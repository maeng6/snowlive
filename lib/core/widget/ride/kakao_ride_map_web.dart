import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/ride_tail_trim.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';

// index.html에 정의된 전역 JS 함수. (Dart 3.10에서 dart:js_util 제거 → js_interop 전환)
// opts: {slope:{area,axis}, turns:{lat,lng,t,imu_events}, showTurns, showRadius} (어드민 패리티)
@JS('snowliveRideMap')
external void _snowliveRideMap(
  web.HTMLElement el,
  JSAny coords,
  bool animate,
  JSAny? opts,
);

@JS('snowliveRideMapMulti')
external void _snowliveRideMapMulti(web.HTMLElement el, JSAny data);

@JS('snowliveMapBgToggle')
external void _snowliveMapBgToggle();

@JS('snowliveMapBgChanged')
external set _snowliveMapBgChanged(JSFunction? f);

/// 지금 고른 지도 종류가 밝은 **일반 지도**인지 — 지도 위 스노우라이브 로고를 검정으로 바꾸는 데 쓴다.
/// 배경 패널에서 고르면 JS가 `sn-map-type` 이벤트로 알리고, 처음 값은 저장된 선택(sn_map_type)에서 읽는다.
final ValueNotifier<bool> kakaoMapLight = _initKakaoMapLight();

ValueNotifier<bool> _initKakaoMapLight() {
  bool read() {
    try {
      return web.window.localStorage.getItem('sn_map_type') == 'ROADMAP';
    } catch (_) {
      return false;
    }
  }

  final n = ValueNotifier<bool>(read());
  try {
    web.window.addEventListener(
      'sn-map-type',
      ((web.Event _) => n.value = read()).toJS,
    );
  } catch (_) {}
  return n;
}

/// 지도 흰 음영 '진하기' 패널 열기/닫기(지도 위 버튼 대신 화면 칩에서 부른다).
void kakaoMapBgToggle() {
  try {
    _snowliveMapBgToggle();
  } catch (_) {}
}

/// 진하기 패널이 열리고 닫힐 때(바깥 터치로 닫힌 경우 포함) 알림. null이면 해제.
void kakaoMapBgListen(void Function(bool open)? onChanged) {
  try {
    _snowliveMapBgChanged = onChanged == null
        ? null
        : ((JSBoolean open) => onChanged(open.toDart)).toJS;
  } catch (_) {}
}

/// RideImuEvent 리스트 → JS 턴오버레이가 읽는 [{t,radius,side}] 평면 리스트.
List<dynamic> _imuJson(List<RideImuEvent> imu) => [
  for (final e in imu) {'t': e.t, 'radius': e.radius, 'side': e.side},
];

/// 누적 궤적 색상 팔레트(RideMultiTrackPainter와 동일 계열).
const List<String> _kMultiPalette = [
  '#3D83ED',
  '#F59E0B',
  '#10B981',
  '#EC4899',
  '#A855F7',
  '#14B8A6',
  '#EF4444',
  '#84CC16',
];

web.HTMLDivElement _makeDiv({String? background}) {
  final div = web.document.createElement('div') as web.HTMLDivElement;
  div.style
    ..setProperty('width', '100%')
    ..setProperty('height', '100%');
  if (background != null) div.style.setProperty('background', background);
  return div;
}

/// 카카오 지도 위에 궤적을 그린다(폴리곤 라인 없음). [animate]면 마커가 궤적을 재생.
/// index.html 의 window.snowliveRideMap(div, [[lat,lng]...], animate) 를 호출.
class KakaoRideMapView extends StatefulWidget {
  final List<List<double>> track; // [[lng,lat], ...]
  final List<List<double>> axis; // [[lng,lat], ...] (역행 꼬리 트림용)
  final bool animate;
  final double height;

  /// 슬로프 외곽 링(흰 음영 범위·경계 폴리곤용) [[lng,lat], ...].
  final List<List<double>> slopeArea;

  /// per-point 시각(ms). 턴 계산용(없으면 턴 생략).
  final List<double> times;

  /// 자이로 턴점(IMU).
  final List<RideImuEvent> imuEvents;

  /// 턴 점 / 턴 반경 오버레이 토글(어드민 동일).
  final bool showTurns;
  final bool showRadius;

  /// 흰 음영 조절 '배경' 버튼의 top(px). null이면 JS 기본(56 = 지표 아래).
  /// 모바일 맵 스타일 탭은 좌상단 알약열(지표·턴·반경)에 가려지므로 반경 아래로 내린다.
  final double? shadeButtonTop;

  /// '배경' 버튼을 화면 알약(지표·턴·반경)과 같은 모양으로 그릴지(모바일).
  final bool shadeButtonPill;

