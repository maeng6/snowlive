/// 라이딩 궤적 **캔버스** — 탭 다섯의 내용물만 그린다.
///
/// PC·타블렛은 팝업(`w_dataLab_routePopup_web.dart`), 모바일은 전체 화면
/// (`v_dataLabRouteFull_web.dart`)으로 껍데기가 다르다. 탭 줄·제목·알약의
/// 자리가 전부 달라서 **껍데기는 공유하지 않고 캔버스만** 공유한다.
///
/// 탭 내용은 모두 기존 코어 공용 위젯이다 — 여기서 하는 일은 배치뿐이다.
library;

import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_charts_painter.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_route_3d_view.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_track_painter.dart';
import 'package:flutter/material.dart';

enum DataLabRouteTab { route3d, tracking, map, route2d, chart }

const Map<DataLabRouteTab, String> kDataLabRouteTabLabels = {
  DataLabRouteTab.route3d: '3D 루트',
  DataLabRouteTab.tracking: '루트 트래킹',
  DataLabRouteTab.map: '맵 스타일',
  DataLabRouteTab.route2d: '2D 루트',
  DataLabRouteTab.chart: '그래프',
};

/// 3D 뷰가 쓰는 배속 목록과 기본값(코어 위젯과 같은 값).
const List<double> kDataLabRouteSpeeds = [1, 2, 4, 8, 16];
const double kDataLabRouteDefaultSpeed = 4;

/// 재생이 있어 배속이 의미 있는 탭.
bool dataLabRouteSpeedVisible(DataLabRouteTab tab) =>
    tab == DataLabRouteTab.route3d || tab == DataLabRouteTab.tracking;

/// 이미지/영상 토글 테두리.
const Color _kToggleBorder = Color(0xFFECECEC);

class DataLabRouteCanvas extends StatefulWidget {
  final RideDetail detail;
  final DataLabRouteTab tab;
  final double speed;

  /// 3D 뷰 좌상단 슬로프 칩. 제목을 캔버스 위에 따로 그리는 화면은 끈다.
  final bool showSlopeChip;

  /// 2D 루트에서 영상(재생) 미리보기인지. 상태는 **껍데기가 들고 있다** —
  /// 저장 버튼 자리가 PC와 모바일에서 달라서 둘 다 이 값을 봐야 한다.
  final bool videoMode;
  final ValueChanged<bool> onVideoModeChanged;

  /// 2D 루트 토글이 캔버스 바닥에서 떨어지는 거리.
  /// 모바일은 탭 줄이 캔버스 위에 떠 있어 그만큼 더 띄운다.
  final double toggleBottom;

  /// 2D 루트 궤적과 그래프의 바깥 여백.
  final EdgeInsets routePadding;
  final EdgeInsets chartPadding;

  /// 캔버스 바닥에 떠 있는 UI(모바일 탭 줄)의 높이.
  /// 3D 뷰가 바닥에 그리는 점수·거리 토글과 속도계를 그만큼 올린다.
  final double bottomInset;

  const DataLabRouteCanvas({
    super.key,
    required this.detail,
    required this.tab,
    required this.speed,
    required this.videoMode,
    required this.onVideoModeChanged,
    this.showSlopeChip = true,
    this.toggleBottom = 20,
    this.routePadding = const EdgeInsets.all(24),
    this.chartPadding = const EdgeInsets.all(32),
    this.bottomInset = 0,
  });

  @override
  State<DataLabRouteCanvas> createState() => _DataLabRouteCanvasState();
}

