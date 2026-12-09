import 'package:flutter/material.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';

/// 비(非)웹 플랫폼 스텁 — 카카오 지도 궤적은 웹 데이터랩에서 제공.
/// 시그니처는 웹 구현(kakao_ride_map_web.dart)과 **같아야** 한다(공통 facade).
class KakaoRideMapView extends StatelessWidget {
  final List<List<double>> track; // [[lng,lat], ...]
  final List<List<double>> axis; // [[lng,lat], ...]
  final bool animate;
  final double height;
  final List<List<double>> slopeArea;
  final List<double> times;
  final List<RideImuEvent> imuEvents;
  final bool showTurns;
  final bool showRadius;
  final double? shadeButtonTop;
  final double speed;
  const KakaoRideMapView({
    super.key,
    required this.track,
    required this.axis,
    this.animate = false,
    this.height = 320,
    this.slopeArea = const [],
    this.times = const [],
    this.imuEvents = const [],
    this.showTurns = false,
    this.showRadius = false,
    this.shadeButtonTop,
    this.speed = 8,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text('카카오 지도 궤적은 웹에서 볼 수 있어요',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
      ),
    );
  }
}

/// 비(非)웹 스텁 — 데이터랩 누적 궤적 지도(여러 궤적)는 웹에서 제공.
class KakaoMultiTrackMapView extends StatelessWidget {
  final List<RideTrackLine> lines;
  final double height;
  final bool showTurns;
  final bool showRadius;
  final double? shadeButtonTop;
  const KakaoMultiTrackMapView({
    super.key,
    required this.lines,
    this.height = 300,
    this.showTurns = false,
    this.showRadius = false,
    this.shadeButtonTop,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('카카오 지도 궤적은 웹에서 볼 수 있어요',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
      ),
    );
  }
}
