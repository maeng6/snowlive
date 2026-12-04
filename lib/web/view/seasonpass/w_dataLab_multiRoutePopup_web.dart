import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'dart:math' as math;

import 'package:com.snowlive/web/util/responsive_web.dart';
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

  // ───────────────────────── 목록 ─────────────────────────

  /// 궤적이 없거나 못 보는 기록은 **목록에서 뺀다**(체크할 수 없으니 자리만 차지한다).
  List<Map<String, dynamic>> get _rows => widget.tracks
      .where((r) => r['has_track'] == true && r['viewable'] == true)
      .toList();

  /// 날짜(yyyy-MM-dd)별 묶음, 최신 날짜부터.
  List<MapEntry<String, List<Map<String, dynamic>>>> get _byDate {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final t in _rows) {
      map.putIfAbsent(_datePart(_when(t)), () => []).add(t);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) MapEntry(k, map[k]!)];
  }

  int _idOf(Map<String, dynamic> t) => (t['riding_track_id'] as num).toInt();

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
          child: _badge(
            (c.maxWidth / _kGuideCanvasW * _kBadgeSize)
                .clamp(_kBadgeSize, _kBadgeMaxSize)
                .toDouble(),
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
            color: SDSColor.snowliveWhite,
          ),
        ),
      );
    } else {
      body = CustomPaint(
        painter: RideMultiTrackPainter(
          lines: _cumLines,
          background: DataLabStyle.canvasBg,
        ),
        size: Size.infinite,
      );
    }
    return Container(color: DataLabStyle.canvasBg, child: body);
  }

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
            '라이딩 궤적',
            style: SDSTextStyle.bold.copyWith(
              fontSize: _kTitleFont,
              color: SDSColor.gray900,
            ),
          ),
          const SizedBox(height: 30),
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

  Widget _group(MapEntry<String, List<Map<String, dynamic>>> g) {
    final rows = g.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          dataLabDotDate(g.key),
          style: SDSTextStyle.bold.copyWith(
            fontSize: _kDateFont,
            color: SDSColor.snowliveBlack,
          ),
        ),
        const SizedBox(height: 16),
        _header(rows),
        for (var i = 0; i < rows.length; i++)
          _row(rows[i], last: i == rows.length - 1),
      ],
    );
  }

  Widget _header(List<Map<String, dynamic>> group) {
    final ids = group.map(_idOf);
    final allOn = ids.isNotEmpty && ids.every(_selected.contains);
    return InkWell(
      onTap: () => _toggleGroup(group),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: _kHeaderH,
        color: SDSColor.gray50,
        child: _cells(
          check: _check(allOn, () => _toggleGroup(group)),
          time: _headText('시간'),
          slope: _headText('슬로프'),
          dur: _headText('소요시간'),
        ),
      ),
    );
  }

  Widget _row(Map<String, dynamic> t, {required bool last}) {
    final id = _idOf(t);
    final on = _selected.contains(id);
    return InkWell(
      onTap: () => _toggleSelect(id),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: _kRowH,
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: SDSColor.gray100)),
        ),
        child: _cells(
          check: _check(on, () => _toggleSelect(id)),
          time: _bodyText(_hm(_when(t))),
          slope: _bodyText('${t['slope'] ?? '-'}'),
          dur: _bodyText(_fmtDur((t['duration_s'] as num?)?.toDouble() ?? 0)),
        ),
      ),
    );
  }

  /// 헤더·행 공통 열 배치 — 12 / 체크 20 / 18 / 60 / 20 / 148 / 18 / 72 / 20.
  Widget _cells({
    required Widget check,
    required Widget time,
    required Widget slope,
    required Widget dur,
  }) => Row(
    children: [
      const SizedBox(width: _kInsetL),
      check,
      const SizedBox(width: _kGapCheckTime),
      SizedBox(width: _kColTimeW, child: time),
      const SizedBox(width: _kGapTimeSlope),
      // 슬로프는 남는 폭을 먹는다 — 목록 폭이 PC 388 / 타블렛은 창 크기에 따라
      // 달라서, 고정폭이면 '소요시간'이 오른쪽 끝에 안 붙는다.
      Expanded(child: slope),
      const SizedBox(width: _kGapSlopeDur),
      SizedBox(width: _kColDurW, child: dur),
      const SizedBox(width: _kInsetR),
    ],
  );

  Widget _headText(String s) => Text(
    s,
    style: SDSTextStyle.bold.copyWith(
      fontSize: _kListFont,
      color: SDSColor.snowliveBlack.withOpacity(0.6),
    ),
  );

  Widget _bodyText(String s) => Text(
    s,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: SDSTextStyle.regular.copyWith(
      fontSize: _kListFont,
      color: SDSColor.snowliveBlack,
    ),
  );

  /// 체크 — 온보딩 약관과 같은 에셋(파란 원/회색 원 + 흰 체크).
  /// 행 전체가 같은 동작이라 여기서는 탭을 가로채기만 한다(동작은 동일).
  Widget _check(bool on, VoidCallback onTap) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: DataLabCheck(checked: on, size: _kCheckSize, onDark: false),
  );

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

  // ───────────────────────── 포맷 ─────────────────────────

  String _when(Map<String, dynamic> t) =>
      (t['pass_time'] ?? t['created_at'] ?? '').toString();

  String _datePart(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  String _hm(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 16 ? s.substring(11, 16) : '-';
  }

  String _fmtDur(double sec) {
    final s = sec.round();
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
    if (h > 0) return '$h시간 $m분';
    if (m > 0) return '$m분 $ss초';
    return '$ss초';
  }
}
