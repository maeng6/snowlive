import 'dart:typed_data';

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:flutter/widgets.dart';

/// 웹이 아닌 곳에서는 지형 3D 뷰어가 없다 — 빈 칸.
class DataLabTerrain3DView extends StatelessWidget {
  /// 웹 전용(영상 저장) — 비웹에서는 항상 없음/null.
  static bool get hasActiveTerrain => false;
  static Future<({Uint8List bytes, String mime})?> recordActiveTerrain({
    void Function(int)? onProgress,
  }) => Future<({Uint8List bytes, String mime})?>.value(null);
  static void cancelActiveRecord() {}
  static void setActiveSaveMetrics(List<List<String>> lines) {}
  static void setActiveSaveTitle(String title) {}

  final RideDetail detail;
  final String slopeKey;
  final double bottomInset;
  final double speed;
  final bool demoRide;
  final bool follow;

  /// 스노우라이브 로고 바닥 높이(px) — 뷰어가 이 자리에 로고를, 그 위에 속도계를 그린다.
  final double logoBottom;

  /// 속도계 오른쪽 여백(px).
  final double hudRight;

  // 웹 버전([w_dataLab_terrain3d_web.dart])과 생성자를 맞춘다(비웹에서는 쓰지 않음).
  final bool showTerrainBg;
  final double durationSec;
  final bool timeRemaining;
  final VoidCallback? onTimeTap;

  const DataLabTerrain3DView({
    super.key,
    required this.detail,
    required this.slopeKey,
    this.bottomInset = 0,
    this.speed = 8,
    this.demoRide = false,
    this.follow = false,
    this.logoBottom = 20,
    this.hudRight = 20,
    this.showTerrainBg = true,
    this.durationSec = 0,
    this.timeRemaining = false,
    this.onTimeTap,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
