/// 여러 경로 한 번에 보기 **전체 화면**(모바일 전용,
/// 피그마 201:91044 / 201:89482 / 201:89987).
///
/// PC·타블렛은 팝업(`w_dataLab_multiRoutePopup_web.dart`)이라 캔버스 옆에 목록이
/// 붙고 **체크하는 즉시** 궤적이 그려진다. 모바일은 캔버스가 화면을 다 쓰고
/// 목록이 바텀시트로 빠져서, 시트에서 고른 뒤 `선택 완료`를 눌러야 반영된다.
///
/// 라우트는 `/ride-multi?from=…&to=…&resort=…&slope=…`. 대시보드가 보고 있던
/// **필터 조건만** 주소에 싣고 목록은 여기서 다시 부른다 — 목록을 arguments로
/// 넘기면 새로고침·주소 공유에서 빈 화면이 된다(대시보드도 `fetchRideList` 한 번으로
/// 전체를 받아 클라이언트에서 거르는 구조라 그대로 재현된다).
library;

import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_rideSelectList_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_bottom_fixed_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_page_header_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 바닥 CTA — 띠에 **배경이 없다**(캔버스가 그대로 비친다). 높이 68 안에
/// 버튼 48이 좌우 10 · 상하 10으로 들어간다(목업 201:91044 픽셀 확인).
const double _kCtaBarH = 68;
const double _kCtaSide = 10;
const double _kCtaH = 48;

/// 아직 아무것도 안 골랐을 때 버튼 바탕 — 흰색이 아니라 gray50(#F5F5F5)이다.
const Color _kCtaOffBg = SDSColor.gray50;

/// 비어 있을 때 캔버스 가운데 배지(목업 140).
const double _kBadgeSize = 140;

/// 캔버스 위 `이미지 저장` 알약 — 경로 보기 화면과 같은 규격.
/// 전용 다운로드 에셋이 없어 아이콘은 구글 Material을 쓴다.
const double _kPillTop = 16;
const double _kPillH = 32;
const double _kPillPadH = 12;
const double _kPillIcon = 16;
const double _kPillIconGap = 2;
const double _kPillFont = 13;
const double _kPillLineH = 16;

/// 선택 시트 — 라이브톡 `게시글 올리기`와 같은 규격(전체폭 + 위만 라운드 16).
/// 높이는 내용만큼 올라오되 화면의 80%까지만 쓴다(사용자 확정).
const double _kSheetRadius = 16;
const double _kSheetMaxHeightRatio = 0.8;
const double _kSheetHandleW = 36;
const double _kSheetHandleH = 4;

/// 시트 안 표 — 목업 201:89482. 좌우 16 기준으로 체크 10 / 시간 50 / 슬로프 120,
/// `소요시간`은 오른쪽 끝에서 10.
const double _kSheetInsetL = 10;
const double _kSheetInsetR = 10;
const double _kSheetGapCheckTime = 20;
const double _kSheetColTimeW = 60;
const double _kSheetGapTimeSlope = 10;

/// 목업은 60인데 실제 값(`14분 52초`)이 안 들어가 말줄임이 된다 → 72로 넓히고
/// 슬로프가 남는 폭을 먹는다.
const double _kSheetColDurW = 72;

class DataLabMultiRouteFullViewWeb extends StatefulWidget {
  const DataLabMultiRouteFullViewWeb({super.key});

  @override
  State<DataLabMultiRouteFullViewWeb> createState() =>
      _DataLabMultiRouteFullViewWebState();
}

