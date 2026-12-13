import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:flutter/widgets.dart';

/// 웹이 아닌 곳에서는 지형 3D 뷰어가 없다 — 빈 칸.
class DataLabTerrain3DView extends StatelessWidget {
  final RideDetail detail;
  final String slopeKey;
  final double bottomInset;
  final double speed;
  final bool demoRide;
  final bool follow;
  const DataLabTerrain3DView({
    super.key,
    required this.detail,
    required this.slopeKey,
    this.bottomInset = 0,
    this.speed = 8,
    this.demoRide = false,
    this.follow = false,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
