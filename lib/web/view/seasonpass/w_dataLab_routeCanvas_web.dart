/// 라이딩 궤적 **캔버스** — 탭 다섯의 내용물만 그린다.
///
/// PC·타블렛은 팝업(`w_dataLab_routePopup_web.dart`), 모바일은 전체 화면
/// (`v_dataLabRouteFull_web.dart`)으로 껍데기가 다르다. 탭 줄·제목·알약의
/// 자리가 전부 달라서 **껍데기는 공유하지 않고 캔버스만** 공유한다.
///
/// 탭 내용은 모두 기존 코어 공용 위젯이다 — 여기서 하는 일은 배치뿐이다.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:com.snowlive/web/util/datalab_mapplayback_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_terrain3d.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/core/widget/ride/ride_playback_bar.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_route_3d_view.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_track_painter.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// 그래프 탭은 제거됐다(사용자 요청). 맵 스타일이 **맨 왼쪽·기본**이다(사용자 확정).
enum DataLabRouteTab { map, route3d, tracking, route2d }

const Map<DataLabRouteTab, String> kDataLabRouteTabLabels = {
  DataLabRouteTab.map: '맵 스타일',
  DataLabRouteTab.route3d: '3D 루트',
  DataLabRouteTab.tracking: '루트추적',
  DataLabRouteTab.route2d: '2D 루트',
};

