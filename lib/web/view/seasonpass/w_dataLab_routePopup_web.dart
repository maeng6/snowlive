import 'package:com.snowlive/web/util/web_pointer_shield.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routeCanvas_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';

/// 라이딩 궤적 팝업(피그마 194:29206 / 195:29514).
///
/// 모달은 목업 1021×821을 기준으로 **창 크기를 따라 커진다**([DataLabPopupSize]).
/// 위는 캔버스(#1D1E1F), 아래는 **흰색** 하단바 66(고정) — 늘어난 높이는 캔버스가 먹는다.
/// 하단바: 좌 `라이딩 궤적 ｜ 슬로프명` · 가운데 탭 5개 · 우 배속/가이드.
///
/// 탭 다섯은 모두 기존 공용 위젯을 그대로 쓴다 — 이 팝업은 껍데기다.
const Size _kGuideSize = Size(1021, 821);

/// 폭 상한 — 여러 경로 팝업(1920)과 목업 비율(1021:1157)을 맞춘 값.
const double _kMaxW = 1700;

/// 하단바 글자 크기 — 목업은 12인데 실제 화면에서 작아 보여 키웠다.
/// 탭 알약 폭도 같이 넓혔다(목업 78은 14짜리 글자에 빠듯했다).
const double _kBarFont = 14;

/// 타블렛(목업 197:61284) — 카드 612×670, 캔버스는 **정사각**, 하단바 58.
/// 제목이 하단바가 아니라 **캔버스 좌상단**에 올라가고, 탭도 가운데가 아니라
/// 왼쪽에 붙는다. 닫기는 카드 **아래 중앙**이다.
const double _kTabletBarH = 58;

/// 타블렛 탭 폭 — 목업은 64지만 글자가 14라 제일 긴 라벨이 빠듯하다.
/// PC와 같은 86으로 둔다(좌우 여백이 글자 양옆에 6씩 남는다).
/// 더 넓히면 폭 768짜리 타블렛에서 오른쪽 알약과 부딪힌다.
const double _kTabletTabW = 86;

/// 타블렛에서 카드 좌우로 남길 여백과 캔버스 한 변의 상·하한.
const double _kTabletMargin = 48;
const double _kTabletCanvasMin = 360;
const double _kTabletCanvasMax = 900;

/// 닫기 버튼(48)이 카드 아래에 설 자리.
const double _kCloseGap = 20;
const double _kCloseSize = 48;

/// 하단바 알약 — 배속은 **흰 바탕 + gray100 테두리**, 가이드는 gray100 채움.
/// 글자는 둘 다 gray900이다.
const Color _kPillBorder = SDSColor.gray100;
const Color _kPillSoft = SDSColor.gray100;

/// 비활성 탭 글자색.
const Color _kTabOffText = Color(0xFF949494);

/// 하단바 좌측 제목 구분선 — 토큰 사이 값이라 따로 둔다.
const Color _kTitleDivider = Color(0xFFD9D9D9);

Future<void> showDataLabRoutePopup(
  BuildContext context, {
  required RideDetail detail,
  required String slopeName,
  String resortName = '',
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) => _RoutePopup(
      detail: detail,
      slopeName: slopeName,
      resortName: resortName,
      onClose: close,
    ),
  );
}

class _RoutePopup extends StatefulWidget {
  final RideDetail detail;
  final String slopeName;
  final String resortName;
  final void Function([void result]) onClose;

  const _RoutePopup({
    required this.detail,
    required this.slopeName,
    this.resortName = '',
    required this.onClose,
  });

  @override
  State<_RoutePopup> createState() => _RoutePopupState();
}

class _RoutePopupState extends State<_RoutePopup> {
  DataLabRouteTab _tab = DataLabRouteTab.map;
  double _speed = kDataLabRouteDefaultSpeed;

  /// 배속 메뉴 열림 여부.
  bool _speedMenuOpen = false;

  /// 궤적 위 턴 점 / 턴 반경 오버레이 토글(어드민 동일, 2D·맵 스타일에 적용).
  bool _showTurns = false;
  bool _showRadius = false;

  /// 궤적에 표시할 지표(최고/평균속도·턴·반경·밸런스). 선택 시 캔버스 위 칩.
  final Set<String> _metrics = {};
  bool _metricMenuOpen = false;

