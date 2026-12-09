import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart'
    show RideTrackLine;
import 'dart:math' as math;

import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_rideSelectList_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:flutter/material.dart';

/// 여러 경로 한 번에 보기 팝업(피그마 195:29928).
///
/// 모달은 목업 1157×821을 기준으로 **창 크기를 따라 커진다**([DataLabPopupSize]).
/// 늘어난 폭은 전부 캔버스가 먹고, 목록 패널은 목업 폭 그대로 고정이다.
/// 아무것도 안 고른 상태에서는 캔버스 가운데에 데이터랩 배지가 뜬다.
const Size _kGuideSize = Size(1157, 821);
const double _kMaxW = 1920;

/// 목록 패널 437 = 캔버스에서 띄우는 25 + 목록 388 + 오른쪽 여백 24.
const double _kPanelW = 437;
const double _kListGapL = 25;
const double _kListPadR = 24;

const double _kHeaderH = 42;
const double _kRowH = 41;

/// 목록 안쪽 좌우 여백과 열 폭(합이 정확히 목록 폭 388이 된다).
/// 목업은 좌우 20인데 체크가 왼쪽에서 멀어 보여 왼쪽만 좁혔다.
const double _kInsetL = 12;
const double _kInsetR = 20;
const double _kCheckSize = 20;
const double _kGapCheckTime = 18;
const double _kColTimeW = 60;
const double _kGapTimeSlope = 20;

const double _kGapSlopeDur = 18;

/// 체크 옆 간격에서 줄인 12만큼 넓혀 오른쪽 끝을 그대로 둔다
/// (글자가 14로 커져 '1분 48초'가 60에는 빠듯하다).
const double _kColDurW = 72;

/// 배지 크기 — 목업(캔버스 720)에서 140. 캔버스가 넓어지면 같은 비율로 키운다.
/// 고정하면 넓은 창에서 가운데 점처럼 작아 보인다.
const double _kGuideCanvasW = 720;
const double _kBadgeSize = 140;
const double _kBadgeMaxSize = 240;

/// 타블렛 — 카드 좌우 여백, 제목 블록 높이(캔버스 아래 24 + 글줄 + 16),
/// 목록이 최소한 보여야 하는 높이.
const double _kTabletMargin = 48;
const double _kTabletTitleH = 24 + 22 + 16;
const double _kTabletListMin = 240;

/// 닫기 버튼(48)이 카드 아래에 설 자리.
const double _kCloseGap = 20;
const double _kCloseSize = 48;

/// 목록 글자 — 목업(헤더·행 13 / 날짜 14 / 타이틀 16)보다 한 단계씩 키우되,
/// 웹이 쓰는 단계(12·13·14·16·18)에 올려 뒤에 깔린 대시보드와 같은 크기로 맞춘다.
/// 표 14 = 대시보드 표, 날짜 16 = 대시보드 날짜 그룹, 타이틀 18 = `내 라이딩`.
const double _kListFont = 14;
const double _kDateFont = 16;
const double _kTitleFont = 18;

Future<void> showDataLabMultiRoutePopup(
  BuildContext context, {
  required List<Map<String, dynamic>> tracks,
  required int userId,
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) =>
        _MultiRoutePopup(tracks: tracks, userId: userId, onClose: close),
  );
}

class _MultiRoutePopup extends StatefulWidget {
  /// 대시보드에서 넘어온 **필터가 적용된** 목록.
  final List<Map<String, dynamic>> tracks;
  final int userId;
  final void Function([void result]) onClose;

  const _MultiRoutePopup({
    required this.tracks,
    required this.userId,
    required this.onClose,
  });

  @override
  State<_MultiRoutePopup> createState() => _MultiRoutePopupState();
}

class _MultiRoutePopupState extends State<_MultiRoutePopup> {
  final RideDetailAPI _rideApi = RideDetailAPI();

  /// riding_track_id(=ranking_id) 누적 선택.
  final Set<int> _selected = {};
  List<RideTrackLine> _cumLines = [];
  bool _cumLoading = false;
  int _cumReq = 0;