class _DataLabMultiRouteFullViewWebState
    extends State<DataLabMultiRouteFullViewWeb> {
  final RideDetailAPI _api = RideDetailAPI();
  final AuthCheckViewModelWeb _authVm = Get.find<AuthCheckViewModelWeb>();
  Worker? _authWorker;

  /// 대시보드에서 넘어온 필터 조건.
  DateTime? _from;
  DateTime? _to;
  int? _resortId;
  int? _slopeId;

  bool _loading = true;
  List<Map<String, dynamic>> _tracks = [];

  /// riding_track_id 누적 선택. 시트에서 고르고 `선택 완료`로 확정한다.
  final Set<int> _selected = {};
  List<RideTrackLine> _lines = [];
  bool _linesLoading = false;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    final p = Get.parameters;
    _from = DateTime.tryParse(p['from'] ?? '');
    _to = DateTime.tryParse(p['to'] ?? '');
    _resortId = int.tryParse(p['resort'] ?? '');
    _slopeId = int.tryParse(p['slope'] ?? '');
    _load();
    // 주소로 바로 들어오면 자동로그인이 아직 안 끝나 user_id가 없다 → 확정되면 다시 받는다.
    _authWorker = ever<WebAuthStatus>(_authVm.statusRx, (status) {
      if (status == WebAuthStatus.authenticated) _load();
    });
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    super.dispose();
  }

  int? get _userId {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user.user_id
        : null;
    return (uid is int) ? uid : int.tryParse('$uid');
  }

  Future<void> _load() async {
    final userId = _userId;
    if (userId == null) {
      // 로그인 확정 전이면 아직 실패로 보지 않는다 — 위 워커가 다시 부른다.
      if (_authVm.status == WebAuthStatus.checking) return;
      setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);
    final res = await _api.fetchRideList(userId: userId);
    if (!mounted) return;
    var rows = <Map<String, dynamic>>[];
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      rows = [
        for (final e in (res.data['tracks'] as List))
          Map<String, dynamic>.from(e),
      ];
    }
    setState(() {
      _tracks = rows.where(_passesFilter).toList();
      _loading = false;
    });
  }

  /// 대시보드와 같은 거르기 규칙(`_filteredTracks`).
  bool _passesFilter(Map<String, dynamic> r) {
    if (_resortId != null && (r['resort_id'] as num?)?.toInt() != _resortId) {
      return false;
    }
    if (_slopeId != null && (r['slope_id'] as num?)?.toInt() != _slopeId) {
      return false;
    }
    final day = DateTime.tryParse(dataLabRideDatePart(dataLabRideWhen(r)));
    if (day == null) return false;
    if (_from != null && day.isBefore(_from!)) return false;
    if (_to != null && day.isAfter(_to!)) return false;
    return true;
  }

  Future<void> _reloadLines() async {
    final req = ++_req;
    final userId = _userId;
    if (_selected.isEmpty || userId == null) {
      setState(() {
        _lines = [];
        _linesLoading = false;
      });
      return;
    }
    setState(() => _linesLoading = true);
    final res = await _api.fetchRideTracks(
      userId: userId,
      ids: _selected.toList(),
    );
    if (!mounted || req != _req) return;
    final lines = <RideTrackLine>[];
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      for (final e in (res.data['tracks'] as List)) {
        lines.add(RideTrackLine.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    setState(() {
      _lines = lines;
      _linesLoading = false;
    });
  }

  void _back() {
    // 주소로 바로 들어오면 돌아갈 화면이 없다 — 데이터랩으로 보낸다.
    final prev = Get.previousRoute;
    if (prev.isNotEmpty && !prev.startsWith(WebRoutes.rideMulti)) {
      Get.back();
    } else {
      Get.offAllNamed(WebRoutes.seasonPass);
    }
  }

  // ───────────────────────── 빌드 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Expanded(
          child: ColoredBox(
            color: DataLabStyle.canvasBg,
            // CTA 띠는 배경이 없어 캔버스 위에 **떠 있다**(목업).
            child: Stack(
              children: [
                Positioned.fill(child: _canvas()),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  // 셸의 오픈채팅이 버튼을 덮지 않게 가리는 높이를 알린다.
                  child: WebBottomFixedBar(
                    opaqueHeight: _kCtaBarH,
                    child: _ctaBar(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 흰 서브헤더 — 웹 공통 규격([WebPageHeader]).
  Widget _header() => ColoredBox(
    color: SDSColor.snowliveWhite,
    child: Padding(
      padding: webSubPagePadding(context, bottom: 16),
      child: WebPageHeader(title: '라이딩 궤적', onBack: _back),
    ),
  );

  Widget _canvas() {
    if (_loading) return const Center(child: DataLabLoadingBox());
    return Stack(
      children: [
        Positioned.fill(child: _canvasBody()),
        // 그릴 궤적이 있을 때만 저장 알약을 띄운다(목업 201:89987).
        if (_lines.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            top: _kPillTop,
            // Row(min)로 감싸야 알약이 글자 폭만큼만 차지한다 —
            // Positioned가 tight 폭을 주면 Material이 그대로 늘어난다.
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [_pill('이미지 저장', _saveImage)],
              ),
            ),
          ),
      ],
    );
  }

  Widget _canvasBody() {
    if (_selected.isEmpty) {
      return const Center(child: _Badge(size: _kBadgeSize));
    }
    if (_linesLoading && _lines.isEmpty) {
      return const Center(child: DataLabLoadingBox());
    }
    return CustomPaint(
      painter: RideMultiTrackPainter(
        lines: _lines,
        background: DataLabStyle.canvasBg,
      ),
      size: Size.infinite,
    );
  }

  Widget _pill(String label, VoidCallback onTap) => Material(
    color: SDSColor.snowliveWhite,
    borderRadius: BorderRadius.circular(_kPillH / 2),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_kPillH / 2),
      child: Container(
        height: _kPillH,
        padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.file_download_outlined,
              size: _kPillIcon,
              color: SDSColor.gray900,
            ),
            const SizedBox(width: _kPillIconGap),
            Text(
              label,
              style: SDSTextStyle.regular.copyWith(
                fontSize: _kPillFont,
                height: _kPillLineH / _kPillFont,
                color: SDSColor.gray900,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // ───────────────────────── 바닥 CTA ─────────────────────────

  /// 아무것도 안 골랐으면 흰 버튼 `라이딩 기록 선택하기`,
  /// 고른 게 있으면 파란 버튼 `선택된 기록 N개`. 둘 다 누르면 시트가 다시 뜬다.
  Widget _ctaBar() {
    final picked = _selected.length;
    final on = picked > 0;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: _kCtaBarH,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _kCtaSide),
            child: SizedBox(
              height: _kCtaH,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _openSheet,
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: on ? SDSColor.snowliveBlue : _kCtaOffBg,
                  disabledBackgroundColor: _kCtaOffBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                child: Text(
                  on ? '선택된 기록 $picked개' : '라이딩 기록 선택하기',
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── 선택 시트 ─────────────────────────

  Future<void> _openSheet() async {
    final picked = await showWebOverlayModal<Set<int>>(
      context: context,
      alignment: Alignment.bottomCenter,
      // 라이브톡 `게시글 올리기`와 같이 전체폭으로 붙인다(기본 여백 24를 없앤다).
      padding: EdgeInsets.zero,
      builder: (ctx, close) =>
          _SelectSheet(tracks: _tracks, initial: _selected, onDone: close),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(picked);
    });
    _reloadLines();
  }

  /// 이미지 저장은 PC 팝업과 같은 상태 — 캔버스 캡처 연결은 아직이다.
  void _saveImage() {
    showWebBoxPopup(
      context: context,
      title: '이미지 저장',
      message: '캔버스 캡처 연결은 다음 단계에서 붙입니다.',
      primaryLabel: '확인',
      filledPrimary: false,
    );
  }
}

/// 비어 있을 때 캔버스 가운데 배지. 원본(600 캔버스)은 둘레에 여백이 있어
/// 목업처럼 확대해 중앙을 자른다(팝업과 같은 방식).
class _Badge extends StatelessWidget {
  final double size;

  const _Badge({required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: ClipRect(
      child: OverflowBox(
        maxWidth: size * DataLabStyle.badgeZoom,
        maxHeight: size * DataLabStyle.badgeZoom,
        child: Image.asset(
          DataLabStyle.badgeAsset,
          width: size * DataLabStyle.badgeZoom,
          height: size * DataLabStyle.badgeZoom,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}

/// 기록 선택 바텀시트(목업 201:89482).
/// 고른 내용은 **`선택 완료`를 눌러야** 바깥으로 넘어간다 — 시트에 가려 캔버스가
/// 안 보이니 즉시 반영해도 보이지 않는다(PC 팝업은 즉시 반영이다).
class _SelectSheet extends StatefulWidget {
  final List<Map<String, dynamic>> tracks;
  final Set<int> initial;
  final void Function([Set<int>? result]) onDone;

  const _SelectSheet({
    required this.tracks,
    required this.initial,
    required this.onDone,
  });

  @override
  State<_SelectSheet> createState() => _SelectSheetState();
}

class _SelectSheetState extends State<_SelectSheet> {
  late final Set<int> _sel = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final groups = dataLabRidesByDate(dataLabSelectableRides(widget.tracks));
    final maxH = MediaQuery.sizeOf(context).height * _kSheetMaxHeightRatio;
    return Material(
      color: SDSColor.snowliveWhite,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(_kSheetRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 핸들 12 → 4 → 24 → 타이틀(시트 상단 40). 라이브톡 핸들 시트와 같다.
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: _kSheetHandleW,
                  height: _kSheetHandleH,
                  decoration: BoxDecoration(
                    color: SDSColor.gray200,
                    borderRadius: BorderRadius.circular(_kSheetHandleH / 2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                '라이딩 기록을 선택해주세요',
                textAlign: TextAlign.center,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 16,
                  color: SDSColor.gray900,
                ),
              ),
              const SizedBox(height: 24),
              Flexible(
                child: groups.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: Text('궤적이 있는 라이딩이 없어요.'),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < groups.length; i++) ...[
                              DataLabRideSelectGroup(
                                group: groups[i],
                                selected: _sel,
                                onToggle: (id) => setState(() {
                                  if (!_sel.remove(id)) _sel.add(id);
                                }),
                                onToggleGroup: (rows) => setState(() {
                                  final ids = rows.map(dataLabRideId).toList();
                                  if (ids.every(_sel.contains)) {
                                    _sel.removeAll(ids);
                                  } else {
                                    _sel.addAll(ids);
                                  }
                                }),
                                insetL: _kSheetInsetL,
                                insetR: _kSheetInsetR,
                                gapCheckTime: _kSheetGapCheckTime,
                                colTimeW: _kSheetColTimeW,
                                gapTimeSlope: _kSheetGapTimeSlope,
                                colDurW: _kSheetColDurW,
                              ),
                              // 그룹 사이 간격(목업 날짜 블록 사이 ≈ 54).
                              if (i != groups.length - 1)
                                const SizedBox(height: 54),
                            ],
                          ],
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  _kCtaSide,
                  10,
                  _kCtaSide,
                  10,
                ),
                child: SizedBox(
                  height: _kCtaH,
                  child: ElevatedButton(
                    onPressed: () => widget.onDone(_sel),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: SDSColor.snowliveBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    child: Text(
                      '선택 완료',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.snowliveWhite,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
