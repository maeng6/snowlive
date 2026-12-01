import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'dart:math' as math;

import 'package:com.snowlive/core/widget/ride/w_ride_charts_painter.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_route_3d_view.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_track_painter.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';

/// 라이딩 궤적 팝업(피그마 194:29206 / 195:29514).
///
/// 모달 1021×821 — 위는 캔버스(#1D1E1F) 755, 아래는 **흰색** 하단바 66.
/// 하단바: 좌 `라이딩 궤적 ｜ 슬로프명` · 가운데 탭 5개 · 우 배속/가이드.
///
/// 탭 다섯은 모두 기존 공용 위젯을 그대로 쓴다 — 이 팝업은 껍데기다.
const double _kModalW = 1021;
const double _kModalH = 821;
const double _kBarH = 66;

/// 캔버스 바탕(목업 #1D1E1F).
const Color _kCanvasBg = Color(0xFF1D1E1F);

/// 하단바 알약 버튼 바탕(목업 4x #E1E1E1 / 가이드 #EFEFEF).
const Color _kPillStrong = Color(0xFFE1E1E1);
const Color _kPillSoft = Color(0xFFEFEFEF);

enum _RouteTab { route3d, tracking, map, route2d, chart }

const Map<_RouteTab, String> _kTabLabels = {
  _RouteTab.route3d: '3D 루트',
  _RouteTab.tracking: '루트 트래킹',
  _RouteTab.map: '맵 스타일',
  _RouteTab.route2d: '2D 루트',
  _RouteTab.chart: '그래프',
};

/// 3D 뷰가 쓰는 배속 목록과 기본값(코어 위젯과 같은 값).
const List<double> _kSpeeds = [1, 2, 4, 8, 16];
const double _kDefaultSpeed = 4;

Future<void> showDataLabRoutePopup(
  BuildContext context, {
  required RideDetail detail,
  required String slopeName,
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) =>
        _RoutePopup(detail: detail, slopeName: slopeName, onClose: close),
  );
}

class _RoutePopup extends StatefulWidget {
  final RideDetail detail;
  final String slopeName;
  final void Function([void result]) onClose;

  const _RoutePopup({
    required this.detail,
    required this.slopeName,
    required this.onClose,
  });

  @override
  State<_RoutePopup> createState() => _RoutePopupState();
}