  /// 스키장 드롭다운 필터 — 기본값은 **내 기록이 가장 많은 스키장**.
  /// 그 스키장 라이딩만 목록에 뜨고, 그 안에서만 궤적을 겹쳐 본다.
  int? _resortFilter;
  bool _resortMenuOpen = false;

  /// 범례에 표시할 지표(여러 경로 보기는 **평균치**만 본다 — 턴/반경 토글 없음).
  final Set<String> _metrics = {};
  bool _metricMenuOpen = false;

  @override
  void initState() {
    super.initState();
    // 기본 선택 = 기록 수가 가장 많은 스키장.
    final counts = _resortCounts;
    if (counts.isNotEmpty) {
      _resortFilter = (counts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .first
          .key;
    }
    _loadToggles();
  }

  /// 저장해 둔 지표 토글을 불러온다(경로 보기와 공유).
  Future<void> _loadToggles() async {
    final metrics = await DataLabTogglePrefs.getMetrics();
    if (!mounted) return;
    setState(() {
      _metrics
        ..clear()
        ..addAll(metrics);
    });
  }

  // ───────────────────────── 스키장 집계 ─────────────────────────

  /// 스키장 id → 라이딩 수(드롭다운 기본값 산정·라벨용).
  Map<int, int> get _resortCounts {
    final m = <int, int>{};
    for (final t in widget.tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id == null) continue;
      m[id] = (m[id] ?? 0) + 1;
    }
    return m;
  }

