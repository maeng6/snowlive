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

import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/datalab_route_capture_web.dart';
import 'package:com.snowlive/web/util/datalab_map_capture_web.dart';
import 'package:com.snowlive/web/util/web_image_save_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_metrics_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routeCanvas_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_saving_overlay_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_icons_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_bottom_fixed_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_page_header_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 캔버스 위에 뜬 알약 줄(목업 200:88053은 상단 20·높이 28).
/// 상단 16 · 높이 34로 맞췄다 — 사용자 확정.
const double _kPillTop = 16;
const double _kPillH = 34;
const double _kPillGap = 8;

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

/// 알약 글자 — 아래 탭 줄과 같은 단계로 맞춘다(목업도 13).
const double _kPillFont = 13;
const double _kPillLineH = 16;

/// 알약 안쪽 좌우 여백과, 배속 알약의 글자↔화살표 간격(목업 200:88055).
const double _kPillPadH = 12;
const double _kPillChevronGap = 6;
const double _kPillChevron = 16;

/// 알약 앞 아이콘 — `가이드`는 라이브톡 `슬로프 현황`과 같은 에셋·크기·색이다.
/// `이미지 저장`은 전용 에셋이 없어 구글 Material 아이콘을 쓴다
/// (2D 루트의 이미지/영상 토글도 같은 이유로 Material 아이콘이다).
const String _kInfoIcon = 'assets/imgs/icons/icon_header_info.png';
const double _kPillIcon = 16;
const double _kPillIconGap = 2;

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

  DataLabRouteTab _tab = DataLabRouteTab.map;
  double _speed = kDataLabRouteDefaultSpeed;
  bool _speedMenuOpen = false;
  bool _videoMode = false;
  bool _saving = false;

  /// 영상 저장 진행률(0~100, 녹화 중). null이면 % 미표시.
  int? _saveProgress;
  Timer? _progressTimer;
  bool _saveCancelled = false;

  /// 영상 저장 취소 — JS 녹화를 중단시킨다(진행 중 버튼).
  void _cancelSave() {
    _saveCancelled = true;
    setCaptureVideoCancel(true);
  }

  /// 턴 점 / 턴 반경 토글(2D 루트·맵 스타일), 지표 표시(모든 탭).
  bool _showTurns = false;
  bool _showRadius = false;
  final Set<String> _metrics = {};
  bool _metricMenuOpen = false;

  /// 2D 루트 배경을 지도로 볼지(알약 '배경' 토글). 캔버스 대신 여기서 제어한다.
  bool _bgMap = false;

  bool get _turnToggleVisible =>
      _tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map;

  /// 저장 알약(이미지/영상) 노출 탭.
  bool get _showSaveTab =>
      _tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map;

  /// 배속 알약 노출: 3D·루트추적은 항상, 맵 스타일은 영상 모드일 때.
  bool get _speedVisibleTab =>
      dataLabRouteSpeedVisible(_tab) ||
      (_tab == DataLabRouteTab.map && _videoMode);

  /// 세로 알약 열에서 '배속'이 몇 번째인지(메뉴를 그 알약 아래에 띄우기 위함).
  int get _speedPillIndex {
    var i = 1; // 지표 다음
    if (_turnToggleVisible) i += 2; // 턴·반경
    if (_tab == DataLabRouteTab.map) i += 1; // 맵 스타일 '배경' 버튼 자리(JS 오버레이)
    if (_showSaveTab) i += 1; // 이미지/영상 저장
    return i;
  }

  @override
  void initState() {
    super.initState();
    _slopeName = Get.parameters['slope'] ?? '';
    _loadToggles();
    _load();
    // 주소로 바로 들어오면 자동로그인이 아직 안 끝나 user_id가 없다 → 확정되면 다시 받는다.
    _authWorker = ever<WebAuthStatus>(_authVm.statusRx, (status) {
      if (status == WebAuthStatus.authenticated) _load();
    });
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    super.dispose();
  }

  /// 저장해 둔 턴·반경·지표 토글을 불러온다(한 번 켜면 기억).
  Future<void> _loadToggles() async {
    final turns = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kTurns);
    final radius = await DataLabTogglePrefs.getBool(DataLabTogglePrefs.kRadius);
    final metrics = await DataLabTogglePrefs.getMetrics();
    if (!mounted) return;
    setState(() {
      _showTurns = turns;
      _showRadius = radius;
      _metrics
        ..clear()
        ..addAll(metrics);
    });
  }

  Future<void> _load() async {
    final trackId = int.tryParse(Get.parameters['id'] ?? '');
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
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
      padding: webSubPagePadding(context, bottom: 16),
      child: WebPageHeader(
        title: '라이딩 경로',
        onBack: _back,
        actions: [
          if (_slopeFullName.isNotEmpty)
            Text(
              _slopeFullName,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 15,
                color: SDSColor.gray900,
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
            // 맵 스타일 흰 음영 '배경' 버튼을 좌상단 알약열(지표·턴·반경) 아래로 내려
            // 가려지지 않게 한다 = 반경 아래.
            mapShadeBtnTop: _kPillTop + 3 * (_kPillH + _kPillGap),
            // 슬로프명은 서브헤더에 있어 캔버스 칩은 끈다.
            showSlopeChip: false,
            toggleBottom: _kToggleBottom,
            // 탭 줄이 캔버스 위에 떠 있어 3D 뷰 바닥 UI를 그만큼 올린다.
            bottomInset: _kBarBottom + _kBarH,
            // 2D 궤적 painter는 자기 배경(#0B1220)을 칠한다 — 여백을 주면
            // 캔버스 배경(#1D1E1F)이 테두리처럼 비쳐 목업과 달라진다.
            routePadding: EdgeInsets.zero,
            // 위는 떠 있는 알약 줄(20+28) 아래로, 아래는 탭 줄 위로 비운다.
            chartPadding: const EdgeInsets.fromLTRB(20, 60, 20, 72),
          ),
        ),
        // 지표 값은 **좌상단**, 버튼 알약은 **우상단**으로 나눠 둔다
        // (한쪽에 몰면 알약 줄이 길어져 값 칩을 덮는다).
        if (_metrics.isNotEmpty)
          Positioned(
            left: 12,
            top: _kPillTop,
            child: DataLabMetricOverlay(
              record: _detail!.record,
              metrics: _metrics,
              alignEnd: false,
            ),
          ),
        Positioned(right: 12, top: _kPillTop, child: _pillColumn()),
        Positioned(
          left: _kBarSide,
          right: _kBarSide,
          bottom: _kBarBottom,
          // 셸의 오픈채팅이 탭 줄을 덮지 않도록 가리는 높이를 알린다.
          child: WebBottomFixedBar(
            opaqueHeight: _kBarBottom + _kBarH,
            child: _tabBar(),
          ),
        ),
        // 배속 메뉴가 열려 있으면 바깥을 눌러 닫는다.
        if (_speedMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _speedMenuOpen = false),
            ),
          ),
        if (_speedMenuOpen)
          Positioned(
            // '배속' 알약의 세로 위치 바로 아래로 연다(탭마다 열 구성이 달라 동적 계산).
            right: 12,
            top:
                _kPillTop +
                _speedPillIndex * (_kPillH + _kPillGap) +
                _kPillH +
                8,
            child: _speedMenu(),
          ),
        // 지표 선택 메뉴.
        if (_metricMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _metricMenuOpen = false),
            ),
          ),
        if (_metricMenuOpen)
          Positioned(
            right: 12,
            top: _kPillTop + _kPillH + 8,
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
        // 저장 중 — 전체 화면 커스텀 로딩(영상은 진행률 % + 취소 버튼).
        if (_saving)
          Positioned.fill(
            child: DataLabSavingOverlay(
              label: _videoMode ? '영상 저장 중' : '이미지 저장 중',
              progress: _videoMode ? _saveProgress : null,
              onCancel: _videoMode ? _cancelSave : null,
            ),
          ),
      ],
    );
  }

  // ───────────────────────── 알약 줄 ─────────────────────────

  /// 좌상단 **세로** 알약 열(사용자 확정): 지표 · 턴 · 반경 · 배경 · (이미지 저장
  /// · 배속 · 가이드는 탭에 따라). 2D 루트에서 `영상`을 고르면 저장 버튼은 숨긴다.
  Widget _pillColumn() {
    // 저장은 2D 루트 + 맵 스타일 탭에서(둘 다 이미지/영상 지원).
    final showSave =
        _tab == DataLabRouteTab.route2d || _tab == DataLabRouteTab.map;
    final items = <Widget>[
      _togglePill(
        '지표',
        _metrics.isNotEmpty,
        () => setState(() => _metricMenuOpen = !_metricMenuOpen),
      ),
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
      // 흰 음영 조절 '배경' 버튼(맵 스타일 탭, 지도 위 JS 오버레이)은
      // 왼쪽에 뜬다 — 알약 줄이 오른쪽으로 옮겨져 더는 겹치지 않는다.
      if (showSave)
        _pill(
          _saving ? '저장 중…' : (_videoMode ? '영상 저장' : '이미지 저장'),
          _saving ? () {} : _saveImage,
          leading: _saveIcon(),
        ),
      if (_speedVisibleTab) _speedPill(),
      // 가이드는 3D·루트추적에서만.
      if (!_turnToggleVisible) _pill('가이드', _openGuide, leading: _infoIcon()),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: _kPillGap),
          items[i],
        ],
      ],
    );
  }

  /// 켜짐이 또렷한 토글 알약(턴·반경·지표). 켜지면 검정 채움 + 흰 글자.
  Widget _togglePill(String label, bool on, VoidCallback onTap) => Material(
    color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
    borderRadius: BorderRadius.circular(_kPillH / 2),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_kPillH / 2),
      child: Container(
        height: _kPillH,
        padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
        alignment: Alignment.center,
        child: Text(
          label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: _kPillFont,
            height: _kPillLineH / _kPillFont,
            color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  /// [leading]을 주면 글자 앞에 붙는다(라이브톡 `슬로프 현황`과 같은 배치).
  Widget _pill(String label, VoidCallback onTap, {Widget? leading}) => Material(
    color: SDSColor.snowliveWhite,
    borderRadius: BorderRadius.circular(_kPillH / 2),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_kPillH / 2),
      child: Container(
        height: _kPillH,
        padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              leading,
              const SizedBox(width: _kPillIconGap),
            ],
            Text(
              label,
              // 지표·턴·반경 토글과 같은 bold.
              style: SDSTextStyle.bold.copyWith(
                fontSize: _kPillFont,
                height: _kPillLineH / _kPillFont,
                color: SDSColor.gray900,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _infoIcon() => Image.asset(
    _kInfoIcon,
    width: _kPillIcon,
    height: _kPillIcon,
    color: SDSColor.gray900,
  );

  // 다운로드 아이콘(공용) — 폰트·에셋 비의존 CustomPaint라 어느 브라우저서든 보인다.
  Widget _saveIcon() =>
      const DataLabDownloadIcon(size: _kPillIcon, color: SDSColor.gray900);

  Widget _speedPill() => Material(
    color: SDSColor.snowliveWhite,
    borderRadius: BorderRadius.circular(_kPillH / 2),
    child: InkWell(
      onTap: () => setState(() => _speedMenuOpen = !_speedMenuOpen),
      borderRadius: BorderRadius.circular(_kPillH / 2),
      child: Container(
        height: _kPillH,
        padding: const EdgeInsets.symmetric(horizontal: _kPillPadH),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _speedLabel(_speed),
              style: SDSTextStyle.regular.copyWith(
                fontSize: _kPillFont,
                height: _kPillLineH / _kPillFont,
                color: SDSColor.gray900,
              ),
            ),
            const SizedBox(width: _kPillChevronGap),
            // 화살표는 검정 원 안의 흰 ∨(팝업과 같은 모양, 목업 16×16).
            Container(
              width: _kPillChevron,
              height: _kPillChevron,
              decoration: const BoxDecoration(
                color: SDSColor.gray900,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 12,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _speedMenu() => WebFilterDropdownPanel<double>(
    title: '재생 속도',
    values: kDataLabRouteSpeeds,
    labelOf: (v) => '${_speedLabel(v)} 배속',
    minWidth: 120,
    onPick: (v) => setState(() {
      _speed = v;
      _speedMenuOpen = false;
    }),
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
    message:
        'alt + 휠 = 줌인·줌아웃\n'
        'alt + 드래그 = 회전\n'
        '더블클릭 = 원위치',
    primaryLabel: '확인',
    filledPrimary: false,
  );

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
      _progressTimer =
          Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        setState(() => _saveProgress = captureVideoProgress());
      });
    }
    try {
      // 파일명 날짜·시간 = 그 라이딩 기록 시각(KST). 없으면 현재시각.
      final stamp = rideFileStamp(d.record?.rideTime);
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
}
