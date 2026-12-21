import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/util/realtime_overlay.dart';
import 'package:com.snowlive/core/viewmodel/liveTalk/vm_liveTalk.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

/// 실시간현황 촬영 화면.
/// 사진: 카메라 → 정방형 크롭(dart:ui) → 캡션/워터마크 오버레이 미리보기 → 업로드.
/// 영상: 카메라 최대 5초 녹화 → 정방형 박스(cover) 미리보기 → 업로드.
/// 캡션·워터마크는 "위젯 오버레이"로만 표시하고 픽셀/영상에 굽지 않는다.
class RealtimeCaptureView extends StatefulWidget {
  final bool isVideo;

  /// 커스텀 카메라(RealtimeCameraView)에서 이미 촬영해 넘긴 파일.
  /// 있으면 image_picker로 다시 카메라를 열지 않고 이 파일로 바로 미리보기한다.
  /// (사진은 여기서 정방형 크롭, 영상은 그대로 사용)
  final File? prefilledFile;
  const RealtimeCaptureView({
    Key? key,
    this.isVideo = false,
    this.prefilledFile,
  }) : super(key: key);

  @override
  State<RealtimeCaptureView> createState() => _RealtimeCaptureViewState();
}

class _RealtimeCaptureViewState extends State<RealtimeCaptureView> {
  final LiveTalkViewModel _liveTalkViewModel = Get.find<LiveTalkViewModel>();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();
  final ResortHomeViewModel _resortHomeViewModel =
      Get.find<ResortHomeViewModel>();
  final ImagePicker _picker = ImagePicker();

  File? _squareFile; // 크롭된 정방형 사진
  File? _videoFile; // 녹화된 영상(최대 5초)
  VideoPlayerController? _videoController;
  bool _processing = true; // 촬영/크롭 처리 중
  bool _uploading = false;
  bool _anonymous = false; // 익명 게시(닉네임=익명·프로필 기본). 마지막 선택을 기억.

  // 촬영본에 함께 올릴 본문(선택). 피드에서는 사진/영상 아래에 표시된다.
  final TextEditingController _contentController = TextEditingController();

  // 익명 체크 상태를 기기에 영속화 — 한번 체크해서 올리면 다음에도 체크 상태.
  static const String _kAnonPrefKey = 'realtime_anonymous';

  // 촬영 시점 컨텍스트 스냅샷
  DateTime _capturedAt = DateTime.now();
  String? _resortName;
  int? _resortId;
  String? _slopeName;
  int? _slopeId;

  bool get _hasMedia =>
      widget.isVideo ? _videoFile != null : _squareFile != null;

