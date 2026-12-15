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

  /// '배경' 버튼을 화면 알약(지표·턴·반경)과 같은 모양으로 그릴지(모바일).
  final bool shadeButtonPill;

  /// 지도 위 '배경' 버튼을 만들지 않고 진하기 패널만 둘지 — 버튼은 화면(Flutter)
  /// 칩 줄에 있고 [kakaoMapBgToggle]로 연다.
  final bool shadeButtonExternal;

  /// 진하기 패널의 바닥 여백(px) — 아래 이미지/영상 토글 바로 위에 띄우려고 화면이 넘긴다.
  /// 없으면 기본(140).
  final double? shadePanelBottom;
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
    this.shadeButtonPill = false,
    this.shadeButtonExternal = false,
    this.shadePanelBottom,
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

  /// '배경' 버튼을 화면 알약(지표·턴·반경)과 같은 모양으로 그릴지(모바일).
  final bool shadeButtonPill;

  /// 지도 위 '배경' 버튼을 만들지 않고 진하기 패널만 둘지 — 버튼은 화면(Flutter)
  /// 칩 줄에 있고 [kakaoMapBgToggle]로 연다.
  final bool shadeButtonExternal;

  /// 지도가 실제로 다 그려졌을 때(타일까지, 실패·빈 화면 포함) — 화면이 로딩을 내리는 데 쓴다.
  final VoidCallback? onDrawn;
  const KakaoMultiTrackMapView({
    super.key,
    required this.lines,
    this.height = 300,
    this.showTurns = false,
    this.showRadius = false,
    this.shadeButtonTop,
    this.shadeButtonPill = false,
    this.shadeButtonExternal = false,
    this.onDrawn,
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

/// 웹이 아닌 곳에서는 지도 진하기 패널이 없다 — no-op.
/// 웹 전용(밝은 일반 지도 여부). 앱에선 항상 false.
final ValueNotifier<bool> kakaoMapLight = ValueNotifier<bool>(false);

void kakaoMapBgToggle() {}

/// 웹이 아닌 곳에서는 지도 진하기 패널이 없다 — no-op.
void kakaoMapBgListen(void Function(bool open)? onChanged) {}
