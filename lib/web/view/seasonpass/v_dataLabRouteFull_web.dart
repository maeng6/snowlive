/// 라이딩 궤적 **전체 화면**(모바일 전용, 피그마 198:81026 / 200:88064).
///
/// PC·타블렛은 팝업(`w_dataLab_routePopup_web.dart`)이지만, 모바일은 팝업에
/// 담기엔 좁아 화면으로 넘어간다. 팝업이 하단 흰 바 한 줄에 모아 두던
/// `제목 | 탭5 | 배속·가이드`가 여기서는 **세 군데로 쪼개진다**:
///   · 제목·슬로프명 → 위쪽 흰 서브헤더(웹 공통 [WebPageHeader] 규격)
///   · 배속·가이드·이미지 저장 → 캔버스 위에 뜬 알약 줄
///   · 탭 5개 → 바닥에 뜬 흰 탭 줄
/// 캔버스 내용물은 팝업과 **같은 위젯**([DataLabRouteCanvas])을 쓴다.
///
/// 라우트는 `/ride-route?id=123&slope=핑크`. 궤적은 여기서 다시 불러온다 —
/// 객체를 arguments로 넘기면 새로고침·주소 공유에서 빈 화면이 된다.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/web_pointer_shield.dart';
import 'package:com.snowlive/core/widget/ride/ride_save_profile.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_route_3d_view.dart'
    show RideRouteCaptureController;
import 'package:com.snowlive/web/util/datalab_overlay_capture_web.dart';
import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/datalab_route_capture_web.dart';
import 'package:com.snowlive/web/util/datalab_map_capture_web.dart';
import 'package:com.snowlive/web/util/web_image_save_web.dart';
import 'package:com.snowlive/web/util/web_in_app.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/datalab_demo_data_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routeCanvas_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_terrain3d.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_saving_overlay_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_icons_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_bottom_fixed_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_page_header_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:get/get.dart';

/// 캔버스 위에 뜬 알약 줄(목업 200:88053은 상단 20·높이 28).
/// 상단 16 · 높이 32 · 간격 6(사용자 확정).
const double _kPillTop = 16;
const double _kPillH = kDataLabMapPillH;
const double _kPillGap = 6;

/// 위쪽 칩 줄 ↔ 지표 값 칩 사이(사용자 확정).
const double _kMetricValuesGap = 20;

/// 바닥 탭 줄 — 좌우 12 · 바닥 12 · 높이 48에 탭 40(목업 198:88040).
const double _kBarSide = 12;
const double _kBarBottom = 12;
const double _kBarH = 48;
const double _kTabH = 40;

/// 안쪽 여백 — 상하(바 48에 탭 40이 들어가 4)와 좌우를 같은 값으로 맞춘다.
const double _kBarPad = (_kBarH - _kTabH) / 2;
const double _kTabGap = 1;

/// 탭 줄 라운드 — 목업은 **6**이다(알약이 아니다). 안쪽 선택 칩은 4.
const double _kBarRadius = 6;
const double _kTabRadius = 4;

/// 탭 글자 — 한 칸은 68이고 제일 긴 `맵 스타일`이 13에서 47.9다(좌우 10씩 남는다).
const double _kTabFont = 13;

/// 알약 글자 — 아래 탭 줄과 같은 13.
const double _kPillFont = 13;
const double _kPillLineH = 16;

/// 알약 안쪽 좌우 여백과, 배속 알약의 글자↔화살표 간격(목업 200:88055).
const double _kPillPadH = 12;
const double _kPillChevronGap = 1;
const double _kPillChevron = 18;

/// 알약 앞 아이콘 — `가이드`는 라이브톡 `슬로프 현황`과 같은 에셋·크기·색이다.
/// `이미지 저장`은 전용 에셋이 없어 구글 Material 아이콘을 쓴다
/// (2D 루트의 이미지/영상 토글도 같은 이유로 Material 아이콘이다).
const String _kInfoIcon = 'assets/imgs/icons/icon_header_info.png';
const double _kPillIcon = 16;

/// 2D 루트 토글 — 오른쪽 셸 오픈채팅 버튼과 **상하 중앙을 맞춘다**(사용자 확정).
/// 오픈채팅은 하단 고정 UI(탭 줄 12+48=60) 위 16에 서므로 중심이 76 + 55/2.
/// 토글 높이는 공유 캔버스(`DataLabRouteCanvas`)의 48이다.
///
/// 오픈채팅 위젯이 선언한 높이는 53인데 그림자가 위아래 1씩 번져 **화면에서는 55**다
/// (화면 실측). 53으로 잡으면 중심이 1.5 어긋난다.
const double _kOpenChatSize = 55;
const double _kOpenChatGap = 16;
const double _kToggleH = 48;
const double _kToggleBottom =
    _kBarBottom + _kBarH + _kOpenChatGap + _kOpenChatSize / 2 - _kToggleH / 2;

/// 비활성 탭 글자색(팝업과 같은 값).
const Color _kTabOffText = Color(0xFF949494);

class DataLabRouteFullViewWeb extends StatefulWidget {
  const DataLabRouteFullViewWeb({super.key});

  @override
  State<DataLabRouteFullViewWeb> createState() =>
      _DataLabRouteFullViewWebState();
}

class _DataLabRouteFullViewWebState extends State<DataLabRouteFullViewWeb> {
  final RideDetailAPI _api = RideDetailAPI();
  final AuthCheckViewModelWeb _authVm = Get.find<AuthCheckViewModelWeb>();
  Worker? _authWorker;