class _DataLabRouteCanvasState extends State<DataLabRouteCanvas>
    with SingleTickerProviderStateMixin {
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

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => SizedBox.expand(child: _body(c.maxHeight)),
  );

  Widget _body(double h) {
    final d = widget.detail;
    final s = d.samples;
    return switch (widget.tab) {
      DataLabRouteTab.route3d =>
        _hasSamples
            ? RideRoute3DView(
                samples: s!,
                slope: d.slope,
                height: h,
                score: d.record?.score,
                distance: d.record?.distance,
                showControls: false,
                speed: widget.speed,
                showSlopeChip: widget.showSlopeChip,
                bottomInset: widget.bottomInset,
              )
            : _empty('궤적 샘플이 없는 라이딩이에요.'),
      DataLabRouteTab.tracking =>
        _hasSamples
            ? RideRoute3DView(
                samples: s!,
                slope: d.slope,
                height: h,
                follow: true,
                score: d.record?.score,
                distance: d.record?.distance,
                showControls: false,
                speed: widget.speed,
                showSlopeChip: widget.showSlopeChip,
                bottomInset: widget.bottomInset,
              )
            : _empty('궤적 샘플이 없는 라이딩이에요.'),
      DataLabRouteTab.map =>
        d.track.length >= 2
            ? KakaoRideMapView(
                track: d.track,
                axis: d.slope?.axis ?? const [],
                animate: false,
              )
            : _empty('지도에 그릴 좌표가 없어요.'),
      DataLabRouteTab.route2d => _route2d(),
      DataLabRouteTab.chart =>
        _hasSamples ? _charts(s!) : _empty('그래프를 그릴 샘플이 없어요.'),
    };
  }

  /// 2D 루트 — 궤적 재생 + 캔버스 하단 중앙의 이미지/영상 토글.
  Widget _route2d() => Stack(
    children: [
      Positioned.fill(
        child: Padding(
          padding: widget.routePadding,
          // 토글은 저장 포맷이자 **미리보기 상태**다 —
          // 이미지는 완성된 궤적 한 장, 영상은 재생 애니메이션.
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) => CustomPaint(
              painter: RideTrackPainter(
                detail: widget.detail,
                progress: widget.videoMode
                    ? (_ctrl.value == 0 ? 0.001 : _ctrl.value)
                    : 1.0,
                showMovingMarker: widget.videoMode,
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
        bottom: widget.toggleBottom,
        child: Center(child: _saveModeToggle()),
      ),
    ],
  );

  /// 이미지/영상 토글 — 목업 116 폭 흰 알약, 항목 아이콘 20 + 라벨 12.
  /// 전용 아이콘 에셋이 없어 구글 Material 아이콘을 쓴다.
  Widget _saveModeToggle() => Container(
    height: 48,
    // 세로 6을 주면 안쪽이 36이라 항목(아이콘 20 + 2 + 라벨 14)이 딱 맞아
    // 2px 오버플로우가 난다 — 4로 줄여 여유를 둔다.
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: SDSColor.snowliveWhite,
      border: Border.all(color: _kToggleBorder),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _saveModeItem(
          '이미지',
          Icons.image_outlined,
          !widget.videoMode,
          () => widget.onVideoModeChanged(false),
        ),
        const SizedBox(width: 10),
        _saveModeItem(
          '영상',
          Icons.videocam_outlined,
          widget.videoMode,
          () => widget.onVideoModeChanged(true),
        ),
      ],
    ),
  );

  Widget _saveModeItem(
    String label,
    IconData icon,
    bool on,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      width: 54,
      height: 36,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: on ? SDSColor.gray900 : SDSColor.gray400),
          const SizedBox(height: 2),
          SizedBox(
            height: 14,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 12,
                height: 14 / 12,
                color: on ? SDSColor.gray900 : SDSColor.gray400,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// 그래프 탭 — 누적 거리 기준 속도·고도 미니 차트(기존 공용 painter 사용).
  Widget _charts(RideSamples s) {
    final cum = _cumulativeDistance(s);
    final alt = [for (final a in s.alt) a ?? double.nan];
    return Padding(
      padding: widget.chartPadding,
      child: Column(
        children: [
          Expanded(
            child: _chartBox('속도 (km/h)', cum, s.spd, SDSColor.snowliveBlue),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: _chartBox('고도 (m)', cum, alt, const Color(0xFF46A2B9)),
          ),
        ],
      ),
    );
  }

  Widget _chartBox(String label, List<double> xs, List<double> ys, Color c) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: SDSTextStyle.regular.copyWith(
              fontSize: 12,
              color: SDSColor.snowliveWhite.withOpacity(0.5),
            ),
          ),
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
      out[i] =
          out[i - 1] +
          _haversine(s.lat[i - 1], s.lng[i - 1], s.lat[i], s.lng[i]);
    }
    return out;
  }

  double _haversine(double la1, double lo1, double la2, double lo2) {
    const r = 6371000.0;
    final dLa = (la2 - la1) * math.pi / 180;
    final dLo = (lo2 - lo1) * math.pi / 180;
    final a =
        math.sin(dLa / 2) * math.sin(dLa / 2) +
        math.cos(la1 * math.pi / 180) *
            math.cos(la2 * math.pi / 180) *
            math.sin(dLo / 2) *
            math.sin(dLo / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  Widget _empty(String msg) => Center(
    child: Text(
      msg,
      style: SDSTextStyle.regular.copyWith(
        fontSize: 14,
        color: SDSColor.snowliveWhite.withOpacity(0.5),
      ),
    ),
  );
}
