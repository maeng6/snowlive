import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_realtime_capture.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

/// 실시간현황 전용 **정방형 커스텀 카메라**.
/// - 뷰파인더가 1:1(정방형)로 보인다(OS 카메라의 4:3/16:9 확인화면을 거치지 않음).
/// - 셔터 **탭 = 사진**, **꾹 누르기 = 최대 5초 영상**(떼면 바로 종료).
/// - 촬영물은 미리보기 화면(RealtimeCaptureView)으로 넘겨 캡션/워터마크 얹고 업로드.
class RealtimeCameraView extends StatefulWidget {
  const RealtimeCameraView({Key? key}) : super(key: key);

  @override
  State<RealtimeCameraView> createState() => _RealtimeCameraViewState();
}

class _RealtimeCameraViewState extends State<RealtimeCameraView>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initializing = true;
  bool _initError = false;
  bool _permDenied = false; // 카메라 권한 거부
  bool _recording = false;
  bool _busy = false; // 촬영/정지 처리 중 중복 방지
  Timer? _autoStopTimer;
  Timer? _tickTimer;
  int _elapsedMs = 0;
  static const int _maxVideoMs = 5000;

  /// 카운트다운 링 갱신 주기.
  static const int _tickMs = 33;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoStopTimer?.cancel();
    _tickTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      c.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    setState(() {
      _initializing = true;
      _initError = false;
      _permDenied = false;
    });
    try {
      // 카메라 + 마이크(영상 소리) 런타임 권한을 **명시적으로** 요청한다.
      // iOS/Android 모두 시스템 권한 팝업이 뜬다. (안드로이드에서 '권한 없음'으로 실패하던 원인:
      //  camera 플러그인 initialize만으론 런타임 요청이 안 떠서 → 여기서 먼저 요청)
      final camStatus = await Permission.camera.request();
      final micStatus = await Permission.microphone.request();
      if (!camStatus.isGranted) {
        if (!mounted) return;
        setState(() {
          _initializing = false;
          _permDenied = true;
        });
        return;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('no_camera', '사용 가능한 카메라 없음');
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: micStatus.isGranted, // 마이크 허용 시 영상 소리 녹음(거부돼도 무음으로 촬영 가능)
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (e) {
      print('카메라 초기화 실패: $e');
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _initError = true;
      });
    }
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy || _recording) return;
    HapticFeedback.lightImpact(); // 즉시 반응감
    setState(() => _busy = true);
    try {
      final XFile shot = await c.takePicture();
      await _openPreview(File(shot.path), isVideo: false);
    } catch (e) {
      print('사진 촬영 실패: $e');
      Get.snackbar('오류', '사진 촬영에 실패했습니다.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startVideo() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy || _recording) return;
    try {
      await c.startVideoRecording();
      _elapsedMs = 0;
      setState(() => _recording = true);
      // 카운트다운 링이 부드럽게 줄도록 촘촘히 틱.
      _tickTimer = Timer.periodic(const Duration(milliseconds: _tickMs), (_) {
        _elapsedMs += _tickMs;
        if (mounted) setState(() {});
      });
      _autoStopTimer = Timer(const Duration(milliseconds: _maxVideoMs), _stopVideo);
    } catch (e) {
      print('영상 녹화 시작 실패: $e');
      Get.snackbar('오류', '영상 촬영에 실패했습니다.');
      setState(() => _recording = false);
    }
  }

  Future<void> _stopVideo() async {
    final c = _controller;
    if (c == null || !_recording || _busy) return;
    setState(() => _busy = true);
    _autoStopTimer?.cancel();
    _tickTimer?.cancel();
    try {
      final XFile f = await c.stopVideoRecording();
      _recording = false;
      await _openPreview(File(f.path), isVideo: true);
    } catch (e) {
      print('영상 녹화 정지 실패: $e');
      Get.snackbar('오류', '영상 저장에 실패했습니다.');
    } finally {
      if (mounted) setState(() {
        _busy = false;
        _recording = false;
      });
    }
  }

  /// 촬영물을 미리보기로 넘긴다. 업로드 성공(result==true)이면 카메라도 닫아 피드로 복귀,
  /// '다시찍기'(result!=true)면 이 카메라 화면이 그대로 남아 즉시 재촬영.
  Future<void> _openPreview(File file, {required bool isVideo}) async {
    final result = await Get.to<bool>(
      () => RealtimeCaptureView(prefilledFile: file, isVideo: isVideo),
    );
    if (result == true && mounted) {
      Get.back(); // 카메라 닫기 → 실시간현황 피드로
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SDSColor.snowliveBlack,
      body: SafeArea(
        child: _initializing
            ? const Center(
                child: CircularProgressIndicator(color: SDSColor.snowliveWhite))
            : _permDenied
                ? _buildPermDenied()
                : (_initError || _controller == null)
                    ? _buildError()
                    : _buildCamera(),
      ),
    );
  }

  Widget _buildPermDenied() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('카메라 권한이 필요해요.\n설정에서 카메라를 허용해주세요.',
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular
                  .copyWith(color: SDSColor.snowliveWhite, fontSize: 14, height: 1.4)),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () => Get.back(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: SDSColor.gray800,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text('닫기',
                      style: SDSTextStyle.bold.copyWith(
                          color: SDSColor.snowliveWhite, fontSize: 14)),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => openAppSettings(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: SDSColor.snowliveBlue,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text('설정 열기',
                      style: SDSTextStyle.bold.copyWith(
                          color: SDSColor.snowliveWhite, fontSize: 14)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('카메라를 열 수 없습니다.\n카메라 권한을 확인해주세요.',
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular
                  .copyWith(color: SDSColor.snowliveWhite, fontSize: 14)),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => Get.back(),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: SDSColor.gray800,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text('닫기',
                  style: SDSTextStyle.bold
                      .copyWith(color: SDSColor.snowliveWhite, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCamera() {
    return Column(
      children: [
        // 상단 바: 닫기
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: SDSColor.snowliveWhite),
                onPressed: _recording ? null : () => Get.back(),
              ),
              const Spacer(),
            ],
          ),
        ),
        const Spacer(),
        // 정방형 뷰파인더
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              alignment: Alignment.center,
              children: [
                _squareViewfinder(),
                // 남은 시간 안내. **화면에만** 그려지고 녹화본에는 안 들어간다
                // (카메라가 센서 영상을 직접 인코딩한다).
                if (_recording) _buildCountdown(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // 녹화 중 경과/안내
        _recording ? _buildRecIndicator() : _buildHint(),
        const Spacer(),
        // 셔터(탭=사진 / 꾹=최대 5초 영상)
        Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: _buildShutter(),
        ),
      ],
    );
  }

  Widget _squareViewfinder() {
    final c = _controller!;
    final preview = c.value.previewSize;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.cover,
            // previewSize는 가로기준(가로>세로)이라 세로화면에선 가로/세로를 바꿔 넣고
            // cover로 정방형을 가득 채워(넘치는 부분은 크롭) 1:1 뷰파인더를 만든다.
            child: SizedBox(
              width: preview?.height ?? 1,
              height: preview?.width ?? 1,
              child: CameraPreview(c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHint() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '한 번 누르면 사진 촬영',
          textAlign: TextAlign.center,
          style: SDSTextStyle.regular.copyWith(
            color: SDSColor.snowliveWhite.withOpacity(0.85),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '꾹 눌러서 영상 촬영 (최대 5초)',
          textAlign: TextAlign.center,
          style: SDSTextStyle.regular.copyWith(
            color: SDSColor.snowliveWhite.withOpacity(0.85),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  /// 남은 초는 가운데 카운트다운 링이 알려주므로 여기선 표시하지 않는다.
  Widget _buildRecIndicator() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(
            color: Colors.redAccent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text('촬영 중…',
            style: SDSTextStyle.bold
                .copyWith(color: SDSColor.snowliveWhite, fontSize: 13)),
      ],
    );
  }

  /// 가운데 카운트다운 — 원 게이지가 줄고 안에 남은 초가 바뀐다.
  Widget _buildCountdown() {
    final remainMs = (_maxVideoMs - _elapsedMs).clamp(0, _maxVideoMs);
    return IgnorePointer(
      child: SizedBox(
        width: _kCountdownSize,
        height: _kCountdownSize,
        child: CustomPaint(
          painter: _CountdownPainter(progress: remainMs / _maxVideoMs),
          child: Center(
            child: Text(
              '${(remainMs / 1000).ceil()}',
              style: SDSTextStyle.extraBold.copyWith(
                fontSize: 40,
                height: 1,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShutter() {
    // 기본 GestureDetector의 롱프레스 판정(500ms)은 "꾹 눌렀는데 늦게 시작"의 원인.
    // 커스텀 LongPressGestureRecognizer로 판정시간을 180ms로 줄이고, 시작 즉시 햅틱 + 녹화.
    return RawGestureDetector(
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          () => TapGestureRecognizer(),
          (r) {
            // onTapDown으로 '누르는 즉시' 햅틱 → 촬영 반응이 바로 오는 느낌.
            r.onTapDown = _busy ? null : (_) => HapticFeedback.selectionClick();
            r.onTap = _busy ? null : _takePhoto;
          },
        ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
              duration: const Duration(milliseconds: 180)),
          (r) {
            r.onLongPressStart = (_) {
              if (_busy || _recording) return;
              HapticFeedback.mediumImpact(); // 꾹 누른 즉시 진동
              _startVideo(); // 바로 녹화 시작
            };
            r.onLongPressEnd = (_) {
              if (_recording) _stopVideo();
            };
          },
        ),
      },
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.transparent,
          border: Border.all(
            color: _recording ? Colors.redAccent : SDSColor.snowliveWhite,
            width: 4,
          ),
        ),
        child: Center(
          child: Container(
            width: _recording ? 34 : 62,
            height: _recording ? 34 : 62,
            decoration: BoxDecoration(
              color: _recording ? Colors.redAccent : SDSColor.snowliveWhite,
              borderRadius:
                  BorderRadius.circular(_recording ? 8 : 31),
            ),
          ),
        ),
      ),
    );
  }
}

/// 카운트다운 링 지름.
const double _kCountdownSize = 96;

/// 남은 시간 원 게이지. [progress] 1 → 0으로 줄어든다.
class _CountdownPainter extends CustomPainter {
  const _CountdownPainter({required this.progress});

  final double progress;

  static const double _stroke = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - _stroke) / 2;

    // 숫자가 밝은 눈밭 위에서도 읽히도록 뒤에 어두운 원을 깐다.
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.black.withOpacity(0.35),
    );
    // 트랙(지나간 자리)은 그리지 않는다 — 남은 만큼만 보이게.
    // 남은 시간 아크 — 12시에서 시작해 시계방향으로 줄어든다.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..color = SDSColor.snowliveWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(_CountdownPainter old) => old.progress != progress;
}