  bool _loading = true;
  RideDetail? _detail;
  String _slopeName = '';
  String _resortName = '';

  DataLabRouteTab _tab = DataLabRouteTab.map;
  double _speed = kDataLabRouteDefaultSpeed;
  bool _videoMode = false;
  bool _saving = false;

  /// 영상 저장 진행률(0~100, 녹화 중). null이면 % 미표시.
  int? _saveProgress;
  Timer? _progressTimer;
  bool _saveCancelled = false;

  /// 3D·루트추적 지형 뷰어 영상 녹화 중(저장 오버레이 라벨·취소 표시용).
  bool _recording3d = false;

  /// 영상 저장 취소 — JS 녹화(맵)·iframe 녹화(3D)를 중단시킨다(진행 중 버튼).
  void _cancelSave() {
    _saveCancelled = true;
    setCaptureVideoCancel(true);
    if (_recording3d) DataLabTerrain3DView.cancelActiveRecord();
  }

  /// 턴 점 / 턴 반경 토글(2D 루트·맵 스타일), 지표 표시(모든 탭).
  bool _showTurns = false;
  bool _showRadius = false;
  final Set<String> _metrics = {};

  /// 속도계 아래 시간 줄 — false=소요시간, true=남은시간(탭 토글).
  bool _timeRemaining = false;

  /// 2D 루트 배경을 지도로 볼지(알약 '배경' 토글). 캔버스 대신 여기서 제어한다.
  bool _bgMap = false;

  bool get _turnToggleVisible =>
      _tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map;

  /// 저장(이미지/영상)은 **앱 인앱 웹뷰로 들어왔을 때만** 노출한다. 일반 브라우저에선
  /// 저장 버튼을 숨긴다(스토어/배포 정책 — 앱 진입점 전용 기능).
  bool get _saveAllowed => webIsInApp();

  /// 저장 알약(이미지/영상) 노출 탭.
  bool get _showSaveTab =>
      _saveAllowed &&
      (_tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map);

  /// 3D·루트추적에서 '영상 저장'(녹화)이 가능한 상태.
  /// 지형 ON = 지형 3D 뷰어 녹화(mp4). 지형 OFF = 2.5D 궤적을 **투명 배경 webm**(릴스 오버레이용)으로.
  bool get _video3dTab =>
      _saveAllowed &&
      dataLabIs3DTab(_tab) &&
      _detail != null &&
      dataLabTerrainKey(_detail!) != null &&
      (_detail!.samples != null);

  /// 배속 알약 노출: 3D·루트추적은 항상, 맵 스타일은 영상 모드일 때.
  bool get _speedVisibleTab =>
      dataLabRouteSpeedVisible(_tab) ||
      (_tab == DataLabRouteTab.map && _videoMode);

  /// 지표 값이 놓이는 영역의 위쪽 끝 — 위쪽 칩 줄 아래로 이만큼 띄운다.
  static const double _metricValuesTop =
      _kPillTop + _kPillH + _kMetricValuesGap;

  /// 지도 진하기 패널이 열려 있는지('배경' 칩 색 반전용).
  bool _bgOpen = false;

  /// 3D 루트를 지형 3D 뷰어로 볼지 — 지형 파일이 있는 슬로프에서만 '지형' 칩이 뜬다.
  /// 기본 ON(지형). 칩을 다시 눌러 끄면 기본(비지형) 3D. 지형 파일이 없으면 자동으로
  /// 기본 3D로 폴백(칩도 안 뜸).
  bool _terrain3d = true;