/// 3D 뷰가 쓰는 배속 목록과 기본값. 데이터랩은 8배속을 기본으로 한다(3D·루트추적).
const List<double> kDataLabRouteSpeeds = [1, 2, 4, 8, 16];
const double kDataLabRouteDefaultSpeed = 8;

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

  /// 턴 점 / 턴 반경 오버레이 토글(2D 루트·맵 스타일에 적용, 어드민 동일).
  final bool showTurns;
  final bool showRadius;

  /// 2D 루트 토글이 캔버스 바닥에서 떨어지는 거리.
  /// 모바일은 탭 줄이 캔버스 위에 떠 있어 그만큼 더 띄운다.
  final double toggleBottom;

  /// 캔버스 오른쪽 아래에 로고를 둘지 — 휴대폰 전체 화면은 로고를 위쪽 버튼 줄 아래에 따로 두므로 끈다
  /// (그때 3D 속도계도 원래 자리).
  final bool brandLogo;

  /// 2D 루트 배경을 지도로 볼지(배경만 맵 스타일). 바깥(껍데기)에서 제어하면
  /// 이 값을 쓰고 캔버스 안 '지도배경' 토글은 숨긴다. null이면 캔버스가 자체 제어.
  final bool? bgMap;
  final ValueChanged<bool>? onBgMapChanged;

  /// 2D 루트 궤적과 그래프의 바깥 여백.
  final EdgeInsets routePadding;
  final EdgeInsets chartPadding;

  /// 캔버스 바닥에 떠 있는 UI(모바일 탭 줄)의 높이.
  /// 3D 뷰가 바닥에 그리는 점수·거리 토글과 속도계를 그만큼 올린다.
  final double bottomInset;

  /// 맵 스타일 지도의 흰 음영 조절 '배경' 버튼 top(px). 모바일은 왼쪽 위 알약
  /// 열(턴·반경·배경·지표)의 반경 아래 자리로 내린다. null이면 JS 기본(56).
  final double? mapShadeBtnTop;

  /// '배경' 버튼을 화면 알약과 같은 모양으로 그릴지(모바일).
  final bool mapShadeBtnPill;

  /// 지도 위 '배경' 버튼 없이 진하기 패널만 둘지 — 버튼은 화면 칩 줄에 있다.
  final bool mapShadeBtnExternal;

  /// 3D 루트를 지형 3D 뷰어로 볼지(칩 '지형'). 지형 파일이 있는 슬로프에서만
  /// 뜻이 있다([dataLabTerrainKey]). 꺼져 있으면 기존 3D.
  final bool terrain3d;

  /// 투명 오버레이 영상 저장(지형 OFF 2.5D) — 프레임 스텝 컨트롤러 + 캡처 RepaintBoundary 키.
  final RideRouteCaptureController? captureController;
  final GlobalKey? captureBoundaryKey;

  /// 속도계 아래 시간 줄 모드 — false=소요시간, true=남은시간. 탭 토글은 [onTimeTap].
  final bool timeRemaining;
  final VoidCallback? onTimeTap;

  /// 저장(캡처)본 지표 위에 찍을 '스키장 · 슬로프' 제목.
  final String saveTitle;

  /// 저장(캡처) 중에만 캡처 범위 안에 함께 그릴 '켜둔 지표' 키 집합(지형 OFF 2.5D 저장 패리티).
  /// 지형 ON 저장은 뷰어가 HUD에 지표를 그리지만, 지형 OFF 2.5D는 캔버스 안에서 그려야 담긴다.
  final Set<String> saveMetrics;

  const DataLabRouteCanvas({
    super.key,
    required this.detail,
    required this.tab,
    required this.speed,
    required this.videoMode,
    required this.onVideoModeChanged,
    this.showTurns = false,
    this.showRadius = false,
    this.showSlopeChip = true,
    this.bgMap,
    this.onBgMapChanged,
    this.toggleBottom = 20,
    this.brandLogo = true,
    this.routePadding = const EdgeInsets.all(24),
    this.chartPadding = const EdgeInsets.all(32),
    this.bottomInset = 0,
    this.mapShadeBtnTop,
    this.mapShadeBtnPill = false,
    this.mapShadeBtnExternal = false,
    this.terrain3d = false,
    this.captureController,
    this.captureBoundaryKey,
    this.timeRemaining = false,
    this.onTimeTap,
    this.saveTitle = '',
    this.saveMetrics = const {},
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
  bool get _terrainDemo => dataLabTerrainDemo();
  String? get _terrainKey => dataLabTerrainKey(widget.detail);

  /// 총 소요시간(초) — 기록(종료-시작) 우선, 없으면 샘플 t 스팬(ms→s).
  double get _durationSec {
    final r = widget.detail.record;
    final st = r?.startedAt, pt = r?.passTime;
    if (st != null && pt != null) {
      final s = pt.difference(st).inSeconds.toDouble();
      if (s > 0) return s;
    }
    final t = widget.detail.samples?.t;
    if (t != null && t.length >= 2) {
      final span = (t.last - t.first) / 1000.0;
      if (span > 0) return span;
    }
    return 0;
  }

  /// 2D 루트 배경을 카카오 지도로 볼지(배경만 맵 스타일). 기본은 어두운 2D 배경.
  /// 바깥에서 제어([widget.onBgMapChanged] 있음)면 [widget.bgMap]을 쓴다.
  bool _bgMapLocal = false;
  bool get _bgMap => widget.bgMap ?? _bgMapLocal;
  void _setBgMap(bool v) {
    if (widget.onBgMapChanged != null) {
      widget.onBgMapChanged!(v);
    } else {
      setState(() => _bgMapLocal = v);
    }
  }

  /// 지형 3D 뷰어는 로고를 스스로(속도계 아래, 짙은 색) 그린다 — 밝은 눈밭이라 흰 로고가 안 보인다.
  bool get _terrainShown =>
      dataLabTerrainShown(widget.detail, widget.tab, widget.terrain3d);

  /// 로고 바닥 높이 — **모든 탭에서 같은 자리**(오른쪽 30). 넓은 화면은 이미지/영상 토글과 세로 가운데,
  /// 좁은 화면(폰)은 가운데 토글(폭 약 150)·지형 3D 재생 바(가운데, 최대 520)와 가로로 겹치므로
  /// 둘 다 피하는 높이(토글 위 · 재생 바·보드/스키 묶음 116 위)로 올린다. 3D 속도계는 이 로고 위에 선다.
  double _logoBottom(double w) {
    final logoL = w - 30 - kDataLabBrandLogoW;
    final barRight = (w + math.min(w - 32, 520)) / 2;
    // 이미지/영상 토글과 세로 가운데 정렬이 기본(타블렛·PC). 토글과 가로로 겹치는 좁은 화면이거나,
    // 지형 3D에서 재생 바(가운데, 최대 520)와 겹칠 때만 위로 올린다.
    final hitsToggle = w / 2 + 75 + 8 > logoL;
    final hitsBar = _terrainShown && barRight + 8 > logoL;
    if (!hitsToggle && !hitsBar)
      return widget.toggleBottom + (48 - kDataLabBrandLogoH) / 2;
    return math.max(widget.toggleBottom + 48 + 12, widget.bottomInset + 128);
  }

  /// 3D 속도계 바닥 여백(속도계 자체 여백 20을 뺀 값) — 로고 위 30에 오게.
  double _hudInset(double w) => widget.brandLogo
      ? _logoBottom(w) + kDataLabBrandLogoH + 30 - 20
      : widget.bottomInset;

  /// 속도계 오른쪽 여백 — PC는 로고와 같은 30, 그 밖은 기본(기존 3D 14 · 지형 20).
  bool get _desktop => context.screenType == WebScreenType.desktop;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(child: _body(c.maxHeight, c.maxWidth)),
          // 스노우라이브 로고 — 모든 탭 같은 자리(_logoBottom, 오른쪽 30). 지형 3D는 뷰어가 같은 자리에
          // 짙은 색으로 그린다(밝은 눈밭). 지형을 끈 3D는 남색 배경이라 흰 로고.
          if (widget.brandLogo && !_terrainShown)
            Positioned(
              right: 30,
              bottom: _logoBottom(c.maxWidth),
              // 맵 스타일, 또는 지도배경을 켠 2D 루트면 카카오 지도 위다.
              child: DataLabBrandLogo(
                onMap:
                    widget.tab == DataLabRouteTab.map ||
                    (widget.tab == DataLabRouteTab.route2d && _bgMap),
              ),
            ),
        ],
      ),
    ),
  );

  /// 지형 OFF 2.5D 뷰를 RepaintBoundary로 감싸 투명 오버레이 영상 저장에 캡처한다.
  /// 저장(캡처) 중에만 캡처 범위 **안**에 지표 칩 + 로고를 함께 그려 지형 ON 저장과 패리티를 맞춘다
  /// (속도계·점수·거리·제목은 RideRoute25DView가 이미 그린다).
  Widget _route25dCapture(double h, double w, dynamic s, {required bool follow}) {
    final cc = widget.captureController;
    final view = RideRoute3DView(
      samples: s,
      slope: widget.detail.slope,
      height: h,
      follow: follow,
      score: widget.detail.record?.score,
      distance: widget.detail.record?.distance,
      showControls: false,
      speed: widget.speed,
      showSlopeChip: widget.showSlopeChip,
      bottomInset: _hudInset(w),
      hudRightPad: _desktop ? 30 : 14,
      showSlopeBorder: false,
      captureController: widget.captureController,
      durationSec: _durationSec,
      timeRemaining: widget.timeRemaining,
      onTimeTap: widget.onTimeTap,
      saveTitle: widget.saveTitle,
      // 지형 ON(3D 뷰어)과 패리티 — 하단 재생바 + '처음 시점' 버튼.
      showPlaybackBar: true,
    );
    return RepaintBoundary(
      key: widget.captureBoundaryKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          view,
          if (cc != null)
            ListenableBuilder(
              listenable: cc,
              builder: (_, __) {
                if (!cc.active) return const SizedBox.shrink();
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 지표 칩 — 좌상단(저장 제목은 뷰가 좌상단 14,14에 이미 그려 그 아래부터).
                    if (widget.saveMetrics.isNotEmpty)
                      Positioned(
                        left: 14,
                        top: 44,
                        bottom: 24,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: DataLabMetricOverlay(
                            record: widget.detail.record,
                            metrics: widget.saveMetrics,
                            alignEnd: false,
                          ),
                        ),
                      ),
                    // 스노우라이브 로고 — 우하단(남색 배경이라 흰 로고).
                    const Positioned(
                      right: 20,
                      bottom: 24,
                      child: DataLabBrandLogo(onMap: false),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _body(double h, [double w = 0]) {
    final d = widget.detail;
    final s = d.samples;
    return switch (widget.tab) {
      DataLabRouteTab.route3d =>
        _terrainKey != null && widget.terrain3d && (_hasSamples || _terrainDemo)
            // 지형 ON: 지형 3D 뷰어(iframe).
            ? DataLabTerrain3DView(
                key: const ValueKey('terrain-route3d'),
                detail: d,
                slopeKey: _terrainKey!,
                bottomInset: widget.bottomInset,
                logoBottom: widget.brandLogo ? _logoBottom(w) : -1,
                hudRight: _desktop ? 30 : 20,
                speed: widget.speed,
                demoRide: _terrainDemo,
                showTerrainBg: true,
                durationSec: _durationSec,
                timeRemaining: widget.timeRemaining,
                onTimeTap: widget.onTimeTap,
              )
            // 지형 OFF: 지형없는 2.5D 뷰(궤적 리본+발광 마커) — 폴리곤 경계선은 숨긴다.
            //   투명 오버레이 영상 저장을 위해 RepaintBoundary로 감싸 캡처한다.
            : _hasSamples
            ? _route25dCapture(h, w, s!, follow: false)
            : _empty('궤적 샘플이 없는 라이딩이에요.'),
      DataLabRouteTab.tracking =>
        _terrainKey != null && widget.terrain3d && (_hasSamples || _terrainDemo)
            // 루트추적 + 지형 ON: 지형 뷰어를 카메라가 라이더 뒤를 따라가는 모드로.
            ? DataLabTerrain3DView(
                key: const ValueKey('terrain-tracking'),
                detail: d,
                slopeKey: _terrainKey!,
                bottomInset: widget.bottomInset,
                logoBottom: widget.brandLogo ? _logoBottom(w) : -1,
                hudRight: _desktop ? 30 : 20,
                speed: widget.speed,
                demoRide: _terrainDemo,
                follow: true,
                showTerrainBg: true,
                durationSec: _durationSec,
                timeRemaining: widget.timeRemaining,
                onTimeTap: widget.onTimeTap,
              )
            // 지형 OFF: 지형없는 2.5D 추적 뷰 — 폴리곤 경계선은 숨긴다. 투명 오버레이 캡처용 RepaintBoundary.
            : _hasSamples
            ? _route25dCapture(h, w, s!, follow: true)
            : _empty('궤적 샘플이 없는 라이딩이에요.'),
      DataLabRouteTab.map =>
        d.track.length >= 2
            ? Stack(
                children: [
                  Positioned.fill(
                    child: KakaoRideMapView(
                      track: d.track,
                      axis: d.slope?.axis ?? const [],
                      // 영상 모드면 지도 위에서 궤적을 재생(움직이는 마커). 배속 반영.
                      animate: widget.videoMode,
                      speed: widget.speed,
                      slopeArea: d.slope?.area ?? const [],
                      times: d.samples?.t ?? const [],
                      imuEvents: d.imuEvents,
                      showTurns: widget.showTurns,
                      showRadius: widget.showRadius,
                      shadeButtonTop: widget.mapShadeBtnTop,
                      shadeButtonPill: widget.mapShadeBtnPill,
                      shadeButtonExternal: widget.mapShadeBtnExternal,
                      // 진하기 패널은 이미지/영상 토글(높이 48) 바로 위 10에.
                      shadePanelBottom: widget.toggleBottom + 48 + 10,
                    ),
                  ),
                  // 영상 모드일 때 재생바 — 3D 루트 재생바와 동일 룩, 이미지/영상 토글 바로 위에 띄운다.
                  if (widget.videoMode)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: widget.toggleBottom + 48 + 10,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            // 카카오맵(플랫폼뷰) 위라 드래그가 지도로 새지 않게 포인터 가로채기.
                            child: PointerInterceptor(
                              child: _MapSeekBar(durationSec: _durationSec),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // 이미지/영상 토글 — 2D 루트와 동일하게 하단 중앙.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: widget.toggleBottom,
                    child: Center(
                      child: PointerInterceptor(child: _saveModeToggle()),
                    ),
                  ),
                ],
              )
            : _empty('지도에 그릴 좌표가 없어요.'),
      DataLabRouteTab.route2d => _route2d(h),
    };
  }

  /// 2D 루트 — 궤적 재생 + 하단 중앙 이미지/영상 토글 + 왼쪽아래 '지도배경' 토글.
  /// 지도배경 ON이면 배경을 카카오 지도로(= 맵 스타일 렌더러) 바꿔 그린다.
  Widget _route2d(double h) {
    final d = widget.detail;
    return Stack(
      children: [
        Positioned.fill(
          child: _bgMap
              ? (d.track.length >= 2
                    ? KakaoRideMapView(
                        track: d.track,
                        axis: d.slope?.axis ?? const [],
                        animate: false,
                        slopeArea: d.slope?.area ?? const [],
                        times: d.samples?.t ?? const [],
                        imuEvents: d.imuEvents,
                        height: h,
                        showTurns: widget.showTurns,
                        showRadius: widget.showRadius,
                      )
                    : _empty('지도에 그릴 좌표가 없어요.'))
              : Padding(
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
                        showTurns: widget.showTurns,
                        showRadius: widget.showRadius,
                        // 2D 루트를 맵 스타일과 똑같은 궤적 로직으로 그린다(사용자 확정).
                        mapStyle: true,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
        ),
        // 배경(2D/지도) 전환 토글 — 왼쪽 아래. 바깥(껍데기)에서 제어하면 숨긴다.
        if (widget.onBgMapChanged == null)
          Positioned(
            left: 12,
            bottom: widget.toggleBottom,
            child: _mapBgToggle(),
          ),
        // 이미지/영상 토글은 2D 배경(painter)일 때만(지도 배경은 재생/저장 없음).
        if (!_bgMap)
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.toggleBottom,
            child: Center(child: _saveModeToggle()),
          ),
      ],
    );
  }

  /// 2D ↔ 지도 배경 전환 토글(켜지면 검정 채움 + 흰 글자).
  Widget _mapBgToggle() => dataLabPillShadow(
    Material(
      color: _bgMap ? SDSColor.gray900 : SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _setBgMap(!_bgMap),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _bgMap ? SDSColor.gray900 : _kToggleBorder,
            ),
          ),
          child: Text(
            '지도배경',
            style: SDSTextStyle.bold.copyWith(
              fontSize: 12,
              color: _bgMap ? SDSColor.snowliveWhite : SDSColor.gray900,
            ),
          ),
        ),
      ),
    ),
  );

  /// 이미지/영상 토글 — 목업 116 폭 흰 알약, 항목 아이콘 20 + 라벨 12.
  /// 이미지는 앱 공용 사진 아이콘(커뮤니티), 영상은 같은 선·모서리로 맞춘
  /// 데이터랩 전용 SVG(테두리 + 재생 삼각형)다.
  Widget _saveModeToggle() {
    // 이 토글은 '저장 포맷'이자 **미리보기/재생 전환**이다. 저장 자체는 앱 인앱 웹뷰에서만
    // (저장 알약은 껍데기에서 따로 게이팅) — 토글은 PC 브라우저에서도 띄워 영상(재생) 미리보기가
    // 되게 한다. 모바일(앱)과 동일하게 하단 중앙 플로팅.
    return Container(
    height: 48,
    // 세로 6을 주면 안쪽이 36이라 항목(아이콘 20 + 2 + 라벨 14)이 딱 맞아
    // 2px 오버플로우가 난다 — 4로 줄여 여유를 둔다.
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: SDSColor.snowliveWhite,
      border: Border.all(color: _kToggleBorder),
      borderRadius: BorderRadius.circular(24),
      boxShadow: kDataLabMapShadow,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _saveModeItem(
          '이미지',
          DataLabIcon(
            'image',
            size: 20,
            color: !widget.videoMode ? SDSColor.gray900 : SDSColor.gray400,
          ),
          !widget.videoMode,
          () => widget.onVideoModeChanged(false),
        ),
        // 항목 사이 구분선 1×16 · gray100
        const SizedBox(width: 8),
        Container(width: 1, height: 16, color: SDSColor.gray100),
        const SizedBox(width: 8),
        _saveModeItem(
          '영상',
          // 파일 이름이 예전 임시 아이콘(icon_datalab_video)과 같으면 1년 캐시 때문에 옛 그림이
          // 남아서 새 이름으로 둔다.
          DataLabIcon(
            'movie',
            size: 20,
            color: widget.videoMode ? SDSColor.gray900 : SDSColor.gray400,
          ),
          widget.videoMode,
          () => widget.onVideoModeChanged(true),
        ),
      ],
    ),
  );
  }

  Widget _saveModeItem(
    String label,
    Widget icon,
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
          icon,
          const SizedBox(height: 2),
          SizedBox(
            height: 14,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular.copyWith(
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

  Widget _empty(String msg) => Center(
    child: Text(
      msg,
      style: SDSTextStyle.regular.copyWith(
        fontSize: 14,
        color: SDSColor.gray900.withOpacity(0.5),
      ),
    ),
  );
}

/// 웹에 같이 배포된 지형(`web/route3d/assets/<폴더>/`) — 슬로프 번호 → 폴더.
/// 팀원이 직접 다듬은 지형이라 Storage 지형보다 먼저 쓴다.
const Map<int, String> kDataLabTerrainSlopes = {
  101: 'sparrow', // 휘닉스 스패로우
};

/// Firebase Storage `terrain/index.json` — 지형 파일이 올라간 슬로프 번호 목록.
/// 지형은 `terrain/<slope_id>/terrain.json·band.png`에 있고 뷰어가 번호로 받는다.
const String kDataLabTerrainIndexUrl =
    'https://firebasestorage.googleapis.com/v0/b/snowlive-cf446.appspot.com/o/terrain%2Findex.json?alt=media';

/// 불러온 Storage 지형 슬로프 번호. 불러오기 전·실패면 null(=웹 배포 지형만).
final ValueNotifier<Set<int>?> dataLabTerrainIndex = ValueNotifier<Set<int>?>(
  null,
);
Future<void>? _terrainIndexLoad;

/// 지형 목록을 한 번만 받는다. 실패하면 다음 호출에 다시 시도한다.
Future<void> ensureDataLabTerrainIndex() => _terrainIndexLoad ??= () async {
  try {
    final r = await http
        .get(Uri.parse(kDataLabTerrainIndexUrl))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw Exception('terrain index ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    dataLabTerrainIndex.value = {
      for (final e in (j['slopes'] as List? ?? const []))
        if (e is Map && e['slope_id'] is num) (e['slope_id'] as num).toInt(),
    };
  } catch (_) {
    _terrainIndexLoad = null;
  }
}();

/// 번호를 아직 모르는 슬로프 — API 슬로프 이름 → 폴더. 번호를 알면 위로 옮긴다.
const Map<String, String> kDataLabTerrainSlopesByName = {
  '펭귄': 'penguin', // 휘닉스 펭귄(팀원 시안 지형)
};

/// 테스트용 — 주소에 `terrain3d=demo`가 있으면 어떤 라이딩이든 지형 3D 뷰어를
/// 펭귄 지형 + 샘플 라이딩으로 고를 수 있다(펭귄 기록이 없어도 룩 확인).
/// '지형' 칩이 뜨는 탭 — 3D 루트·루트추적.
bool dataLabIs3DTab(DataLabRouteTab t) =>
    t == DataLabRouteTab.route3d || t == DataLabRouteTab.tracking;

/// 경로 보기 '조작 방법' 안내 문구. 지형 3D(three.js 뷰어)와 기존 3D(카카오 지도)는
/// 조작이 달라 나눈다. [touch]면 폰·타블렛(터치), 아니면 PC(트랙패드·마우스).
/// [follow]는 루트추적(카메라가 라이더를 따라감 — 직접 조작 없음).
String dataLabGuideMessage({
  required bool terrain,
  required bool touch,
  bool follow = false,
}) {
  if (terrain && follow) {
    return '카메라가 라이더 뒤를 자동으로 따라가요\n'
        '${touch ? '두 손가락 벌리기·오므리기' : '트랙패드 두 손가락 · 휠'} = 줌인·줌아웃\n'
        '재생 바를 끌면 원하는 위치로 이동해요';
  }
  // 기존 3D도 지형 3D와 같은 조작(원위치만 '처음 시점' 대신 더블클릭).
  final reset = terrain ? '처음 시점 = 원위치' : '더블클릭 = 원위치';
  if (touch) {
    return '한 손가락 드래그 = 이동\n'
        '두 손가락 비틀기 = 회전\n'
        '두 손가락 벌리기·오므리기 = 줌인·줌아웃\n'
        '${terrain ? '두 손가락 위아래 = 기울기\n' : ''}'
        '$reset';
  }
  return '드래그 = 회전\n'
      '트랙패드 두 손가락 밀기 = 이동\n'
      '${terrain ? '(마우스: 오른쪽 드래그 또는 shift + 드래그)' : '(마우스: shift + 드래그)'}\n'
      '트랙패드 두 손가락 벌리기·오므리기 = 줌인·줌아웃\n'
      '(마우스: 휠)\n'
      '$reset';
}

bool dataLabTerrainDemo() {
  String? q(Uri u) {
    final v = u.queryParameters['terrain3d'];
    if (v != null) return v;
    final f = u.fragment, i = f.indexOf('?');
    return i < 0 ? null : Uri.splitQueryString(f.substring(i + 1))['terrain3d'];
  }

  return q(Uri.base) == 'demo';
}

/// 이 라이딩을 지형 3D 뷰어로 그릴 수 있으면 뷰어의 `slope` 값 — 웹 배포 지형은 폴더 이름,
/// Storage 지형은 슬로프 번호. 지형이 없는 슬로프면 null.
/// Storage 목록은 [ensureDataLabTerrainIndex]로 미리 받아 둬야 한다.
String? dataLabTerrainKey(RideDetail d) {
  if (dataLabTerrainDemo()) return 'penguin';
  final id = d.slope?.slopeId;
  if (id != null && kDataLabTerrainSlopes.containsKey(id)) {
    return kDataLabTerrainSlopes[id];
  }
  final byName = kDataLabTerrainSlopesByName[d.slope?.fullname ?? ''];
  if (byName != null) return byName;
  if (id != null && (dataLabTerrainIndex.value?.contains(id) ?? false)) {
    return '$id';
  }
  return null;
}

/// 지금 탭에 지형 3D(밝은 눈밭)가 떠 있는지 — 로고 색·자리를 정할 때 쓴다.
/// 꺼져 있거나 지형 파일이 없으면 기존 3D(남색 배경)다.
bool dataLabTerrainShown(RideDetail d, DataLabRouteTab tab, bool terrain3d) =>
    dataLabIs3DTab(tab) &&
    terrain3d &&
    dataLabTerrainKey(d) != null &&
    ((d.samples?.hasData ?? false) || dataLabTerrainDemo());

/// 맵 스타일(카카오) 영상 재생바 — 3D 루트 재생바와 동일 룩(둥근 pill: 재생/일시정지 버튼
/// + 진행 트랙(진행=파랑/잔여=회색) + 소요/총 시간). JS 재생(window._snRide)을 폴링해
/// 진행을 표시하고, 드래그/버튼으로 제어한다. 이미지/영상 토글 바로 위에 뜬다(PC·모바일 공통).
class _MapSeekBar extends StatefulWidget {
  final double durationSec;
  const _MapSeekBar({required this.durationSec});

  @override
  State<_MapSeekBar> createState() => _MapSeekBarState();
}

class _MapSeekBarState extends State<_MapSeekBar> {
  Timer? _timer;
  double _frac = 0;
  bool _paused = false;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted || _dragging) return;
      final f = mapPlaybackFrac();
      if ((f - _frac).abs() > 0.001) setState(() => _frac = f.clamp(0.0, 1.0));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _fmt(double sec) {
    final s = sec.round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final dur = widget.durationSec;
    return RidePlaybackBar(
      progress: _frac,
      playing: !_paused,
      onPlayPause: () {
        setState(() => _paused = !_paused);
        mapPlaybackSetPaused(_paused);
      },
      onSeekStart: (_) {
        _dragging = true;
        _paused = true;
        mapPlaybackSetPaused(true);
        // 스크럽 중 지도가 같이 끌려가지 않게 지도 드래그를 끈다.
        mapPlaybackSetDraggable(false);
      },
      onSeek: (v) => setState(() => _frac = v),
      onSeekEnd: (v) {
        _dragging = false;
        mapPlaybackSeek(v);
        mapPlaybackSetDraggable(true);
      },
      // 맵 스타일은 '처음 시점' 없음(돌아갈 시점 없음) + 카카오맵(플랫폼뷰) 위라 블러 끔.
      onReset: null,
      blur: false,
      timeLabel: dur > 0 ? '${_fmt(dur * _frac)} / ${_fmt(dur)}' : '',
    );
  }
}