  /// 지도 위 '배경' 버튼을 만들지 않고 진하기 패널만 둘지 — 버튼은 화면(Flutter)
  /// 칩 줄에 있고 [kakaoMapBgToggle]로 연다.
  final bool shadeButtonExternal;

  /// 진하기 패널의 바닥 여백(px) — 아래 이미지/영상 토글 바로 위에 띄우려고 화면이 넘긴다.
  /// 없으면 기본(140).
  final double? shadePanelBottom;

  /// 재생(animate) 배속. 3D 루트와 동일 목록(1·2·4·8·16), 기본 8.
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
  State<KakaoRideMapView> createState() => _KakaoRideMapViewState();
}

int _seq = 0;

class _KakaoRideMapViewState extends State<KakaoRideMapView> {
  late final String _viewType;
  web.HTMLDivElement? _div;

  @override
  void initState() {
    super.initState();
    _viewType = 'snow-ridemap-view-${_seq++}';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final div = _makeDiv();
      _div = div;
      // DOM 부착 후 지도 초기화(JS 쪽에서 크기 준비까지 추가로 폴링).
      Future.delayed(const Duration(milliseconds: 60), _draw);
      return div;
    });
  }

  @override
  void didUpdateWidget(covariant KakaoRideMapView old) {
    super.didUpdateWidget(old);
    // 토글(턴/반경) 변경 시 지도를 다시 그린다(JS가 매 호출 새 지도 생성).
    if (old.showTurns != widget.showTurns ||
        old.showRadius != widget.showRadius ||
        old.animate != widget.animate ||
        (widget.animate && old.speed != widget.speed)) {
      _draw();
    }
  }

  void _draw() {
    final el = _div;
    final t = widget.track;
    if (el == null || t.length < 2) return;
    // 렌더 규칙과 동일하게 역행 꼬리 트림 후 [lat,lng] 로 변환.
    final keep = (widget.axis.length >= 2)
        ? rideTailKeepLenByRetreat(t, widget.axis)
        : t.length;
    final cut = keep < t.length ? t.sublist(0, keep) : t;
    final latlng = cut.map((p) => [p[1], p[0]]).toList(); // [[lat,lng],...]
    // 턴 오버레이 입력(어드민 동일): 트림된 궤적 좌표 + 시각 + IMU.
    final lat = cut.map((p) => p[1]).toList();
    final lng = cut.map((p) => p[0]).toList();
    final tms = (widget.times.length >= cut.length)
        ? widget.times.sublist(0, cut.length)
        : widget.times;
    // 1배속 재생길이 = 실제 라이딩 경과시간(3D 루트와 **완전히 동일**). 전체 samples.t 스팬(ms).
    // track↔samples 길이 불일치/꼬리트림과 무관하게 항상 전체 주행시간을 쓴다.
    final double rideMs = widget.times.length >= 2
        ? (widget.times.last - widget.times.first)
        : 0;
    final opts = <String, dynamic>{
      'slope': {
        'area': widget.slopeArea.map((p) => [p[1], p[0]]).toList(),
        'axis': widget.axis.map((p) => [p[1], p[0]]).toList(),
      },
      'turns': {
        'lat': lat,
        'lng': lng,
        't': tms,
        'imu_events': _imuJson(widget.imuEvents),
      },
      'showTurns': widget.showTurns,
      'showRadius': widget.showRadius,
      'speed': widget.speed,
      'rideMs': rideMs,
      if (widget.shadeButtonTop != null) 'bgBtnTop': widget.shadeButtonTop,
      if (widget.shadeButtonPill) 'bgBtnPill': true,
      if (widget.shadeButtonExternal) 'bgBtnExternal': true,
      if (widget.shadePanelBottom != null) 'bgPanelBottom': widget.shadePanelBottom,
    };
    try {
      final js = latlng.jsify();
      if (js != null) _snowliveRideMap(el, js, widget.animate, opts.jsify());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}

/// 카카오 위성지도 위에 **여러 궤적**을 색상별로 겹쳐 그린다(데이터랩 누적 궤적).
/// 어드민 라이딩 조회의 궤적 지도와 동일 구성. index.html 의
/// window.snowliveRideMapMulti(div, [{color, coords:[[lat,lng]...]}...]) 호출.
class KakaoMultiTrackMapView extends StatefulWidget {
  final List<RideTrackLine> lines;
  final double height;

  /// 턴 점 / 턴 반경 오버레이 토글(어드민 동일, 선택된 모든 궤적에 적용).
  final bool showTurns;
  final bool showRadius;

  /// 흰 음영 조절 '배경' 버튼의 top(px). null이면 JS 기본(56 = 지표 아래).
  /// 모바일은 좌상단 알약열(지표·턴·반경)에 가려지므로 반경 아래로 내린다.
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
  State<KakaoMultiTrackMapView> createState() => _KakaoMultiTrackMapViewState();
}

class _KakaoMultiTrackMapViewState extends State<KakaoMultiTrackMapView> {
  late final String _viewType;
  web.HTMLDivElement? _div;

  /// JS가 그리기를 마치면 보내는 `sn-multi-drawn` 이벤트 → [KakaoMultiTrackMapView.onDrawn].
  late final JSFunction _onDrawnJs = ((web.Event _) {
    if (mounted) widget.onDrawn?.call();
  }).toJS;

  @override
  void dispose() {
    try {
      web.window.removeEventListener('sn-multi-drawn', _onDrawnJs);
    } catch (_) {}
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    try {
      web.window.addEventListener('sn-multi-drawn', _onDrawnJs);
    } catch (_) {}
    _viewType = 'snow-multimap-view-${_seq++}';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      // 지도가 뜨기 전·못 불러올 때 보이는 바탕 — 데이터랩 캔버스와 같은 어두운 색(흰색이면 튀었다).
      final div = _makeDiv(background: '#1D1E1F');
      _div = div;
      Future.delayed(const Duration(milliseconds: 60), _draw);
      return div;
    });
  }

  @override
  void didUpdateWidget(covariant KakaoMultiTrackMapView old) {
    super.didUpdateWidget(old);
    // JS는 그릴 때마다 지도를 **새로 만든다** — 부모가 다시 그려질 때마다 그리면(배경 패널의
    // 열림 신호 → setState → 여기 → 새 지도 → 다시 신호 …) 지도가 끝없이 새로 생겨 메모리가
    // 쌓이고 아이폰에서 페이지가 강제 종료됐다. 그릴 내용이 바뀔 때만 다시 그린다.
    if (!identical(old.lines, widget.lines) ||
        old.showTurns != widget.showTurns ||
        old.showRadius != widget.showRadius ||
        old.shadeButtonExternal != widget.shadeButtonExternal) {
      _draw();
    }
  }

  void _draw() {
    final el = _div;
    if (el == null) return;
    final lines = <dynamic>[];
    final slopes = <dynamic>[];
    final seenSlope = <String>{};
    for (var i = 0; i < widget.lines.length; i++) {
      final ln = widget.lines[i];
      final t = ln.coords; // [[lng,lat], ...]
      if (t.length < 2) continue;
      // 렌더 규칙과 동일: 역행 꼬리 트림 후 [lat,lng] 로 변환.
      final keep = (ln.axis.length >= 2)
          ? rideTailKeepLenByRetreat(t, ln.axis)
          : t.length;
      final cut = keep < t.length ? t.sublist(0, keep) : t;
      final cutLat = cut.map((p) => p[1]).toList();
      final cutLng = cut.map((p) => p[0]).toList();
      final tms = (ln.t.length >= cut.length)
          ? ln.t.sublist(0, cut.length)
          : ln.t;
      final wantTurns = widget.showTurns || widget.showRadius;
      lines.add({
        'color': _kMultiPalette[i % _kMultiPalette.length],
        'coords': cut.map((p) => [p[1], p[0]]).toList(),
        // 턴/반경 오버레이 입력 — 켰을 때만 보낸다(여러 경로 보기는 끄고 쓴다: 수백 개를 보내면 무겁다).
        if (wantTurns) 'turns': {
          'lat': cutLat,
          'lng': cutLng,
          't': tms,
          'imu_events': _imuJson(ln.imuEvents),
        },
      });
      // 슬로프 폴리곤/축(어드민처럼 경계선). 같은 슬로프는 한 번만.
      if (ln.area.length >= 3) {
        final key = '${ln.area.first[0]},${ln.area.first[1]}';
        if (seenSlope.add(key)) {
          slopes.add({
            'area': ln.area.map((p) => [p[1], p[0]]).toList(),
            'axis': ln.axis.map((p) => [p[1], p[0]]).toList(),
          });
        }
      }
    }
    try {
      final js = {
        'lines': lines,
        'slopes': slopes,
        'showTurns': widget.showTurns,
        'showRadius': widget.showRadius,
        if (widget.shadeButtonTop != null) 'bgBtnTop': widget.shadeButtonTop,
      if (widget.shadeButtonPill) 'bgBtnPill': true,
      if (widget.shadeButtonExternal) 'bgBtnExternal': true,
      }.jsify();
      if (js != null) _snowliveRideMapMulti(el, js);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
