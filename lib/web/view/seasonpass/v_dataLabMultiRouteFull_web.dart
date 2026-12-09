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

import 'dart:typed_data';

import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_saving_overlay_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_icons_web.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/datalab_route_capture_web.dart';
import 'package:com.snowlive/web/util/datalab_map_capture_web.dart';
import 'package:com.snowlive/web/util/web_image_save_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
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
const double _kPillGap = 8; // 세로 알약 간격(경로 보기와 동일)
const double _kPillH = 34;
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
  bool _saving = false;
  bool _linesLoading = false;
  int _req = 0;

  /// 지표 표시(선택된 기록들의 **평균치**).
  final Set<String> _metrics = {};
  bool _metricMenuOpen = false;

  /// 턴 점 / 턴 반경 오버레이(경로 보기와 동일 토글·동일 prefs 공유).
  bool _showTurns = false;
  bool _showRadius = false;

  @override
  void initState() {
    super.initState();
    final p = Get.parameters;
    _from = DateTime.tryParse(p['from'] ?? '');
    _to = DateTime.tryParse(p['to'] ?? '');
    _resortId = int.tryParse(p['resort'] ?? '');
    _slopeId = int.tryParse(p['slope'] ?? '');
    _loadMetrics();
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

  Future<void> _loadMetrics() async {
    final m = await DataLabTogglePrefs.getMetrics();
    final t = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kTurns);
    final r = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kRadius);
    if (!mounted) return;
    setState(() {
      _metrics
        ..clear()
        ..addAll(m);
      _showTurns = t;
      _showRadius = r;
    });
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
    return Stack(
      children: [
        Column(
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
        ),
        // 이미지 저장 중 — 전체 화면 커스텀 로딩(탭 차단).
        if (_saving) const Positioned.fill(child: DataLabSavingOverlay()),
      ],
    );
  }

  /// 흰 서브헤더 — 웹 공통 규격([WebPageHeader]).
  Widget _header() => ColoredBox(
    color: SDSColor.snowliveWhite,
    child: Padding(
      padding: webSubPagePadding(context, bottom: 16),
      child: WebPageHeader(title: '라이딩 경로', onBack: _back),
    ),
  );

  Widget _canvas() {
    if (_loading) return const Center(child: DataLabLoadingBox());
    return Stack(
      children: [
        Positioned.fill(child: _canvasBody()),
        // 좌상단 **세로 알약 열** — 경로 보기와 동일(지표·턴·반경·이미지 저장).
        // 라이딩 기록을 선택(궤적 표시)했을 때만 보인다(사용자 확정).
        if (_lines.isNotEmpty)
          Positioned(left: 12, top: _kPillTop, child: _pillColumn()),
        // 선택 기록들의 지표 평균(우상단).
        if (_metrics.isNotEmpty && _lines.isNotEmpty)
          Positioned(
            top: _kPillTop + _kPillH + 10,
            right: 12,
            child: _avgMetricsPanel(),
          ),
        // 지표 선택 메뉴 — 바깥 탭으로 닫기.
        if (_metricMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _metricMenuOpen = false),
            ),
          ),
        if (_metricMenuOpen)
          Positioned(
            left: 12,
            top: _kPillTop + _kPillH + 8,
            child: DataLabMetricMenu(
              selected: _metrics,
              onToggle: (k) {
                setState(() {
                  if (!_metrics.add(k)) _metrics.remove(k);
                });
                DataLabTogglePrefs.setMetrics(_metrics);
              },
            ),
          ),
      ],
    );
  }

  /// 좌상단 **세로** 알약 열 — 경로 보기와 똑같이 지표·턴·반경·이미지 저장(PC·모바일 공통).
  Widget _pillColumn() {
    final items = <Widget>[
      _metricTogglePill(),
      _toggleChip('턴', _showTurns, () {
        setState(() => _showTurns = !_showTurns);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kTurns, _showTurns);
      }),
      _toggleChip('반경', _showRadius, () {
        setState(() => _showRadius = !_showRadius);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kRadius, _showRadius);
      }),
      // 흰 음영 조절 '배경' 버튼(JS 오버레이)이 반경 바로 밑(index 3)에 뜨므로
      // 같은 자리에 빈칸을 둬 '이미지 저장'이 한 칸 밀리게 한다(안 그러면 겹쳐 가려짐).
      const SizedBox(height: _kPillH),
      // 영상 저장은 제거 — 이미지 저장만(사용자 요청). 지도 배경 PNG 저장.
      _pill(_saving ? '저장 중…' : '이미지 저장',
          _saving ? () {} : () => _save(false)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: _kPillGap),
          items[i],
        ],
      ],
    );
  }

  /// 좌상단 지표 토글 알약 — **경로 보기와 똑같은** 흰 알약(가운데 정렬 글자).
  /// 켜지면 검정 채움 + 흰 글자. 지도 위에서도 보이게 옅은 테두리를 둔다.
  Widget _metricTogglePill() {
    final on = _metrics.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _metricMenuOpen = !_metricMenuOpen),
        borderRadius: BorderRadius.circular(_kPillH / 2),
        child: Container(
          height: _kPillH,
          padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
            borderRadius: BorderRadius.circular(_kPillH / 2),
            border: Border.all(
                color: on ? SDSColor.gray900 : SDSColor.gray200),
          ),
          child: Text(
            '지표',
            style: SDSTextStyle.bold.copyWith(
              fontSize: _kPillFont,
              height: _kPillLineH / _kPillFont,
              color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
            ),
          ),
        ),
      ),
    );
  }

  /// 턴·반경 토글 칩 — 지표 알약과 동일 규격(켜지면 검정 채움 + 흰 글자).
  Widget _toggleChip(String label, bool on, VoidCallback onTap) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(_kPillH / 2),
          child: Container(
            height: _kPillH,
            padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
              borderRadius: BorderRadius.circular(_kPillH / 2),
              border:
                  Border.all(color: on ? SDSColor.gray900 : SDSColor.gray200),
            ),
            child: Text(
              label,
              style: SDSTextStyle.bold.copyWith(
                fontSize: _kPillFont,
                height: _kPillLineH / _kPillFont,
                color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
              ),
            ),
          ),
        ),
      );

  /// 선택된 궤적들 지표의 **평균치** 패널.
  Widget _avgMetricsPanel() {
    final rows = <Widget>[];
    for (final (key, label) in kDataLabMetricDefs) {
      if (!_metrics.contains(key)) continue;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: SDSTextStyle.regular.copyWith(
                    fontSize: 12,
                    color: SDSColor.snowliveWhite.withOpacity(0.7))),
            const SizedBox(width: 8),
            Text(_avgMetric(key),
                style: SDSTextStyle.bold.copyWith(
                    fontSize: 12, color: SDSColor.snowliveWhite)),
          ],
        ),
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text('선택 ${_lines.length}개 평균',
                style: SDSTextStyle.bold.copyWith(
                    fontSize: 11,
                    color: SDSColor.snowliveWhite.withOpacity(0.6))),
          ),
          ...rows,
        ],
      ),
    );
  }

  String _avgMetric(String key) {
    double? avg(Iterable<num?> xs) {
      final v = xs.whereType<num>().map((e) => e.toDouble()).toList();
      if (v.isEmpty) return null;
      return v.reduce((a, b) => a + b) / v.length;
    }

    String n(double v) =>
        v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
    switch (key) {
      case 'max':
        final a = avg(_lines.map((l) => l.maxSpeed));
        return a == null ? '-' : '${n(a)}km/h';
      case 'avg':
        final a = avg(_lines.map((l) => l.avgSpeed));
        return a == null ? '-' : '${n(a)}km/h';
      case 'count':
        final a = avg(_lines.map((l) => l.turnCount));
        return a == null ? '-' : '${a.round()}';
      case 'short':
        final a = avg(_lines.map((l) => l.turnShort));
        return a == null ? '-' : '${a.round()}';
      case 'medium':
        final a = avg(_lines.map((l) => l.turnMedium));
        return a == null ? '-' : '${a.round()}';
      case 'long':
        final a = avg(_lines.map((l) => l.turnLong));
        return a == null ? '-' : '${a.round()}';
      case 'radius':
        final a = avg(_lines.map((l) => l.turnRadiusAvg));
        return a == null ? '-' : '${a.toStringAsFixed(1)}m';
      case 'balance':
        final a = avg(_lines.map((l) => l.turnSymmetry));
        return a == null ? '-' : '${a.round()}%';
    }
    return '-';
  }

  Widget _canvasBody() {
    if (_selected.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Badge(size: _kBadgeSize),
            const SizedBox(height: 16),
            Text(
              '라이딩 기록을 선택해주세요',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: SDSColor.snowliveWhite.withOpacity(0.8),
              ),
            ),
          ],
        ),
      );
    }
    if (_linesLoading && _lines.isEmpty) {
      return const Center(child: DataLabLoadingBox());
    }
    // 카카오 위성지도 위 누적 궤적(어드민 라이딩 조회와 동일 스타일, 사용자 확정).
    return LayoutBuilder(
      builder: (_, c) => KakaoMultiTrackMapView(
        lines: _lines,
        height: c.maxHeight,
        showTurns: _showTurns,
        showRadius: _showRadius,
        // 흰 음영 조절 '배경' 버튼을 좌상단 알약열(지표·턴·반경) 아래 = 반경 밑으로 내려
        // 가려지지 않게 한다(index 3).
        shadeButtonTop: _kPillTop + 3 * (_kPillH + _kPillGap),
      ),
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
            const DataLabDownloadIcon(size: _kPillIcon, color: SDSColor.gray900),
            const SizedBox(width: _kPillIconGap),
            Text(
              label,
              textAlign: TextAlign.center,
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

  /// 누적 궤적을 오프스크린 렌더해 이미지(PNG)·영상(GIF)으로 저장한다.
  Future<void> _save(bool video) async {
    if (_saving || _lines.isEmpty) return;
    setState(() => _saving = true);
    try {
      // 파일명 날짜·시간 = 선택한 라이딩 중 가장 이른 기록 시각(KST). 없으면 현재시각.
      DateTime? earliest;
      for (final l in _lines) {
        final rt = l.rideTime;
        if (rt != null && (earliest == null || rt.isBefore(earliest))) {
          earliest = rt;
        }
      }
      final stamp = rideFileStamp(earliest);
      if (video) {
        final bytes = await captureMultiRouteGif(_lines,
            showTurns: _showTurns, showRadius: _showRadius);
        await saveWebBytesToDevice(
            bytes: bytes,
            filename: 'snowlive_routes_$stamp.gif',
            mime: 'image/gif');
      } else {
        // 이미지: 화면의 실제 지도 위에 궤적을 얹어 PNG로(지도까지 캡쳐).
        // 지도 캡쳐 실패 시 궤적 전용 페인터 PNG로 폴백.
        Uint8List bytes;
        try {
          bytes = await captureRouteMapPng();
        } catch (_) {
          bytes = await captureMultiRoutePng(_lines,
              showTurns: _showTurns, showRadius: _showRadius);
        }
        if (!mounted) return;
        final fn = 'snowlive_routes_$stamp.png';
        final result = await saveWebBytesToDevice(
            bytes: bytes, filename: fn, mime: 'image/png');
        // 아이폰: 지도 캡쳐가 길어 Safari가 공유 시트를 막은 경우(needsUserTap)
        // — 이미 만든 이미지로 '사진에 저장' 한 번 더 탭.
        if (result == WebImageSaveResult.needsUserTap && mounted) {
          final ok = await showWebConfirmDialog(
            context: context,
            title: '이미지가 준비됐어요',
            message: '사진 앱에 저장하려면 공유 화면에서\n'
                '‘이미지 저장’을 눌러주세요.',
            confirmLabel: '사진에 저장',
          );
          if (ok && mounted) {
            await shareWebPngNow(bytes: bytes, filename: fn);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        showWebBoxPopup(
          context: context,
          title: '저장 실패',
          message: '궤적을 저장하지 못했어요.\n$e',
          primaryLabel: '확인',
          filledPrimary: false,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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

  /// 스키장 필터(null=전체). 모바일 시트에도 PC 팝업처럼 스키장 필터를 둔다.
  int? _resortFilter;

  /// 밀어서 내려 닫기 — 핸들·제목 영역을 아래로 끈 거리(↓만, 0 이상).
  double _dragDy = 0;

  void _onDragUpdate(DragUpdateDetails d) {
    setState(() => _dragDy = (_dragDy + d.delta.dy).clamp(0.0, 1000.0));
  }

  void _onDragEnd(DragEndDetails d) {
    final fast = d.primaryVelocity != null && d.primaryVelocity! > 700;
    if (_dragDy > 90 || fast) {
      widget.onDone(); // 선택 적용 없이 닫기(밀어 내리기 = 취소).
    } else {
      setState(() => _dragDy = 0); // 되돌아감.
    }
  }

  Map<int, String> get _resortNames {
    final m = <int, String>{};
    for (final t in widget.tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id != null) m[id] = '${t['resort_name'] ?? '-'}';
    }
    return m;
  }

  Map<int, int> get _resortCounts {
    final m = <int, int>{};
    for (final t in widget.tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id != null) m[id] = (m[id] ?? 0) + 1;
    }
    return m;
  }

  Widget _resortChip(int? id, String label, int count) {
    final on = _resortFilter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _resortFilter = id),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? SDSColor.snowliveBlue : SDSColor.gray50,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
                color: on ? SDSColor.snowliveBlue : SDSColor.gray200),
          ),
          child: Text(
            '$label ($count)',
            style: SDSTextStyle.bold.copyWith(
              fontSize: 13,
              color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final counts = _resortCounts;
    final names = _resortNames;
    final resortIds = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    // '전체' 없이 스키장 단위로만 선택(사용자 요청) — 기본은 첫 스키장.
    if (_resortFilter == null && resortIds.isNotEmpty) {
      _resortFilter = resortIds.first;
    }
    final filtered = widget.tracks
        .where((t) => (t['resort_id'] as num?)?.toInt() == _resortFilter)
        .toList();
    final groups = dataLabRidesByDate(dataLabSelectableRides(filtered));
    final maxH = MediaQuery.sizeOf(context).height * _kSheetMaxHeightRatio;
    return Transform.translate(
      offset: Offset(0, _dragDy),
      child: Material(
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
              // 핸들·제목 영역을 아래로 밀면 시트가 닫힌다(스크롤 목록과 충돌 안 하게
              // 상단만 드래그 핸들로 둔다).
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: _onDragEnd,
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
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              // 스키장 필터 — PC 팝업처럼 모바일 시트에도 둔다(사용자 확정).
              if (resortIds.length > 1)
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      // '전체' 제거 — 스키장 단위로만 선택(사용자 요청).
                      for (final id in resortIds)
                        _resortChip(id, names[id] ?? '-', counts[id] ?? 0),
                    ],
                  ),
                ),
              if (resortIds.length > 1) const SizedBox(height: 14),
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
    ),
    );
  }
}
