import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:com.snowlive/core/widget/ride/ride_save_profile.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/ride_playback_bar.dart';
import 'package:com.snowlive/core/widget/ride/ride_tail_trim.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:three_js/three_js.dart' as three;

/// 테마색 — 스노우라이브 블루. 리본/글로우/커튼/계기판/배속 선택 톤 통일.
const Color _kBlue = SDSColor.snowliveBlue;

/// 2.5D 궤적 뷰의 '투명 오버레이 영상 저장'(릴스 편집용)을 위한 프레임 스텝 컨트롤러.
/// 순수 Flutter(웹/앱 공용 — 웹 의존성 없음). 웹 캡처 코드가 [begin]→[setProgress]*→[end]로
/// 애니메이션을 멈추고 진행률을 프레임 단위로 직접 돌린다. 뷰는 이 값으로 다시 그린다.
class RideRouteCaptureController extends ChangeNotifier {
  bool _active = false;
  double _progress = 0;
  bool get active => _active;
  double get progress => _progress;

  /// 저장본 윗줄(프로필·로고). null이면 저장용 글자를 아직 그리지 않는다(지표 자리를 재는 중).
  RideSaveHeader? get header => _header;
  RideSaveHeader? _header;

  /// 지표를 왼쪽(프로필 아래)에 둘지. 기본은 오른쪽(로고·슬로프명 아래).
  bool get metricsLeft => _metricsLeft;
  bool _metricsLeft = false;

  void showLabels(RideSaveHeader header, {required bool metricsLeft}) {
    _header = header;
    _metricsLeft = metricsLeft;
    notifyListeners();
  }

  void begin() {
    _header = null;
    _metricsLeft = false;
    _active = true;
    notifyListeners();
  }

  void setProgress(double t) {
    _progress = t.clamp(0.0, 1.0);
    notifyListeners();
  }

  void end() {
    _active = false;
    notifyListeners();
  }
}

/// 2.5D 궤적 뷰의 '재생 바'(진행률 표시·탐색·일시정지·처음 시점)를 바깥(데이터랩 캔버스)에서
/// 제어하기 위한 훅. 뷰가 [progress]를 매 프레임 써 주고, 바는 타이머로 그 값을 읽어 표시하며
/// [setPaused]/[seek]/[resetView]로 뷰를 조작한다. 리스너를 쓰지 않아 dispose가 필요 없다.
class RideRoutePlaybackController {
  /// 현재 재생 진행률(0~1, 월클록). 뷰가 매 프레임 갱신 · 바가 폴링해서 읽는다.
  double progress = 0;

  /// 뷰가 등록하는 조작 핸들러(뷰 dispose 때 해제). 바가 호출한다.
  void Function(bool paused)? onSetPaused;
  void Function(double frac)? onSeek;
  VoidCallback? onResetView;

  void setPaused(bool paused) => onSetPaused?.call(paused);
  void seek(double frac) => onSeek?.call(frac);
  void resetView() => onResetView?.call();
}

/// 라이딩 궤적 3D 뷰(앱·웹 공용). PaceFace의 three_js 3D 경로 연출을 그대로 이식했다
/// — 고도 그라데이션 튜브 + 경사도 커튼(경로 아래 그라데이션 면) + 발광 마커 + 자동 회전.
///
/// 궤적 samples(lat/lng/alt)를 RoutePoint로 바꿔 [Route3DThreeJsWidget]에 넘긴다.
class RideRoute3DView extends StatelessWidget {
  final RideSamples samples;

  /// 슬로프 면(외곽 폴리곤·진행축). 있으면 바닥에 슬로프 경계+면을 함께 그린다(웹 2.5D).
  final RideSlope? slope;
  final double height;

  /// 카메라가 슬로프를 따라 내려가며 확대해 보여주는 플라이다운 모드(긴 슬로프용).
  final bool follow;

  /// 리본/커튼 기본색(PaceFace warmAccent 0xFFECFF90). 고도 그라데이션과 톤 통일.
  static const Color kRibbon = Color(0xFFECFF90);

  /// 라이딩 최종 점수. 있으면 내려가면서 0→최종으로 실시간 누적 표시.
  final double? score;

  /// 라이딩 총 거리(m). 있으면 점수 아래에 실시간 누적 거리 표시.
  final double? distance;

  /// 캔버스 좌상단의 배속·도움말 컨트롤 노출 여부.
  /// 웹 궤적 팝업처럼 **바깥(하단바)에 같은 컨트롤이 따로 있는 화면**은 끈다.
  final bool showControls;

  /// 재생 배속을 바깥에서 지정할 때. null이면 내부 기본값(4배).
  final double? speed;

  /// 캔버스 우상단 슬로프명 칩. 바깥에 슬로프명을 따로 쓰는 화면은 끈다.
  final bool showSlopeChip;

  /// 캔버스 **바닥**에 다른 UI가 떠 있을 때 비워 둘 높이.
  /// 캔버스 안 아래쪽 요소(점수·거리 토글, 속도계 HUD)가 그만큼 위로 올라간다.
  /// 웹 모바일 궤적 화면처럼 탭 줄이 캔버스 위에 뜨는 경우에 쓴다.
  final double bottomInset;

  /// 속도계 HUD 오른쪽 여백(기본 14). 웹 PC 경로 화면은 30.
  final double hudRightPad;

  /// 슬로프 외곽 경계선(폴리곤 라인) 표시 여부. 기본 표시(앱 동일), 웹 지형 OFF는 끈다.
  final bool showSlopeBorder;

  /// 배경(그라데이션)을 투명하게 — 투명 오버레이 영상 저장 캡처용.
  final bool transparentBg;

  /// 투명 오버레이 영상 저장 프레임 스텝 컨트롤러(웹 캡처 코드가 돌린다).
  final RideRouteCaptureController? captureController;

  /// 총 소요시간(초, 속도계 아래 시간 줄용).
  final double durationSec;

  /// 시간 줄 표시 모드 — false=소요시간, true=남은시간.
  final bool timeRemaining;

  /// 시간 줄 탭 → 소요/남은 토글.
  final VoidCallback? onTimeTap;

  /// 재생 바(바깥 플로팅 UI)가 진행률을 읽고 재생/탐색/처음시점을 제어하는 훅.
  final RideRoutePlaybackController? playbackController;

  /// 저장(캡처) 중 좌상단 제목 아래에 그릴 '켜둔 지표' [라벨, 값] 목록(지형 ON 저장과 동일).
  final List<List<String>> saveMetrics;

  /// 저장(캡처) 중 우상단에 스노우라이브 로고를 그릴지.
  final bool saveLogo;

  const RideRoute3DView({
    super.key,
    required this.samples,
    this.slope,
    this.height = 470,
    this.follow = false,
    this.score,
    this.distance,
    this.showControls = true,
    this.speed,
    this.showSlopeChip = true,
    this.bottomInset = 0,
    this.hudRightPad = 14,
    this.showSlopeBorder = true,
    this.transparentBg = false,
    this.captureController,
    this.durationSec = 0,
    this.timeRemaining = false,
    this.onTimeTap,
    this.playbackController,
    this.saveMetrics = const [],
    this.saveLogo = false,
    this.showPlaybackBar = false,
  });

  /// 하단 중앙 재생바(진행 탐색) + '처음 시점' 버튼 — 지형 ON(3D 뷰어)과 패리티.
  final bool showPlaybackBar;