  /// 속도계 아래 시간 줄 — false=소요시간, true=남은시간(탭 토글).
  bool _timeRemaining = false;

  /// 지표 메뉴를 '지표' 알약 위에 붙이는 연결 — 알약이 줄 맨 왼쪽이라 탭마다 자리가 바뀐다.
  final LayerLink _metricLink = LayerLink();

  /// 턴/반경 토글은 궤적이 보이는 2D 루트·맵 스타일에서만 의미가 있다.
  bool get _turnToggleVisible =>
      _tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map;

  /// 2D 루트 배경을 지도로 볼지('배경' 토글). 캔버스 좌하단 대신 **반경 옆**에서 제어.
  bool _bgMap = false;

  /// 3D 루트를 지형 3D 뷰어로 볼지 — 지형 파일이 있는 슬로프에서만 '지형' 칩이 뜬다.
  /// 기본 ON(지형). 칩을 다시 눌러 끄면 기본(비지형) 3D. 지형 파일 없으면 자동 폴백.
  bool _terrain3d = true;

  /// 2D 루트 탭에서 무엇을 저장할지(이미지 vs 영상). 버튼 라벨만 바꾼다.
  bool _videoMode = false;

  /// 지도 진하기 패널이 열려 있는지('배경' 알약 색 반전용).
  bool _bgOpen = false;

  // 맵 스타일 재생바는 공유 캔버스(이미지/영상 토글 위 플로팅)로 이동됨.

  @override
  void initState() {
    super.initState();
    _loadToggles();
    // Storage 지형 목록이 늦게 오면 '지형' 칩을 그때 띄운다.
    ensureDataLabTerrainIndex().then((_) {
      if (mounted) setState(() {});
    });
    // 지도 진하기 패널이 열리고 닫히면(바깥 클릭 포함) '배경' 알약 색을 맞춘다.
    kakaoMapBgListen((open) {
      // 값이 바뀔 때만 다시 그린다(지도를 새로 그릴 때마다 '닫힘' 신호가 온다).
      if (mounted && open != _bgOpen) setState(() => _bgOpen = open);
    });
  }

  @override
  void dispose() {
    kakaoMapBgListen(null);
    super.dispose();
  }