  /// 투명 오버레이 영상 저장(지형 OFF 2.5D) — 프레임 스텝 컨트롤러 + 캡처 RepaintBoundary 키.
  final RideRouteCaptureController _capController = RideRouteCaptureController();
  final GlobalKey _capKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 저장본에 찍을 내 프로필 사진을 미리 받아 둔다(저장 누른 뒤 기다림을 줄인다).
    prepareCaptureSaveProfile();
    _slopeName = Get.parameters['slope'] ?? '';
    _resortName = Get.parameters['resort'] ?? '';
    _loadToggles();
    _load();
    // Storage 지형 목록이 늦게 오면 '지형' 칩을 그때 띄운다.
    ensureDataLabTerrainIndex().then((_) {
      if (mounted) setState(() {});
    });
    // 지도 진하기 패널이 열리고 닫히면(바깥 터치 포함) '배경' 칩 색을 맞춘다.
    kakaoMapBgListen((open) {
      // 값이 바뀔 때만 다시 그린다(지도를 새로 그릴 때마다 '닫힘' 신호가 온다).
      if (mounted && open != _bgOpen) setState(() => _bgOpen = open);
    });
    // 주소로 바로 들어오면 자동로그인이 아직 안 끝나 user_id가 없다 → 확정되면 다시 받는다.
    _authWorker = ever<WebAuthStatus>(_authVm.statusRx, (status) {
      if (status == WebAuthStatus.authenticated) _load();
    });
  }

  @override
  void dispose() {
    kakaoMapBgListen(null);
    _authWorker?.dispose();
    _capController.dispose();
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

  Future<void> _load() async {
    final trackId = int.tryParse(Get.parameters['id'] ?? '');
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user.user_id
        : null;
    final userId = DataLabDemo.userIdOr(
      (uid is int) ? uid : int.tryParse('$uid'),
    );
    if (trackId == null || userId == null) {
      // 로그인 확정 전이면 아직 실패로 보지 않는다 — 위 워커가 다시 부른다.
      if (userId == null && _authVm.status == WebAuthStatus.checking) return;
      setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);
    final res = await _api.fetchRideDetail(userId: userId, trackId: trackId);
    if (!mounted) return;
    if (res.success && res.data is Map) {
      _detail = RideDetail.fromJson(Map<String, dynamic>.from(res.data));
    }
    setState(() => _loading = false);
  }

  void _back() {
    // 주소로 바로 들어오면 돌아갈 화면이 없다 — 데이터랩으로 보낸다.
    // `canPop()`은 이 경우에도 true라서 `Get.back()`이 같은 화면만 다시 그린다.
    final prev = Get.previousRoute;
    if (prev.isNotEmpty && !prev.startsWith(WebRoutes.rideRoute)) {
      Get.back();
    } else {
      Get.offAllNamed(WebRoutes.seasonPass);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Expanded(
          child: ColoredBox(color: DataLabStyle.canvasBg, child: _canvasArea()),
        ),
      ],
    );
  }

  /// 흰 서브헤더 — 웹 공통 규격([WebPageHeader]) 그대로 쓰고,
  /// 오른쪽 액션 자리에 슬로프명을 붙인다.
  Widget _header() => ColoredBox(
    color: SDSColor.snowliveWhite,
    child: Padding(
      padding: dataLabSubHeaderPadding(context),
      child: WebPageHeader(
        title: '라이딩 경로',
        onBack: _back,
        // 앱 웹뷰는 네이티브 뒤로가기 바가 있어 ←가 두 개가 된다 — 웹 쪽은 숨긴다.
        showBack: !webIsInApp(),
        titleSize: dataLabSubHeaderTitleSize(context),
        // 타이틀은 제 폭만 — 남는 폭은 전부 슬로프명 몫(반반 나누면 짧은 이름도 줄어든다).
        expandTitle: false,
        actions: [
          if (_slopeFullName.isNotEmpty)
            // 모바일(인앱 포함)은 16, 타블렛은 타이틀과 같은 크기 · 레귤러. 이름이 길면
            // 타이틀과 16 간격을 지키고 그 안에 들어가게 글자를 줄인다(오른쪽 정렬).
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Builder(
                      builder: (context) {
                        final fs =
                            context.screenType == WebScreenType.tablet
                            ? dataLabSubHeaderTitleSize(context)
                            : 16.0;
                        // 스키장명을 슬로프명 왼쪽에 같은 색으로 둔다(PC 하단바와 동일).
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_resortName.isNotEmpty) ...[
                              Text(
                                _resortName,
                                maxLines: 1,
                                style: SDSTextStyle.regular.copyWith(
                                  fontSize: fs,
                                  color: SDSColor.gray900,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              _slopeFullName,
                              maxLines: 1,
                              style: SDSTextStyle.regular.copyWith(
                                fontSize: fs,
                                color: SDSColor.gray900,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// 주소로 넘어온 이름은 표의 줄임말(nickname)이다 — 상세는 자리가
  /// 넉넉하므로 서버가 준 풀네임을 쓴다(없으면 넘어온 이름).
  String get _slopeFullName {
    final full = _detail?.slope?.fullname?.trim() ?? '';
    return full.isNotEmpty ? full : _slopeName;
  }

  /// 저장본(이미지/영상) 지표 위에 찍을 '스키장 · 슬로프' 제목.
  String get _saveTitleText {
    final s = _slopeFullName.trim();
    final r = _resortName.trim();
    if (r.isEmpty) return s;
    if (s.isEmpty) return r;
    return '$r · $s';
  }

  Widget _canvasArea() {
    if (_loading) {
      return const Center(child: DataLabLoadingBox());
    }
    if (_detail == null) {
      return Center(
        child: Text(
          '궤적을 불러오지 못했어요.',
          style: SDSTextStyle.regular.copyWith(
            fontSize: 14,
            color: SDSColor.gray900.withOpacity(0.5),
          ),
        ),
      );
    }
    final logoW = context.screenType == WebScreenType.mobile
        ? kDataLabBrandLogoMobileW
        : kDataLabBrandLogoW;
    // 하단 safe area — 탭 줄·토글·3D 바닥 UI를 그만큼 올린다(없으면 0).
    final sb = MediaQuery.of(context).padding.bottom;
    return Stack(
      children: [
        Positioned.fill(
          child: DataLabRouteCanvas(
            detail: _detail!,
            tab: _tab,
            speed: _speed,
            videoMode: _videoMode,
            onVideoModeChanged: (v) => setState(() => _videoMode = v),
            showTurns: _showTurns,
            showRadius: _showRadius,
            // 배경(지도) 전환은 좌상단 알약으로 옮겨 여기서 제어한다.
            bgMap: _bgMap,
            onBgMapChanged: (v) => setState(() => _bgMap = v),
            // 맵 스타일 흰 음영 '배경' 버튼은 위쪽 칩 줄(Flutter)에 있다 — 지도엔
            // 진하기 패널만 둔다.
            mapShadeBtnExternal: true,
            terrain3d: _terrain3d,
            // 투명 오버레이 영상 저장(지형 OFF 2.5D) 캡처 핸들.
            captureController: _capController,
            captureBoundaryKey: _capKey,
            timeRemaining: _timeRemaining,
            onTimeTap: _toggleTime,
            saveTitle: _saveTitleText,
            // 지형 OFF 2.5D 저장에 지표 칩도 캡처 범위 안에 담기게(지형 ON 저장과 패리티).
            saveMetrics: _metrics,
            // 슬로프명은 서브헤더에 있어 캔버스 칩은 끈다.
            showSlopeChip: false,
            toggleBottom: _kToggleBottom + sb,
            // 탭 줄이 캔버스 위에 떠 있어 3D 뷰 바닥 UI를 그만큼 올린다.
            bottomInset: _kBarBottom + _kBarH + sb,
            // 2D 궤적 painter는 자기 배경(#0B1220)을 칠한다 — 여백을 주면
            // 캔버스 배경(#1D1E1F)이 테두리처럼 비쳐 목업과 달라진다.
            routePadding: EdgeInsets.zero,
            // 위는 떠 있는 알약 줄(20+28) 아래로, 아래는 탭 줄 위로 비운다.
            chartPadding: EdgeInsets.fromLTRB(20, 60, 20, 72 + sb),
          ),
        ),
        // 지표 값 — 왼쪽, 위쪽 칩 줄 아래 20부터. 지표를 많이 켜 길어져도
        // 바닥 탭 줄 위까지만 쓴다.
        // 3D 영상 저장 중엔 캔버스가 저장본용 제목·지표·로고를 직접 그리므로, 화면용은
        // 버튼·탭 줄과 함께 숨긴다(안 그러면 제목과 로고가 두 벌로 보인다).
        if (!_recording3d &&
            (_metrics.isNotEmpty || _saveTitleText.isNotEmpty))
          Positioned(
            left: 12,
            right: 12,
            top: _metricValuesTop,
            bottom: _kBarBottom + _kBarH + sb + _kPillGap,
            child: Align(
              alignment: Alignment.topLeft,
              child: DataLabMetricOverlay(
                record: _detail!.record,
                metrics: _metrics,
                alignEnd: false,
                title: _saveTitleText,
                titleSize: context.screenType == WebScreenType.mobile ? 16 : 18,
                titleGap: 20,
                onMap:
                    _tab == DataLabRouteTab.map ||
                    (_tab == DataLabRouteTab.route2d && _bgMap),
                dark: dataLabTerrainShown(_detail!, _tab, _terrain3d),
              ),
            ),
          ),
        // 스노우라이브 로고 — 위쪽 버튼 줄 아래, 지표 값과 같은 줄의 오른쪽(이미지 저장 밑).
        if (!_recording3d)
          Positioned(
          right: 16, // 버튼 줄(12)보다 4 안쪽
          // 왼쪽 '스키장 · 슬로프' 제목과 세로 가운데를 맞춘다.
          top:
              _metricValuesTop + (kDataLabMetricTitleH - logoW * 33 / 292) / 2,
          child: DataLabBrandLogo(
            width: logoW,
            onMap:
                _tab == DataLabRouteTab.map ||
                (_tab == DataLabRouteTab.route2d && _bgMap),
            // 지형 3D(밝은 눈밭)일 때만 검정, 지형을 끈 3D는 남색 배경이라 흰색.
            dark:
                _detail != null &&
                dataLabTerrainShown(_detail!, _tab, _terrain3d),
          ),
        ),
        // 위쪽 한 줄 — 왼쪽: 보기 칩(지표·턴·반경·배경, 넘치면 흐려지고 좌우로 민다)
        // / 오른쪽: 실행(저장·배속·가이드, 세로).
        if (!_recording3d)
          Positioned(
          left: 12,
          right: 12,
          top: _kPillTop,
          // 3D 지형 뷰어(iframe) 위에서도 칩·버튼이 눌리게.
          child: WebPointerShield(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DataLabChipScroller(
                    height: _kPillH,
                    gap: _kPillGap,
                    children: _toggleChips(),
                  ),
                ),
                const SizedBox(width: _kPillGap),
                _actionColumn(),
              ],
            ),
          ),
        ),
        Positioned(
          left: _kBarSide,
          right: _kBarSide,
          bottom: _kBarBottom + sb,
          // 셸의 오픈채팅이 탭 줄을 덮지 않도록 가리는 높이를 알린다.
          child: WebBottomFixedBar(
            opaqueHeight: _kBarBottom + _kBarH + sb,
            child: Visibility.maintain(
              visible: !_recording3d,
              child: WebPointerShield(child: _tabBar()),
            ),
          ),
        ),
        // 저장 중 — 전체 화면 커스텀 로딩(영상은 진행률 % + 취소 버튼).
        if (_saving)
          Positioned.fill(
            child: DataLabSavingOverlay(
              label: (_videoMode || _recording3d) ? '영상 저장 중' : '이미지 저장 중',
              progress: (_videoMode || _recording3d) ? _saveProgress : null,
              onCancel: (_videoMode || _recording3d) ? _cancelSave : null,
            ),
          ),
      ],
    );
  }

  // ───────────────────────── 알약 줄 ─────────────────────────

  /// 위쪽 액션 그룹 — 이미지/영상 저장 · 배속 · 가이드(탭에 따라).
  /// 위쪽 오른쪽 액션 — 이미지/영상 저장 · 배속 · 가이드(탭에 따라), **가로**로.
  Widget _actionColumn() => _pillStack([
    if (_showSaveTab)
      _pill(
        _saving ? '저장 중…' : (_videoMode ? '영상 저장' : '이미지 저장'),
        _saving ? () {} : _saveImage,
        leading: _saveIcon(),
      ),
    // 3D·루트추적(지형 뷰어) — 캔버스를 녹화해 영상으로 저장.
    if (_video3dTab)
      _pill(
        _saving ? '저장 중…' : '영상 저장',
        _saving ? () {} : _save3dVideo,
        leading: _saveIcon(),
      ),
    if (_speedVisibleTab) _speedPill(),
    // 가이드는 3D·루트추적에서만.
    if (!_turnToggleVisible) _pill('가이드', _openGuide, leading: _infoIcon()),
  ]);

  /// 위쪽 칩 줄 — 지표 · 턴 · 반경 · 배경(맵 스타일). 지표가 맨 앞이라 넘쳐도
  /// 항상 보인다.
  List<Widget> _toggleChips() => [
    _togglePill('지표', _metrics.isNotEmpty, _openMetricSheet),
    if (_turnToggleVisible) ...[
      _togglePill('턴', _showTurns, () {
        setState(() => _showTurns = !_showTurns);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kTurns, _showTurns);
      }),
      _togglePill('반경', _showRadius, () {
        setState(() => _showRadius = !_showRadius);
        DataLabTogglePrefs.setBool(DataLabTogglePrefs.kRadius, _showRadius);
      }),
    ],
    // 지도 흰 음영 진하기 — 패널은 지도(JS)에 있고 여기서 연다.
    if (_tab == DataLabRouteTab.map)
      _togglePill('배경', _bgOpen, kakaoMapBgToggle, check: false),
    // 3D 스타일 고르기 — 지형 파일이 있는 슬로프만(켜면 지형 3D 뷰어).
    if (dataLabIs3DTab(_tab) &&
        _detail != null &&
        dataLabTerrainKey(_detail!) != null)
      _togglePill(
        '지형',
        _terrain3d,
        () => setState(() => _terrain3d = !_terrain3d),
      ),
  ];

  Widget _pillStack(List<Widget> items) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: _kPillGap),
        items[i],
      ],
    ],
  );

  /// 켜짐이 또렷한 토글 알약(턴·반경·지표). 켜지면 검정 채움 + 흰 글자.
  Widget _togglePill(
    String label,
    bool on,
    VoidCallback onTap, {
    bool check = true,
  }) => DataLabMapToggle(label: label, on: on, onTap: onTap, check: check);

  /// [leading]을 주면 글자 앞에 붙는다(라이브톡 `슬로프 현황`과 같은 배치).
  Widget _pill(String label, VoidCallback onTap, {Widget? leading}) =>
      DataLabMapPill(label: label, onTap: onTap, leading: leading);

  // 알약 앞 아이콘(가이드·저장)은 글자보다 한 단계 옅은 gray500.
  Widget _infoIcon() => Image.asset(
    _kInfoIcon,
    width: _kPillIcon,
    height: _kPillIcon,
    color: SDSColor.gray500,
  );

  // 다운로드 아이콘(공용) — 폰트·에셋 비의존 CustomPaint라 어느 브라우저서든 보인다.
  Widget _saveIcon() =>
      const DataLabDownloadIcon(size: _kPillIcon, color: SDSColor.gray500);

  Widget _speedPill() => dataLabPillShadow(
    Material(
      color: SDSColor.snowliveWhite,
      shape: const StadiumBorder(side: BorderSide(color: SDSColor.gray200)),
      child: InkWell(
        onTap: _openSpeedSheet,
        borderRadius: BorderRadius.circular(_kPillH / 2),
        child: Container(
          height: _kPillH,
          // 화살표 글리프 양옆에 자체 여백이 있어 오른쪽만 줄인다(필터 칩과 같다).
          padding: const EdgeInsets.only(left: _kPillPadH, right: 9),
          // 다른 알약과 같이 세로 가운데(없으면 Row가 위에 붙는다).
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 글자는 다른 알약과 같은 13 bold, 화살표는 필터 칩과 같은 ⌄(원 없이).
              Text(
                _speedLabel(_speed),
                style: SDSTextStyle.bold.copyWith(
                  fontSize: _kPillFont,
                  height: _kPillLineH / _kPillFont,
                  color: SDSColor.gray900,
                ),
              ),
              const SizedBox(width: _kPillChevronGap),
              const DataLabArrowDown(
                size: _kPillChevron,
                color: SDSColor.gray500,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// 배속 고르기 — 모바일 공통 선택 시트(요일별/슬로프별 보기 전환과 같은 규격).
  Future<void> _openSpeedSheet() async {
    final picked = await showWebFilterSheet<double>(
      context: context,
      values: kDataLabRouteSpeeds,
      labelOf: (v) => '${_speedLabel(v)} 배속',
    );
    if (picked != null && mounted) setState(() => _speed = picked);
  }

  /// 지표 고르기 — 모바일 공통 시트(표시할 필드와 같은 규격). 누르는 즉시 반영.
  void _openMetricSheet() => showDataLabMetricSheet(
    context,
    selected: _metrics,
    onToggle: (k) {
      setState(() {
        if (!_metrics.add(k)) _metrics.remove(k);
      });
      DataLabTogglePrefs.setMetrics(_metrics);
    },
  );

  static String _speedLabel(double v) =>
      '${v == v.roundToDouble() ? v.round() : v}x';

  // ───────────────────────── 탭 줄 ─────────────────────────

  /// 흰 알약 줄 위에 탭 다섯을 **같은 폭으로** 나눈다(목업 335/5 ≈ 67).
  Widget _tabBar() => Container(
    height: _kBarH,
    decoration: BoxDecoration(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(_kBarRadius),
      boxShadow: kDataLabMapShadow,
    ),
    padding: const EdgeInsets.all(_kBarPad),
    child: Row(
      children: [
        for (final t in _kVisibleTabs) ...[
          if (t != _kVisibleTabs.first) const SizedBox(width: _kTabGap),
          Expanded(child: _tabItem(t)),
        ],
      ],
    ),
  );

  /// 표시할 탭 — 2D 루트는 제외(사용자 요청). 맵 스타일이 이미지/영상을 다 담당한다.
  static const List<DataLabRouteTab> _kVisibleTabs = [
    DataLabRouteTab.map,
    DataLabRouteTab.route3d,
    DataLabRouteTab.tracking,
  ];

  Widget _tabItem(DataLabRouteTab t) {
    final on = t == _tab;
    return InkWell(
      onTap: () => setState(() => _tab = t),
      borderRadius: BorderRadius.circular(_kTabRadius),
      child: Container(
        height: _kTabH,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? SDSColor.gray900 : Colors.transparent,
          borderRadius: BorderRadius.circular(_kTabRadius),
        ),
        child: Text(
          kDataLabRouteTabLabels[t]!,
          maxLines: 1,
          style: SDSTextStyle.bold.copyWith(
            fontSize: _kTabFont,
            height: 16 / _kTabFont,
            color: on ? SDSColor.snowliveWhite : _kTabOffText,
          ),
        ),
      ),
    );
  }

  // ───────────────────────── 알약 동작 ─────────────────────────

  Future<void> _openGuide() => showWebBoxPopup(
    context: context,
    title: '조작 방법',
    message: dataLabGuideMessage(
      terrain: _terrain3d,
      touch: true,
      follow: _tab == DataLabRouteTab.tracking,
    ),
    primaryLabel: '확인',
    filledPrimary: false,
  );

  /// 저장 결과물에 찍을 '켜둔 지표'의 [라벨, 값] 목록 — def 순서, 값 없는 건 제외.
  /// (로고와 이 지표만 저장본에 함께 나오고, 버튼류는 캡처에 포함되지 않는다.)
  List<List<String>> _metricPairsForSave() {
    final r = _detail?.record;
    final out = <List<String>>[];
    for (final (key, label) in kDataLabMetricDefs) {
      if (!_metrics.contains(key)) continue;
      final v = dataLabMetricValue(r, key);
      if (v == null) continue;
      out.add([label, v]);
    }
    return out;
  }

  /// 2D 궤적을 오프스크린 렌더해 이미지(PNG)·영상(GIF)으로 저장한다.
  Future<void> _saveImage() async {
    final d = _detail;
    if (_saving || d == null) return;
    _saveCancelled = false;
    setCaptureVideoCancel(false);
    setState(() {
      _saving = true;
      _saveProgress = _videoMode ? 0 : null;
    });
    // 영상은 오래 걸려 — 진행률 %를 주기적으로 읽어 오버레이에 보여준다.
    if (_videoMode) {
      _progressTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        setState(() => _saveProgress = captureVideoProgress());
      });
    }
    // '저장 중…' 다이얼로그가 반드시 한 번 그려지도록 다음 프레임까지 양보한다
    // (이미지 캡처가 아주 빨라도 저장 중 표시가 잠깐이라도 보이게).
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      // 파일명 날짜·시간 = 그 라이딩 기록 시각(KST). 없으면 현재시각.
      final stamp = rideFileStamp(d.record?.rideTime);
      // 저장본에 함께 찍을 '켜둔 지표' — 2D는 인자, 맵은 JS 전역으로 넘긴다.
      final metricLines = _metricPairsForSave();
      setCaptureSaveMetrics(metricLines);
      setCaptureSaveTitle(_saveTitleText); // 지표 위 '스키장 · 슬로프'
      await prepareCaptureSaveProfile();
      // 맵 스타일 탭: 화면의 실제 지도 위에 궤적을 얹어 저장(지도까지 캡쳐).
      // 영상이면 지도 배경 위 재생 GIF, 이미지면 PNG. 지도 캡쳐 실패 시 2D 페인터로 폴백.
      if (_tab == DataLabRouteTab.map) {
        Uint8List bytes;
        String mime = _videoMode ? 'image/gif' : 'image/png';
        String ext = _videoMode ? 'gif' : 'png';
        if (_videoMode) {
          // ① 실제 동영상(MediaRecorder·부드럽고 고화질) → ② 지도배경 GIF → ③ 2D 페인터 GIF.
          try {
            final v = await captureRouteMapVideo(speed: _speed);
            bytes = v.bytes;
            mime = v.mime;
            ext = v.ext;
          } catch (e) {
            // 사용자가 '취소'를 누른 경우엔 폴백(GIF 생성)으로 넘어가지 않고 중단한다.
            if (_saveCancelled || '$e'.contains('cancelled')) rethrow;
            try {
              bytes = await captureRouteMapGif();
            } catch (_) {
              if (_saveCancelled) rethrow;
              bytes = await captureSingleRouteGif(
                d,
                showTurns: _showTurns,
                showRadius: _showRadius,
                metricLines: metricLines,
                title: _saveTitleText,
              );
            }
          }
        } else {
          try {
            bytes = await captureRouteMapPng();
          } catch (_) {
            bytes = await captureSingleRoutePng(
              d,
              showTurns: _showTurns,
              showRadius: _showRadius,
              metricLines: metricLines,
              title: _saveTitleText,
            );
          }
        }
        if (!mounted) return;
        final fn = 'snowlive_route_$stamp.$ext';
        final result = await saveWebBytesToDevice(
          bytes: bytes,
          filename: fn,
          mime: mime,
        );
        // 아이폰: 캡쳐가 길어 Safari가 공유 시트를 막은 경우(needsUserTap) —
        // 이미 만들어둔 파일로 '저장' 한 번 더 탭.
        if (result == WebImageSaveResult.needsUserTap && mounted) {
          final ok = await showWebConfirmDialog(
            context: context,
            title: '${_videoMode ? '영상' : '이미지'}이 준비됐어요',
            message: '저장하려면 공유 화면에서\n저장을 눌러주세요.',
            confirmLabel: '저장',
          );
          if (ok && mounted) {
            await shareWebBytesNow(bytes: bytes, filename: fn, mime: mime);
          }
        }
      } else if (_videoMode) {
        final bytes = await captureSingleRouteGif(
          d,
          showTurns: _showTurns,
          showRadius: _showRadius,
          metricLines: metricLines,
          title: _saveTitleText,
        );
        await saveWebBytesToDevice(
          bytes: bytes,
          filename: 'snowlive_route_$stamp.gif',
          mime: 'image/gif',
        );
      } else {
        final bytes = await captureSingleRoutePng(
          d,
          showTurns: _showTurns,
          showRadius: _showRadius,
          metricLines: metricLines,
          title: _saveTitleText,
        );
        await saveWebBytesToDevice(
          bytes: bytes,
          filename: 'snowlive_route_$stamp.png',
          mime: 'image/png',
        );
      }
    } catch (e) {
      // 사용자가 '취소'를 눌러 멈춘 경우엔 실패 안내를 띄우지 않는다.
      final cancelled = _saveCancelled || '$e'.contains('cancelled');
      if (mounted && !cancelled) {
        showWebBoxPopup(
          context: context,
          title: '저장 실패',
          message: '궤적을 저장하지 못했어요.\n$e',
          primaryLabel: '확인',
          filledPrimary: false,
        );
      }
    } finally {
      _progressTimer?.cancel();
      _progressTimer = null;
      setCaptureVideoCancel(false);
      if (mounted) {
        setState(() {
          _saving = false;
          _saveProgress = null;
        });
      }
    }
  }

  /// 3D·루트추적(지형 뷰어)을 처음부터 한 번 재생하며 캔버스를 녹화해 webm 영상으로 저장한다.
  /// 지형 뷰어(three.js)가 떠 있어야 한다 — 녹화는 뷰어(iframe) 안에서 MediaRecorder로 돈다.
  Future<void> _save3dVideo() async {
    final d = _detail;
    if (_saving || d == null) return;
    // 지형 OFF = 지형없는 2.5D 궤적을 투명 배경 webm(릴스 오버레이용)으로 저장.
    if (!_terrain3d) {
      await _saveTransparentOverlay();
      return;
    }
    if (!DataLabTerrain3DView.hasActiveTerrain) {
      showWebBoxPopup(
        context: context,
        title: '영상 저장',
        message: '3D 지형 보기에서만 영상으로 저장할 수 있어요.',
        primaryLabel: '확인',
        filledPrimary: false,
      );
      return;
    }
    // 지형 토글 OFF면 배경 없이(궤적만) 저장됨을 먼저 확인받는다.
    if (!_terrain3d) {
      final ok = await showWebConfirmDialog(
        context: context,
        title: '배경 없이 저장',
        message: '지형 배경 없이 궤적만 영상으로 저장할까요?\n'
            '지형 배경을 함께 저장하려면 \'지형\'을 켜 주세요.',
        confirmLabel: '배경 없이 저장',
      );
      if (ok != true || !mounted) return;
    }
    _saveCancelled = false;
    setState(() {
      _saving = true;
      _recording3d = true;
      _saveProgress = 0;
    });
    try {
      final stamp = rideFileStamp(d.record?.rideTime);
      // 저장본 HUD에 찍을 '켜둔 지표'를 뷰어에 먼저 넘긴다(캡처 중에만 그려짐).
      DataLabTerrain3DView.setActiveSaveMetrics(_metricPairsForSave());
      DataLabTerrain3DView.setActiveSaveTitle(_saveTitleText);
      await prepareCaptureSaveProfile(); // 뷰어가 부모 페이지에서 바로 읽는다
      final res = await DataLabTerrain3DView.recordActiveTerrain(
        onProgress: (p) {
          if (mounted) setState(() => _saveProgress = p);
        },
      );
      if (res == null) {
        if (_saveCancelled) return; // 취소면 조용히
        throw Exception('녹화를 완료하지 못했어요.');
      }
      if (!mounted) return;
      final ext = res.mime.contains('mp4') ? 'mp4' : 'webm';
      await saveWebBytesToDevice(
        bytes: res.bytes,
        filename: 'snowlive_route_$stamp.$ext',
        mime: res.mime,
      );
    } catch (e) {
      if (mounted && !_saveCancelled) {
        showWebBoxPopup(
          context: context,
          title: '저장 실패',
          message: '영상을 저장하지 못했어요.\n$e',
          primaryLabel: '확인',
          filledPrimary: false,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _recording3d = false;
          _saveProgress = null;
        });
      }
    }
  }

  /// 지형 OFF 저장본의 지표를 왼쪽에 둘지 — 다 그려진 궤적을 한 번 찍어 보고, 오른쪽에 두면
  /// 궤적을 가리는데 왼쪽이 덜 가릴 때만 왼쪽. 영상 도중 바뀌지 않게 시작 전에 정한다.
  Future<bool> _overlayMetricsLeft(
    RenderRepaintBoundary boundary,
    RideSaveHeader header,
  ) async {
    // 루트추적은 카메라가 라이더를 따라가 궤적이 늘 가운데 아래에 있다.
    if (_metrics.isEmpty || _tab == DataLabRouteTab.tracking) return false;
    _capController.setProgress(1.0);
    await WidgetsBinding.instance.endOfFrame;
    final im = await boundary.toImage();
    final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = im.width, h = im.height;
    im.dispose();
    if (bd == null) return false;
    final px = bd.buffer.asUint8List();
    const colW = 148; // 여백 20 + 가장 긴 지표 줄
    int ink(int x0, double top) {
      final y1 = (top + _metrics.length * 22 + 8).clamp(0, h).toInt();
      var n = 0;
      for (var y = (top - 8).toInt(); y < y1; y++) {
        for (var x = x0; x < x0 + colW && x < w; x++) {
          final i = (y * w + x) * 4;
          if (px[i] > 60 || px[i + 1] > 60 || px[i + 2] > 60) n++;
        }
      }
      return n;
    }

    final right = ink((w - colW).clamp(0, w).toInt(), 86);
    return right > 0 && ink(0, header.hasProfile ? 60 : 20) < right;
  }

  /// 지형 OFF(2.5D 궤적)를 **투명 배경 webm**(릴스 오버레이용)으로 저장.
  /// RepaintBoundary를 프레임마다 toImage(알파) → 알파 캔버스 + MediaRecorder(VP9/VP8)로 녹화.
  /// 배경은 투명, 궤적·발광 마커·속도계/점수/거리 HUD만 담긴다.
  Future<void> _saveTransparentOverlay() async {
    final d = _detail;
    if (d == null) return;
    final boundary =
        _capKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      showWebBoxPopup(
        context: context,
        title: '영상 저장',
        message: '궤적 화면을 찾지 못했어요.',
        primaryLabel: '확인',
        filledPrimary: false,
      );
      return;
    }
    _saveCancelled = false;
    setState(() {
      _saving = true;
      _recording3d = true;
      _saveProgress = 0;
    });
    var recording = false;
    try {
      // 부드럽게 — 30fps. WebCodecs가 프레임마다 정확한 타임스탬프를 찍어 '출력 길이'는 실제시간
      // 그대로, 생성은 실시간 대기 없이 CPU 속도로(빠름). 해상도(dpr)는 화면 그대로 유지.
      const fps = 30;
      // 지표·속도계·로고가 선명하게 나오도록 캡처 해상도 상한을 3.0으로 올린다.
      final double dpr =
          MediaQuery.of(context).devicePixelRatio.clamp(1.0, 3.0).toDouble();
      _capController.begin();
      final header = await RideSaveHeader.load();
      final metricsLeft = await _overlayMetricsLeft(boundary, header);
      _capController.showLabels(header, metricsLeft: metricsLeft);
      _capController.setProgress(0.0);
      await WidgetsBinding.instance.endOfFrame;
      final first = await boundary.toImage(pixelRatio: dpr);
      final W = first.width, H = first.height;
      first.dispose();
      if (!await overlayBeginRecording(width: W, height: H, fps: fps)) {
        throw Exception('영상 저장 미지원 [${overlayDiag()}]');
      }
      recording = true;
      // 라이딩 실제 길이(초) 기준 프레임 수 — 최소 2초, 최대 30초.
      final tArr = d.samples?.t;
      double durSec = 6;
      if (tArr != null && tArr.length >= 2) {
        durSec = ((tArr.last - tArr.first) / 1000.0).clamp(2.0, 30.0).toDouble();
      }
      final int n = (durSec * fps).round().clamp(fps, 30 * fps).toInt();
      for (int i = 0; i <= n; i++) {
        if (_saveCancelled) break;
        final p = i / n;
        _capController.setProgress(p);
        await WidgetsBinding.instance.endOfFrame;
        final img = await boundary.toImage(pixelRatio: dpr);
        final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        final iw = img.width, ih = img.height;
        img.dispose();
        if (bd != null && iw == W && ih == H) {
          // 프레임정확 인코딩 — 실시간 대기 없음(encode 큐만 양보).
          await overlayPushFrame(bd.buffer.asUint8List(), W, H);
        }
        if (mounted) setState(() => _saveProgress = (p * 100).round());
      }
      final bytes = await overlayEndRecording();
      recording = false;
      if (_saveCancelled || !mounted) return;
      final stamp = rideFileStamp(d.record?.rideTime);
      if (bytes.isEmpty) throw Exception('빈 영상');
      // 검은 배경 영상 — 편집기 '스크린' 블렌드로 올리면 검정이 빠지고 궤적/HUD만 남는다.
      // mp4는 갤러리 저장, webm(안드 폴백)은 공유/다운로드로 파일을 넘긴다.
      final ext = overlayExt();
      final isMp4 = ext == 'mp4';
      final r = await saveWebBytesToDevice(
        bytes: bytes,
        filename: 'snowlive_overlay_$stamp.$ext',
        mime: isMp4 ? 'video/mp4' : 'video/webm',
        viaGallery: isMp4,
      );
      if (r == WebImageSaveResult.failed) {
        throw Exception('파일을 내보내지 못했어요');
      }
    } catch (e) {
      if (recording) {
        try {
          await overlayEndRecording();
        } catch (_) {}
      }
      if (mounted && !_saveCancelled) {
        showWebBoxPopup(
          context: context,
          title: '저장 실패',
          message: '영상을 저장하지 못했어요.\n$e',
          primaryLabel: '확인',
          filledPrimary: false,
        );
      }
    } finally {
      _capController.end();
      if (mounted) {
        setState(() {
          _saving = false;
          _recording3d = false;
          _saveProgress = null;
        });
      }
    }
  }
}