  List<RoutePoint> _routePoints() {
    final n = samples.length;
    final out = <RoutePoint>[];
    for (int i = 0; i < n; i++) {
      final a = (i < samples.alt.length) ? samples.alt[i] : null;
      out.add(
        RoutePoint(
          latitude: samples.lat[i],
          longitude: samples.lng[i],
          altitude: (a != null && a.isFinite) ? a : null,
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    // 웹·앱 공통으로 네이티브 CustomPainter 2.5D를 쓴다 — 슬로프 경계+면, 궤적 리본,
    // 발광 마커, 회전까지 양 플랫폼에서 "완전히 동일한 그림"을 보장한다. (three_js는
    // 웹에서 렌더가 불안정하고 슬로프 면도 없어 제외)
    // 말미 저속 '꼬리' 트림(어드민 riding_browser·2D painter와 동일 규칙) — 리프트 접근/정차
    // 꼬리를 3D에서도 그리지 않도록 샘플 단계에서 잘라 넘긴다.
    return RideRoute25DView(
      samples: _trimmedSamples(samples, slope),
      slope: slope,
      height: height,
      follow: follow,
      showControls: showControls,
      speed: speed,
      showSlopeChip: showSlopeChip,
      score: score,
      distance: distance,
      bottomInset: bottomInset,
      hudRightPad: hudRightPad,
      showSlopeBorder: showSlopeBorder,
      transparentBg: transparentBg,
      captureController: captureController,
      durationSec: durationSec,
      timeRemaining: timeRemaining,
      onTimeTap: onTimeTap,
      showPlaybackBar: showPlaybackBar,
    );
  }

  /// 두 경위도점 사이 직선거리(m, haversine).
  static double _havM(double lng1, double lat1, double lng2, double lat2) {
    const r = math.pi / 180, radius = 6371000.0;
    final d1 = (lat2 - lat1) * r, d2 = (lng2 - lng1) * r;
    final x =
        math.sin(d1 / 2) * math.sin(d1 / 2) +
        math.cos(lat1 * r) *
            math.cos(lat2 * r) *
            math.sin(d2 / 2) *
            math.sin(d2 / 2);
    return 2 * radius * math.asin(math.min(1.0, math.sqrt(x)));
  }

  /// 말미 저속 꼬리를 잘라낸 샘플 복사본. 남는 점<5면 트림 안 함.
  /// 라이딩 판정은 '앱 평활속도(spd)' 우선(≥8km/h). t기반 순간속도는 노이즈로 뻥튀기돼
  /// 느린 꼬리를 못 자르므로(예 5030) 폴백으로만. 둘 다 없으면 이동거리(≥6m).
  /// 데이터·점수 불변(렌더 전용). 2D painter·어드민과 동일 규칙.
  static RideSamples _trimmedSamples(RideSamples s, RideSlope? slope) {
    final n = s.lat.length;
    if (n < 6 || s.lng.length != n) return s;
    final hasSpd = s.spd.length == n;
    final hasT = s.t.length == n;
    int last = n - 1;
    while (last >= 1) {
      // '완전 정지'만 트림(2km/h). 바닥까지 느린 활강은 유지 → 폴리곤 끝까지 표시. 2.5D·어드민 동일.
      const tailKmh = 2.0, tailM = 2.0;
      bool riding;
      if (hasSpd) {
        riding = s.spd[last] >= tailKmh;
      } else {
        final d = _havM(
          s.lng[last - 1],
          s.lat[last - 1],
          s.lng[last],
          s.lat[last],
        );
        if (hasT) {
          final dts = (s.t[last] - s.t[last - 1]) / 1000.0;
          riding = dts > 0 ? (d / dts) * 3.6 >= tailKmh : d >= tailM;
        } else {
          riding = d >= tailM;
        }
      }
      if (riding) break;
      last--;
    }
    if (last < 4) return s; // 전체가 느린 기록 → 트림 안 함
    int keep = last + 1;
    // 역행 꼬리(바닥 드리프트·리프트접근=축 진행률 역행) 추가 컷. 둘 중 더 짧게.
    final axis = slope?.axis;
    if (axis != null && axis.length >= 2) {
      final track = <List<double>>[
        for (int i = 0; i < n; i++) [s.lng[i], s.lat[i]],
      ];
      final keepRetreat = rideTailKeepLenByRetreat(track, axis);
      if (keepRetreat < keep) keep = keepRetreat;
    }
    if (keep < 2) return s;
    List<T> cut<T>(List<T> a) => a.length >= keep ? a.sublist(0, keep) : a;
    return RideSamples(
      t: cut(s.t),
      lat: cut(s.lat),
      lng: cut(s.lng),
      alt: cut(s.alt),
      spd: cut(s.spd),
    );
  }
}

/// 좌표 전용 라우트 포인트(PaceFace RoutePoint 호환 필드).
class RoutePoint {
  final double latitude;
  final double longitude;
  final double? altitude;
  const RoutePoint({
    required this.latitude,
    required this.longitude,
    this.altitude,
  });
}

/// 3D 경로 렌더링 모드
enum Route3DRenderMode { static, rotating }

// ─────────────────────────────────────────────
// 공통 헬퍼 (PaceFace route_3d_threejs_widget.dart 이식)
// ─────────────────────────────────────────────

/// GPS RoutePoint → 정규화된 3D 좌표 변환
List<three.Vector3> convertRoutePoints(List<RoutePoint> routePoints) {
  double minLat = double.infinity, maxLat = double.negativeInfinity;
  double minLng = double.infinity, maxLng = double.negativeInfinity;
  double minAlt = double.infinity, maxAlt = double.negativeInfinity;

  for (final point in routePoints) {
    minLat = math.min(minLat, point.latitude);
    maxLat = math.max(maxLat, point.latitude);
    minLng = math.min(minLng, point.longitude);
    maxLng = math.max(maxLng, point.longitude);
    if (point.altitude != null) {
      minAlt = math.min(minAlt, point.altitude!);
      maxAlt = math.max(maxAlt, point.altitude!);
    }
  }

  if (minAlt == double.infinity) {
    minAlt = 0;
    maxAlt = 0;
  }

  final latRange = maxLat - minLat;
  final lngRange = maxLng - minLng;
  final altRange = maxAlt - minAlt;

  // 실제 물리적 거리(m) 기반 고도 스케일 계산
  final midLat = (minLat + maxLat) / 2;
  final latMeters = latRange * 111320;
  final lngMeters = lngRange * 111320 * math.cos(midLat * math.pi / 180);
  final maxExtentMeters = math.max(latMeters, lngMeters);

  double yMultiplier;
  if (altRange <= 0 || maxExtentMeters <= 0) {
    yMultiplier = 0;
  } else {
    final realRatio = altRange / maxExtentMeters;
    yMultiplier = (realRatio * 2 * 3.0).clamp(0.05, 0.8);
  }

  List<three.Vector3> points = [];

  for (final point in routePoints) {
    double x = lngRange > 0
        ? ((point.longitude - minLng) / lngRange) * 2 - 1
        : 0;
    double z = latRange > 0
        ? ((point.latitude - minLat) / latRange) * 2 - 1
        : 0;
    double y = altRange > 0 && point.altitude != null
        ? ((point.altitude! - minAlt) / altRange) * yMultiplier
        : 0;
    points.add(three.Vector3(x, y, z));
  }

  // 경로 단순화 (300포인트 이하로)
  if (points.length > 300) {
    final step = points.length / 300;
    points = List.generate(300, (i) => points[(i * step).floor()]);
  }

  return points;
}

/// 커튼 mesh 생성 (경로 아래 그라데이션 면) — 경사도 커튼.
three.Mesh buildCurtainMesh(
  three.CatmullRomCurve3 curve,
  int segments,
  double minY,
  double maxY, {
  Color? color,
}) {
  final positions = <double>[];
  final alphas = <double>[];
  final indices = <int>[];

  for (int i = 0; i <= segments; i++) {
    final t = (i / segments).clamp(0.0, 1.0);
    final p = curve.getPointAt(t) as three.Vector3;

    positions.addAll([p.x, p.y, p.z]);
    alphas.add(0.25);

    positions.addAll([p.x, minY, p.z]);
    alphas.add(0.0);
  }

  for (int i = 0; i < segments; i++) {
    final tl = i * 2;
    final bl = tl + 1;
    final tr = (i + 1) * 2;
    final br = tr + 1;
    indices.addAll([tl, bl, tr, tr, bl, br]);
  }

  final geometry = three.BufferGeometry();
  geometry.setAttributeFromString(
    'position',
    three.Float32BufferAttribute.fromList(positions, 3, false),
  );
  geometry.setAttributeFromString(
    'aAlpha',
    three.Float32BufferAttribute.fromList(alphas, 1, false),
  );
  geometry.setIndex(indices);

  final c = color ?? const Color(0xFFECFF90);
  final material = three.ShaderMaterial.fromMap({
    'transparent': true,
    'side': 2,
    'depthWrite': false,
    'vertexShader': '''
      attribute float aAlpha;
      varying float vAlpha;
      void main() {
        vAlpha = aAlpha;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    ''',
    'fragmentShader': '''
      uniform vec3 uColor;
      varying float vAlpha;
      void main() {
        gl_FragColor = vec4(uColor, vAlpha);
      }
    ''',
    'uniforms': {
      'uColor': {
        'value': three.Vector3(c.r.toDouble(), c.g.toDouble(), c.b.toDouble()),
      },
    },
  });

  return three.Mesh(geometry, material);
}

/// 마커 위치 업데이트 (공 + 발광 디스크)
void updateMarkerOnCurve(
  three.Mesh marker,
  three.Mesh? glowDisk,
  three.CatmullRomCurve3 curve,
  double progress,
) {
  final clamped = progress.clamp(0.0, 1.0);
  final pos = curve.getPointAt(clamped) as three.Vector3;

  marker.position.setValues(pos.x, pos.y + 0.05, pos.z);

  if (glowDisk != null) {
    glowDisk.position.setValues(pos.x, pos.y + 0.05, pos.z);
  }
}

/// 고도 기반 그라데이션 색상 (0=white → 1=warmAccent 0xFFECFF90)
List<double> elevationColor(double t) {
  t = t.clamp(0.0, 1.0);
  return [1.0 - 0.0746 * t, 1.0, 1.0 - 0.4353 * t];
}

// ─────────────────────────────────────────────
// 프리뷰 위젯 (rotating 모드) — PaceFace 이식
// ─────────────────────────────────────────────

class Route3DThreeJsWidget extends StatefulWidget {
  final List<RoutePoint> routePoints;
  final Route3DRenderMode renderMode;
  final Color ribbonColor;
  final Color? graphColor;
  final bool showElevationGradient;
  final double size;
  final double initialRotation;
  final Duration animationDuration;

  const Route3DThreeJsWidget({
    super.key,
    required this.routePoints,
    this.renderMode = Route3DRenderMode.rotating,
    required this.ribbonColor,
    this.graphColor,
    this.showElevationGradient = false,
    this.size = 180,
    this.initialRotation = 0,
    this.animationDuration = const Duration(seconds: 10),
  });

  @override
  State<Route3DThreeJsWidget> createState() => Route3DThreeJsWidgetState();
}

class Route3DThreeJsWidgetState extends State<Route3DThreeJsWidget> {
  three.ThreeJS? _threeJs;
  three.Scene? _scene;
  three.PerspectiveCamera? _camera;
  three.Mesh? _tubeMesh;
  three.Mesh? _markerMesh;
  three.Mesh? _glowDisk;
  three.Object3D? _routeGroup;
  three.CatmullRomCurve3? _curve;

  bool _isReady = false;
  bool _disposed = false;
  double _currentRotation = 0;
  double _markerProgress = 0;
  double get markerProgress => _markerProgress;
  double _glowTime = 0;

  DateTime _lastAnimateTime = DateTime.now();
  Timer? _healthCheckTimer;
  int _consecutiveRestarts = 0;

  @override
  void initState() {
    super.initState();
    _currentRotation = widget.initialRotation;
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted && !_disposed) {
        _initThreeJs();
        setState(() {});
      }
    });
    if (widget.renderMode == Route3DRenderMode.rotating) {
      _healthCheckTimer = Timer.periodic(
        const Duration(seconds: 2),
        _checkHealth,
      );
    }
  }

  void _initThreeJs() {
    _disposed = false;
    _isReady = false;
    _threeJs = three.ThreeJS(
      onSetupComplete: () {
        if (mounted && !_disposed) setState(() {});
      },
      setup: _setup,
      settings: three.Settings(
        alpha: true,
        clearAlpha: 0.0,
        clearColor: 0x000000,
        antialias: true,
        enableShadowMap: false,
      ),
      size: Size(widget.size, widget.size),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _healthCheckTimer?.cancel();
    _threeJs?.dispose();
    _threeJs = null;
    super.dispose();
  }

  void _checkHealth(Timer timer) {
    if (_disposed || !mounted) {
      timer.cancel();
      return;
    }
    if (!_isReady) return;
    if (_consecutiveRestarts >= 3) return;

    final elapsed = DateTime.now().difference(_lastAnimateTime);
    if (elapsed > const Duration(seconds: 2)) {
      _consecutiveRestarts++;
      _threeJs?.dispose();
      _threeJs = null;
      _isReady = false;
      _lastAnimateTime = DateTime.now();
      _initThreeJs();
      if (mounted) setState(() {});
    }
  }

  void setRotationAngle(double angle) {
    _currentRotation = angle;
    if (_routeGroup != null) _routeGroup!.rotation.y = angle;
  }

  void setMarkerProgress(double progress) {
    _markerProgress = progress;
    _updateMarker(progress);
  }

  Future<void> _setup() async {
    if (_disposed) return;

    _scene = three.Scene();
    _threeJs!.scene = _scene!;

    _camera = three.PerspectiveCamera(45, 1.0, 0.1, 100);
    _threeJs!.camera = _camera!;

    _scene!.add(three.AmbientLight(0xffffff, 0.6));
    final dirLight = three.DirectionalLight(0xffffff, 0.8);
    dirLight.position.setValues(2, 3, 2);
    _scene!.add(dirLight);
    final dirLight2 = three.DirectionalLight(0xffffff, 0.3);
    dirLight2.position.setValues(-2, 1, -1);
    _scene!.add(dirLight2);

    _buildRoute();

    if (widget.renderMode == Route3DRenderMode.rotating) {
      _threeJs!.addAnimationEvent(_animate);
    }

    _isReady = true;
  }

  void _buildRoute() {
    if (widget.routePoints.length < 2) return;

    final pathPoints = convertRoutePoints(widget.routePoints);
    if (pathPoints.length < 2) return;

    double maxRadius = 0;
    double maxY = 0;
    double minY = double.infinity;
    for (final p in pathPoints) {
      final horizontalDist = math.sqrt(p.x * p.x + p.z * p.z);
      maxRadius = math.max(maxRadius, horizontalDist);
      maxY = math.max(maxY, p.y);
      minY = math.min(minY, p.y);
    }
    if (minY == double.infinity) minY = 0;
    final sceneRadius = math.max(maxRadius, maxY + 0.1);
    final fovRad = 45 * math.pi / 180;
    final camDist = (sceneRadius / math.tan(fovRad / 2)) * 1.15;
    final camHeight = camDist * 0.4;
    final centerY = maxY * 0.4;
    _camera!.position.setValues(0, camHeight, camDist);
    _camera!.lookAt(three.Vector3(0, centerY, 0));

    _routeGroup = three.Object3D();
    _routeGroup!.rotation.y = _currentRotation;
    _scene!.add(_routeGroup!);

    _curve = three.CatmullRomCurve3(
      points: pathPoints,
      closed: false,
      curveType: 'centripetal',
      tension: 0.5,
    );

    final tubularSegments = math.max(pathPoints.length * 2, 64);
    const radialSegments = 8;
    final tubeGeometry = three.TubeGeometry(
      _curve,
      tubularSegments,
      0.016,
      radialSegments,
      false,
    );

    final r = widget.ribbonColor.r;
    final g = widget.ribbonColor.g;
    final b = widget.ribbonColor.b;

    final yRange = maxY - minY;
    final useGradient = widget.showElevationGradient && yRange > 0.01;

    if (useGradient) {
      try {
        final colors = <double>[];
        for (int i = 0; i <= tubularSegments; i++) {
          final t = (i / tubularSegments).clamp(0.0, 1.0);
          final point = _curve!.getPointAt(t) as three.Vector3;
          final ny = (point.y - minY) / yRange;
          final c = elevationColor(ny);
          for (int j = 0; j <= radialSegments; j++) {
            colors.addAll(c);
          }
        }
        tubeGeometry.setAttributeFromString(
          'color',
          three.Float32BufferAttribute.fromList(colors, 3, false),
        );
      } catch (_) {}
    }

    final tubeMaterial = three.MeshBasicMaterial({
      three.MaterialProperty.color: useGradient
          ? three.Color(1.0, 1.0, 1.0)
          : three.Color(r, g, b),
      three.MaterialProperty.vertexColors: useGradient,
    });

    _tubeMesh = three.Mesh(tubeGeometry, tubeMaterial);
    _routeGroup!.add(_tubeMesh!);

    // 경사도 커튼
    _routeGroup!.add(
      buildCurtainMesh(
        _curve!,
        tubularSegments,
        minY,
        maxY,
        color: widget.graphColor ?? widget.ribbonColor,
      ),
    );

    final markerGeometry = three.SphereGeometry(0.04, 16, 12);
    final markerMaterial = three.MeshPhongMaterial({
      three.MaterialProperty.color: three.Color.fromHex32(0xFFFFFF),
      three.MaterialProperty.emissive: three.Color.fromHex32(0xFFFFFF),
      three.MaterialProperty.shininess: 0.0,
    });
    _markerMesh = three.Mesh(markerGeometry, markerMaterial);
    _routeGroup!.add(_markerMesh!);

    final glowGeometry = three.SphereGeometry(0.12, 16, 8);
    final glowMaterial = three.MeshPhongMaterial({
      three.MaterialProperty.color: three.Color.fromHex32(0xFFFFFF),
      three.MaterialProperty.emissive: three.Color.fromHex32(0xFFFFFF),
      three.MaterialProperty.transparent: true,
      three.MaterialProperty.opacity: 0.4,
    });
    _glowDisk = three.Mesh(glowGeometry, glowMaterial);
    _routeGroup!.add(_glowDisk!);

    _updateMarker(0);
  }

  void _updateMarker(double progress) {
    if (_markerMesh == null || _curve == null) return;
    updateMarkerOnCurve(_markerMesh!, _glowDisk, _curve!, progress);
  }

  void _animate(double dt) {
    _lastAnimateTime = DateTime.now();
    _consecutiveRestarts = 0;
    if (!_isReady || _routeGroup == null || _disposed) return;

    if (widget.renderMode == Route3DRenderMode.rotating) {
      final durationMs = widget.animationDuration.inMilliseconds;
      final rotSpeed = (2 * math.pi) / (durationMs / 1000.0);
      _currentRotation += rotSpeed * dt;
      _markerProgress = (_currentRotation % (2 * math.pi)) / (2 * math.pi);
    }

    _routeGroup!.rotation.y = _currentRotation;
    _updateMarker(_markerProgress);

    _glowTime += dt;
    if (_glowDisk != null) {
      final pulse = 0.35 + 0.2 * math.sin(_glowTime * 4.0);
      _glowDisk!.material!.opacity = pulse;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_threeJs == null) {
      return SizedBox(width: widget.size, height: widget.size);
    }
    // ⚠️ 웹에서는 three_js가 HtmlElementView(DOM 플랫폼뷰)로 렌더된다. 플랫폼뷰를
    // AnimatedOpacity/Opacity로 감싸면 CanvasKit 합성에서 사라지거나 위치가 깨진다
    // → 투명도 래퍼 없이 그대로 붙인다. (앱은 Texture라 무관하지만 공통으로 둔다.)
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: IgnorePointer(child: _threeJs!.build()),
    );
  }
}