  /// 저장해 둔 턴·반경·지표 토글을 불러온다(한 번 켜면 기억).
  Future<void> _loadToggles() async {
    final turns = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kTurns);
    final radius = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kRadius);
    final metrics = await DataLabTogglePrefs.getMetrics();
    final timeRem = await DataLabTogglePrefs.getBool(
      DataLabTogglePrefs.kTimeRemaining,
    );
    if (!mounted) return;
    setState(() {
      _showTurns = turns;
      _showRadius = radius;
      _timeRemaining = timeRem;
      _metrics
        ..clear()
        ..addAll(metrics);
    });
  }

  /// 소요시간 ↔ 남은시간 토글(기억).
  void _toggleTime() {
    setState(() => _timeRemaining = !_timeRemaining);
    DataLabTogglePrefs.setBool(
      DataLabTogglePrefs.kTimeRemaining,
      _timeRemaining,
    );
  }

  /// 배속이 의미 있는 탭(재생이 있는 것). 맵 스타일은 영상 모드일 때만 재생이 돈다.
  bool get _speedVisible =>
      dataLabRouteSpeedVisible(_tab) ||
      (_tab == DataLabRouteTab.map && _videoMode);

  /// 타블렛/모바일 — 웹 공통 브레이크포인트(1024).
  bool get _tablet => !context.isDesktop;

  double get _barH => _tablet ? _kTabletBarH : 66;
  double get _tabW => _tablet ? _kTabletTabW : 86;
  double get _pillH => _tablet ? 36 : 38;

  /// 타블렛 카드 — 캔버스를 **정사각**으로 두고 창 크기를 따라 늘고 준다.
  /// 아래 닫기 버튼 자리(48 + 간격)를 높이 계산에서 미리 뺀다.
  Size _tabletSize(BuildContext context) {
    final v = MediaQuery.of(context).size;
    final byW = v.width - _kTabletMargin * 2;
    // 모달이 화면 정중앙에 서므로 닫기 자리는 위아래 **양쪽**에서 빼야 한다.
    final byH = v.height - (_kCloseGap + _kCloseSize + 16) * 2 - _kTabletBarH;
    final canvas = math
        .min(byW, byH)
        .clamp(_kTabletCanvasMin, _kTabletCanvasMax)
        .toDouble();
    return Size(canvas, canvas + _kTabletBarH);
  }

  @override
  Widget build(BuildContext context) {
    final size = _tablet
        ? _tabletSize(context)
        : DataLabPopupSize.of(context, guide: _kGuideSize, maxWidth: _kMaxW);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: DataLabStyle.canvasBg,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Column(
              children: [
                Expanded(child: _canvas()),
                // 맵 재생바는 공유 캔버스(이미지/영상 토글 위 플로팅)로 일원화됨.
                _bottomBar(),
              ],
            ),
          ),
        ),
        // 배속 메뉴가 열려 있으면 바깥 탭으로 닫는다.
        if (_speedMenuOpen)
          Positioned.fill(
            // 3D 지형 뷰어(iframe) 위에서도 바깥 탭·메뉴 선택이 먹게 — 이 판이
            // 화면 전체에 깔려 그 위의 메뉴까지 클릭이 Flutter로 온다.
            child: WebPointerShield(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _speedMenuOpen = false),
              ),
            ),
          ),
        if (_speedMenuOpen) _speedMenu(),
        // 지표 선택 메뉴.
        if (_metricMenuOpen)
          Positioned.fill(
            // 3D 지형 뷰어(iframe) 위에서도 바깥 탭·메뉴 선택이 먹게 — 이 판이
            // 화면 전체에 깔려 그 위의 메뉴까지 클릭이 Flutter로 온다.
            child: WebPointerShield(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _metricMenuOpen = false),
              ),
            ),
          ),
        if (_metricMenuOpen) _metricMenu(),
        // 닫기 — PC는 모달 바깥 우측 상단, 타블렛은 **카드 아래 중앙**(목업).
        if (_tablet)
          Positioned(
            left: 0,
            right: 0,
            bottom: -(_kCloseGap + _kCloseSize),
            child: Center(child: _closeButton()),
          )
        else
          Positioned(right: -68, top: 0, child: _closeButton()),
      ],
    );
  }

  // ───────────────────────── 캔버스 ─────────────────────────

  /// 타블렛은 하단바에 제목 자리가 없어(탭+액션으로 꽉 찬다) **캔버스
  /// 좌상단**에 올린다(목업 24, 24.5). PC는 하단바 왼쪽에 둔다.
  Widget _canvas() => _tablet
      ? Stack(
          children: [
            Positioned.fill(child: _canvasInner()),
            Positioned(left: 24, top: 24, child: _title()),
          ],
        )
      : _canvasInner();

  double get _overlayTop => _tablet ? 60 : 30;

  /// 맵 스타일, 또는 지도배경을 켠 2D 루트면 카카오 지도 위다.
  bool get _onKakaoMap =>
      _tab == DataLabRouteTab.map ||
      (_tab == DataLabRouteTab.route2d && _bgMap);

  /// 지형 3D(밝은 눈밭) 위 — 지형을 끈 3D는 남색 배경이라 아니다.
  bool get _onSnow => dataLabTerrainShown(widget.detail, _tab, _terrain3d);

  Widget _canvasInner() => Stack(
    children: [
      Positioned.fill(
        child: DataLabRouteCanvas(
          detail: widget.detail,
          tab: _tab,
          speed: _speed,
          videoMode: _videoMode,
          onVideoModeChanged: (v) => setState(() => _videoMode = v),
          showTurns: _showTurns,
          showRadius: _showRadius,
          // 배경(지도) 전환은 좌하단 토글 대신 하단바 '배경' 칩으로 제어한다.
          bgMap: _bgMap,
          onBgMapChanged: (v) => setState(() => _bgMap = v),
          // 타블렛은 제목을 캔버스 좌상단에 올려 슬로프명이 겹친다.
          showSlopeChip: false,
          terrain3d: _terrain3d,
          // 맵 스타일 흰 음영 '배경' 버튼은 모바일처럼 화면(하단바) 알약으로 — 지도엔 패널만.
          mapShadeBtnExternal: true,
          timeRemaining: _timeRemaining,
          onTimeTap: _toggleTime,
          saveMetrics: _metrics,
        ),
      ),
      // 제목 + 지표 칩 — 좌상단, 로고 — 우상단. 휴대폰·타블렛 화면과 같은 배치다.
      // (좁아지면 좌상단에 '라이딩 경로' 제목이 먼저 있어 그 아래로 내린다.)
      if (_metrics.isNotEmpty || _titleText.isNotEmpty)
        Positioned(
          top: _overlayTop,
          left: 20,
          child: DataLabMetricOverlay(
            record: widget.detail.record,
            metrics: _metrics,
            alignEnd: false,
            title: _titleText,
            titleGap: 20,
            titleSize: 18,
            onMap: _onKakaoMap,
            dark: _onSnow,
          ),
        ),
      Positioned(
        top: _overlayTop + (kDataLabMetricTitleH - kDataLabBrandLogoH) / 2,
        right: 20,
        child: DataLabBrandLogo(onMap: _onKakaoMap, dark: _onSnow),
      ),
    ],
  );

  // ───────────────────────── 하단바 ─────────────────────────

  /// 하단바.
  /// - PC: 좌 제목 · **정중앙** 탭 · 우 알약(좁으면 탭이 밀린다 — [_BottomBarLayout])
  /// - 타블렛: 제목은 캔버스 좌상단으로 빠지고, 탭이 **왼쪽**에 붙는다(목업)
  Widget _bottomBar() {
    if (_tablet) {
      return Container(
        height: _barH,
        color: SDSColor.snowliveWhite,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        // 제목은 캔버스 좌상단에 있다(목업) → 여기는 탭(좌측)과
        // 액션(우측 끝)만 둔다.
        child: Row(children: [_tabs(), const Spacer(), ..._barActions()]),
      );
    }
    return Container(
      height: _barH,
      color: SDSColor.snowliveWhite,
      child: ClipRect(
        child: CustomMultiChildLayout(
          delegate: _BottomBarLayout(),
          children: [
            LayoutId(id: _BarSlot.title, child: _title()),
            LayoutId(id: _BarSlot.titleShort, child: _titleHead()),
            LayoutId(id: _BarSlot.tabs, child: _tabs()),
            LayoutId(
              id: _BarSlot.actions,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _barActions(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 하단바 오른쪽 — 지표 · 지형 · 배속 · 턴/반경 · 배경 · 가이드.
  ///
  /// 줄은 **우측 정렬**이라 탭마다 들락거리는 지형·배속·턴/반경에 따라 지표 자리가
  /// 옮겨진다(지표 맨 왼쪽은 사용자 확정). 지표 메뉴는 지표 알약 위치를 재서 붙인다.
  List<Widget> _barActions() => [
    // 지표 표시 선택(모든 탭) — 맨 왼쪽. 모바일처럼 체크 토글 모양이고, 하나라도
    // 켜져 있으면 켜짐으로 보인다(누르면 지표 메뉴).
    CompositedTransformTarget(
      link: _metricLink,
      child: _togglePill(
        '지표',
        _metrics.isNotEmpty,
        () => setState(() => _metricMenuOpen = !_metricMenuOpen),
      ),
    ),
    const SizedBox(width: 8),
    // 3D 스타일 고르기 — 지형 파일이 있는 슬로프만(켜면 지형 3D 뷰어).
    if (dataLabIs3DTab(_tab) && dataLabTerrainKey(widget.detail) != null) ...[
      _togglePill(
        '지형',
        _terrain3d,
        () => setState(() => _terrain3d = !_terrain3d),
      ),
      const SizedBox(width: 8),
    ],
    if (_speedVisible) ...[_speedDropdown(), const SizedBox(width: 8)],
    // 턴/반경 토글(각각) — 궤적이 보이는 탭에서만.
    if (_turnToggleVisible) ...[
      _togglePill('턴', _showTurns, () {
        setState(() => _showTurns = !_showTurns);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kTurns, _showTurns);
      }),
      const SizedBox(width: 6),
      _togglePill('반경', _showRadius, () {
        setState(() => _showRadius = !_showRadius);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kRadius, _showRadius);
      }),
      const SizedBox(width: 8),
    ],
    // 지도 흰 음영 진하기 — 모바일과 같이 반경 옆. 패널은 지도(JS)에 있고 여기서 연다.
    // 켜고 끄는 토글이 아니라 패널을 여는 버튼이라 체크는 없다.
    if (_tab == DataLabRouteTab.map) ...[
      _togglePill('배경', _bgOpen, kakaoMapBgToggle, check: false),
      const SizedBox(width: 8),
    ],
    // 2D 루트의 '배경'(2D↔지도) 칩은 제거(사용자 확정). 흰 음영 조절 '배경' 버튼은
    // 맵 스타일 탭에서 지도 위(JS)에 뜬다.
    // 저장 버튼은 두지 않는다 — 이미지/영상 저장은 앱 안에서만 된다.
    // 가이드(alt+휠/드래그 설명)는 3D·루트추적에서만 — 맵/2D 루트에선 숨긴다.
    if (!_turnToggleVisible) _pill('가이드', _kPillSoft, _openGuide),
  ];

  /// 켜짐/꺼짐이 또렷한 토글 알약(지표·지형·턴·반경). 켜지면 검정 채움 + 흰 글자.
  /// 모바일 칩과 같은 체크 아이콘(13, 꺼짐 gray400 · 켜짐 흰색)을 앞에 붙인다.
  Widget _togglePill(
    String label,
    bool on,
    VoidCallback onTap, {
    bool check = true,
  }) => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: _pillH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on
              ? (hovered
                    ? DataLabStyle.hovered(SDSColor.snowliveBlack)
                    : SDSColor.snowliveBlack)
              : (hovered
                    ? DataLabStyle.hovered(SDSColor.snowliveWhite)
                    : SDSColor.snowliveWhite),
          border: Border.all(color: on ? SDSColor.snowliveBlack : _kPillBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (check) ...[
              DataLabIcon(
                'check',
                size: 13,
                color: on ? SDSColor.snowliveWhite : SDSColor.gray400,
              ),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: SDSTextStyle.regular.copyWith(
                fontSize: _kBarFont,
                height: 18 / _kBarFont,
                color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// 제목 `라이딩 궤적 ｜ 슬로프명`.
  /// PC는 흰 하단바 위라 검정 16, 타블렛은 **어두운 캔버스 위**라 흰색이다
  /// (목업 13이지만 같은 바의 탭·알약이 14라 14로 맞췄다).
  /// 표에서 넘어온 이름은 줄임말(nickname)이다 — 궤적 상세는 자리가
  /// 넉넉하므로 서버가 준 풀네임을 쓴다.
  String get _slopeFullName =>
      widget.detail.slope?.fullname?.trim().isNotEmpty == true
      ? widget.detail.slope!.fullname!
      : widget.slopeName;

  /// 지표 위에 얹을 '스키장 · 슬로프' 제목.
  String get _titleText {
    final s = _slopeFullName.trim();
    final r = widget.resortName.trim();
    if (r.isEmpty) return s;
    if (s.isEmpty) return r;
    return '$r · $s';
  }

  Widget _titleHead() => Text(
    '라이딩 경로',
    style: SDSTextStyle.bold.copyWith(
      fontSize: _tablet ? _kBarFont : 16,
      color: _tablet ? SDSColor.snowliveWhite : SDSColor.gray900,
    ),
  );

  Widget _title() => Row(
    children: [
      _titleHead(),
      Container(
        width: 1,
        height: 11,
        margin: EdgeInsets.symmetric(horizontal: _tablet ? 10 : 14),
        color: _kTitleDivider,
      ),
      // 스키장명(흐리게)을 슬로프명 왼쪽에 붙인다.
      if (widget.resortName.trim().isNotEmpty) ...[
        Text(
          widget.resortName.trim(),
          style: SDSTextStyle.bold.copyWith(
            fontSize: _tablet ? _kBarFont : 16,
            // PC는 흰 하단바 위라 슬로프명과 같은 색, 타블렛은 흐리게.
            color: _tablet
                ? SDSColor.snowliveWhite.withOpacity(0.5)
                : SDSColor.gray900,
          ),
        ),
        const SizedBox(width: 6),
      ],
      Text(
        _slopeFullName,
        style: SDSTextStyle.bold.copyWith(
          fontSize: _tablet ? _kBarFont : 16,
          color: _tablet ? SDSColor.snowliveWhite : SDSColor.gray900,
        ),
      ),
    ],
  );

  /// 표시할 탭 — 2D 루트 제외(사용자 요청). 맵 스타일이 이미지/영상을 담당.
  static const List<DataLabRouteTab> _kVisibleTabs = [
    DataLabRouteTab.map,
    DataLabRouteTab.route3d,
    DataLabRouteTab.tracking,
  ];

  /// 탭 — **컨테이너 배경은 없다**(하단바와 같은 흰색). 활성 탭만 검정 알약이다.
  Widget _tabs() => SizedBox(
    height: _pillH + 8,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 2D 루트 탭 제외(사용자 요청) — 맵 스타일이 이미지/영상을 담당.
          for (final t in _kVisibleTabs) ...[
            if (t != _kVisibleTabs.first) const SizedBox(width: 1),
            _tabItem(t),
          ],
        ],
      ),
    ),
  );

  Widget _tabItem(DataLabRouteTab t) {
    final on = t == _tab;
    return DataLabHover(
      builder: (hovered) => InkWell(
        onTap: () => setState(() => _tab = t),
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: _tabW,
          height: _pillH,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? SDSColor.snowliveBlack : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            kDataLabRouteTabLabels[t]!,
            style: (on ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
              fontSize: _kBarFont,
              height: 18 / _kBarFont,
              // 활성(검정 알약)은 글자를 죽이고, 비활성은 흰 바탕 위 회색
              // 글자라 반대로 진해지게 한다 — 둘 다 "조금 어두워지는" 쪽이다.
              color: on
                  ? SDSColor.snowliveWhite.withOpacity(
                      hovered ? DataLabStyle.hoverContentOpacity : 1,
                    )
                  : (hovered ? SDSColor.gray700 : _kTabOffText),
            ),
          ),
        ),
      ),
    );
  }

  /// 배속 — 생김새는 웹 공통 드롭다운 패널([WebFilterDropdownPanel])을 그대로 쓰되,
  /// **팝업 Stack 안에 직접** 올린다. 공통 `showWebFilterMenu`는 앵커에 붙는
  /// CompositedTransformFollower를 쓰는데, 이 팝업은 별도 Overlay 레이어라
  /// 앵커 연결이 끊겨 패널이 아예 그려지지 않는다(showWhenUnlinked: false).
  Widget _speedDropdown() => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: () => setState(() => _speedMenuOpen = !_speedMenuOpen),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: _pillH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          // 밝은 바탕이라 바탕을 살짝 어둡게 해서 hover를 표시한다.
          color: hovered
              ? DataLabStyle.hovered(SDSColor.snowliveWhite)
              : SDSColor.snowliveWhite,
          border: Border.all(color: _kPillBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _speedLabel(_speed),
              style: SDSTextStyle.regular.copyWith(
                fontSize: _kBarFont,
                height: 18 / _kBarFont,
                color: SDSColor.gray900,
              ),
            ),
            const SizedBox(width: 6),
            // 화살표는 검정 원 안의 흰 ∨(목업 16×16).
            Container(
              width: 16,
              height: 16,
              decoration: const BoxDecoration(
                color: SDSColor.snowliveBlack,
                shape: BoxShape.circle,
              ),
              child: const DataLabArrowDown(
                size: 12,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static String _speedLabel(double v) =>
      '${v == v.roundToDouble() ? v.round() : v}x';

  /// 배속 메뉴 — 하단바 바로 위, 배속 칩 쪽에 붙는다.
  Widget _speedMenu() => Positioned(
    right: 92,
    bottom: _barH + 8,
    child: WebFilterDropdownPanel<double>(
      title: '재생 속도',
      values: kDataLabRouteSpeeds,
      labelOf: (v) => '${_speedLabel(v)} 배속',
      minWidth: 120,
      onPick: (v) => setState(() {
        _speed = v;
        _speedMenuOpen = false;
      }),
    ),
  );

  /// 지표 선택 메뉴 — 하단바 '지표' 칩 위 8에, 칩 왼쪽 끝에 맞춰 붙는다.
  Widget _metricMenu() => Positioned(
    left: 0,
    top: 0,
    child: CompositedTransformFollower(
      link: _metricLink,
      targetAnchor: Alignment.topLeft,
      followerAnchor: Alignment.bottomLeft,
      offset: const Offset(0, -8),
      child: DataLabMetricMenu(
        selected: _metrics,
        onToggle: (k) {
          setState(() {
            if (!_metrics.add(k)) _metrics.remove(k);
          });
          DataLabTogglePrefs.setMetrics(_metrics);
        },
      ),
    ),
  );

  Widget _pill(
    String label,
    Color bg,
    VoidCallback onTap, {
    Color textColor = SDSColor.gray900,
  }) => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: _pillH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // 밝은 바탕이라 바탕을 살짝 어둡게 해서 hover를 표시한다.
          color: hovered ? DataLabStyle.hovered(bg) : bg,
          border: Border.all(color: hovered ? DataLabStyle.hovered(bg) : bg),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kBarFont,
            height: 18 / _kBarFont,
            color: textColor,
          ),
        ),
      ),
    ),
  );

  /// 닫기 — 모달 카드 **바깥**이라 Material 조상이 없다. InkWell을 쓰려면
  /// 자기 Material을 들고 있어야 한다(없으면 "No Material widget found"로 터짐).
  /// 닫기 — 목업은 **흰 원 + 검정 X**다. 모달 카드 바깥이라 Material 조상이
  /// 없으므로 자기 Material을 들고 있어야 한다.
  Widget _closeButton() => Material(
    color: SDSColor.snowliveWhite,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: widget.onClose,
      child: const SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: DataLabIcon('close', size: 22, color: SDSColor.gray900),
        ),
      ),
    ),
  );

  // ───────────────────────── 액션 ─────────────────────────

  /// 조작법 — 지형 3D가 켜져 있으면 그 조작법, 아니면 기존 3D(카카오) 조작법.
  Future<void> _openGuide() => showWebBoxPopup(
    context: context,
    title: '조작 방법',
    message: dataLabGuideMessage(
      terrain: _terrain3d,
      touch: false,
      follow: _tab == DataLabRouteTab.tracking,
    ),
    primaryLabel: '확인',
    filledPrimary: false,
  );
}

