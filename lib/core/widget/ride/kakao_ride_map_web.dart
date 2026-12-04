import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'package:com.snowlive/core/widget/ride/ride_tail_trim.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';

// index.html에 정의된 전역 JS 함수. (Dart 3.10에서 dart:js_util 제거 → js_interop 전환)
@JS('snowliveRideMap')
external void _snowliveRideMap(web.HTMLElement el, JSAny coords, bool animate);

@JS('snowliveRideMapMulti')
external void _snowliveRideMapMulti(web.HTMLElement el, JSAny data);

/// 누적 궤적 색상 팔레트(RideMultiTrackPainter와 동일 계열).
const List<String> _kMultiPalette = [
  '#3D83ED', '#F59E0B', '#10B981', '#EC4899',
  '#A855F7', '#14B8A6', '#EF4444', '#84CC16',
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
  const KakaoRideMapView({
    super.key,
    required this.track,
    required this.axis,
    this.animate = false,
    this.height = 320,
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
    try {
      final js = latlng.jsify();
      if (js != null) _snowliveRideMap(el, js, widget.animate);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}

/// 카카오 위성지도 위에 **여러 궤적**을 색상별로 겹쳐 그린다(데이터랩 누적 궤적).
/// 어드민 라이딩 조회의 궤적 지도와 동일 구성. index.html 의
/// window.snowliveRideMapMulti(div, [{color, coords:[[lat,lng]...]}...]) 호출.
class KakaoMultiTrackMapView extends StatefulWidget {
  final List<RideTrackLine> lines;
  final double height;
  const KakaoMultiTrackMapView(
      {super.key, required this.lines, this.height = 300});

  @override
  State<KakaoMultiTrackMapView> createState() => _KakaoMultiTrackMapViewState();
}

class _KakaoMultiTrackMapViewState extends State<KakaoMultiTrackMapView> {
  late final String _viewType;
  web.HTMLDivElement? _div;

  @override
  void initState() {
    super.initState();
    _viewType = 'snow-multimap-view-${_seq++}';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final div = _makeDiv(background: '#ffffff');
      _div = div;
      Future.delayed(const Duration(milliseconds: 60), _draw);
      return div;
    });
  }

  @override
  void didUpdateWidget(covariant KakaoMultiTrackMapView old) {
    super.didUpdateWidget(old);
    _draw();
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
      lines.add({
        'color': _kMultiPalette[i % _kMultiPalette.length],
        'coords': cut.map((p) => [p[1], p[0]]).toList(),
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
      final js = {'lines': lines, 'slopes': slopes}.jsify();
      if (js != null) _snowliveRideMapMulti(el, js);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