  @override
  void initState() {
    super.initState();
    _loadAnonPref();
    if (widget.prefilledFile != null) {
      // 커스텀 카메라에서 촬영물을 받은 경우: image_picker를 열지 않고 바로 처리.
      WidgetsBinding.instance.addPostFrameCallback((_) => _processPrefilled());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openCamera());
    }
  }

  /// 커스텀 카메라에서 넘어온 파일 처리(사진=정방형 크롭, 영상=그대로).
  Future<void> _processPrefilled() async {
    setState(() => _processing = true);
    try {
      final f = widget.prefilledFile!;
      _snapshotContext();
      if (widget.isVideo) {
        await _videoController?.dispose();
        final controller = VideoPlayerController.file(f);
        await controller.initialize();
        await controller.setLooping(true);
        await controller.setVolume(0);
        await controller.play();
        if (!mounted) {
          controller.dispose();
          return;
        }
        setState(() {
          _videoFile = f;
          _videoController = controller;
          _processing = false;
        });
      } else {
        final bytes = await f.readAsBytes();
        final square = await _cropToSquare(bytes);
        if (!mounted) return;
        setState(() {
          _squareFile = square;
          _processing = false;
        });
      }
    } catch (e) {
      print('prefilled 처리 실패: $e');
      if (mounted) {
        Get.back(result: false); // 카메라로 복귀
      }
    }
  }

  Future<void> _loadAnonPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_kAnonPrefKey) ?? false;
      if (mounted && saved != _anonymous) setState(() => _anonymous = saved);
    } catch (_) {}
  }

  Future<void> _toggleAnon() async {
    final next = !_anonymous;
    setState(() => _anonymous = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kAnonPrefKey, next); // 선택 즉시 기억 → 다음에도 유지
    } catch (_) {}
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _snapshotContext() {
    _capturedAt = DateTime.now();
    // 스키장명·슬로프명은 모두 '닉네임'으로 표기(캡션/피드 공통).
    _resortName =
        _resortHomeViewModel.currentResortNickname ??
        (_resortHomeViewModel.resort_info['nickname'] as String?) ??
        (_resortHomeViewModel.resort_info['fullname'] as String?);
    _resortId =
        _resortHomeViewModel.currentResortId ??
        _userViewModel.user.instant_resort;
    // 슬로프명 = '현재 좌표가 들어있는 슬로프 폴리곤'의 닉네임(세션 여부와 무관).
    //  - 슬로프 폴리곤 안: 그 슬로프 닉네임 표시
    //  - 슬로프 밖(스키장 경계 안): null → 캡션은 스키장명만
    _slopeName = _resortHomeViewModel.currentRidingSlopeNickname;
    _slopeId = _resortHomeViewModel.currentRidingSlopeId;
  }

  Future<void> _openCamera() async {
    setState(() => _processing = true);
    try {
      if (widget.isVideo) {
        await _recordVideo();
      } else {
        await _takePhoto();
      }
    } catch (e) {
      print('realtime capture error: $e');
      if (!mounted) return;
      if (!_hasMedia) {
        Get.back();
        Get.snackbar(
          '오류',
          widget.isVideo ? '영상 촬영에 실패했습니다.' : '사진 촬영에 실패했습니다.',
        );
      } else {
        setState(() => _processing = false);
      }
    }
  }

  Future<void> _takePhoto() async {
    // 무압축 — image_picker의 재압축을 끈다(원본 그대로). 이후 정방형 크롭(PNG 무손실)
    // → 업로드 단계에서 한 번만 JPEG(품질 90/1440)로 압축한다.
    final XFile? shot = await _picker.pickImage(
      source: ImageSource.camera,
    );
    if (shot == null) {
      if (!_hasMedia && mounted) {
        Get.back();
      } else if (mounted) {
        setState(() => _processing = false);
      }
      return;
    }

    final bytes = await shot.readAsBytes();
    final square = await _cropToSquare(bytes);
    _snapshotContext();

    if (!mounted) return;
    setState(() {
      _squareFile = square;
      _processing = false;
    });
  }

  Future<void> _recordVideo() async {
    final XFile? shot = await _picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(seconds: 5),
    );
    if (shot == null) {
      if (!_hasMedia && mounted) {
        Get.back();
      } else if (mounted) {
        setState(() => _processing = false);
      }
      return;
    }

    final file = File(shot.path);
    _snapshotContext();

    // 이전 컨트롤러 정리 후 새 영상 로드(루프·무음 미리보기)
    await _videoController?.dispose();
    final controller = VideoPlayerController.file(file);
    await controller.initialize();
    await controller.setLooping(true);
    await controller.setVolume(0);
    await controller.play();

    if (!mounted) {
      controller.dispose();
      return;
    }
    setState(() {
      _videoFile = file;
      _videoController = controller;
      _processing = false;
    });
  }

  /// dart:ui로 중앙 정방형 크롭 → 임시 PNG 파일.
  Future<File> _cropToSquare(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final ui.Image src = frame.image;

    final double w = src.width.toDouble();
    final double h = src.height.toDouble();
    final double side = w < h ? w : h;
    final double dx = (w - side) / 2.0;
    final double dy = (h - side) / 2.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final srcRect = Rect.fromLTWH(dx, dy, side, side);
    final dstRect = Rect.fromLTWH(0, 0, side, side);
    canvas.drawImageRect(src, srcRect, dstRect, Paint());
    final picture = recorder.endRecording();
    final ui.Image out = await picture.toImage(side.round(), side.round());
    final byteData = await out.toByteData(format: ui.ImageByteFormat.png);
    final outBytes = byteData!.buffer.asUint8List();

    final tempDir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${tempDir.path}/realtime_$ts.png');
    await file.writeAsBytes(outBytes);
    return file;
  }

  String _formatTime(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _upload() async {
    if (!_hasMedia || _uploading) return;
    // 키보드가 떠 있으면 내려 UX 정리.
    FocusScope.of(context).unfocus();
    setState(() => _uploading = true);

    final String content = _contentController.text.trim();

    final bool ok;
    if (widget.isVideo) {
      ok = await _liveTalkViewModel.uploadRealtimeVideo(
        videoFile: _videoFile!,
        content: content,
        resortId: _resortId,
        resortName: _resortName,
        slopeId: _slopeId,
        slopeName: _slopeName,
        capturedAt: _capturedAt,
        isAnonymous: _anonymous,
      );
    } else {
      ok = await _liveTalkViewModel.uploadRealtimePhoto(
        squareFile: _squareFile!,
        content: content,
        resortId: _resortId,
        resortName: _resortName,
        slopeId: _slopeId,
        slopeName: _slopeName,
        capturedAt: _capturedAt,
        isAnonymous: _anonymous,
      );
    }

    if (!mounted) return;
    if (ok) {
      // 피드는 업로드 메서드 내부에서 새로고침됨. 커스텀 카메라 경로면 결과(true)를 돌려줘
      // 카메라 화면도 함께 닫히게 한다.
      Get.back(result: widget.prefilledFile != null ? true : null);
    } else {
      setState(() => _uploading = false);
    }
  }

  /// '다시찍기' — 커스텀 카메라 경로면 카메라로 복귀(result:false), 아니면 image_picker 재오픈.
  void _retake() {
    if (widget.prefilledFile != null) {
      Get.back(result: false);
    } else {
      _openCamera();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SDSColor.snowliveBlack,
      appBar: AppBar(
        backgroundColor: SDSColor.snowliveBlack,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: SDSColor.snowliveWhite),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '실시간현황',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 16,
            color: SDSColor.snowliveWhite,
          ),
        ),
        centerTitle: true,
      ),
      body: _processing
          ? const Center(
              child: CircularProgressIndicator(color: SDSColor.snowliveWhite),
            )
          : (!_hasMedia ? const SizedBox.shrink() : _buildPreview()),
    );
  }

  Widget _buildPreview() {
    return Column(
      children: [
        // 미디어 + 입력폼 — 키보드가 올라오면 스크롤되게 해 겹침/오버플로를 막는다.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 16),
                // 정방형 미디어 + 오버레이(캡션·워터마크)
                AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildMedia(),

                        // 하단 캡션 줄 — 좌측 스키장·시각 + 우측 로고
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildCaptionOverlay(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // 본문 입력(선택) — 미리보기 아래. 피드에선 사진/영상 아래에 표시.
                _buildContentField(),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        // 버튼 영역 — 하단 시스템바/탭바에 가리지 않게 safe-area 인셋만큼 띄운다.
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            20 + MediaQuery.of(context).padding.bottom,
          ),
          // 익명(좌) → 다시찍기 → 업로드(우) 순.
          child: Row(
            children: [
              _buildAnonToggle(),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _uploading ? null : _retake,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: SDSColor.gray800,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: Text(
                        '다시찍기',
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 15,
                          color: SDSColor.snowliveWhite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _uploading ? null : _upload,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: SDSColor.snowliveBlue,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: _uploading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: SDSColor.snowliveWhite,
                              ),
                            )
                          : Text(
                              '업로드',
                              style: SDSTextStyle.bold.copyWith(
                                fontSize: 15,
                                color: SDSColor.snowliveWhite,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 익명 체크 토글 — 버튼 줄 맨 왼쪽. 체크 시 닉네임=익명·프로필 기본으로 게시.
  Widget _buildAnonToggle() {
    return GestureDetector(
      onTap: _uploading ? null : _toggleAnon,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: SDSColor.gray800,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AnonCheck(checked: _anonymous),
            const SizedBox(width: 6),
            Text(
              '익명',
              style: SDSTextStyle.bold.copyWith(
                fontSize: 14,
                color: _anonymous ? SDSColor.snowliveWhite : SDSColor.gray300,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 본문 입력폼(선택) — 어두운 배경에 맞춘 회색 박스. 최대 200자.
  Widget _buildContentField() {
    return Container(
      decoration: BoxDecoration(
        color: SDSColor.gray800,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: TextField(
        controller: _contentController,
        enabled: !_uploading,
        minLines: 1,
        maxLines: 4,
        maxLength: 200,
        cursorColor: SDSColor.snowliveBlue,
        textInputAction: TextInputAction.newline,
        style: SDSTextStyle.regular.copyWith(
          fontSize: 15,
          color: SDSColor.snowliveWhite,
          height: 1.4,
        ),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          counterText: '',
          hintText: '내용을 입력해주세요(선택)',
          hintStyle: SDSTextStyle.regular.copyWith(
            fontSize: 15,
            color: SDSColor.gray500,
          ),
        ),
      ),
    );
  }

  Widget _buildMedia() {
    if (widget.isVideo) {
      final c = _videoController;
      if (c == null || !c.value.isInitialized) {
        return const ColoredBox(color: SDSColor.snowliveBlack);
      }
      // 정방형 박스를 꽉 채우도록 center-crop(cover)
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: c.value.size.width,
          height: c.value.size.height,
          child: VideoPlayer(c),
        ),
      );
    }
    return Image.file(_squareFile!, fit: BoxFit.cover);
  }

  /// 하단 워터마크 줄 — **좌측 스키장·날짜 + 우측 로고**, 아래 끝을 맞춘다.
  /// ⚠️ 값은 realtime_overlay.dart(실제로 굽는 쪽)와 같아야 한다.
  Widget _buildCaptionOverlay() {
    final resort = (_resortName != null && _resortName!.isNotEmpty)
        ? _resortName!
        : '';
    final firstLine = (_slopeName != null && _slopeName!.isNotEmpty)
        ? '$resort · ${_slopeName!}'
        : resort;

    const shadow = [
      Shadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 1)),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(left: 16, right: 16, top: 14, bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withOpacity(0.45)],
        ),
      ),
      child: Row(
        // 아래 끝을 맞추면 글자 디센더 여백과 로고 PNG 여백이 달라 어긋나 보여
        // 세로 가운데로 맞춘다(굽는 쪽과 같은 규칙).
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (firstLine.isNotEmpty)
                  Text(
                    firstLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 14,
                      color: SDSColor.snowliveWhite,
                      shadows: shadow,
                    ),
                  ),
                const SizedBox(height: 1),
                Text(
                  _formatTime(_capturedAt),
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 13,
                    color: SDSColor.snowliveWhite,
                    shadows: shadow,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Opacity(
            opacity: 0.7,
            child: Image.asset(
              'assets/imgs/logos/snowlive_logo_stacked.png',
              height: kRealtimeLogoH,
            ),
          ),
        ],
      ),
    );
  }
}

/// 익명 체크 아이콘 — **어두운 배경용** 색(데이터랩 다크 체크와 같은 값).
/// 체크 `snowliveBlue` 원 + 흰 체크 / 미체크 `gray700` 원 + `gray500` 체크.
/// 기존 `icon_check_unfilled.png`는 밝은 배경용이라 검은 알약 위에서 밝은
/// 덩어리로 떠 보여서 코드로 그린다.
class _AnonCheck extends StatelessWidget {
  const _AnonCheck({required this.checked});

  final bool checked;

  static const double _size = 22;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(_size, _size),
      painter: _AnonCheckPainter(
        fill: checked ? SDSColor.snowliveBlue : SDSColor.gray700,
        stroke: checked ? SDSColor.snowliveWhite : SDSColor.gray500,
      ),
    );
  }
}

class _AnonCheckPainter extends CustomPainter {
  const _AnonCheckPainter({required this.fill, required this.stroke});

  final Color fill;
  final Color stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // 목업 기준 24 박스의 좌표를 실제 크기로 환산한다.
    final k = size.width / 24;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      12 * k,
      Paint()..color = fill,
    );
    final path = Path()
      ..moveTo(6.5 * k, 11.5 * k)
      ..lineTo(11 * k, 16 * k)
      ..lineTo(18.5 * k, 8.5 * k);
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_AnonCheckPainter old) =>
      old.fill != fill || old.stroke != stroke;
}