// ─────────────────────────────────────────────
// 웹 전용 2.5D (CustomPainter) — WebGL 없이 확실히 렌더/재생된다.
// 경위도→정규화 + 실제거리 고도스케일(PaceFace 동일) + Y축 회전 + 아이소메트릭 투영.
// 고도 그라데이션 리본 + 경사 커튼 + 발광 마커(아크길이 균일 이동으로 부드럽게).
// ─────────────────────────────────────────────

class RideRoute25DView extends StatefulWidget {
  final RideSamples samples;
  final RideSlope? slope;
  final double height;
  final bool follow; // 카메라 추적(플라이다운) 모드
  final double? score; // 최종 점수(있으면 내려가며 실시간 누적 표시)
  final double? distance; // 총 거리(m)
  final bool showControls; // 캔버스 안 배속·도움말 노출
  final double? speed; // 바깥에서 지정한 배속
  /// 우상단 슬로프명 칩. 바깥에서 슬로프명을 따로 보여주면 중복이라 끈다.
  final bool showSlopeChip;

  /// 캔버스 **바닥**에 다른 UI가 떠 있을 때 비워 둘 높이.
  /// 캔버스 안 아래쪽 요소(점수·거리 토글, 속도계 HUD)가 그만큼 위로 올라간다.
  /// 웹 모바일 궤적 화면처럼 탭 줄이 캔버스 위에 뜨는 경우에 쓴다.
  final double bottomInset;

  /// 속도계 HUD 오른쪽 여백(기본 14). 웹 PC 경로 화면은 30.
  final double hudRightPad;

  /// 슬로프 외곽 경계선(폴리곤 라인) 표시 여부. 기본 표시(앱 동일), 웹 지형 OFF는 끈다.
  final bool showSlopeBorder;

  /// 배경(그라데이션)을 투명하게 — 투명 오버레이 영상 저장 캡처용.
  final bool transparentBg;

  /// 투명 오버레이 영상 저장 프레임 스텝 컨트롤러.
  final RideRouteCaptureController? captureController;

  /// 총 소요시간(초). >0이면 속도계 아래(점수·거리 밑)에 시간 줄을 그린다.
  final double durationSec;

  /// 시간 줄 표시 모드 — false=소요시간, true=남은시간.
  final bool timeRemaining;

  /// 시간 줄(속도계 우하단) 탭 → 소요/남은 토글. null이면 탭 영역 없음.
  final VoidCallback? onTimeTap;

  /// 하단 중앙에 재생바(진행 탐색) + '처음 시점' 버튼을 띄울지 — 지형 ON(3D 뷰어)과 패리티.
  /// 캡처(저장) 중에는 자동으로 숨긴다.
  final bool showPlaybackBar;

  const RideRoute25DView({
    super.key,
    required this.samples,
    this.slope,
    this.height = 470,
    this.follow = false,
    this.score,
    this.distance,
    this.showControls = true,
    this.speed,
    this.showSlopeChip = true,
    this.bottomInset = 0,
    this.hudRightPad = 14,
    this.showSlopeBorder = true,
    this.transparentBg = false,
    this.captureController,
    this.durationSec = 0,
    this.timeRemaining = false,
    this.onTimeTap,
    this.showPlaybackBar = false,
  });

  @override
  State<RideRoute25DView> createState() => _RideRoute25DViewState();
}

class _P25 {
  final double x, y, z, t; // t = 고도 정규화(0~1)
  const _P25(this.x, this.y, this.z, this.t);
}