enum _BarSlot { title, titleShort, tabs, actions }

/// PC 하단바 배치 — 제목은 왼쪽, 버튼은 오른쪽, 탭은 정중앙.
///
/// 창이 좁아 탭이 버튼에 닿으면 간격 [_gap]을 두고 탭을 왼쪽으로 민다. 그래서 제목
/// 자리가 모자라면 슬로프명을 뺀 '라이딩 경로'만, 그것도 안 되면 제목을 숨긴다
/// (스키장 · 슬로프명은 캔버스 왼쪽 위에도 있다).
class _BottomBarLayout extends MultiChildLayoutDelegate {
  static const double _gap = 20;
  static const double _left = 24;
  static const double _right = 13;

  /// 탭 묶음 좌우의 투명 여백 — 간격은 눈에 보이는 탭 알약부터 잰다.
  static const double _tabsPad = 4;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(maxHeight: size.height);
    final title = layoutChild(_BarSlot.title, loose);
    final short = layoutChild(_BarSlot.titleShort, loose);
    final tabs = layoutChild(_BarSlot.tabs, loose);
    final actions = layoutChild(_BarSlot.actions, loose);
    double midY(Size s) => (size.height - s.height) / 2;

    final actionsX = size.width - _right - actions.width;
    final tabsX = math.min(
      (size.width - tabs.width) / 2,
      actionsX - _gap - tabs.width + _tabsPad,
    );
    positionChild(_BarSlot.actions, Offset(actionsX, midY(actions)));
    positionChild(_BarSlot.tabs, Offset(tabsX, midY(tabs)));

    final room = tabsX + _tabsPad - _gap - _left;
    final showTitle = title.width <= room;
    final showShort = !showTitle && short.width <= room;
    // 안 쓰는 제목은 바 아래로 내려 잘라 낸다(바깥 ClipRect).
    final hidden = Offset(0, size.height * 2);
    positionChild(
      _BarSlot.title,
      showTitle ? Offset(_left, midY(title)) : hidden,
    );
    positionChild(
      _BarSlot.titleShort,
      showShort ? Offset(_left, midY(short)) : hidden,
    );
  }

  @override
  bool shouldRelayout(_BottomBarLayout oldDelegate) => false;
}