  /// 스키장 id → 이름.
  Map<int, String> get _resortNames {
    final m = <int, String>{};
    for (final t in widget.tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id == null) continue;
      m[id] = '${t['resort_name'] ?? '-'}';
    }
    return m;
  }

  /// 드롭다운 정렬(기록 많은 순).
  List<int> get _resortIdsByCount {
    final counts = _resortCounts;
    return counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }

  /// 선택 스키장으로 거른 라이딩(필터 없으면 전체).
  List<Map<String, dynamic>> get _resortTracks {
    if (_resortFilter == null) return widget.tracks;
    return widget.tracks
        .where((t) => (t['resort_id'] as num?)?.toInt() == _resortFilter)
        .toList();
  }

  // ───────────────────────── 목록 ─────────────────────────

  List<MapEntry<String, List<Map<String, dynamic>>>> get _byDate =>
      dataLabRidesByDate(dataLabSelectableRides(_resortTracks));

  int _idOf(Map<String, dynamic> t) => dataLabRideId(t);

  // ───────────────────────── 선택 ─────────────────────────

  /// 행·체크박스 탭 — 둘 다 누적 선택(추가/해제)으로 똑같이 동작한다.
  void _toggleSelect(int id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
    _reloadCum();
  }

  /// 표 헤더의 체크 — **그 날짜 그룹만** 전체 선택/해제한다.
  void _toggleGroup(List<Map<String, dynamic>> group) {
    final ids = group.map(_idOf).toList();
    final allOn = ids.every(_selected.contains);
    setState(() {
      if (allOn) {
        _selected.removeAll(ids);
      } else {
        _selected.addAll(ids);
      }
    });
    _reloadCum();
  }

  Future<void> _reloadCum() async {
    final req = ++_cumReq;
    if (_selected.isEmpty) {
      setState(() {
        _cumLines = [];
        _cumLoading = false;
      });
      return;
    }
    setState(() => _cumLoading = true);
    final res = await _rideApi.fetchRideTracks(
      userId: widget.userId,
      ids: _selected.toList(),
    );
    if (!mounted || req != _cumReq) return;
    final lines = <RideTrackLine>[];
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      for (final e in (res.data['tracks'] as List)) {
        lines.add(RideTrackLine.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    setState(() {
      _cumLines = lines;
      _cumLoading = false;
    });
  }

  // ───────────────────────── 빌드 ─────────────────────────

  /// 타블렛/모바일 — 웹 공통 브레이크포인트(1024).
  bool get _tablet => !context.isDesktop;

  /// 타블렛 카드(목업 197:64301) — 캔버스가 **정사각**이고 그 아래 목록이 붙는다.
  /// 창 크기를 따라 늘고 줄되, 목록이 [_kTabletListMin]만큼은 보이게 캔버스를 깎는다.
  Size _tabletSize(BuildContext context) {
    final v = MediaQuery.of(context).size;
    // 모달은 화면 **정중앙**에 선다 → 카드 아래 닫기 자리를 확보하려면
    // 위아래 **양쪽**에서 그만큼씩 빼야 한다. 한쪽만 빼면 카드가 커져서
    // 닫기 버튼이 화면 밖으로 밀린다.
    final availH = v.height - (_kCloseGap + _kCloseSize + 16) * 2;
    var canvas = (v.width - _kTabletMargin * 2).clamp(300.0, 900.0).toDouble();
    if (canvas + _kTabletTitleH + _kTabletListMin > availH) {
      canvas = (availH - _kTabletTitleH - _kTabletListMin)
          .clamp(260.0, canvas)
          .toDouble();
    }
    return Size(canvas, math.min(availH, canvas + _kTabletTitleH + 640));
  }

  @override
  Widget build(BuildContext context) {
    final size = _tablet
        ? _tabletSize(context)
        : DataLabPopupSize.of(context, guide: _kGuideSize, maxWidth: _kMaxW);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: _tablet
                // 타블렛은 세로로 쌓는다 — 위 정사각 캔버스, 아래 목록.
                ? Column(
                    children: [
                      SizedBox(
                        height: size.width,
                        width: double.infinity,
                        child: _canvas(),
                      ),
                      Expanded(child: _panel()),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: _canvas()),
                      SizedBox(width: _kPanelW, child: _panel()),
                    ],
                  ),
          ),
        ),
        // 드롭다운/지표 메뉴가 열려 있으면 바깥 탭으로 닫는다.
        if (_resortMenuOpen || _metricMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() {
                _resortMenuOpen = false;
                _metricMenuOpen = false;
              }),
            ),
          ),
        if (_resortMenuOpen) _resortMenu(),
        if (_metricMenuOpen)
          Positioned(
            top: 48,
            left: 12,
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
        // 닫기 — PC는 모달 바깥 우측 상단, 타블렛은 **카드 아래 중앙**(사용자 확정).
        if (_tablet)
          Positioned(
            left: 0,
            right: 0,
            bottom: -(_kCloseGap + _kCloseSize),
            child: Center(child: _closeButton()),
          )
        else
          Positioned(right: -68, top: 0, child: _closeButton()),
      ],
    );
  }

  // ───────────────────────── 캔버스 ─────────────────────────

  Widget _canvas() {
    Widget body;
    if (_selected.isEmpty) {
      body = LayoutBuilder(
        builder: (_, c) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _badge(
                (c.maxWidth / _kGuideCanvasW * _kBadgeSize)
                    .clamp(_kBadgeSize, _kBadgeMaxSize)
                    .toDouble(),
              ),
              const SizedBox(height: 12),
              // 뱃지 밑 안내 — 흰 힌트 텍스트(사용자 확정).
              Text(
                '라이딩 기록을 선택해주세요',
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 14,
                  color: SDSColor.gray900.withOpacity(0.85),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (_cumLoading && _cumLines.isEmpty) {
      body = const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: SDSColor.snowliveBlue,
          ),
        ),
      );
    } else {
      // 카카오 위성지도 위 누적 궤적(어드민 라이딩 조회와 동일 스타일, 사용자 확정).
      body = LayoutBuilder(
        builder: (_, c) => KakaoMultiTrackMapView(
          lines: _cumLines,
          height: c.maxHeight,
          // 여러 경로 보기는 턴 점/반경을 그리지 않는다 — 지표(평균)만 본다.
          showTurns: false,
          showRadius: false,
        ),
      );
    }
    // 캔버스 위 플로팅 — 좌상단 토글(턴·반경·지표), 우상단 지표 범례.
    return Container(
      color: DataLabStyle.canvasBg,
      child: Stack(
        children: [
          Positioned.fill(child: body),
          Positioned(top: 12, left: 12, child: _canvasToolbar()),
          // PC 여러 경로 보기에서는 저장 버튼을 두지 않는다(저장은 모바일/경로 보기에서).
          if (_metrics.isNotEmpty && _cumLines.isNotEmpty)
            Positioned(top: 12, right: 12, child: _legend()),
        ],
      ),
    );
  }

  /// 캔버스 좌상단 플로팅 토글 — 여러 경로 보기는 **지표(평균)만**(턴/반경 없음).
  Widget _canvasToolbar() => _floatToggle('지표', _metrics.isNotEmpty,
      () => setState(() => _metricMenuOpen = !_metricMenuOpen));

  /// 지표 토글 — **경로 보기와 똑같은** 흰 알약(가운데 정렬 글자, 아이콘 없음).
  /// 켜지면 검정 채움 + 흰 글자. 지도 위에서도 보이게 옅은 테두리를 둔다.
  Widget _floatToggle(String label, bool on, VoidCallback onTap) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: on ? SDSColor.gray900 : SDSColor.gray200),
            ),
            child: Text(
              label,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 13,
                color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
              ),
            ),
          ),
        ),
      );

  /// 선택된 라이딩들 지표의 **평균치** 패널(우상단). 선택 색/슬로프별이 아니라
  /// 전체 평균을 한 묶음으로 보여준다(사용자 확정).
  Widget _legend() {
    final rows = <Widget>[];
    for (final (key, label) in kDataLabMetricDefs) {
      if (!_metrics.contains(key)) continue;
      rows.add(_avgChip(label, _avgMetric(key)));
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
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('선택 ${_cumLines.length}개 평균',
                style: SDSTextStyle.bold.copyWith(
                    fontSize: 11,
                    color: SDSColor.snowliveWhite.withOpacity(0.6))),
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 5),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _avgChip(String label, String value) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: SDSTextStyle.regular.copyWith(
                  fontSize: 12,
                  color: SDSColor.snowliveWhite.withOpacity(0.7))),
          const SizedBox(width: 8),
          Text(value,
              style: SDSTextStyle.bold.copyWith(
                  fontSize: 12, color: SDSColor.snowliveWhite)),
        ],
      );

  /// 선택된 궤적들의 지표 평균(값 없으면 '-').
  String _avgMetric(String key) {
    double? avg(Iterable<num?> xs) {
      final v = xs.whereType<num>().map((e) => e.toDouble()).toList();
      if (v.isEmpty) return null;
      return v.reduce((a, b) => a + b) / v.length;
    }

    switch (key) {
      case 'max':
        final a = avg(_cumLines.map((l) => l.maxSpeed));
        return a == null ? '-' : '${_n(a)}km/h';
      case 'avg':
        final a = avg(_cumLines.map((l) => l.avgSpeed));
        return a == null ? '-' : '${_n(a)}km/h';
      case 'count':
        final a = avg(_cumLines.map((l) => l.turnCount));
        return a == null ? '-' : '${a.round()}';
      case 'short':
        final a = avg(_cumLines.map((l) => l.turnShort));
        return a == null ? '-' : '${a.round()}';
      case 'medium':
        final a = avg(_cumLines.map((l) => l.turnMedium));
        return a == null ? '-' : '${a.round()}';
      case 'long':
        final a = avg(_cumLines.map((l) => l.turnLong));
        return a == null ? '-' : '${a.round()}';
      case 'radius':
        final a = avg(_cumLines.map((l) => l.turnRadiusAvg));
        return a == null ? '-' : '${a.toStringAsFixed(1)}m';
      case 'balance':
        final a = avg(_cumLines.map((l) => l.turnSymmetry));
        return a == null ? '-' : '${a.round()}%';
    }
    return '-';
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  /// 배지 원본(600 캔버스)은 둘레에 여백이 있어 목업처럼 확대해 중앙을 자른다.
  Widget _badge(double size) => SizedBox(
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

  // ───────────────────────── 목록 패널 ─────────────────────────

  Widget _panel() {
    final groups = _byDate;
    return Padding(
      padding: EdgeInsets.only(
        left: _tablet ? 20 : _kListGapL,
        right: _tablet ? 20 : _kListPadR,
        top: 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '라이딩 경로',
            style: SDSTextStyle.bold.copyWith(
              fontSize: _kTitleFont,
              color: SDSColor.gray900,
            ),
          ),
          const SizedBox(height: 16),
          // 스키장 드롭다운 — 기본은 기록이 가장 많은 스키장.
          _resortDropdown(),
          const SizedBox(height: 18),
          Expanded(
            child: groups.isEmpty
                ? _emptyList()
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < groups.length; i++) ...[
                          _group(groups[i]),
                          // 그룹 사이 44, 마지막 뒤는 스크롤 여유 24.
                          SizedBox(height: i == groups.length - 1 ? 24 : 44),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyList() => Align(
    alignment: Alignment.topLeft,
    child: Text(
      '궤적이 있는 라이딩이 없어요.',
      style: SDSTextStyle.regular.copyWith(
        fontSize: 13,
        color: SDSColor.gray500,
      ),
    ),
  );

  Widget _group(MapEntry<String, List<Map<String, dynamic>>> g) =>
      DataLabRideSelectGroup(
        group: g,
        selected: _selected,
        onToggle: _toggleSelect,
        onToggleGroup: _toggleGroup,
        // 열 치수는 기본값(PC 값)을 그대로 쓴다.
        insetL: _kInsetL,
        insetR: _kInsetR,
        checkSize: _kCheckSize,
        gapCheckTime: _kGapCheckTime,
        colTimeW: _kColTimeW,
        gapTimeSlope: _kGapTimeSlope,
        gapSlopeDur: _kGapSlopeDur,
        colDurW: _kColDurW,
        headerH: _kHeaderH,
        rowH: _kRowH,
        listFont: _kListFont,
        dateFont: _kDateFont,
      );

  /// 스키장을 바꾸면 선택을 비우고(다른 스키장 궤적 섞임 방지) 궤적을 지운다.
  void _setResort(int? id) {
    setState(() {
      _resortFilter = id;
      _resortMenuOpen = false;
      _selected.clear();
      _cumLines = [];
    });
  }

  /// 스키장 드롭다운 버튼(열면 아래 목록). 라벨은 '스키장명 (n)'.
  Widget _resortDropdown() {
    final names = _resortNames;
    final label = _resortFilter == null
        ? '전체 스키장'
        : '${names[_resortFilter] ?? '-'} (${_resortCounts[_resortFilter] ?? 0})';
    return InkWell(
      onTap: () => setState(() => _resortMenuOpen = !_resortMenuOpen),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 14,
                  color: SDSColor.gray900,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: SDSColor.gray500),
          ],
        ),
      ),
    );
  }

  /// 스키장 선택 패널(드롭다운 열림 시).
  Widget _resortMenu() {
    final names = _resortNames;
    final counts = _resortCounts;
    final ids = _resortIdsByCount;
    final items = <Widget>[
      _resortMenuItem(null, '전체 스키장', widget.tracks.length),
      for (final id in ids)
        _resortMenuItem(id, names[id] ?? '-', counts[id] ?? 0),
    ];
    return Positioned(
      // 패널 안(제목 아래)에 드롭다운이 열리게 대략 맞춘다.
      right: _tablet ? 20 : _kListPadR,
      left: _tablet ? 20 : null,
      top: _tablet
          ? (_tabletSize(context).width + _kTabletTitleH + 24 + 18 + 42 + 4)
          : (24 + _kTitleFont + 16 + 42 + 4),
      child: Align(
        alignment: Alignment.topRight,
        child: Material(
          color: SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(10),
          elevation: 6,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: _tablet ? double.infinity : _kPanelW - 49,
                maxHeight: 320),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: items,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resortMenuItem(int? id, String name, int count) {
    final on = _resortFilter == id;
    return InkWell(
      onTap: () => _setResort(id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        color: on ? SDSColor.gray100 : Colors.transparent,
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (on ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
                  fontSize: 14,
                  color: SDSColor.gray900,
                ),
              ),
            ),
            Text(
              '$count',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 13,
                color: SDSColor.gray500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _closeButton() => Material(
    color: SDSColor.snowliveWhite,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: widget.onClose,
      child: const SizedBox(
        width: 48,
        height: 48,
        child: Icon(Icons.close, size: 22, color: SDSColor.gray900),
      ),
    ),
  );
}