class _RideRoute25DViewState extends State<RideRoute25DView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  List<_P25> _pts = const []; // 라이딩 궤적(아크길이 균일 리샘플)
  List<bool> _gapAt =
      const []; // _pts와 1:1 — 해당 점으로 오는 구간이 '갭'(>70m)이면 true(끊음)
  List<_P25> _ring = const []; // 슬로프 면(외곽 폴리곤, 진행축으로 기울임)
  double _maxR = 1, _maxY = 0;
  double _aux = 1, _auz = 0; // 진행축 단위벡터(플라이다운 카메라가 쓴다)
  List<double> _spd = const []; // _pts와 1:1 정렬된 지점별 속도(km/h)
  // _pts와 1:1 — 지점별 **정규화 누적 실제시간**(0..1). 재생 진행률(0~1 월클록)을
  // '거리'가 아닌 '실제 경과시간'에 매핑하는 데 쓴다. 비어 있으면 기존 거리-선형 폴백.
  List<double> _cumT = const [];
  double _maxSpd = 1; // 계기판 최대 눈금
  // 뷰 조작 상태: 줌(2D 스케일)·팬(px)·3D 회전(라디안).
  double _vScale = 1.0;
  Offset _vPan = Offset.zero;
  double _manualRot = 0.0; // 사용자 수동 3D 회전
  bool _userRotated = false; // 상호작용 시작하면 자동회전 정지
  // 제스처 시작 스냅샷
  double _s0 = 1.0, _r0 = 0.0;
  Offset _p0 = Offset.zero, _f0 = Offset.zero;
  // 두 손가락 제스처 모드: 0=미정, 1=회전전용, 2=줌전용(회전·줌 동시 금지).
  int _twoMode = 0;

  // 재생바 상태(showPlaybackBar). _playing=재생 중, _scrubbing=드래그 탐색 중.
  bool _playing = true;
  bool _scrubbing = false;

  // 재생 속도 배율. 1배속 = 실제 라이딩 경과시간. 컨트롤러 duration = 실제시간 / 배율.
  late double _speed; // 기본 4배(실측 주행은 수 분이라 너무 느리지 않게). 1x=실제시간.
  static const List<double> _speedOptions = [1.0, 2.0, 4.0, 8.0, 16.0];
  // 1배속 기준시간 = 실제 라이딩 경과시간(샘플 t, ms). (최소 3초, 최대 15분)
  int get _baseMs {
    final t = widget.samples.t;
    if (t.length >= 2) {
      final ms = (t.last - t.first).round();
      if (ms > 500) return ms.clamp(3000, 900000);
    }
    return (widget.follow ? 9 : 42) * 1000;
  }

  @override
  void initState() {
    super.initState();
    _speed = widget.speed ?? 4.0;
    _build();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_baseMs / _speed).round()),
    )..repeat();
    widget.captureController?.addListener(_onCapture);
  }

  // 투명 오버레이 영상 캡처 — 컨트롤러가 애니메이션을 멈추고 진행률을 프레임 단위로 돌린다.
  void _onCapture() {
    final cap = widget.captureController;
    if (cap == null || !mounted) return;
    if (cap.active) {
      if (_ctrl.isAnimating) _ctrl.stop();
      _ctrl.value = cap.progress; // 프레임 진행률 → 궤적·마커·HUD 다시 그림
    } else {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    }
    setState(() {}); // 배경 투명/복원
  }

  @override
  void didUpdateWidget(covariant RideRoute25DView old) {
    super.didUpdateWidget(old);
    final sp = widget.speed;
    if (sp != null && sp != _speed) _setSpeed(sp);
  }

  void _setSpeed(double sp) {
    if (sp == _speed) return;
    setState(() => _speed = sp);
    // 현재 진행 위치를 유지한 채 속도만 바꾼다.
    _ctrl.duration = Duration(milliseconds: (_baseMs / sp).round());
    _ctrl.repeat(min: 0.0, max: 1.0);
  }

  /// 재생 진행률(0~1, **월클록 균일** = 컨트롤러 value)을 '실제 경과시간' 기준 진행률로
  /// 변환한다. _pts는 거리 균일 리샘플이라 그대로 쓰면 '거리당 등속'으로 재생돼 느린·빠른
  /// 구간이 실제와 어긋난다. _cumT(지점별 정규화 실제시간)를 역매핑해 **시간이 많이 걸린
  /// 구간에 오래 머물게** 한다 → 1배속 = 현실 속도, 다른 배속은 그 배수. (_cumT 없으면 폴백.)
  double _timeProgress(double f) {
    final c = _cumT;
    final n = c.length;
    if (n < 2) return f; // 타임스탬프 없음 → 기존 거리-선형
    f = f.clamp(0.0, 1.0);
    // c는 0..1 단조증가. c[i] <= f <= c[i+1]인 i 이진탐색.
    int lo = 0, hi = n - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (c[mid] < f) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final i1 = lo;
    final i0 = i1 == 0 ? 0 : i1 - 1;
    final c0 = c[i0], c1 = c[i1];
    final seg = c1 - c0;
    final frac = seg > 1e-9 ? (f - c0) / seg : 0.0;
    return (i0 + frac) / (n - 1); // 시간기준 지점 → 진행률(0..1)
  }

  Size _vpSize() {
    final box = context.findRenderObject();
    return box is RenderBox ? box.size : const Size(300, 300);
  }

  // 중앙 정렬 스케일 기준 팬 범위 클램프(빈칸 방지).
  Offset _clampPan(Offset p) {
    final sz = _vpSize();
    final mx = (_vScale - 1) * sz.width / 2, my = (_vScale - 1) * sz.height / 2;
    return Offset(p.dx.clamp(-mx, mx), p.dy.clamp(-my, my));
  }

  /// 이번 드래그를 이동(팬)으로 쓸지 — 웹에서 shift 또는 오른쪽 버튼으로 누르고 시작했을 때.
  bool _panDrag = false;

  /// 터치로 시작한 제스처인지 — 터치는 한 손가락 = 이동(지도 앱처럼), 마우스 드래그는 회전.
  bool _touch = false;

  void _onPointerDown(PointerDownEvent e) {
    _touch = e.kind == PointerDeviceKind.touch;
    _panDrag = _touch ||
        HardwareKeyboard.instance.isShiftPressed ||
        (e.buttons & kSecondaryMouseButton) != 0;
  }

  /// 웹: 지형 3D와 같은 조작 — 마우스 휠·트랙패드 벌리기 = 줌, 트랙패드 두 손가락 밀기 = 이동.
  /// 앱(네이티브): 예전대로 alt + 휠일 때만 줌(그 외 휠은 스크롤로 통과).
  void _onPointerSignal(PointerSignalEvent event) {
    if (kIsWeb) {
      if (event is PointerScaleEvent) {
        GestureBinding.instance.pointerSignalResolver.register(event, (e) {
          final s = e as PointerScaleEvent;
          _applyZoom(s.scale, s.localPosition);
        });
        return;
      }
      if (event is! PointerScrollEvent) return;
      GestureBinding.instance.pointerSignalResolver.register(event, (e) {
        final s = e as PointerScrollEvent;
        final d = s.scrollDelta;
        // 마우스 휠은 세로로만, 큰 칸 단위(정수 50 이상)로 온다 — 트랙패드는 작고 가로도 섞인다.
        final mouseWheel =
            d.dx == 0 && d.dy.abs() >= 50 && d.dy == d.dy.roundToDouble();
        if (mouseWheel) {
          _applyZoom(d.dy < 0 ? 1.15 : (1 / 1.15), s.localPosition);
        } else {
          setState(() => _vPan = _clampPan(_vPan - d));
        }
      });
      return;
    }
    if (event is! PointerScrollEvent) return;
    if (!HardwareKeyboard.instance.isAltPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      final s = e as PointerScrollEvent;
      _applyZoom(s.scrollDelta.dy < 0 ? 1.15 : (1 / 1.15), s.localPosition);
    });
  }

  void _applyZoom(double factor, Offset focal) {
    final sz = _vpSize();
    final center = Offset(sz.width / 2, sz.height / 2);
    final old = _vScale;
    final ns = (old * factor).clamp(1.0, 8.0);
    if ((ns - old).abs() < 1e-3) return;
    final k = ns / old;
    final pan = (focal - center) * (1 - k) + _vPan * k;
    setState(() {
      _vScale = ns;
      _vPan = _clampPan(pan);
    });
  }

  void _onScaleStart(ScaleStartDetails d) {
    // 처음 상호작용하면 자동회전을 현재 각도에서 '멈춘다'(점프 없이).
    if (!_userRotated) _manualRot = (_ctrl.value - 0.5) * (math.pi / 2);
    _userRotated = true;
    _s0 = _vScale;
    _p0 = _vPan;
    _r0 = _manualRot;
    _f0 = d.focalPoint;
    _twoMode = 0; // 이번 제스처 모드 미정으로 초기화
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (kIsWeb) {
      // 웹: 지형 3D와 같은 조작 — 마우스 드래그 = 회전, shift/오른쪽 드래그 = 이동,
      // 터치 한 손가락 = 이동, 두 손가락 = 벌리기 줌 + 비틀기 회전(동시에) + 이동.
      setState(() {
        if (d.pointerCount >= 2) {
          _vScale = (_s0 * d.scale).clamp(1.0, 8.0);
          // 비틀기 회전은 손가락 각도의 절반만(그대로면 확대하며 조금만 비틀어도 크게 돈다).
          _manualRot = _r0 - d.rotation * 0.5;
          _vPan = _clampPan(_p0 + (d.focalPoint - _f0));
        } else if (_panDrag) {
          _vPan = _clampPan(_p0 + (d.focalPoint - _f0));
        } else {
          _manualRot = _r0 + (d.focalPoint - _f0).dx * 0.01;
        }
      });
      return;
    }
    final altDrag =
        kIsWeb && d.pointerCount <= 1 && HardwareKeyboard.instance.isAltPressed;
    setState(() {
      if (d.pointerCount >= 2) {
        // 두 손가락: 회전과 줌 중 "먼저 임계를 넘은 쪽" 하나만 적용(동시 금지).
        if (_twoMode == 0) {
          final rotR = d.rotation.abs() / 0.12; // 약 7°
          final zoomR = (d.scale - 1).abs() / 0.08; // 약 8%
          if (rotR > 1 || zoomR > 1) _twoMode = rotR >= zoomR ? 1 : 2;
        }
        if (_twoMode == 1) {
          // 회전 전용: 손가락 비트는 방향과 같게(화면 기준). 줌은 건드리지 않음.
          _manualRot = _r0 - d.rotation;
        } else if (_twoMode == 2) {
          // 줌 전용: 회전은 건드리지 않음.
          _vScale = (_s0 * d.scale).clamp(1.0, 8.0);
        }
        // 팬(이동)은 두 모드 모두에서 허용.
        _vPan = _clampPan(_p0 + (d.focalPoint - _f0));
      } else if (altDrag) {
        // 웹 alt+드래그: 가로 이동량으로 3D 회전.
        _manualRot = _r0 + (d.focalPoint - _f0).dx * 0.01;
      } else {
        // 한 손가락/드래그: 팬(이동).
        _vPan = _clampPan(_p0 + (d.focalPoint - _f0));
      }
    });
  }

  void _resetView() {
    setState(() {
      _vScale = 1.0;
      _vPan = Offset.zero;
      _manualRot = 0.0;
      _userRotated = false;
    });
  }

  /// 도움말 버튼 — 탭하면 조작법 말풍선.
  Widget _helpButton() => Tooltip(
    triggerMode: TooltipTriggerMode.tap,
    preferBelow: true,
    margin: const EdgeInsets.symmetric(horizontal: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xF20B1220),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _kBlue.withValues(alpha: 0.5)),
    ),
    textStyle: const TextStyle(color: Colors.white, fontSize: 12, height: 1.5),
    message: 'alt+휠 = 줌인아웃\nalt+드래그 = 회전 (앱: 두 손가락 비틀기)\n더블클릭 = 원위치',
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: const Color(0xCC0B1220),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: const Icon(Icons.info_outline, size: 15, color: Colors.white),
    ),
  );

  @override
  void dispose() {
    widget.captureController?.removeListener(_onCapture);
    _ctrl.dispose();
    super.dispose();
  }

  void _build() {
    final s = widget.samples;
    final n = s.length;
    if (n < 2) return;
    final ring = (widget.slope?.hasPolygon ?? false)
        ? widget.slope!.area
        : const <List<double>>[];
    final axis = (widget.slope?.hasPolygon ?? false)
        ? widget.slope!.axis
        : const <List<double>>[];

    // 궤적 + 슬로프 외곽을 모두 담는 공통 경위도 bbox(같은 좌표계로 정규화해야 겹쳐 그린다).
    double minLat = double.infinity, maxLat = -double.infinity;
    double minLng = double.infinity, maxLng = -double.infinity;
    double minAlt = double.infinity, maxAlt = -double.infinity;
    void acc(double lng, double lat) {
      minLat = math.min(minLat, lat);
      maxLat = math.max(maxLat, lat);
      minLng = math.min(minLng, lng);
      maxLng = math.max(maxLng, lng);
    }

    for (int i = 0; i < n; i++) {
      acc(s.lng[i], s.lat[i]);
      final a = (i < s.alt.length) ? s.alt[i] : null;
      if (a != null && a.isFinite) {
        minAlt = math.min(minAlt, a);
        maxAlt = math.max(maxAlt, a);
      }
    }
    for (final p in ring) acc(p[0], p[1]);
    if (minAlt == double.infinity) {
      minAlt = 0;
      maxAlt = 0;
    }
    final latR = maxLat - minLat,
        lngR = maxLng - minLng,
        altR = maxAlt - minAlt;
    final midLat = (minLat + maxLat) / 2;
    final midLng = (minLng + maxLng) / 2;
    final cosLat = math.cos(midLat * math.pi / 180);
    final latM = latR * 111320, lngM = lngR * 111320 * cosLat;
    final ext = math.max(latM, lngM);
    final yMult = (altR <= 0 || ext <= 0)
        ? 0.0
        : (altR / ext * 2 * 3.0).clamp(0.08, 0.8);

    // ⚠️ 경도/위도를 각각 꽉 채워 정규화하면 가로세로가 뭉개져 폴리곤 모양·면적이
    // 틀어진다. 경도에 cos(위도) 보정을 주고 **x·z를 같은(공통) 스케일**로 정규화해
    // 실제 비율을 보존한다(2D 궤적 이미지와 동일한 기하 → 등록된 경계·면적 그대로).
    final halfX = (lngR / 2) * cosLat;
    final halfZ = latR / 2;
    final half = math.max(halfX, halfZ);
    final norm = half <= 0 ? 1.0 : 1.0 / half;
    double nx(double lng) => (lng - midLng) * cosLat * norm;
    double nz(double lat) => (lat - midLat) * norm;

    // ── 라이딩 궤적: 정규화 → 3D 아크길이 균일 리샘플 (게인 적용 전 좌표) ──
    final raw = <List<double>>[];
    for (int i = 0; i < n; i++) {
      final a = (i < s.alt.length) ? s.alt[i] : null;
      final y = (altR > 0 && a != null && a.isFinite)
          ? ((a - minAlt) / altR) * yMult
          : 0.0;
      raw.add([nx(s.lng[i]), y, nz(s.lat[i])]);
    }
    final cum = <double>[0];
    for (int i = 1; i < raw.length; i++) {
      final dx = raw[i][0] - raw[i - 1][0],
          dy = raw[i][1] - raw[i - 1][1],
          dz = raw[i][2] - raw[i - 1][2];
      cum.add(cum[i - 1] + math.sqrt(dx * dx + dy * dy + dz * dz));
    }
    // 지점별 속도(km/h) — 원본 샘플에서 가져와 리샘플 때 함께 보간한다(계기판용).
    final rawSpd = <double>[
      for (int i = 0; i < n; i++)
        (i < s.spd.length && s.spd[i].isFinite) ? s.spd[i] : 0.0,
    ];
    // 지점별 원본 타임스탬프(ms) — 리샘플 때 속도와 똑같이 보간해서 각 출력점의 '실제
    // 경과시간'을 복원한다. 시간이 없거나(길이부족) 단조증가가 아니면 시간재생 폴백.
    final bool hasTs = s.t.length >= n;
    bool tMono = hasTs;
    if (hasTs) {
      for (int i = 1; i < n && tMono; i++) {
        if (!(s.t[i].isFinite) || s.t[i] < s.t[i - 1]) tMono = false;
      }
    }
    final useT = hasTs && tMono;
    final rawT = <double>[
      for (int i = 0; i < n; i++) (useT ? s.t[i] : 0.0),
    ];
    final total = cum.last;
    // 희소한(1초) 샘플을 직선보간하면 S자가 각진다 → Catmull-Rom 스플라인으로
    // 부드럽게, 출력도 촘촘히(500점).
    final rawN = raw.length;
    double crc(double p0, double p1, double p2, double p3, double t) {
      final t2 = t * t, t3 = t2 * t;
      return 0.5 *
          ((2 * p1) +
              (-p0 + p2) * t +
              (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
              (-p0 + 3 * p1 - 3 * p2 + p3) * t3);
    }

    double crAt(int idx, int comp, double t) {
      final i0 = (idx - 1).clamp(0, rawN - 1);
      final i1 = idx.clamp(0, rawN - 1);
      final i2 = (idx + 1).clamp(0, rawN - 1);
      final i3 = (idx + 2).clamp(0, rawN - 1);
      return crc(raw[i0][comp], raw[i1][comp], raw[i2][comp], raw[i3][comp], t);
    }

    // 실제 경위도 70m 초과 세그먼트 = '갭'(GPS 유실·세션 병합 점프). 이 세그먼트를 지나는
    // 출력점을 끊어(어드민 2D와 동일) 리본이 직선으로 가로지르지 않게 한다. 멈춤(근거리)은 실선.
    final gapRawAfter = List<bool>.filled(rawN, false);
    for (int i = 0; i + 1 < n; i++) {
      gapRawAfter[i] =
          RideRoute3DView._havM(
            s.lng[i],
            s.lat[i],
            s.lng[i + 1],
            s.lat[i + 1],
          ) >
          70.0;
    }
    const outN = 500;
    final out = <_P25>[];
    final outSpd = <double>[];
    final outT = <double>[]; // 출력점별 실제 경과시간(ms) — 속도와 같은 보간.
    final gapAt = <bool>[];
    int seg = 0;
    for (int k = 0; k < outN; k++) {
      final d = total * k / (outN - 1);
      while (seg < raw.length - 2 && cum[seg + 1] < d) seg++;
      final segLen = (cum[seg + 1] - cum[seg]);
      final f = segLen <= 0 ? 0.0 : ((d - cum[seg]) / segLen).clamp(0.0, 1.0);
      final x = crAt(seg, 0, f);
      final y = crAt(seg, 1, f);
      final z = crAt(seg, 2, f);
      final t = yMult <= 0 ? 0.5 : (y / yMult).clamp(0.0, 1.0);
      out.add(_P25(x, y, z, t));
      outSpd.add(rawSpd[seg] + (rawSpd[seg + 1] - rawSpd[seg]) * f);
      if (useT) outT.add(rawT[seg] + (rawT[seg + 1] - rawT[seg]) * f);
      gapAt.add(k > 0 && (seg < rawN ? gapRawAfter[seg] : false));
    }
    _spd = outSpd;
    _gapAt = gapAt;
    // 출력점별 정규화 누적 실제시간(0..1). 이게 있으면 재생 진행률을 '거리'가 아닌
    // '실제 경과시간'에 매핑해 1배속 = 현실 속도가 된다. (없으면 거리-선형 폴백.)
    if (useT && outT.length == outN) {
      final t0 = outT.first, tSpan = outT.last - outT.first;
      _cumT = tSpan > 0
          ? [for (final tt in outT) ((tt - t0) / tSpan).clamp(0.0, 1.0)]
          : const [];
    } else {
      _cumT = const [];
    }
    // 계기판 눈금 범위는 0~120 고정.
    _maxSpd = 120.0;

    // ── 슬로프 면: 외곽 폴리곤을 진행축 기준으로 기울인다(입구=높음, 출구=낮음) ──
    double ex = 0, ez = 0, avx = 1, avz = 0, len2 = 1;
    if (axis.length >= 2) {
      ex = nx(axis.first[0]);
      ez = nz(axis.first[1]);
      final xx = nx(axis.last[0]), xz = nz(axis.last[1]);
      avx = xx - ex;
      avz = xz - ez;
      len2 = (avx * avx + avz * avz);
      if (len2 <= 0) len2 = 1;
    }
    final rp = <_P25>[];
    if (ring.length >= 3) {
      for (final p in ring) {
        final x = nx(p[0]), z = nz(p[1]);
        final u = axis.length >= 2
            ? (((x - ex) * avx + (z - ez) * avz) / len2).clamp(0.0, 1.0)
            : 0.0;
        rp.add(_P25(x, (1 - u) * yMult, z, 0)); // 입구(u=0) 높음 → 출구(u=1) 낮음
      }
    }

    // ── 궤적을 '슬로프 면 위'에 올린다 ──
    // 슬로프 면은 진행축 기준 선형 기울기로 y를 주는데, 궤적은 실제 고도로 y를 줘서
    // 2.5D 투영상 리본이 면보다 떠(경계 밖처럼) 보인다. 각 궤적점의 진행축 투영 u로
    // 면의 y=(1-u)*yMult를 구해 궤적 y를 '면 위'로 맞춘다. 고도는 리본 색(t)으로 유지.
    if (axis.length >= 2 && yMult > 0) {
      for (int i = 0; i < out.length; i++) {
        final p = out[i];
        final u = (((p.x - ex) * avx + (p.z - ez) * avz) / len2).clamp(
          0.0,
          1.0,
        );
        out[i] = _P25(p.x, (1 - u) * yMult, p.z, p.t);
      }
    }

    // ── 가로폭(cross) 게인: 좁고 긴 슬로프의 **가로너비를 화면에서 일정 비율 이상**으로
    //    키운다(레인보우파라다이스처럼 폭이 좁아 궤적·면이 다 겹치는 문제 해결). 진행축
    //    (aux,auz) 기준으로 along은 그대로 두고 cross만 확대 → 궤적 진폭도 같이 커져
    //    슬로프 폭 안에 유지되고, **모델 좌표에 반영**돼 회전해도 왜곡이 없다.
    double aux = 1, auz = 0;
    if (axis.length >= 2 && len2 > 1e-9) {
      final l = math.sqrt(len2);
      aux = avx / l;
      auz = avz / l;
    } else if (out.length >= 2) {
      final dx = out.last.x - out.first.x, dz = out.last.z - out.first.z;
      final l = math.sqrt(dx * dx + dz * dz);
      if (l > 1e-9) {
        aux = dx / l;
        auz = dz / l;
      }
    }
    double cMax = 1e-9, aMax = 1e-9;
    void measure(double x, double z) {
      final al = (x * aux + z * auz).abs();
      final cr = (-x * auz + z * aux).abs();
      if (al > aMax) aMax = al;
      if (cr > cMax) cMax = cr;
    }

    for (final p in out) measure(p.x, p.z);
    for (final p in rp) measure(p.x, p.z);
    // 가로폭 반경이 세로(진행) 반경의 최소 0.6배가 되도록(좁으면 확대, 넓으면 그대로, 최대 8배).
    final gain = (0.6 * aMax / cMax).clamp(1.0, 8.0);

    _aux = aux;
    _auz = auz;

    _P25 widen(_P25 p) {
      final al = p.x * aux + p.z * auz;
      final cr = (-p.x * auz + p.z * aux) * gain;
      return _P25(al * aux - cr * auz, p.y, al * auz + cr * aux, p.t);
    }

    double maxR = 0, maxY = 0;
    _pts = [for (final p in out) widen(p)];
    _ring = [for (final p in rp) widen(p)];
    for (final p in _pts) {
      maxR = math.max(maxR, math.sqrt(p.x * p.x + p.z * p.z));
      maxY = math.max(maxY, p.y);
    }
    for (final p in _ring) {
      maxR = math.max(maxR, math.sqrt(p.x * p.x + p.z * p.z));
    }

    _maxR = maxR <= 0 ? 1 : maxR;
    _maxY = maxY;
  }

  @override
  Widget build(BuildContext context) {
    if (_pts.length < 2) return const SizedBox.shrink();
    // 투명 오버레이 영상 캡처 중엔 배경(그라데이션)을 투명하게 — 궤적·마커·HUD만 알파로 남는다.
    final bool _transparent =
        widget.transparentBg || (widget.captureController?.active ?? false);
    return ClipRRect(
      borderRadius: BorderRadius.circular(_transparent ? 0 : 12),
      child: Container(
        height: widget.height,
        decoration: _transparent
            ? const BoxDecoration(color: Color(0x00000000))
            : const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0B1220), Color(0xFF162133)],
                ),
              ),
        child: Stack(
          children: [
            Positioned.fill(
              // 줌: alt+휠(웹) / 두 손가락 핀치(앱). 회전: alt+드래그(웹) / 두 손가락 비틀기(앱).
              // 팬: 한 손가락·클릭 드래그. 더블탭: 원위치. alt 없는 휠은 다이얼로그 스크롤로 통과.
              child: Listener(
                onPointerDown: _onPointerDown,
                onPointerSignal: _onPointerSignal,
                child: GestureDetector(
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onDoubleTap: _resetView,
                  child: ClipRect(
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..translate(_vPan.dx, _vPan.dy)
                        ..scale(_vScale),
                      child: AnimatedBuilder(
                        animation: _ctrl,
                        builder: (_, __) => CustomPaint(
                          size: Size.infinite,
                          painter: widget.follow
                              ? _RideFollowPainter(
                                  pts: _pts,
                                  ring: _ring,
                                  gapAt: _gapAt,
                                  aux: _aux,
                                  auz: _auz,
                                  progress: _timeProgress(_ctrl.value),
                                  maxY: _maxY,
                                  showSlopeBorder: widget.showSlopeBorder,
                                )
                              : _Ride25DPainter(
                                  pts: _pts,
                                  ring: _ring,
                                  gapAt: _gapAt,
                                  showSlopeBorder: widget.showSlopeBorder,
                                  // 자동 90° 스윕(상호작용 전) 또는 수동 회전(상호작용 후).
                                  rotation:
                                      math.atan2(-_aux, _auz) +
                                      (_userRotated
                                          ? _manualRot
                                          : (_ctrl.value - 0.5) *
                                                (math.pi / 2)),
                                  markerProgress: _timeProgress(_ctrl.value),
                                  maxR: _maxR,
                                  maxY: _maxY,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // ── 고정 HUD(줌/팬에 안 따라감): 속도계 + 실시간 누적점수/거리 ──
            Positioned.fill(
              child: IgnorePointer(
                child: LayoutBuilder(
                  builder: (_, box) => AnimatedBuilder(
                    animation: _ctrl,
                    builder: (_, __) => CustomPaint(
                      size: Size.infinite,
                      painter: _HudPainter(
                        spd: _spd,
                        maxSpd: _maxSpd,
                        progress: _timeProgress(_ctrl.value),
                        finalScore: widget.score ?? 0,
                        finalDistance: widget.distance ?? 0,
                        // 점수·거리는 지표처럼 **항상** 보인다(끌 이유가 없고,
                        // 끄면 그 자리가 빈 채로 남는다).
                        showScore: true,
                        showDist: true,
                        durationSec: widget.durationSec,
                        timeRemaining: widget.timeRemaining,
                        bottomInset: _hudInset(box.maxWidth),
                        rightPad: (widget.captureController?.active ?? false)
                            ? 20
                            : widget.hudRightPad,
                        bright: widget.captureController?.active ?? false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 속도계 우하단(점수·거리·시간) 탭 → 소요/남은 시간 토글.
            // HUD는 IgnorePointer라 탭이 안 먹으므로 그 영역에만 탭존을 따로 둔다.
            if (widget.onTimeTap != null && widget.durationSec > 0)
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (_, box) => Padding(
                    padding: EdgeInsets.only(bottom: _hudInset(box.maxWidth)),
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: SizedBox(
                        width: 150,
                        height: 180,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: widget.onTimeTap,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // 재생 속도 조절 + 도움말(i) (좌상단).
            if (widget.showControls)
              Positioned(
                top: 8,
                left: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _speedControl(),
                    const SizedBox(width: 6),
                    _helpButton(),
                  ],
                ),
              ),
            // 재생바(진행 탐색) + '처음 시점' — 지형 OFF 패리티. 저장(캡처) 중엔 숨긴다.
            if (widget.showPlaybackBar &&
                !(widget.captureController?.active ?? false))
              Positioned(
                left: 0,
                right: 0,
                bottom: widget.bottomInset + 14,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(child: _playbackBar()),
                ),
              ),
            // 슬로프명(우상단).
            if (widget.showSlopeChip &&
                (widget.slope?.fullname ?? '').isNotEmpty)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0B1220),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _kBlue.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    widget.slope!.fullname!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _togglePlay() {
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _ctrl.repeat();
      } else {
        _ctrl.stop();
      }
    });
  }

  /// 속도계 묶음의 바닥 여백 — 좁은 화면에서 재생바(가운데, 최대 520)와 가로로 겹치면
  /// 재생바·'처음 시점' 위로 올린다. 기준은 지형 3D 뷰어(web/route3d)와 같다.
  /// 저장(캡처) 중엔 아래 UI가 없으니 마지막 글자 밑이 바닥에서 30이 되게 내린다.
  double _hudInset(double w) {
    if (widget.captureController?.active ?? false) return _kCaptureHudInset;
    final barRight = (w + math.min(w - 32, 520)) / 2;
    final hitsBar = widget.showPlaybackBar && w - 20 - 150 < barRight + 8;
    return widget.bottomInset + (hitsBar ? 116 : 0);
  }

  /// 하단 중앙 재생바(지형 OFF 패리티) — 3D 루트(지형) 뷰어 재생바와 **디자인·동작 동일**.
  /// '처음 시점'(카메라, follow 제외) + 재생/정지 + 탐색 + 시간. 공용 [RidePlaybackBar] 사용.
  Widget _playbackBar() {
    String fmt(double sec) {
      final s = sec.round();
      return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final cur = widget.durationSec * _timeProgress(_ctrl.value);
        return RidePlaybackBar(
          progress: _ctrl.value,
          playing: _playing,
          onPlayPause: _togglePlay,
          onReset: widget.follow ? null : _resetView,
          onSeekStart: (_) {
            _scrubbing = true;
            _ctrl.stop();
          },
          onSeek: (v) => _ctrl.value = v,
          onSeekEnd: (v) {
            _scrubbing = false;
            _ctrl.value = v;
            if (_playing) _ctrl.repeat();
          },
          timeLabel: widget.durationSec > 0
              ? '${fmt(cur)} / ${fmt(widget.durationSec)}'
              : '',
        );
      },
    );
  }

  Widget _speedControl() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final sp in _speedOptions)
            GestureDetector(
              onTap: () => _setSpeed(sp),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _speed == sp ? _kBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  sp == sp.roundToDouble()
                      ? '${sp.toInt()}x'
                      : '${sp.toStringAsFixed(1)}x',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _speed == sp
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ride25DPainter extends CustomPainter {
  final List<_P25> pts;
  final List<_P25> ring; // 슬로프 면(외곽 폴리곤)
  final List<bool> gapAt; // pts와 1:1 — 그 점으로 오는 구간이 갭(>70m)이면 true(끊음)
  final double rotation, markerProgress, maxR, maxY;
  final bool showSlopeBorder; // 슬로프 외곽 경계선(폴리곤 라인) 표시 여부
  _Ride25DPainter({
    required this.pts,
    required this.ring,
    required this.gapAt,
    required this.rotation,
    required this.markerProgress,
    required this.maxR,
    required this.maxY,
    this.showSlopeBorder = true,
  });

  static const double _depthK = 0.55;
  static const double _yScale = 1.15;
  static const Color _accent = _kBlue;

  // 고도 그라데이션: 0=흰색 → 1=accent
  Color _elev(double t) =>
      Color.lerp(Colors.white, _accent, t.clamp(0.0, 1.0))!;

  @override
  void paint(Canvas canvas, Size size) {
    final n = pts.length;
    final cos = math.cos(rotation), sin = math.sin(rotation);
    const pad = 8.0;
    // 맵 스타일처럼 **슬로프 폴리곤 전체가 화면 중앙에 들어오도록** 축소한다(사용자 확정).
    // maxR은 궤적+폴리곤 외곽을 모두 포함하므로 kFill≤1이면 회전해도 폴리곤이 잘리지 않는다.
    // 가장자리 여백을 조금 남겨(0.92) 폴리곤이 꽉 차 보이지 않게 한다.
    const double kFill = 0.92;
    final halfW = maxR;
    final halfH = maxR * _depthK + maxY * _yScale;
    final s =
        kFill *
        math.min(
          (size.width / 2 - pad) / (halfW <= 0 ? 1 : halfW),
          (size.height / 2 - pad) / (halfH <= 0 ? 1 : halfH),
        );
    final cx = size.width / 2;
    final cy = size.height / 2 + maxY * _yScale * s * 0.5;

    Offset proj(double x, double y, double z) {
      final rx = x * cos + z * sin;
      final rz = -x * sin + z * cos;
      return Offset(cx + rx * s, cy + (rz * _depthK - y * _yScale) * s);
    }

    final top = List<Offset>.generate(
      n,
      (i) => proj(pts[i].x, pts[i].y, pts[i].z),
    );

    // 1) 슬로프 면 — 외곽 폴리곤(진행축으로 기울임)을 반투명 면 + 커튼 + 경계선으로 그린다.
    //    showSlopeBorder=false면(웹 지형 OFF) 슬로프 배경 전체를 숨겨 궤적만 남긴다.
    if (showSlopeBorder && ring.length >= 3) {
      final rp = List<Offset>.generate(
        ring.length,
        (i) => proj(ring[i].x, ring[i].y, ring[i].z),
      );
      // 1-a) 눈 커튼 — 슬로프 경계(폴리곤 라인) 아래로 바닥까지 떨어지는 흰색 그라데이션
      //      벽(눈 슬로프 느낌). 면/궤적보다 먼저 그려 뒤에 깔리게 한다.
      final rfloor = List<Offset>.generate(
        ring.length,
        (i) => proj(ring[i].x, 0, ring[i].z),
      );
      // 스무딩된 폴리곤 라인에 맞춰 커튼 윗변도 매끄럽게: top·floor를 같은 방식으로
      // 리샘플해 대응 인덱스끼리 벽을 세운다(각진 커튼 방지).
      final sTop = _smoothClosedPoints(rp);
      final sFloor = _smoothClosedPoints(rfloor);
      final m = sTop.length;
      for (int i = 1; i <= m; i++) {
        final a = i - 1, b = i % m;
        final path = Path()
          ..moveTo(sTop[a].dx, sTop[a].dy)
          ..lineTo(sTop[b].dx, sTop[b].dy)
          ..lineTo(sFloor[b].dx, sFloor[b].dy)
          ..lineTo(sFloor[a].dx, sFloor[a].dy)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(sTop[b], sFloor[b], [
              Colors.white.withValues(alpha: 0.20),
              Colors.white.withValues(alpha: 0.0),
            ]),
        );
      }
      final surf = _smoothClosedPath(rp); // 각진 경계를 부드럽게
      // 면: 은은한 청백색 채움(눈 슬로프 느낌).
      canvas.drawPath(
        surf,
        Paint()..color = const Color(0xFF9DB8FF).withValues(alpha: 0.10),
      );
      // 경계: 또렷한 외곽선. (showSlopeBorder=false면 폴리곤 경계선 숨김)
      if (showSlopeBorder) {
        canvas.drawPath(
          surf,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFBFD0FF).withValues(alpha: 0.55),
        );
      }
    }

    // 2) 궤적 — 라이딩 진행(markerProgress)에 따라 "현재 지점까지만" 그린다.
    //    (미리 전체 경로를 그려두지 않고, 타는 만큼 그려지도록 점열을 현재 위치에서 끊는다.)
    final mi = (markerProgress * (n - 1)).clamp(0, n - 1).toDouble();
    final i0 = mi.floor(), i1 = math.min(i0 + 1, n - 1);
    // 다음 점이 갭이면(=끊긴 구간) 마커를 직선비행시키지 않고 현재 점에 머무른다.
    final markerGap = i1 > i0 && i1 < gapAt.length && gapAt[i1];
    final f = markerGap ? 0.0 : (mi - i0);
    final mPos = Offset.lerp(top[i0], top[i1], f)!;
    final floor = List<Offset>.generate(n, (i) => proj(pts[i].x, 0, pts[i].z));
    final mFloor = Offset.lerp(floor[i0], floor[i1], f)!;
    // 현재 지점까지의 점열(마지막 원소는 보간된 마커 위치).
    final dTop = <Offset>[...top.sublist(0, i0 + 1), mPos];
    final dFloor = <Offset>[...floor.sublist(0, i0 + 1), mFloor];
    final dn = dTop.length;
    final dElev = <double>[
      for (int i = 0; i <= i0; i++) pts[i].t,
      pts[i0].t + (pts[i1].t - pts[i0].t) * f,
    ];
    // dGap[k]=true → dTop[k-1]→dTop[k] 구간은 갭(그리지 않고 건너뜀). 마지막 원소=마커 구간.
    final dGap = <bool>[
      for (int i = 0; i <= i0; i++) (i >= 1 && i < gapAt.length && gapAt[i]),
      markerGap,
    ];

    // 2-a) 커튼월(PaceFace) — 궤적 리본에서 바닥(y=0)까지 떨어지는 반투명 그라데이션 벽.
    //      위=accent 진함(0.26) → 아래=투명(0)으로 고도 프로파일을 보여준다.
    const cs = 4;
    for (int i = cs; i < dn + cs - 1; i += cs) {
      final a = i - cs, b = math.min(i, dn - 1);
      if (a >= b) break;
      // 구간 (a,b] 안에 갭이 있으면 커튼 쿼드를 건너뛴다(끊긴 리본 위에 벽 안 세움).
      bool anyGap = false;
      for (int k = a + 1; k <= b; k++) {
        if (k < dGap.length && dGap[k]) {
          anyGap = true;
          break;
        }
      }
      if (anyGap) continue;
      final path = Path()
        ..moveTo(dTop[a].dx, dTop[a].dy)
        ..lineTo(dTop[b].dx, dTop[b].dy)
        ..lineTo(dFloor[b].dx, dFloor[b].dy)
        ..lineTo(dFloor[a].dx, dFloor[a].dy)
        ..close();
      final shader = ui.Gradient.linear(dTop[b], dFloor[b], [
        _accent.withValues(alpha: 0.26),
        _accent.withValues(alpha: 0.0),
      ]);
      canvas.drawPath(path, Paint()..shader = shader);
    }

    // 2-b) 리본 — 글로우(블러) + 본선(고도 그라데이션)
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
      ..color = _accent.withValues(alpha: 0.18);
    final glowPath = Path()..moveTo(dTop.first.dx, dTop.first.dy);
    for (int i = 1; i < dn; i++) {
      if (i < dGap.length && dGap[i]) {
        glowPath.moveTo(dTop[i].dx, dTop[i].dy); // 갭: 건너뛰기(선 없음)
      } else {
        glowPath.lineTo(dTop[i].dx, dTop[i].dy);
      }
    }
    canvas.drawPath(glowPath, glow);

    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (int i = 1; i < dn; i++) {
      if (i < dGap.length && dGap[i]) continue; // 갭: 이 구간 선 안 그림
      core.color = _elev((dElev[i - 1] + dElev[i]) / 2);
      canvas.drawLine(dTop[i - 1], dTop[i], core);
    }

    // 3) 마커 — 현재 지점. 글로우 펄스 + 바닥 수직선.
    canvas.drawLine(
      mPos,
      mFloor,
      Paint()
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    final pulse = 0.5 + 0.5 * math.sin(markerProgress * 2 * math.pi * 3);
    canvas.drawCircle(
      mPos,
      12 + pulse * 3,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(mPos, 5.5, Paint()..color = Colors.white);
    // 속도계·점수는 고정 HUD(_HudPainter)에서 따로 그린다(줌/팬 영향 없음).
  }

  @override
  bool shouldRepaint(covariant _Ride25DPainter old) =>
      old.rotation != rotation ||
      old.markerProgress != markerProgress ||
      old.pts != pts;
}

// ─────────────────────────────────────────────
// 플라이다운(카메라 추적) — 진행축을 세로로 세우고, 현재 위치를 확대해 따라 내려간다.
// 긴 슬로프를 전체 압축 없이 점진적으로 보여준다(마커를 화면에 고정, 월드가 스크롤).
// ─────────────────────────────────────────────
class _RideFollowPainter extends CustomPainter {
  final List<_P25> pts;
  final List<_P25> ring;
  final List<bool> gapAt; // pts와 1:1 — 그 점으로 오는 구간이 갭(>70m)이면 true(끊음)
  final double aux, auz, progress, maxY;
  final bool showSlopeBorder; // 슬로프 외곽 경계선(폴리곤 라인) 표시 여부
  _RideFollowPainter({
    required this.pts,
    required this.ring,
    required this.gapAt,
    required this.aux,
    required this.auz,
    required this.progress,
    required this.maxY,
    this.showSlopeBorder = true,
  });

  static const Color _accent = _kBlue;
  static const double _dK = 1.0; // along → 세로(깊이)
  static const double _yS = 0.5; // 고도 들어올림
  static const double _ob = 0.22; // 3/4 사선 기울기

  Color _elev(double t) =>
      Color.lerp(Colors.white, _accent, t.clamp(0.0, 1.0))!;

  @override
  void paint(Canvas canvas, Size size) {
    final n = pts.length;
    if (n < 2) return;
    double along(_P25 p) => p.x * aux + p.z * auz;
    double cross(_P25 p) => -p.x * auz + p.z * aux;

    double aMin = double.infinity, aMax = -double.infinity;
    double ringCHalf = 0, trajCHalf = 1e-6;
    for (final p in pts) {
      final a = along(p);
      if (a < aMin) aMin = a;
      if (a > aMax) aMax = a;
      final c = cross(p).abs();
      if (c > trajCHalf) trajCHalf = c;
    }
    for (final p in ring) {
      final c = cross(p).abs();
      if (c > ringCHalf) ringCHalf = c;
    }
    final aMid = (aMin + aMax) / 2;
    // 플라이다운 확대: 슬로프 전체 폭(2*ringCHalf)이 카드 가로의 kZoom배를 차지하도록
    // 전체 스케일을 키운다. s는 along·cross·y에 모두 곱해져 전체가 같은 배율로 확대된다.
    // (카메라가 마커를 따라가므로 넘치는 길이는 스크롤되며 지나간다. 숫자만 바꿔 조절.)
    const double kZoom = 0.85; // 카드 폭 대비 슬로프 폭 비율(1/3=0.33 → 0.85로 확대)
    final baseC = ringCHalf > 1e-6 ? ringCHalf : trajCHalf;
    final s = (size.width * kZoom) / (2 * baseC);

    Offset proj(_P25 p) {
      final a = along(p) - aMid;
      final c = cross(p);
      return Offset(c * s + a * s * _ob, a * s * _dK - p.y * s * _yS);
    }

    // 마커(진행 progress) — 화면 고정 앵커로 두고 월드를 스크롤한다.
    final mi = (progress * (n - 1)).clamp(0, n - 1).toDouble();
    final i0 = mi.floor(), i1 = math.min(i0 + 1, n - 1);
    // 다음 점이 갭이면 마커를 현재 점에 머무른다(직선비행 방지).
    final markerGap = i1 > i0 && i1 < gapAt.length && gapAt[i1];
    final f = markerGap ? 0.0 : (mi - i0);
    final mp = _P25(
      pts[i0].x + (pts[i1].x - pts[i0].x) * f,
      pts[i0].y + (pts[i1].y - pts[i0].y) * f,
      pts[i0].z + (pts[i1].z - pts[i0].z) * f,
      0,
    );
    final mWorld = proj(mp);
    canvas.save();
    canvas.translate(
      size.width * 0.5 - mWorld.dx,
      size.height * 0.56 - mWorld.dy,
    );

    final top = List<Offset>.generate(n, (i) => proj(pts[i]));
    final floor = List<Offset>.generate(
      n,
      (i) => proj(_P25(pts[i].x, 0, pts[i].z, 0)),
    );

    // 슬로프 면 (showSlopeBorder=false면 면·커튼·경계 전부 숨겨 궤적만 남긴다)
    if (showSlopeBorder && ring.length >= 3) {
      final rp = List<Offset>.generate(ring.length, (i) => proj(ring[i]));
      // 눈 커튼 — 슬로프 경계(폴리곤 라인) 아래로 바닥까지 떨어지는 흰색 그라데이션.
      final rfloor = List<Offset>.generate(
        ring.length,
        (i) => proj(_P25(ring[i].x, 0, ring[i].z, 0)),
      );
      // 스무딩된 폴리곤 라인에 맞춰 커튼 윗변도 매끄럽게 리샘플.
      final sTop = _smoothClosedPoints(rp);
      final sFloor = _smoothClosedPoints(rfloor);
      final m = sTop.length;
      for (int i = 1; i <= m; i++) {
        final a = i - 1, b = i % m;
        final path = Path()
          ..moveTo(sTop[a].dx, sTop[a].dy)
          ..lineTo(sTop[b].dx, sTop[b].dy)
          ..lineTo(sFloor[b].dx, sFloor[b].dy)
          ..lineTo(sFloor[a].dx, sFloor[a].dy)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(sTop[b], sFloor[b], [
              Colors.white.withValues(alpha: 0.20),
              Colors.white.withValues(alpha: 0.0),
            ]),
        );
      }
      final surf = _smoothClosedPath(rp); // 각진 경계를 부드럽게
      canvas.drawPath(
        surf,
        Paint()..color = const Color(0xFF9DB8FF).withValues(alpha: 0.10),
      );
      if (showSlopeBorder) {
        canvas.drawPath(
          surf,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFBFD0FF).withValues(alpha: 0.55),
        );
      }
    }
    // 궤적 — 라이딩 진행(progress)에 따라 "현재 지점까지만" 그린다(미리 그려두지 않음).
    final mFloor = proj(_P25(mp.x, 0, mp.z, 0));
    final dTop = <Offset>[...top.sublist(0, i0 + 1), mWorld];
    final dFloor = <Offset>[...floor.sublist(0, i0 + 1), mFloor];
    final dn = dTop.length;
    final dElev = <double>[
      for (int i = 0; i <= i0; i++) pts[i].t,
      pts[i0].t + (pts[i1].t - pts[i0].t) * f,
    ];
    // dGap[k]=true → dTop[k-1]→dTop[k] 구간은 갭(그리지 않고 건너뜀).
    final dGap = <bool>[
      for (int i = 0; i <= i0; i++) (i >= 1 && i < gapAt.length && gapAt[i]),
      markerGap,
    ];
    // 커튼월 — 성능 위해 세그먼트를 묶어 그라데이션 쿼드 수를 줄인다.
    const cs = 4;
    for (int i = cs; i < dn + cs - 1; i += cs) {
      final a = i - cs, b = math.min(i, dn - 1);
      if (a >= b) break;
      bool anyGap = false;
      for (int k = a + 1; k <= b; k++) {
        if (k < dGap.length && dGap[k]) {
          anyGap = true;
          break;
        }
      }
      if (anyGap) continue;
      final path = Path()
        ..moveTo(dTop[a].dx, dTop[a].dy)
        ..lineTo(dTop[b].dx, dTop[b].dy)
        ..lineTo(dFloor[b].dx, dFloor[b].dy)
        ..lineTo(dFloor[a].dx, dFloor[a].dy)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(dTop[b], dFloor[b], [
            _accent.withValues(alpha: 0.26),
            _accent.withValues(alpha: 0.0),
          ]),
      );
    }
    // 리본
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
      ..color = _accent.withValues(alpha: 0.18);
    final gp = Path()..moveTo(dTop.first.dx, dTop.first.dy);
    for (int i = 1; i < dn; i++) {
      if (i < dGap.length && dGap[i]) {
        gp.moveTo(dTop[i].dx, dTop[i].dy); // 갭: 건너뛰기
      } else {
        gp.lineTo(dTop[i].dx, dTop[i].dy);
      }
    }
    canvas.drawPath(gp, glow);
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (int i = 1; i < dn; i++) {
      if (i < dGap.length && dGap[i]) continue; // 갭: 이 구간 선 안 그림
      core.color = _elev((dElev[i - 1] + dElev[i]) / 2);
      canvas.drawLine(dTop[i - 1], dTop[i], core);
    }
    // 마커(앵커 위치)
    final pulse = 0.5 + 0.5 * math.sin(progress * 2 * math.pi * 6);
    canvas.drawCircle(
      mWorld,
      14 + pulse * 3,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(mWorld, 6, Paint()..color = Colors.white);
    canvas.restore();
    // 속도계·점수는 고정 HUD(_HudPainter)에서 따로 그린다.
  }

  @override
  bool shouldRepaint(covariant _RideFollowPainter old) =>
      old.progress != progress || old.pts != pts;
}

/// 줌/팬에 영향받지 않는 고정 HUD — 속도계(최고속도 빨간선 포함) + 실시간
/// 누적점수/거리를 우하단에 그린다.
class _HudPainter extends CustomPainter {
  final List<double> spd; // _pts와 1:1 지점별 속도(km/h)
  final double maxSpd; // 계기판 최대 눈금
  final double progress; // 0~1
  final double finalScore;
  final double finalDistance; // m
  final bool showScore;
  final bool showDist;

  /// 총 소요시간(초). >0이면 거리 아래에 시간 줄을 그린다.
  final double durationSec;

  /// 시간 줄 모드 — false=소요시간, true=남은시간.
  final bool timeRemaining;

  /// 캔버스 바닥에 떠 있는 다른 UI의 높이 — 아래에 붙는 요소를 그만큼 올린다.
  final double bottomInset;
  final double rightPad;

  /// 저장본(검은 배경) — 반투명한 흰색을 더 밝게 그린다.
  final bool bright;
  _HudPainter({
    required this.spd,
    required this.maxSpd,
    required this.progress,
    required this.finalScore,
    required this.finalDistance,
    required this.showScore,
    required this.showDist,
    this.durationSec = 0,
    this.timeRemaining = false,
    this.bottomInset = 0,
    this.rightPad = 14,
    this.bright = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (spd.isEmpty) return;
    final n = spd.length;
    final mi = (progress * (n - 1)).clamp(0, n - 1).toDouble();
    final i0 = mi.floor(), i1 = math.min(i0 + 1, n - 1);
    final f = mi - i0;
    final curSpd = spd[i0] + (spd[i1] - spd[i0]) * f;
    double peak = 0;
    for (final v in spd) if (v > peak) peak = v;
    // 바닥 여백만큼 캔버스를 줄여서 넘긴다 — 아래에 붙는 요소만 올라가고
    // 위에 붙는 요소는 제자리에 남는다.
    final hudSize = Size(size.width, size.height - bottomInset);
    _drawSpeedometer(
      canvas,
      hudSize,
      curSpd,
      maxSpd,
      finalScore * progress,
      finalScore,
      finalDistance * progress,
      peak,
      showScore,
      showDist,
      rightPad,
      20,
      false,
      durationSec,
      timeRemaining,
      progress,
      bright,
    );
  }

  @override
  bool shouldRepaint(covariant _HudPainter old) =>
      old.progress != progress ||
      old.spd != spd ||
      old.bright != bright ||
      old.showScore != showScore ||
      old.showDist != showDist ||
      old.durationSec != durationSec ||
      old.timeRemaining != timeRemaining ||
      old.bottomInset != bottomInset;
}

/// 폴리곤 경계를 '부드럽게' 그린다 — 각 변의 중점을 잇고 꼭짓점을 제어점으로 하는
/// 2차 베지어(코너 라운딩). Catmull-Rom과 달리 **오버슈트/자기교차가 없어** 곡선이
/// 꼬이지 않는다. 점이 3개 미만이면 직선 폴백.
Path _smoothClosedPath(List<Offset> p) {
  final n = p.length;
  final path = Path();
  if (n == 0) return path;
  if (n < 3) {
    path.moveTo(p.first.dx, p.first.dy);
    for (int i = 1; i < n; i++) path.lineTo(p[i].dx, p[i].dy);
    return path;
  }
  Offset mid(Offset a, Offset b) =>
      Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  final start = mid(p[n - 1], p[0]);
  path.moveTo(start.dx, start.dy);
  for (int i = 0; i < n; i++) {
    final cur = p[i];
    final nxt = p[(i + 1) % n];
    final m = mid(cur, nxt);
    path.quadraticBezierTo(cur.dx, cur.dy, m.dx, m.dy);
  }
  path.close();
  return path;
}

/// `_smoothClosedPath`와 똑같은 중점-2차베지어 닫힌곡선을 "점열"로 리샘플한다.
/// 커튼(폴리곤 라인 아래 벽)의 윗변/바닥변을 스무딩된 면 경계에 정확히 맞추기 위해 사용.
/// top·floor를 같은 perSeg로 리샘플하면 대응 인덱스끼리 매끄러운 벽을 세울 수 있다.
List<Offset> _smoothClosedPoints(List<Offset> p, {int perSeg = 6}) {
  final n = p.length;
  if (n < 3) return List<Offset>.from(p);
  Offset mid(Offset a, Offset b) =>
      Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  final out = <Offset>[];
  Offset prevM = mid(p[n - 1], p[0]); // 곡선 시작점(마지막↔첫 변의 중점)
  for (int i = 0; i < n; i++) {
    final c = p[i]; // 제어점(원본 꼭짓점)
    final m = mid(p[i], p[(i + 1) % n]); // 세그먼트 끝점(중점)
    for (int s = 0; s < perSeg; s++) {
      final t = s / perSeg, u = 1 - t;
      out.add(
        Offset(
          u * u * prevM.dx + 2 * u * t * c.dx + t * t * m.dx,
          u * u * prevM.dy + 2 * u * t * c.dy + t * t * m.dy,
        ),
      );
    }
    prevM = m;
  }
  return out; // 닫힌 루프(out.last → out.first로 자연스럽게 이어짐)
}

/// 자동차 계기판형 속도계를 우하단에 그리고, 그 아래에 실시간 누적점수(현재/획득)를 쓴다.
/// 빠를수록 바늘이 더 돌아가고(0→270°), 색은 블루 테마. (3D·플라이다운 공용)
/// 계기판 아래 점수·거리 줄의 글자 크기 — 이름과 값이 같은 크기여야
/// 한 줄로 읽힌다.
const double _kHudFont = 14;

/// 3D 경로의 고정 HUD(오른쪽 아래 속도계 + 실시간 누적 점수·거리)만 따로 그린다.
/// 기존 3D와 같은 그림을 다른 3D(지형 3D 뷰어 등) 위에도 겹칠 때 쓴다.
class RideSpeedHud extends StatelessWidget {
  final double speed; // 현재 속도(km/h)
  final double peakSpeed; // 최고 속도(km/h)
  final double progress; // 0~1 — 점수·거리를 이 비율만큼 누적해 보인다
  final double finalScore;
  final double finalDistance; // m
  final double maxSpeed; // 계기판 최대 눈금
  final double bottomInset;
  final double rightPad;
  final double bottomPad;

  /// 밝은 배경 위(지형 3D) — 흰 글자·원을 검정으로.
  final bool lightBg;

  /// 거리 줄을 보일지(데모처럼 기록과 다른 라이딩이면 끈다).
  final bool showDistance;
  const RideSpeedHud({
    super.key,
    required this.speed,
    required this.peakSpeed,
    required this.progress,
    this.finalScore = 0,
    this.finalDistance = 0,
    this.maxSpeed = 120,
    this.bottomInset = 0,
    this.rightPad = 14,
    this.bottomPad = 20,
    this.lightBg = false,
    this.showDistance = true,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SpeedHudPainter(this),
    ),
  );
}

class _SpeedHudPainter extends CustomPainter {
  final RideSpeedHud h;
  _SpeedHudPainter(this.h);

  @override
  void paint(Canvas canvas, Size size) {
    final p = h.progress.clamp(0.0, 1.0);
    _drawSpeedometer(
      canvas,
      Size(size.width, size.height - h.bottomInset),
      h.speed,
      h.maxSpeed,
      h.finalScore * p,
      h.finalScore,
      h.finalDistance * p,
      h.peakSpeed,
      true,
      h.showDistance,
      h.rightPad,
      h.bottomPad,
      h.lightBg,
    );
  }

  @override
  bool shouldRepaint(covariant _SpeedHudPainter old) =>
      old.h.speed != h.speed ||
      old.h.progress != h.progress ||
      old.h.bottomInset != h.bottomInset;
}

/// 저장본에서 속도계 묶음을 띄우는 값 — 어두운 배경 속도계의 바닥 여백에 더해 글자 밑이 30.
const double _kCaptureHudInset = 3;

double _baseline(TextPainter t) =>
    t.computeDistanceToActualBaseline(TextBaseline.alphabetic);

void _drawSpeedometer(
  Canvas canvas,
  Size size,
  double spd,
  double maxSpd,
  double curScore,
  double finalScore, [
  double curDist = 0,
  double peakSpd = 0,
  bool drawScore = true,
  bool drawDist = true,
  double rightPad = 14,
  double bottomPad = 20,
  // 밝은 배경(지형 3D 눈밭) 위 — 흰 글자·원이 묻혀서 흰색을 검정으로 바꾼다
  // (진하기는 그대로). 파란 속도 호는 그대로.
  bool lightBg = false,
  // 속도계 아래 시간 줄: durationSec>0이면 그린다. progress(0~1)로 소요/남은 계산.
  double durationSec = 0,
  bool timeRemaining = false,
  double progress = 0,
  // 검은 배경 저장본 — 다른 영상 위에 겹쳐 쓰므로 옅은 흰색을 또렷하게 올린다.
  bool bright = false,
]) {
  final r = (math.min(size.width, size.height) * 0.17).clamp(34.0, 54.0);
  const lineH = 20.0;
  final linesH =
      (drawScore && finalScore > 0 ? lineH : 0.0) +
      (drawDist ? lineH : 0.0) +
      (durationSec > 0 ? lineH : 0.0);
  final cx = size.width - r - rightPad;
  // 아래로 점수 + 거리 + 바닥 여백이 들어갈 자리를 비운다. 밝은 배경은
  // 실제로 그리는 줄만큼만 비워 맨 아래 글자 밑이 정확히 [bottomPad]다. 어두운 배경은
  // 점수·거리 자리(50)를 늘 비우고, 시간 줄이 있으면 그만큼 더 올린다.
  final cy = lightBg
      ? size.height - bottomPad - linesH - 6 - r
      : size.height -
            r -
            (50 + (durationSec > 0 ? lineH : 0) + bottomPad);
  final center = Offset(cx, cy);
  final ink = lightBg ? const Color(0xFF111111) : Colors.white; // 글자·바탕 원 색
  final ratio = (spd / (maxSpd <= 0 ? 1 : maxSpd)).clamp(0.0, 1.0);
  const start = 0.75 * math.pi; // 7시 30분 위치
  const sweep = 1.5 * math.pi; // 270°(아래가 열린 계기판)
  // 블루 테마: 느림=연한 하늘색 → 빠름=스노우라이브 블루.
  // 지형 3D(밝은 배경)는 하늘색 대신 흰색에서 시작한다.
  final fillColor = Color.lerp(
    lightBg ? Colors.white : const Color(0xFF9FD2FF),
    _kBlue,
    ratio,
  )!;

  // 눈금·바늘·최고속도 선·배경 원판은 두지 않는다 — 작은 HUD에서 선이
  // 겹쳐 지저분해지고, 읽는 값은 결국 가운데 숫자다.
  final rect = Rect.fromCircle(center: center, radius: r);
  final track = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6
    ..strokeCap = StrokeCap.round
    ..color = ink.withValues(alpha: bright ? 0.35 : 0.16);
  canvas.drawArc(rect, start, sweep, false, track);
  canvas.drawArc(
    rect,
    start,
    sweep * ratio,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = fillColor,
  );

  // 숫자(km/h) — 원 가운데.
  final tp = TextPainter(
    text: TextSpan(
      children: [
        TextSpan(
          text: spd.round().toString(),
          style: TextStyle(
            color: ink,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.0,
          ),
        ),
        TextSpan(
          text: ' km/h',
          style: TextStyle(
            color: ink.withValues(alpha: bright ? 1 : 0.7),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout();
  tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));

  // 계기판 아래: 체크된 것만 위에서부터 쌓는다(점수 → 거리).
  // 박스·테두리 없이 글자만 둔다 — 알약이 두 줄이면 계기판보다 눈에 띈다.
  double ly = cy + r + 6;

  // 항목 이름은 왼쪽에 작게 — 숫자만 있으면 무슨 값인지 알 수 없다.
  // 속도계 폭의 표처럼 이름은 왼쪽 끝, 값은 오른쪽 끝에 맞춰 묶음 전체가 속도계
  // 가운데에 온다(값이 바뀌어도 줄이 흔들리지 않는다). 지형 3D 뷰어와 같은 배치.
  final half = math.max(r, 54.0);
  void line(String label, List<TextSpan> value) {
    final name = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: ink.withValues(alpha: bright ? 0.9 : 0.5),
          fontSize: _kHudFont,
          fontWeight: FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final val = TextPainter(
      text: TextSpan(children: value),
      textDirection: TextDirection.ltr,
    )..layout();
    // 한글과 숫자는 줄 상자 높이가 달라 글자 밑선으로 맞춘다.
    final base = math.max(_baseline(name), _baseline(val));
    name.paint(canvas, Offset(cx - half, ly + base - _baseline(name)));
    val.paint(canvas, Offset(cx + half - val.width, ly + base - _baseline(val)));
    ly += lineH;
  }

  // 실시간 누적점수 — "현재점수 / 획득점수"(소수 1자리).
  // 지금 값만 흰색으로 또렷하게, 목표치는 흐리게 깔아 둔다.
  if (drawScore && finalScore > 0) {
    line('점수', [
      TextSpan(
        text: curScore.toStringAsFixed(1),
        style: TextStyle(
          color: ink,
          fontSize: _kHudFont,
          fontWeight: FontWeight.w800,
        ),
      ),
      TextSpan(
        text: ' / ${finalScore.toStringAsFixed(1)}',
        style: TextStyle(
          color: ink.withValues(alpha: bright ? 0.7 : 0.4),
          fontSize: _kHudFont,
          fontWeight: FontWeight.w600,
        ),
      ),
    ]);
  }

  // 실시간 누적 거리(1000m 미만 m, 이상 km).
  if (drawDist) {
    final distStr = curDist < 1000
        ? '${curDist.round()}m'
        : '${(curDist / 1000).toStringAsFixed(2)}km';
    line('거리', [
      TextSpan(
        text: distStr,
        style: TextStyle(
          color: ink,
          fontSize: _kHudFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ]);
  }

  // 소요/남은 시간(거리 아래). 탭 토글은 뷰(GestureDetector)가 처리한다.
  if (durationSec > 0) {
    final p = progress.clamp(0.0, 1.0);
    final elapsed = durationSec * p;
    final shownSec = timeRemaining ? (durationSec - elapsed) : elapsed;
    final tt = shownSec.round();
    final mm = tt ~/ 60, ss = tt % 60;
    final timeStr = '$mm:${ss.toString().padLeft(2, '0')}';
    line(timeRemaining ? '남은시간' : '소요시간', [
      TextSpan(
        text: timeStr,
        style: TextStyle(
          color: ink,
          fontSize: _kHudFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ]);
  }
}