class _RoutePopupState extends State<_RoutePopup>
    with SingleTickerProviderStateMixin {
  _RouteTab _tab = _RouteTab.route3d;
  double _speed = _kDefaultSpeed;

  /// 배속 메뉴 열림 여부.
  bool _speedMenuOpen = false;

  /// 2D 루트 탭에서 무엇을 저장할지. 영상은 웹에서 만들 수 없어
  /// 고르면 저장 버튼을 숨긴다(앱에서만 가능).
  bool _videoMode = false;

  /// 2D 루트 재생용.
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  bool get _hasSamples => widget.detail.samples?.hasData ?? false;

  /// 배속이 의미 있는 탭(재생이 있는 것).
  bool get _speedVisible =>
      _tab == _RouteTab.route3d || _tab == _RouteTab.tracking;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: _kCanvasBg,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: _kModalW,
            height: _kModalH,
            child: Column(
              children: [
                Expanded(child: _canvas()),
                _bottomBar(),
              ],
            ),
          ),
        ),
        // 배속 메뉴가 열려 있으면 바깥 탭으로 닫는다.
        if (_speedMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _speedMenuOpen = false),
            ),
          ),
        if (_speedMenuOpen) _speedMenu(),
        // 닫기 — 모달 **바깥** 우측 상단(목업 48×48 원).
        Positioned(
          right: -68,
          top: 0,
          child: _closeButton(),
        ),
      ],
    );
  }

  // ───────────────────────── 캔버스 ─────────────────────────

  Widget _canvas() => LayoutBuilder(
        builder: (context, c) => SizedBox.expand(child: _canvasBody(c.maxHeight)),
      );

  Widget _canvasBody(double h) {
    final d = widget.detail;
    final s = d.samples;
    final body = switch (_tab) {
      _RouteTab.route3d => _hasSamples
          ? RideRoute3DView(
              samples: s!,
              slope: d.slope,
              height: h,
              score: d.record?.score,
              distance: d.record?.distance,
              showControls: false,
              speed: _speed,
            )
          : _empty('궤적 샘플이 없는 라이딩이에요.'),
      _RouteTab.tracking => _hasSamples
          ? RideRoute3DView(
              samples: s!,
              slope: d.slope,
              height: h,
              follow: true,
              score: d.record?.score,
              distance: d.record?.distance,
              showControls: false,
              speed: _speed,
            )
          : _empty('궤적 샘플이 없는 라이딩이에요.'),
      _RouteTab.map => d.track.length >= 2
          ? KakaoRideMapView(
              track: d.track,
              axis: d.slope?.axis ?? const [],
              animate: false,
            )
          : _empty('지도에 그릴 좌표가 없어요.'),
      _RouteTab.route2d => _route2d(),
      _RouteTab.chart =>
        _hasSamples ? _charts(s!) : _empty('그래프를 그릴 샘플이 없어요.'),
    };
    return body;
  }

  /// 2D 루트 — 궤적 재생 + 캔버스 하단 중앙의 이미지/영상 토글.
  Widget _route2d() => Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, __) => CustomPaint(
                  painter: RideTrackPainter(
                    detail: widget.detail,
                    progress: _ctrl.value == 0 ? 0.001 : _ctrl.value,
                    showMovingMarker: true,
                    showGpsPoints: false,
                    smooth: true,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: Center(child: _saveModeToggle()),
          ),
        ],
      );

  Widget _saveModeToggle() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _saveModeItem('이미지', Icons.image_outlined, !_videoMode,
                () => setState(() => _videoMode = false)),
            const SizedBox(width: 6),
            _saveModeItem('영상', Icons.videocam_outlined, _videoMode,
                () => setState(() => _videoMode = true)),
          ],
        ),
      );

  Widget _saveModeItem(
          String label, IconData icon, bool on, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: on ? SDSColor.gray100 : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 16,
                  color: on ? SDSColor.gray900 : SDSColor.gray500),
              Text(label,
                  style: SDSTextStyle.regular.copyWith(
                      fontSize: 11,
                      color: on ? SDSColor.gray900 : SDSColor.gray500)),
            ],
          ),
        ),
      );

  /// 그래프 탭 — 누적 거리 기준 속도·고도 미니 차트(기존 공용 painter 사용).
  Widget _charts(RideSamples s) {
    final cum = _cumulativeDistance(s);
    final alt = [for (final a in s.alt) a ?? double.nan];
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 32),
      child: Column(
        children: [
          Expanded(child: _chartBox('속도 (km/h)', cum, s.spd, SDSColor.snowliveBlue)),
          const SizedBox(height: 24),
          Expanded(child: _chartBox('고도 (m)', cum, alt, const Color(0xFF46A2B9))),
        ],
      ),
    );
  }

  Widget _chartBox(String label, List<double> xs, List<double> ys, Color c) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: SDSTextStyle.regular.copyWith(
                  fontSize: 12,
                  color: SDSColor.snowliveWhite.withOpacity(0.5))),
          const SizedBox(height: 8),
          Expanded(
            child: CustomPaint(
              painter: MiniChartPainter(xs: xs, ys: ys, color: c),
              size: Size.infinite,
            ),
          ),
        ],
      );

  /// 샘플 좌표로 누적 거리(m)를 만든다 — 기존 상세 화면과 같은 방식.
  List<double> _cumulativeDistance(RideSamples s) {
    final out = List<double>.filled(s.length, 0);
    for (var i = 1; i < s.length; i++) {
      out[i] = out[i - 1] +
          _haversine(s.lat[i - 1], s.lng[i - 1], s.lat[i], s.lng[i]);
    }
    return out;
  }

  double _haversine(double la1, double lo1, double la2, double lo2) {
    const r = 6371000.0;
    final dLa = (la2 - la1) * math.pi / 180;
    final dLo = (lo2 - lo1) * math.pi / 180;
    final a = math.sin(dLa / 2) * math.sin(dLa / 2) +
        math.cos(la1 * math.pi / 180) *
            math.cos(la2 * math.pi / 180) *
            math.sin(dLo / 2) *
            math.sin(dLo / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  Widget _empty(String msg) => Center(
        child: Text(msg,
            style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: SDSColor.snowliveWhite.withOpacity(0.5))),
      );

  // ───────────────────────── 하단바 ─────────────────────────

  Widget _bottomBar() => Container(
        height: _kBarH,
        color: SDSColor.snowliveWhite,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Expanded(child: _title()),
            _tabs(),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // 2D 루트에서 '영상'을 고르면 저장 버튼을 숨긴다 —
                  // 웹에서는 영상을 만들 수 없다(앱 전용).
                  if (_tab == _RouteTab.route2d && !_videoMode) ...[
                    _pill('이미지 저장', _kPillSoft, _saveImage),
                    const SizedBox(width: 8),
                  ],
                  if (_speedVisible) ...[
                    _speedDropdown(),
                    const SizedBox(width: 8),
                  ],
                  _pill('가이드', _kPillSoft, _openGuide),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _title() => Row(
        children: [
          Text('라이딩 궤적',
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 15, color: SDSColor.gray900)),
          Container(
            width: 1,
            height: 11,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            color: SDSColor.gray300,
          ),
          Text(widget.slopeName,
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 15, color: SDSColor.gray900)),
        ],
      );

  /// 탭 5개 — 목업은 402×40 안에 78×32짜리 다섯.
  /// **컨테이너 배경은 없다**(하단바와 같은 흰색). 활성 탭만 검정 알약이다.
  Widget _tabs() => SizedBox(
        height: 40,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in _RouteTab.values) ...[
                if (t != _RouteTab.values.first) const SizedBox(width: 1),
                _tabItem(t),
              ],
            ],
          ),
        ),
      );

  Widget _tabItem(_RouteTab t) {
    final on = t == _tab;
    return InkWell(
      onTap: () => setState(() => _tab = t),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 78,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? SDSColor.snowliveBlack : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          _kTabLabels[t]!,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 13,
            color: on ? SDSColor.snowliveWhite : SDSColor.gray500,
          ),
        ),
      ),
    );
  }

  /// 배속 — 생김새는 웹 공통 드롭다운 패널([WebFilterDropdownPanel])을 그대로 쓰되,
  /// **팝업 Stack 안에 직접** 올린다. 공통 `showWebFilterMenu`는 앵커에 붙는
  /// CompositedTransformFollower를 쓰는데, 이 팝업은 별도 Overlay 레이어라
  /// 앵커 연결이 끊겨 패널이 아예 그려지지 않는다(showWhenUnlinked: false).
  Widget _speedDropdown() => InkWell(
        onTap: () => setState(() => _speedMenuOpen = !_speedMenuOpen),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 32,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: _kPillStrong,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_speedLabel(_speed),
                  style: SDSTextStyle.bold
                      .copyWith(fontSize: 13, color: SDSColor.gray900)),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 16, color: SDSColor.gray900),
            ],
          ),
        ),
      );

  static String _speedLabel(double v) =>
      '${v == v.roundToDouble() ? v.round() : v}x';

  /// 배속 메뉴 — 하단바 바로 위, 배속 칩 쪽에 붙는다.
  Widget _speedMenu() => Positioned(
        right: 92,
        bottom: _kBarH + 8,
        child: WebFilterDropdownPanel<double>(
          title: '재생 속도',
          values: _kSpeeds,
          labelOf: (v) => '${_speedLabel(v)} 배속',
          minWidth: 120,
          onPick: (v) => setState(() {
            _speed = v;
            _speedMenuOpen = false;
          }),
        ),
      );

  Widget _pill(String label, Color bg, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(label,
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 13, color: SDSColor.gray900)),
        ),
      );

  /// 닫기 — 모달 카드 **바깥**이라 Material 조상이 없다. InkWell을 쓰려면
  /// 자기 Material을 들고 있어야 한다(없으면 "No Material widget found"로 터짐).
  Widget _closeButton() => Material(
        color: SDSColor.gray900,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onClose,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.close,
                size: 22, color: SDSColor.snowliveWhite),
          ),
        ),
      );

  // ───────────────────────── 액션 ─────────────────────────

  /// 조작법 — 3D 뷰의 도움말(i) 말풍선에 있던 내용 그대로.
  Future<void> _openGuide() => showWebBoxPopup(
        context: context,
        title: '조작 방법',
        message: 'alt + 휠 = 줌인·줌아웃\n'
            'alt + 드래그 = 회전\n'
            '더블클릭 = 원위치',
        primaryLabel: '확인',
        filledPrimary: false,
      );

  void _saveImage() {
    // 이미지 저장은 기존 공용 경로(ride_image_save)를 그대로 쓴다 — 다음 단계에서
    // 캔버스 캡처 키를 연결한다.
    showWebBoxPopup(
      context: context,
      title: '이미지 저장',
      message: '캔버스 캡처 연결은 다음 단계에서 붙입니다.',
      primaryLabel: '확인',
      filledPrimary: false,
    );
  }
}
