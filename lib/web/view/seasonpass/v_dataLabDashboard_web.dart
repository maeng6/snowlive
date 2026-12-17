import 'dart:async';
import 'dart:math' as math;

import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/view/seasonpass/datalab_demo_data_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_charts_web.dart';
import 'package:com.snowlive/web/view/seasonpass/dataLab_toggle_prefs_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_distribution_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_paymentInfo_popup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routePopup_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_datePopup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_multiRoutePopup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

/// 데이터랩 대시보드(유료 이용 중) — 피그마 194:24273 / 194:25479.
///
/// 상단 타이틀 + 필터칩(기간·스키장·슬로프), 통계 카드 5개, 내 라이딩 표,
/// 우측 하단 플로팅 배지(누르면 시즌권 상태 팝업).
///
/// 데이터·집계·필터 로직은 기존 라이트 화면에서 그대로 가져왔다 — 바뀐 건
/// 껍데기뿐이다. 차트 5종은 분포·백분위 데이터가 생길 때까지 자리만 비워둔다.
/// 모바일 대시보드 카드 높이 — 카드는 1열로 쭉 내려간다.
/// [_statCard]가 차트 위아래로 쓰는 고정분이 124다(패딩 40 + 라벨 17 +
/// 값 28 + 차트 위 여백 10 + 캡션 29) → 280이면 차트에 156이 남아
/// 세로 막대(축 라벨 22 포함)·계기판·S자가 눌리지 않는다.
const double _kMobileCardH = 284;

/// 슬로프별 TOP5(가로 막대)를 띄울 수 있는 카드는 더 높다 — 더보기 칩(32) +
/// 간격 10 + 막대 5줄(110) + 바닥 4 = 156이 차트 자리에 통째로 들어가야 해서
/// 280으로는 1~2px이 모자라 넘친다. 횟수·시간·거리가 같은 값을 쓴다.
const double _kMobileSlopeCardH = 304;
const double _kMobileCardGap = 12;

/// 웹 공통 목록 홈 모바일 상단 여백(`webHomePagePadding`)과 같은 16.
/// PC·타블렛 통계 카드 1·2행 높이. 두 행이 세로로 붙어 있어 높이가 다르면
/// 같은 자리의 차트가 서로 다른 크기로 보인다 → 한 값으로 묶는다.
/// 값은 가장 빡빡한 1행(육각형 + 값 + 캡션)이 안 눌리는 선에서 잡았다.
// 카드 제목과 큰 숫자 사이. 값 글꼴(24)이 글줄 위 여백을 품고 있어
// 숫자 사이가 실제보다 떠 보인다 — 모든 카드가 같은 값을 쓴다.
/// 카드 제목(턴 밸런스·평균 속도 탭 등) 글자 크기. 폭에 상관없이 한 값이다 —
/// 좁은 화면에서 12로 줄이면 속도 탭이 눌러볼 만큼 커 보이지 않는다.
/// 차트 안 축·눈금 글자. 접근성 하한(12)에 맞춘다 — 10은 흰색 저농도와
/// 겹쳐 다크 카드 위에서 대비가 2.7:1까지 떨어진다.
const double _kChartAxisFont = 12;

/// 턴 분포도 '좌 턴 / 우 턴' 라벨 글줄 높이(글자 12 기준)와 부채 꼭대기와의 간격.
const double _kFanSideLabelH = 16;
const double _kFanSideLabelGap = 6;

/// 그래프 아래 캡션(`스키어 전체 평균 67%` 등).
const double _kChartCaptionFont = 12;

/// '표시할 필드' 팝업 카드 폭 — 항목이 한 줄짜리라 날짜 팝업(390)보다 좁다.
const double _kFieldMenuW = 320;

/// 카드 머리줄에 서는 알약 높이 — 상위% 배지와 보기 전환 드롭다운이
/// 같은 줄에 나란히 서므로 **같은 값으로 못 박는다**(패딩으로 맞추면
/// 글줄·아이콘 크기가 달라 미세하게 어긋난다).
const double _kHeaderChipH = 27;

const double _kStatLabelFont = 14;
const double _kLabelValueGap = 1;
const double _kLabelValueGapMobile = 3;
// 턴 밸런스 카드 가운데 숫자 — 그래프 자리를 통째로 쓰는 값이라 크게 간다.
const double _kTurnBalanceBigFont = 56;
const double _kWideRowH = 300;

/// 3행(속도·턴)은 한 행에 3단이라 카드가 좁다 — 같은 300을 주면 세로로
/// 길쭉해 보여 260으로 둔다.
const double _kTurnRowH = 260;

const double _kMobileTitleTop = 16;

/// 타이틀 ↔ 탭/필터 줄 — 웹 공통 `webTitleToFilterGap` 모바일 20.
const double _kMobileTitleGap = 20;
const double _kMobileTabH = 43;
const double _kMobileFilterGap = 10;
const double _kMobileTabGap = 14;

/// 타이틀 글상자 높이 — `height: 1.0`을 걸어 글자 크기와 같게 묶는다.
/// 아래 고정 바의 기준 y가 여기서 나오므로, 타이틀 크기를 바꾸면 같이 바꾼다.
const double _kMobileTitleH = 20;

/// 상단에 고정됐을 때 헤더와 띄울 간격. 바가 자기 안에 품는다.
const double _kMobileBarPadTop = 12;
const double _kMobileBarTop =
    _kMobileTitleTop + _kMobileTitleH + _kMobileTitleGap - _kMobileBarPadTop;
const double _kMobileBarH =
    _kMobileBarPadTop + _kChipHeight + _kMobileFilterGap + _kMobileTabH;

/// 모바일 `내 라이딩` 줄 카드(목업 201:91372 Rectangle 764) · 그 아래 간격 ·
/// 날짜 카드 사이 간격 · 표의 시간 열 폭.
const double _kMobileListHeadH = 68;
const double _kMobileListHeadGap = 12;
const double _kMobileListCardGap = 12;

/// 카드 보기에서 날짜 위 여백.
const double _kMobileDateTopGap = 20;

/// 탭·보기 전환 로딩 최소 노출 시간.
const Duration _kSwitchLoadingMs = Duration(milliseconds: 400);

/// 모바일 오픈채팅 플로팅 버튼(w_web_shell.dart) 규격 — 배지를 그 위에 맞춰
/// 올리려고 같은 값을 쓴다. 저쪽이 바뀌면 여기도 같이 봐야 한다.
const double _kOpenChatSize = 64;
const double _kOpenChatRight = 10;
const double _kOpenChatBottom = 16;

/// 내 라이딩 그리드 한 열의 정의(변경버전 재이식). [text]가 셀 문자열을 뽑고,
/// [route]면 '경로 보기' 버튼을 그린다. [pinned]이면 가로 스크롤 때 왼쪽에
/// 고정된다(번호·시간·스키장·슬로프·총점). [key]는 숨김 토글 키 — null이면
/// 항상 보이고 '데이터' 필드 필터로 끌 수 없다. [strong]은 총점처럼 진하게.
class _GridCol {
  final String label;
  final String? key;
  final double width;
  final bool pinned;
  final bool route;
  final bool strong;
  final String Function(Map<String, dynamic> t)? text;
  const _GridCol(
    this.label,
    this.key,
    this.width, {
    this.pinned = false,
    this.route = false,
    this.strong = false,
    this.text,
  });
}

class DataLabDashboardView extends StatefulWidget {
  /// 비구독자 **체험(목업)** 모드 — 서버를 부르지 않고 가상 라이딩 데이터로
  /// 대시보드를 채워 "이런 서비스예요"를 보여준다. 상단에 `예시` 리본,
  /// 하단에 '라이브로그 이용하기' CTA가 붙고, 결제 동선은 [onUse]로 넘긴다.
  final bool demo;

  /// 체험 모드에서 '이용하기'를 눌렀을 때(결제 안내로 이동). demo일 때만 쓴다.
  final VoidCallback? onUse;

  /// 이용권 판별 중 **틀만** 띄우는 모드 — 서버를 부르지 않고 숫자·그래프를
  /// 0으로 둔 채 카드 틀을 그리고, 가운데에 로딩 아이콘을 겹친다. 판별이
  /// 끝나면 바깥([DataLabSeasonPassHome])이 실제/체험 대시보드로 갈아 끼우고,
  /// 그때 0에서 값으로 차오른다.
  final bool skeleton;

  const DataLabDashboardView({
    super.key,
    this.demo = false,
    this.onUse,
    this.skeleton = false,
  });

  @override
  State<DataLabDashboardView> createState() => _DataLabDashboardViewState();
}

class _DataLabDashboardViewState extends State<DataLabDashboardView> {
  final RideDetailAPI _rideApi = RideDetailAPI();
  late final SeasonPassViewModelWeb _vm = Get.find<SeasonPassViewModelWeb>();

  bool _loadingTracks = true;
  List<Map<String, dynamic>> _tracks = [];

  /// **처음** 불러오는 중인지 — 이때는 '아직 기록이 없어요' 같은 빈 안내
  /// 대신 0을 보여 준다. 새로고침·필터 변경 중에는 이미 값이 있어 false다.
  bool get _tracksPending =>
      widget.skeleton || (_loadingTracks && _tracks.isEmpty);
  bool get _statsPending => widget.skeleton || (_stats == null && _statsLoading);

  /// 슬로프·스키장 열의 **글자 폭**(기준 폰트 14). 목록을 받은 뒤 한 번 잰다.
  /// 실제 열 폭은 글자 크기에 맞춰 [_measuredColW]가 환산한다.
  double _slopeTextW = 90;
  double _resortTextW = 70;

  /// 잰 글자 폭 → 실제 열 폭. 셀 좌우 패딩과 측정 오차 여유를 더한다.
  /// 모바일은 패딩이 좁아(8) 여유까지 24를 더하면 슬로프명과 다음 열 사이가
  /// 멀어진다 → 패딩 기준으로 계산한다.
  // 측정폭(기준폰트 14) → 실제 열 폭. 셀 좌우 패딩 + 측정/폰트스케일 오차 여유.
  // 모바일은 _colW가 패딩 차이(-4)를 깎아 여유가 0이 되면 글자가 말줄임되므로
  // 넉넉히 더해 준다(슬로프·스키장명 안 잘리게).
  double _measuredColW(double textW) =>
      textW * (_cellFont / 14) + _kCellPad * 2 + (_mobile ? 14 : 4);

  /// 슬로프 열 — 모바일은 시간 열과 너무 벌어져 여유를 2로 줄인다
  /// (글자 자리 = 글자 폭 + 2, 그 뒤로 셀 여백 8 + 다음 열 여백 8).
  /// 모바일은 [_colW]가 4를 깎으므로 여기서 미리 더해 둔다.
  double get _slopeColW => _mobile
      ? _slopeTextW * (_cellFont / 14) +
            _kCellPadMobile * 2 +
            (_kCellPad - _kCellPadMobile) * 2 +
            2
      : _measuredColW(_slopeTextW);

  double get _resortColW => _measuredColW(_resortTextW);

  Worker? _authWorker;
  Worker? _messageWorker;

  // 집계 기간(기본: 로드된 라이딩의 최소~최대 날짜).
  DateTime? _sumStart;
  DateTime? _sumEnd;

  // 스키장·슬로프 필터. null = 전체.
  int? _resortFilter;
  int? _slopeFilter;

  /// 모바일 탭 — 0 대시보드 / 1 전체 라이딩 기록(목업 197:71658).
  int _mobileTab = 0;

  /// 기록 탭의 보기 — false 표(197:74580) / true 카드(201:91372).
  bool _mobileCardView = false;

  /// 탭·보기를 막 바꿔 아직 새 내용을 그리기 전. 표가 길면 한 프레임이 길어서
  /// 화면이 멈춘 것처럼 보인다 — 그동안 공통 로딩 박스를 띄운다.
  bool _switching = false;

  /// 모바일 탭 줄을 상단에 고정하려면 페이지 스크롤 위치가 필요하다.
  final ScrollController _scrollCtrl = ScrollController();

  /// 표가 좁아 가로로 스크롤될 때 그 오프셋 — 고정 헤더의 스크롤 열을 같은
  /// 만큼 밀어 본문과 정렬시키기 위해 공유한다.
  /// 가로 스크롤 컨트롤러 — **날짜 묶음마다 하나**. 하나로 묶으면 한 날짜를
  /// 밀었을 때 다른 날짜까지 같이 밀려, 보던 열을 잃는다.
  final List<ScrollController> _hCtrls = [];
  ScrollController _hCtrl(int i) {
    while (_hCtrls.length <= i) {
      _hCtrls.add(ScrollController());
    }
    return _hCtrls[i];
  }

  /// 직전 레이아웃에서 표가 가로 스크롤 분기(모바일/좁은 화면)였는지.
  /// 고정 헤더를 어느 구조로 그릴지 정한다.
  bool _tableIsHScroll = false;

  // 전체 라이딩 기록 표 — 날짜+열머리글을 스크롤 중 상단에 고정하고, 다음
  // 날짜 묶음이 올라오면 밀어내기 위한 측정용 키들.
  final GlobalKey _scrollAreaKey = GlobalKey(); // 뷰포트 상단 기준
  final GlobalKey _mobileBarKey = GlobalKey(); // 모바일 상단 바(고정 핀 아래)
  final GlobalKey _tableKey = GlobalKey(); // 표 콘텐츠 영역(좌/폭 정렬 기준)
  final List<GlobalKey> _groupKeys = [];
  GlobalKey _groupKey(int i) {
    while (_groupKeys.length <= i) {
      _groupKeys.add(GlobalKey());
    }
    return _groupKeys[i];
  }

  Timer? _switchTimer;

  // ── 분포/백분위 통계(ride-stats) ──
  // 각 카드의 '분포' 버튼을 켜면 그 카드 차트 자리에 전체유저 분포(종 모양)+내
  // 위치+상위%를 그린다. 데이터는 season/ride-stats/(_stats). 스키장 필터 연동.
  RideStats? _stats;
  bool _statsLoading = true;
  int _statsReq = 0;
  // 분포 보기가 켜진 카드 키들(비면 전부 4.6.33 기본 차트).
  final Set<String> _distOn = {};
  // 속도 카드 탭: 0 평균 / 1 최고.
  int _speedTab = 0;
  // 슬로프 횟수 카드 보기: 0 요일별 / 1 슬로프별(TOP5).
  int _countMode = 0;
  // 라이딩 시간 카드 보기: 0 시간대별 / 1 슬로프별(TOP5).
  int _timeMode = 0;
  // 턴 평균 반경 카드에 띄울 그래프: 0 턴 평균 반경(S자) / 1 턴 밸런스(부채).
  int _turnMode = 0;

  /// 숨긴 그리드 필드(데이터 키 집합). '데이터' 알약필터로 토글, 기기에 저장.
  final Set<String> _hiddenFields = {};
  static const String _kHiddenFieldsPref = 'dataLab_hiddenFields';

  @override
  void initState() {
    super.initState();
    // 체험(목업) 모드: 그리드·경로·통계를 로컬 데이터로 공급하는 훅을 켠다
    // (여기서 여는 단일/여러 경로 팝업·모바일 전체화면 경로도 같이 먹는다).
    if (widget.demo) DataLabDemo.activate();
    _precacheViewIcons();
    _loadToggles();
    if (widget.skeleton) return; // 틀만 — 서버 호출·구독 없음.
    _loadTracks();
    _messageWorker = ever<String?>(_vm.message, (m) {
      if (m == null || m.isEmpty || !mounted) return;
      showWebToast(context, m);
      _vm.message.value = null;
    });
    if (Get.isRegistered<AuthCheckViewModelWeb>()) {
      _authWorker = ever(
        Get.find<AuthCheckViewModelWeb>().statusRx,
        (_) => _loadTracks(),
      );
    }
  }

  /// 보기 전환 아이콘(SVG)을 미리 읽어 둔다 — 처음 쓰는 순간 파일을 읽고
  /// 파싱하느라 한 박자 늦게 뜬다(탭을 옮길 때마다 눈에 띈다).
  void _precacheViewIcons() {
    for (final a in const [
      'icon_datalab_view_list',
      'icon_datalab_view_card',
    ]) {
      final loader = SvgAssetLoader('assets/imgs/icons/$a.svg');
      svg.cache.putIfAbsent(
        loader.cacheKey(null),
        () => loader.loadBytes(null),
      );
    }
  }

  @override
  void dispose() {
    if (widget.demo) DataLabDemo.deactivate();
    _authWorker?.dispose();
    _messageWorker?.dispose();
    _switchTimer?.cancel();
    _scrollCtrl.dispose();
    for (final c in _hCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadTracks() async {
    // 체험(목업) 모드: 서버를 부르지 않고 가상 라이딩으로 채운다.
    if (widget.demo) {
      _tracks = _demoTracks();
      _tracks.sort((a, b) => _when(b).compareTo(_when(a)));
      final dates = _tracks
          .map((t) => DateTime.tryParse(_datePart(_when(t))))
          .whereType<DateTime>()
          .toList();
      if (dates.isNotEmpty) {
        dates.sort();
        _sumStart ??= dates.first;
        _sumEnd ??= dates.last;
      }
      _measureSlopeColumn();
      if (mounted) setState(() => _loadingTracks = false);
      _loadStats();
      return;
    }
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) {
      if (mounted) setState(() => _loadingTracks = false);
      return;
    }
    final res = await _rideApi.fetchRideList(userId: userId);
    if (!mounted) return;
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      _tracks = (res.data['tracks'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      // 실제 라이딩 시각(pass_time) 기준 최신순. created_at은 DB 적재 시각이라
      // 더미는 전부 같은 값이 될 수 있어 날짜 구분이 안 된다.
      _tracks.sort((a, b) => _when(b).compareTo(_when(a)));
      final dates = _tracks
          .map((t) => DateTime.tryParse(_datePart(_when(t))))
          .whereType<DateTime>()
          .toList();
      if (dates.isNotEmpty) {
        dates.sort();
        _sumStart ??= dates.first;
        _sumEnd ??= dates.last;
      }
      _measureSlopeColumn();
    }
    setState(() => _loadingTracks = false);
    _loadStats(); // 분포/백분위 통계(ride-stats)도 같이 불러온다.
  }

  /// 당겨서 새로고침 — 구독상태·라이딩 목록·통계를 다시 불러온다(앱 웹뷰용).
  Future<void> _refresh() async {
    _vm.refreshAll();
    await _loadTracks(); // _loadTracks 끝에서 _loadStats도 호출된다.
  }

  /// 분포/백분위 통계 로드(스키장 필터 _resortFilter 기준). 요청 경합 가드.
  Future<void> _loadStats() async {
    // 체험(목업) 모드: 가상 분포/백분위 통계.
    if (widget.demo) {
      if (mounted) {
        setState(() {
          _stats = RideStats.fromJson(_demoStats());
          _statsLoading = false;
        });
      }
      return;
    }
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) {
      if (mounted) setState(() => _statsLoading = false);
      return;
    }
    final req = ++_statsReq;
    if (mounted) setState(() => _statsLoading = true);
    final res = await _rideApi.fetchRideStats(
      userId: userId,
      resortId: _resortFilter,
    );
    if (!mounted || req != _statsReq) return;
    setState(() {
      if (res.success && res.data is Map) {
        _stats = RideStats.fromJson(Map<String, dynamic>.from(res.data));
      }
      _statsLoading = false;
    });
  }

  // ───────────────────────── 체험(목업) 데이터 ─────────────────────────

  /// 비구독자 체험(목업) 데이터는 [DataLabDemo]가 단일 원천으로 관리한다.
  /// (그리드·단일경로·여러경로·통계 전부 RideDetailAPI 훅으로 공급 — 모바일
  /// 전체화면 경로까지 같은 데이터가 나온다.)
  List<Map<String, dynamic>> _demoTracks() => DataLabDemo.tracks();

  Map<String, dynamic> _demoStats() => DataLabDemo.stats();

  /// 지표 분포(RideDist) → 카드 키로 조회. 분포 버튼이 켜진 카드가 쓴다.
  RideDist? _distFor(String key) {
    final s = _stats;
    if (s == null) return null;
    switch (key) {
      case 'count':
        return s.slopeCount;
      case 'time':
        return s.rideTime;
      case 'dist':
        return s.rideDistance;
      case 'avg':
        return s.avgSpeed;
      case 'max':
        return s.maxSpeed;
      case 'score':
        return s.score;
      case 'turnBalance':
        return s.turnBalance;
    }
    return null;
  }

  static const Map<String, Color> _distColors = {
    'count': Color(0xFF3D83ED),
    'time': Color(0xFF8B5CF6),
    'dist': Color(0xFF10B981),
    'avg': Color(0xFF38BDF8),
    'max': Color(0xFFF59E0B),
    'score': Color(0xFFFB7185),
    'turnBalance': Color(0xFFEC4899),
  };

  void _toggleDist(String key) => setState(() {
    if (!_distOn.remove(key)) _distOn.add(key);
  });

  /// 저장해 둔 숨김 필드를 불러온다(한 번 끄면 기억).
  Future<void> _loadToggles() async {
    final saved = await DataLabTogglePrefs.getStringList(_kHiddenFieldsPref);
    if (saved.isEmpty || !mounted) return;
    setState(() {
      _hiddenFields
        ..clear()
        ..addAll(saved);
    });
  }

  /// 숨김 필드를 기기에 저장한다.
  Future<void> _persistToggles() => DataLabTogglePrefs.setStringList(
    _kHiddenFieldsPref,
    _hiddenFields.toList(),
  );

  /// 카드 머리줄의 '분포' 토글 버튼 — 켜지면 그 카드 차트가 전체유저 분포로 바뀐다.
  Widget _distToggleBtn(String key) {
    final on = _distOn.contains(key);
    final c = _distColors[key] ?? SDSColor.snowliveBlue;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleDist(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: on
              ? c.withOpacity(0.9)
              : SDSColor.snowliveBlack.withOpacity(0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: on ? c : SDSColor.snowliveBlack.withOpacity(0.15),
            width: 1,
          ),
        ),
        child: Text(
          '분포',
          style: SDSTextStyle.bold.copyWith(
            fontSize: _kChartCaptionFont,
            height: 1.0,
            color: on
                ? SDSColor.snowliveWhite
                : SDSColor.gray900.withOpacity(0.6),
          ),
        ),
      ),
    );
  }

  /// 전체유저 분포(히스토그램)는 숨기고 **상위 X%만** 알약으로 표기한다
  /// (횟수·거리·시간 — 앱 사용량 분포가 그대로 노출되는 걸 막는 A안).
  /// 백분위는 집계 수치라 개별 유저 데이터가 드러나지 않는다.
  Widget _topPctChip(String key) {
    final c = _distColors[key] ?? SDSColor.snowliveBlue;
    final d = _distFor(key);
    if (d == null || d.topPct == null) return const SizedBox.shrink();
    return Container(
      height: _kHeaderChipH,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withOpacity(0.5), width: 1),
      ),
      child: Text(
        topPctLabel(d.topPct),
        style: SDSTextStyle.bold.copyWith(
          fontSize: _kChartCaptionFont,
          height: 1.0,
          color: c.withOpacity(0.95),
        ),
      ),
    );
  }

  /// 분포 뷰 공용 — 종 모양 분포 + 내 위치 + 상위%. 데이터 없으면 안내.
  Widget _distView(String key) {
    final d = _distFor(key);
    final c = _distColors[key] ?? SDSColor.snowliveBlue;
    if (_statsLoading && d == null) {
      return Center(child: Text('불러오는 중…', style: _axisLabelStyle));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: (d == null)
              ? Center(child: Text('비교 데이터가 아직 없어요.', style: _axisLabelStyle))
              : DataLabDistChart(
                  dist: d,
                  barColor: c,
                  axisFmt: (v) => _distAxisFmt(key, v),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          d == null ? '' : topPctLabel(d.topPct),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 12,
            color: c.withOpacity(0.95),
          ),
        ),
      ],
    );
  }

  /// 열 폭은 위 기준 이름으로 잡되, 혹시 그보다 긴 이름이 기록에 들어오면
  /// 그쪽에 맞춘다(잘리지 않게).
  /// 글자가 잘리지 않게 **실제 들어온 값 중 가장 긴 것**에 맞춰 열 폭을 잰다.
  /// 상수 목록에 기대지 않는다 — 새 슬로프·스키장이 생겨도 알아서 맞는다.
  /// 기준 폰트 14로 재고 실제 글자 크기 비율로 환산한다([_measuredColW]).
  void _measureSlopeColumn() {
    final body = SDSTextStyle.regular.copyWith(fontSize: 14);
    var w = _textWidth('슬로프', body);
    for (final t in _tracks) {
      final tw = _textWidth('${t['slope'] ?? ''}', body);
      if (tw > w) w = tw;
    }
    _slopeTextW = w;

    var rw = _textWidth('스키장', body);
    for (final t in _tracks) {
      final tw = _textWidth('${t['resort_name'] ?? ''}', body);
      if (tw > rw) rw = tw;
    }
    _resortTextW = rw;
  }

  double _textWidth(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  // ───────────────────────── 필터·집계 ─────────────────────────

  List<Map<String, dynamic>> get _filteredTracks => _tracks.where((r) {
    if (_resortFilter != null &&
        (r['resort_id'] as num?)?.toInt() != _resortFilter)
      return false;
    if (_slopeFilter != null &&
        (r['slope_id'] as num?)?.toInt() != _slopeFilter)
      return false;
    final day = DateTime.tryParse(_datePart(_when(r)));
    if (day == null) return false;
    if (_sumStart != null && day.isBefore(_sumStart!)) return false;
    if (_sumEnd != null && day.isAfter(_sumEnd!)) return false;
    return true;
  }).toList();

  /// 기간·필터가 적용된 라이딩의 합계. 기존 라이트 화면과 같은 계산이다.
  Map<String, dynamic> get _summary {
    int count = 0, spdN = 0;
    double dur = 0, dist = 0, spdSum = 0, scoreSum = 0, maxSpd = 0;
    for (final t in _filteredTracks) {
      count++;
      dur += (t['duration_s'] as num?)?.toDouble() ?? 0;
      dist += (t['distance'] as num?)?.toDouble() ?? 0;
      final av = (t['avg_speed'] as num?)?.toDouble() ?? 0;
      if (av > 0) {
        spdSum += av;
        spdN++;
      }
      final mx = (t['max_speed'] as num?)?.toDouble() ?? 0;
      if (mx > maxSpd) maxSpd = mx;
      scoreSum += (t['score'] as num?)?.toDouble() ?? 0;
    }
    return {
      'count': count,
      'dur': dur,
      'dist': dist,
      'avg': spdN > 0 ? spdSum / spdN : 0.0,
      'max': maxSpd,
      'score': scoreSum,
    };
  }

  /// 필터(날짜·스키장·슬로프)에 걸린 라이딩들의 특정 필드 평균(>0만).
  /// 턴 밸런스·턴 반경 같은 카드 값을 상단 필터에 맞춰 바뀌게 쓴다.
  double? _avgField(String key) {
    double sum = 0;
    int n = 0;
    for (final t in _filteredTracks) {
      final v = (t[key] as num?)?.toDouble();
      if (v != null && v > 0) {
        sum += v;
        n++;
      }
    }
    return n > 0 ? sum / n : null;
  }

  /// 선택 기간의 모든 날짜(과거 → 최신). 기록이 없는 날도 자리를 차지한다.
  List<DateTime> get _days {
    var s = _sumStart, e = _sumEnd;
    // 전체 기간 — 축을 비우면 차트가 통째로 사라진다 → 불러온 기록의 처음~마지막 날.
    if (s == null || e == null) {
      final days = <DateTime>[
        for (final t in _filteredTracks)
          if (DateTime.tryParse(_datePart(_when(t))) != null)
            DateTime.parse(_datePart(_when(t))),
      ]..sort();
      if (days.isEmpty) return const [];
      s ??= days.first;
      e ??= days.last;
    }
    final out = <DateTime>[];
    for (var d = s; !d.isAfter(e); d = d.add(const Duration(days: 1))) {
      out.add(d);
    }
    return out;
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// 날짜별 합계(과거 → 최신).
  List<double> _series(double Function(Map<String, dynamic> t) pick) {
    final byDay = <String, double>{};
    for (final t in _filteredTracks) {
      final k = _datePart(_when(t));
      byDay[k] = (byDay[k] ?? 0) + pick(t);
    }
    return [for (final d in _days) byDay[_dayKey(d)] ?? 0];
  }

  /// 누적 시리즈(거리 라인용).
  List<double> _cumulative(List<double> xs) {
    var acc = 0.0;
    return [for (final v in xs) acc += v];
  }

  /// 요일별 라벨(월→일).
  static const List<String> _weekdayLabels = [
    '월',
    '화',
    '수',
    '목',
    '금',
    '토',
    '일',
  ];

  /// 요일별 횟수(월→일, 7칸). 날짜축이 아니라 요일축이라 주말만 타는 사람도
  /// 토·일이 높게 '프로필'로 보이고 중간이 비지 않는다 — '무슨 요일에 타나'.
  List<double> _countByWeekday() {
    final out = List<double>.filled(7, 0);
    for (final t in _filteredTracks) {
      final dt = DateTime.tryParse(_datePart(_when(t)));
      if (dt == null) continue;
      out[dt.weekday - 1] += 1; // DateTime.weekday: 월=1 … 일=7
    }
    return out;
  }

  /// 시간대 x축 라벨 — 00시부터 24시까지 6시간 간격 눈금(24칸 막대 위치에 맞춤).
  static const List<String> _hourAxisLabels = [
    '00시',
    '06시',
    '12시',
    '18시',
    '24시',
  ];

  /// 시간대별(0~23시) 라이딩 시간(초) — '하루 중 몇 시에 타나'. 24칸 히스토그램이라
  /// 탄 시간대가 그 위치에 뭉쳐 보이고, 라이딩 횟수(요일축)와 모양이 겹치지 않는다.
  List<double> _durByHour() {
    final out = List<double>.filled(24, 0);
    for (final t in _filteredTracks) {
      final hm = _hm(_when(t)); // "HH:MM" 또는 "-"
      final hour = int.tryParse(hm.split(':').first);
      if (hour == null || hour < 0 || hour > 23) continue;
      out[hour] += (t['duration_s'] as num?)?.toDouble() ?? 0;
    }
    return out;
  }

  String get _rangeStartLabel => _days.isEmpty ? '' : _ymdShort(_days.first);
  String get _rangeEndLabel => _days.isEmpty ? '' : _ymdShort(_days.last);

  String _ymdShort(DateTime d) =>
      '${d.year % 100}.${d.month.toString().padLeft(2, '0')}.'
      '${d.day.toString().padLeft(2, '0')}';

  /// 날짜(yyyy-MM-dd)별 묶음. 최신 날짜부터.
  List<MapEntry<String, List<Map<String, dynamic>>>> get _byDate {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final t in _filteredTracks) {
      map.putIfAbsent(_datePart(_when(t)), () => []).add(t);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    // 번호(_seq): 날짜 묶음마다 시간이 가장 이른 라이딩이 1번(표시 정렬과 무관).
    for (final list in map.values) {
      final byTime = [...list]..sort((a, b) => _when(a).compareTo(_when(b)));
      for (var i = 0; i < byTime.length; i++) {
        byTime[i]['_seq'] = i + 1;
      }
    }
    return [for (final k in keys) MapEntry(k, map[k]!)];
  }

  // ───────────────────────── 빌드 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => widget.demo
          // 체험(샘플) 페이지: 맨 위에 화면 끝까지 꽉 찬 파란 안내 띠 + 그 아래 대시보드.
          ? Column(
              children: [
                _demoBanner(),
                Expanded(child: _page(c.maxWidth)),
              ],
            )
          : _page(c.maxWidth),
    );
  }

  /// 필터칩 + 배지 묶음은 **카드(블록) 우측 끝**에 정렬한다.
  /// 블록(최대 1280)이 가운데 서므로 블록 바깥 여백은 `(avail - 블록)/2`이고,
  /// 창이 좁아지면 그 값이 페이지 여백(PC 40 / 타블렛 20)으로 수렴한다 → 어느 폭에서든
  /// 배지 오른쪽이 카드 오른쪽과 같은 선에 선다.
  /// 타블렛/모바일 레이아웃 — 웹 공통 브레이크포인트(1024)를 그대로 쓴다.
  bool get _tablet => !context.isDesktop;

  /// 모바일(≤768)은 구조가 다르다 — 통계 카드 1열 + 표가 별도 탭.
  bool get _mobile => context.screenType == WebScreenType.mobile;

  /// 좌우 여백 — 웹 공통 목록 홈 값(PC 40 / 타블렛 20 / 모바일 16).
  double get _pagePad => webHomePagePadding(context).left;

  /// 위쪽 타이틀 바(타이틀·필터칩·배지)의 좌우 여백 — 아래 카드와 같은 선.
  /// 페이지 여백([_pagePad]: PC 40 / 타블렛 20)을 빼고 블록 최대폭으로 자른
  /// 나머지의 절반이다. 타블렛에 PC 값(40)을 쓰면 카드(20)보다 안쪽에 섰다.
  double _blockSideGap(double avail) {
    final blockW = (avail - _pagePad * 2).clamp(
      0.0,
      DataLabStyle.dashboardWidth,
    );
    return (avail - blockW) / 2;
  }

  Widget _page(double avail) {
    return Container(
      key: _scrollAreaKey,
      // 콘텐츠가 뷰포트보다 짧을 때를 위한 바탕(그라데이션 시작색).
      color: SDSColor.gray900,
      child: Stack(
        children: [
          RefreshIndicator(
            // 당겨서 새로고침(앱 인앱 웹뷰). 콘텐츠가 짧아도 당길 수 있게
            // AlwaysScrollable로 둔다.
            onRefresh: _refresh,
            color: SDSColor.snowliveWhite,
            backgroundColor: DataLabStyle.cardBg,
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              // 그라데이션은 **페이지 전체 높이** 기준이다(목업도 스크롤을 내릴수록
              // 밝아진다) → 뷰포트가 아니라 스크롤 콘텐츠에 입힌다.
              child: Container(
                decoration: const BoxDecoration(
                  gradient: DataLabStyle.pageGradient,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: _pagePad),
                  child: DataLabStyle.block(
                    width: DataLabStyle.dashboardWidth,
                    child: _mobile ? _mobileBody() : _wideBody(),
                  ),
                ),
              ),
            ),
          ),
          // 전체 라이딩 기록 표: 날짜+열머리글을 스크롤 중 상단에 고정(sticky).
          _stickyGroupHeader(),
          ..._floatingControls(avail),
          // 체험(목업) 모드의 이용 안내는 맨 위 파란 띠([_demoBanner])가 맡는다 —
          // 하단 '라이브로그 이용하기' CTA는 띠와 겹쳐 뺐다.
          // 탭·보기 전환, 기간·스키장·슬로프 변경 중 — 내용을 치우지 않고 **위에
          // 겹쳐서** 공통 로딩을 띄운다(치우면 높이가 줄었다 늘며 스크롤이 튄다).
          if (_switching)
            const Positioned.fill(
              child: IgnorePointer(child: Center(child: DataLabLoadingBox())),
            ),
          // 이용권 판별 중 — 틀 위에 로딩 아이콘만 겹친다(조작은 막는다).
          if (widget.skeleton)
            const Positioned.fill(
              child: AbsorbPointer(child: Center(child: DataLabLoadingBox())),
            ),
        ],
      ),
    );
  }

  /// 체험(샘플) 안내 띠 — 화면 양 끝까지 스노우라이브 블루, 높이 60. 안내 문구와 흰 버튼
  /// ('라이브로그 시즌권 이용하기')을 16 간격으로 가운데 정렬. 버튼은 [widget.onUse](결제 화면).
  /// 휴대폰은 폭이 모자라 문구가 두 줄로 내려가므로 높이는 최소 60으로 늘어난다.
  Widget _demoBanner() {
    final m = _mobile;
    final text = Text(
      '현재 보시는 라이브로그 데이터는 샘플 데이터에요! '
      '자세한 라이딩 기록 데이터를 보시려면 라이브로그 시즌권을 구매해 이용해보세요!',
      textAlign: m ? TextAlign.left : TextAlign.center,
      style: SDSTextStyle.bold.copyWith(
        fontSize: m ? 12 : 14,
        height: m ? 16 / 12 : 18 / 14,
        color: SDSColor.snowliveWhite,
      ),
    );
    final button = Material(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(5),
      child: InkWell(
        onTap: widget.onUse,
        borderRadius: BorderRadius.circular(5),
        hoverColor: DataLabStyle.hoverScrim,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: m ? 10 : 14, vertical: m ? 8 : 9),
          child: Text(
            '라이브로그 시즌권 이용하기',
            style: SDSTextStyle.bold.copyWith(
              fontSize: m ? 12 : 14,
              height: m ? 16 / 12 : 18 / 14,
              color: SDSColor.gray900,
            ),
          ),
        ),
      ),
    );
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 60),
      color: SDSColor.snowliveBlue,
      padding: EdgeInsets.symmetric(horizontal: _pagePad, vertical: 10),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 넓은 화면은 문구 폭만큼, 휴대폰은 남는 폭을 다 써서 줄바꿈.
          if (m) Expanded(child: text) else Flexible(child: text),
          const SizedBox(width: 16),
          button,
        ],
      ),
    );
  }

  /// 표의 날짜 머리글 + 열 머리글을 스크롤 중 상단에 **고정**하고, 다음 날짜
  /// 묶음이 올라오면 위로 밀어낸다(iOS 섹션 헤더식). 좁은 화면(가로 스크롤)
  /// 에서도 고정 열은 그대로 두고 스크롤 열만 가로 오프셋만큼 밀어 본문과
  /// 정렬시킨다.
  Widget _stickyGroupHeader() {
    // 컨트롤러를 미리 만들어 둬야 첫 프레임부터 가로 스크롤을 따라간다.
    if (_byDate.isNotEmpty) _hCtrl(_byDate.length - 1);
    return AnimatedBuilder(
      // 세로 스크롤(고정 위치)뿐 아니라 가로 스크롤(열 정렬)에도 다시 그린다.
      // 묶음마다 컨트롤러가 달라 전부 듣는다.
      animation: Listenable.merge([_scrollCtrl, ..._hCtrls]),
      builder: (context, _) {
        final vb =
            _scrollAreaKey.currentContext?.findRenderObject() as RenderBox?;
        final tb = _tableKey.currentContext?.findRenderObject() as RenderBox?;
        if (vb == null || tb == null || !vb.attached || !tb.attached) {
          return const SizedBox.shrink();
        }
        final vbTop = vb.localToGlobal(Offset.zero);
        final tOrigin = tb.localToGlobal(Offset.zero);
        // 표 좌/폭/상단(뷰포트 기준) — 행과 똑같이 정렬된다.
        final tLeft = tOrigin.dx - vbTop.dx;
        final tTop = tOrigin.dy - vbTop.dy;
        final tWidth = tb.size.width;

        // 고정선(핀 Y) — 모바일은 상단 고정 바 바로 아래, 그 외는 뷰포트 상단.
        // 바와 똑같은 식으로 계산해(측정 타이밍에 의존하지 않음) 항상 정확히
        // 바 밑에 붙게 한다.
        double pinTop = 0;
        if (_mobile) {
          final offset = _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;
          pinTop = math.max(0.0, _kMobileBarTop - offset) + _kMobileBarH;
        } else {
          // PC·타블렛은 상단 고정 바 바로 아래에서 표 머리글을 고정한다.
          pinTop = _kPcTopBarH;
        }

        // 각 날짜 묶음 머리글의 Y(뷰포트 기준) — 표 상단에서 위 묶음들의
        // 고정 높이(날짜줄+열머리글+행들+묶음간격)를 누적해 **계산**한다.
        // GlobalKey 측정에 의존하지 않아 모바일/좁은 화면에서도 안정적이다.
        final groups = _byDate;
        double? groupTop(int i) {
          if (i < 0 || i >= groups.length) return null;
          var y = tTop;
          for (var j = 0; j < i; j++) {
            final rows = groups[j].value.length;
            y += _kDateHeadH + _rowH + rows * _rowH + _kGroupGap;
          }
          return y;
        }

        // 현재 고정할 묶음 = 머리글이 핀선 위로 올라간 마지막 묶음.
        final n = _byDate.length;
        int active = -1;
        for (var i = 0; i < n; i++) {
          final t = groupTop(i);
          if (t == null) continue;
          if (t <= pinTop + 0.5) {
            active = i;
          } else {
            break;
          }
        }
        if (active < 0) return const SizedBox.shrink();

        // 날짜줄 + 열머리글 + 고정될 때만 주는 윗여백.
        final headerH = _kPinTopPad + _kDateHeadH + _rowH;
        // 다음 묶음이 올라오면 밀어낸다.
        double push = 0;
        final nextTop = groupTop(active + 1);
        if (nextTop != null) {
          // 다음 묶음이 올라올 때가 아니라, **이 묶음의 마지막 행 윗선**이
          // 머리글 밑단에 닿는 순간부터 밀어 올린다(머리글이 마지막 행을
          // 덮은 채로 버티지 않게).
          final lastRowTop = nextTop - _kGroupGap - _rowH;
          if (lastRowTop < pinTop + headerH) {
            push = (pinTop + headerH) - lastRowTop;
          }
        }

        // 헤더(날짜줄 + 열머리글). 넓은 화면은 한 줄로, 좁은 화면은 고정 열 +
        // 가로 스크롤 열(본문과 같은 오프셋으로 민다)로 나눠 그린다.
        final Widget headerBody;
        if (!_tableIsHScroll) {
          headerBody = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [_dateHead(_byDate[active].key), _tableHeader()],
          );
        } else {
          final full = math.max(tWidth, _tableMinW);
          final ac = _hCtrl(active);
          final hOffset = ac.hasClients ? ac.offset : 0.0;
          // 본문과 같은 규칙으로 번호 열을 접는다.
          final hFold = _foldT(hOffset);
          final hStickyW = _stickyW(hFold);
          headerBody = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _dateHead(_byDate[active].key),
              SizedBox(
                height: _rowH,
                child: Stack(
                  children: [
                    // 가로 스크롤 열 머리글 — 본문 가로 오프셋만큼 왼쪽으로 민다.
                    Padding(
                      padding: EdgeInsets.only(left: hStickyW),
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: 0,
                          maxWidth: double.infinity,
                          child: Transform.translate(
                            offset: Offset(-hOffset, 0),
                            child: SizedBox(
                              width: full - _stickyContentW,
                              // 본문 줄과 같은 끝 여백(행 바깥).
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: _tableInset.right,
                                ),
                                child: _tableHeader(skipSticky: true),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 왼쪽 고정 열 머리글(번호~총점).
                    SizedBox(
                      width: hStickyW + _kStickyFadeW,
                      child: _stickyCell(
                        header: true,
                        fade: (hOffset / _kStickyFadeW).clamp(0.0, 1.0),
                        fold: hFold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        return Positioned(
          left: tLeft,
          width: tWidth,
          top: pinTop - push,
          // 윗여백은 바탕 안쪽에 둔다 — 핀 위치를 내리면 바와 머리글 사이가
          // 뚫려 그 틈으로 표가 비친다.
          child: ColoredBox(
            color: DataLabStyle.cardBg,
            child: Padding(
              padding: const EdgeInsets.only(top: _kPinTopPad),
              child: headerBody,
            ),
          ),
        );
      },
    );
  }

  /// PC·타블렛 — 한 화면에 통계 2행 + 표.
  Widget _wideBody() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // PC는 상단 고정 바(_kPcTopBarH)만큼 비운다(바가 콘텐츠를 덮지 않게).
      // 타블렛은 상단 바가 없어 공통 여백(20)을 쓴다.
      SizedBox(height: _titleTop),
      // 타이틀은 상단 바에 띄워 고정하므로 여기서는 자리만 지킨다.
      Opacity(opacity: 0, child: _header()),
      const SizedBox(height: 49),
      _statRow1(),
      const SizedBox(height: 15),
      _statRow2(),
      const SizedBox(height: 15),
      _statRow3(),
      const SizedBox(height: 48),
      _ridingCard(),
      SizedBox(height: _tablet ? 34 : 40),
      _paymentInfoButton(),
      // 페이지 끝 여백 — 버튼이 화면 밑단에 붙어 보이지 않게.
      const SizedBox(height: 100),
    ],
  );

  /// 모바일 — 목업(197:71658) 기준. 타이틀 아래 탭 줄이 상단에 고정되고,
  /// 대시보드 탭은 통계 카드 1열, 기록 탭은 표만 보여준다.
  Widget _mobileBody() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // 타이틀 글상자 높이를 못 박아야 상단 고정 바의 natural y가 정확해진다.
      const SizedBox(height: _kMobileTitleTop),
      SizedBox(height: _kMobileTitleH, child: _header()),
      // 바가 자기 위쪽 여백(_kMobileBarPadTop)을 품고 있어 그만큼 뺀다 —
      // 쉬는 자리에서는 목업과 같은 18이 된다.
      const SizedBox(height: _kMobileTitleGap - _kMobileBarPadTop),
      // 상단 바(필터+탭)는 **스크롤뷰 밖**에서 그린다 — 안에 두면 뒤따르는
      // 카드가 위에 덮여 고정됐을 때 가려진다. 여기선 자리만 비운다.
      const SizedBox(height: _kMobileBarH),
      const SizedBox(height: _kMobileTabGap),
      if (_mobileTab == 0) _statColumnMobile() else _ridingCard(),
      const SizedBox(height: 34),
      _paymentInfoButton(),
      // 하단 safe area만큼 더 비워 마지막 내용이 홈 인디케이터에 걸리지 않게.
      SizedBox(height: 100 + MediaQuery.of(context).padding.bottom),
    ],
  );

  /// 스크롤을 내리면 상단 0에 멈춰 떠 있는 바. 스크롤뷰 바깥(Stack 위)이라
  /// 카드에 가리지 않는다.
  Widget _mobileStickyBar() => AnimatedBuilder(
    animation: _scrollCtrl,
    builder: (context, child) {
      final offset = _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;
      // 위쪽은 막지 않는다 — 맨 위에서 아래로 당기면(overscroll) offset이
      // 음수가 되는데, 여기서 50으로 묶으면 콘텐츠만 내려가고 바는 멈춰 있어
      // 타이틀이 바 밑으로 파고든다. 바도 같이 내려가야 자연스럽다.
      final top = math.max(0.0, _kMobileBarTop - offset);
      return Positioned(left: 0, right: 0, top: top, child: child!);
    },
    child: _mobileTopBar(),
  );

  /// 모바일 상단 바 — 필터 칩 줄 + 탭 줄. 상단에 고정될 때 뒤 카드가 비치지
  /// 않게 바탕을 깐다(페이지 그라데이션이 gray900 → #1A1A1A로 아주 얕아서
  /// 시작색 한 가지로 덮어도 티가 안 난다).
  Widget _mobileTopBar() => Column(
    key: _mobileBarKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        color: DataLabStyle.barBg,
        // 위쪽 여백을 바가 품는다 — 상단에 고정됐을 때 헤더에 딱 붙지 않게
        // 하면서, 그 틈으로 카드가 비치지 않도록 바탕까지 같이 덮는다.
        // 좌우 여백은 여기서 준다 — 바탕과 밑단 선은 화면 끝까지 가야 한다.
        padding: EdgeInsets.only(
          top: _kMobileBarPadTop,
          left: _pagePad,
          right: _pagePad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _kChipHeight,
              // 칩 3개(날짜·필터·데이터)가 좁은 폰에서 한 줄에 다 안 들어가면
              // 가로로 밀어 볼 수 있게 한다(넘침 방지).
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: Row(
                  children: [
                    _dateChip(),
                    const SizedBox(width: 6),
                    _mobileAllFilterChip(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: _kMobileFilterGap),
            _mobileTabs(),
          ],
        ),
      ),
      // 바 밑단 선 — PC 상단 바와 같은 방식이다(그라데이션으로 흐리면
      // 고정됐을 때 경계가 모호해진다). 맨 위에서는 선이 없다가 바가
      // 상단에 붙는 동안 짙어진다. 탭을 가로채면 안 되므로 IgnorePointer.
      IgnorePointer(
        child: AnimatedBuilder(
          animation: _scrollCtrl,
          builder: (context, _) {
            final offset = _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;
            final lineOp = (offset / _kMobileBarTop).clamp(0.0, 1.0);
            return Container(
              height: 1,
              color: SDSColor.snowliveWhite.withOpacity(0.08 * lineOp),
            );
          },
        ),
      ),
    ],
  );

  /// 모바일 필터 시트(목업 204:94631) — 스키장·슬로프를 한 번에 고른다.
  /// (목업의 `시즌`은 PC에서 빼기로 해 여기도 없다.)
  ///
  /// PC·타블렛 칩은 고르는 즉시 반영하지만 여기는 **적용을 눌러야** 반영한다 —
  /// 시트가 화면을 덮어 즉시 반영해도 결과가 안 보이고, 두 값을 같이 바꾸는 게
  /// 보통이라 한 번에 적용하는 게 맞다(날짜 시트도 확인 버튼 방식이다).
  Future<void> _openMobileFilterSheet() async {
    var resort = _resortFilter;
    var slope = _slopeFilter;

    Map<int?, String> resortItems() {
      final items = <int?, String>{null: '전체 스키장'};
      for (final t in _tracks) {
        final id = (t['resort_id'] as num?)?.toInt();
        if (id != null) items[id] = '${t['resort_name'] ?? id}';
      }
      return items;
    }

    Map<int?, String> slopeItems() {
      final items = <int?, String>{null: '전체 슬로프'};
      for (final t in _tracks) {
        if (resort != null && (t['resort_id'] as num?)?.toInt() != resort) {
          continue;
        }
        final id = (t['slope_id'] as num?)?.toInt();
        if (id != null) items[id] = '${t['slope'] ?? id}';
      }
      return items;
    }

    final applied = await showWebOverlayModal<bool>(
      context: context,
      alignment: Alignment.bottomCenter,
      // 라이브톡 `게시글 올리기` 시트와 같은 규격 — 전체폭 + 위만 라운드다.
      // (중고거래 필터가 쓰는 '떠 있는 카드'는 값 하나 고르는 단순 목록용이고,
      //  입력이 들어가는 폼 성격 시트는 이쪽을 쓴다.)
      padding: EdgeInsets.zero,
      builder: (ctx, close) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> pick({
            required Map<int?, String> items,
            required int? value,
            required String title,
            required ValueChanged<int?> onPick,
          }) async {
            final keys = items.keys.toList();
            final picked = await showWebFilterSheet<int?>(
              context: ctx,
              values: keys,
              labelOf: (v) => items[v] ?? '',
              title: title,
            );
            // 배경 탭으로 닫으면 null — '전체'(null)와 구분이 안 돼서
            // 목록에 null이 들어있는 경우만 선택으로 친다.
            if (picked != null || keys.contains(null)) {
              setSheet(() => onPick(picked));
            }
          }

          return Material(
            type: MaterialType.transparency,
            // 흰 바탕은 바닥(홈 인디케이터 영역)까지 채우고, 내용만 하단 safe
            // area만큼 올린다 — SafeArea로 감싸면 흰 바탕까지 같이 잘린다.
            child: Builder(
              builder: (ctx) => Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: SDSColor.snowliveWhite,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                clipBehavior: Clip.antiAlias,
                // 타이틀은 시트 상단 28(목업 204:94631) — 날짜 시트와 같다.
                padding: EdgeInsets.fromLTRB(
                  16,
                  28,
                  16,
                  16 + MediaQuery.of(ctx).padding.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Text(
                        '필터',
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 16,
                          color: SDSColor.gray900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _sheetField(
                      label: '스키장',
                      value: resortItems()[resort] ?? '전체 스키장',
                      onTap: () => pick(
                        items: resortItems(),
                        value: resort,
                        title: '스키장',
                        onPick: (v) {
                          resort = v;
                          slope = null; // 스키장이 바뀌면 슬로프는 초기화.
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _sheetField(
                      label: '슬로프',
                      value: slopeItems()[slope] ?? '전체 슬로프',
                      onTap: () => pick(
                        items: slopeItems(),
                        value: slope,
                        title: '슬로프',
                        onPick: (v) => slope = v,
                      ),
                    ),
                    const SizedBox(height: 44),
                    Row(
                      children: [
                        Expanded(
                          child: _sheetButton(
                            label: '취소',
                            background: SDSColor.gray100,
                            textColor: SDSColor.gray600,
                            onTap: () => close(false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _sheetButton(
                            label: '적용',
                            background: SDSColor.snowliveBlue,
                            onTap: () => close(true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (applied == true && mounted) {
      final resortChanged = resort != _resortFilter;
      await _applyWithLoading(() {
        _resortFilter = resort;
        _slopeFilter = slope;
      });
      // 분포 통계도 선택 스키장 기준으로 갱신(PC 스키장 칩과 같다).
      if (resortChanged) _loadStats();
    }
  }

  /// 시트 안의 라벨 + 선택 필드(목업 204:94631).
  Widget _sheetField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: SDSTextStyle.regular.copyWith(
          fontSize: 13,
          color: SDSColor.gray900,
        ),
      ),
      const SizedBox(height: 8),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: SDSColor.gray50,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 14,
                    color: SDSColor.gray900,
                  ),
                ),
              ),
              const DataLabArrowDown(size: 20, color: SDSColor.gray600),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _sheetButton({
    required String label,
    required Color background,
    required VoidCallback onTap,
    Color textColor = SDSColor.snowliveWhite,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: SDSTextStyle.bold.copyWith(fontSize: 16, color: textColor),
      ),
    ),
  );

  /// 스키장·슬로프를 하나로 묶은 칩(목업 198:77615). 탭하면 필터 시트가 뜬다.
  /// 모바일은 칩 3개가 한 줄에 안 들어가 목업도 이렇게 접어 뒀다.
  /// 오른쪽 화살표는 타블렛 필터 칩([DataLabDropChip])과 같은 모양·간격이다.
  /// 화살표 글리프 양옆에 자체 여백이 있어 오른쪽 패딩은 왼쪽보다 줄인다.
  Widget _mobileAllFilterChip() => _chip(
    padding: const EdgeInsets.only(left: 12, right: 9),
    onTap: _openMobileFilterSheet,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_mobileFilterLabel, style: _chipTextStyle),
        const SizedBox(width: 1),
        const DataLabArrowDown(size: 16, color: SDSColor.snowliveWhite),
      ],
    ),
  );

  /// 고른 게 없으면 '전체', 있으면 고른 값을 보여준다(둘 다면 슬로프 우선).
  /// ⚠️ 슬로프 이름 필드는 `slope`다(`slope_name`이 아니다) — 표·필터 시트도
  /// 같은 키를 쓴다. 틀리면 이름 대신 id 숫자가 찍힌다.
  String get _mobileFilterLabel {
    if (_slopeFilter != null) {
      for (final t in _tracks) {
        if ((t['slope_id'] as num?)?.toInt() == _slopeFilter) {
          final name = t['slope'];
          if (name != null && '$name'.isNotEmpty) return '$name';
        }
      }
    }
    if (_resortFilter != null) {
      for (final t in _tracks) {
        if ((t['resort_id'] as num?)?.toInt() == _resortFilter) {
          final name = t['resort_name'];
          if (name != null && '$name'.isNotEmpty) return '$name';
        }
      }
    }
    return '전체 스키장';
  }

  /// 모바일 탭 줄 — `대시보드 ｜ 전체 라이딩 기록`(목업 197:72199).
  Widget _mobileTabs() => SizedBox(
    height: _kMobileTabH,
    child: Row(
      children: [
        _mobileTabText('대시보드', 0),
        Container(
          width: 1,
          height: 15,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          color: SDSColor.gray700,
        ),
        _mobileTabText('전체 라이딩 기록', 1),
        const Spacer(),
        // 보기 전환은 기록 탭에서만 의미가 있다(목업 대시보드엔 없다).
        if (_mobileTab == 1) ...[
          _mobileViewIcon('icon_datalab_view_list', false, 16),
          const SizedBox(width: 12),
          _mobileViewIcon('icon_datalab_view_card', true, 18),
        ],
      ],
    ),
  );

  /// 표↔카드 보기 토글(목업 201:92024 에셋). 폭 18 고정이고 높이만 다르다.
  /// 꺼진 쪽은 목업대로 흰색 15%.
  Widget _mobileViewIcon(String asset, bool cardView, double height) {
    final on = _mobileCardView == cardView;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 아이콘이 작아 탭 영역을 좌우로 넓힌다.
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: SvgPicture.asset(
          'assets/imgs/icons/$asset.svg',
          width: 18,
          height: height,
          colorFilter: ColorFilter.mode(
            on ? DataLabStyle.onPage : DataLabStyle.onPage.withOpacity(0.15),
            BlendMode.srcIn,
          ),
        ),
      ),
      onTap: () => _switchMobile(() => _mobileCardView = cardView),
    );
  }

  /// 탭·보기 전환 — 바뀐 내용 위에 로딩을 잠깐 겹쳐 띄운다. 한 프레임만
  /// 띄우면 로티가 첫 장면에서 멈춘 것처럼 보여 최소 시간을 준다.
  void _switchMobile(VoidCallback apply) => _applyWithLoading(apply);

  /// 기간·스키장·슬로프 필터 변경 — 기록이 많으면 카드·표를 다시 그리는 동안
  /// 화면이 멈추거나 덜 그려진 채 보인다. 그래서 **먼저** 공통 로딩 아이콘을
  /// 지금 화면 위에 겹쳐 그리고(카드·표는 치우지 않아 폭·높이가 그대로다),
  /// 그다음 프레임에 필터를 적용한다. 너무 빨리 사라지면 깜빡여 보여 최소
  /// 시간([_kSwitchLoadingMs])을 둔다.
  Future<void> _applyWithLoading(VoidCallback apply) async {
    _switchTimer?.cancel();
    setState(() => _switching = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(apply);
    _switchTimer = Timer(_kSwitchLoadingMs, () {
      if (mounted) setState(() => _switching = false);
    });
  }

  Widget _mobileTabText(String label, int index) {
    final on = _mobileTab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _switchMobile(() => _mobileTab = index),
      child: Text(
        label,
        style: SDSTextStyle.bold.copyWith(
          fontSize: 16,
          color: on ? SDSColor.snowliveWhite : SDSColor.gray600,
        ),
      ),
    );
  }

  /// 타이틀. 필터칩은 화면에 떠 있어서([_floatingControls]) 여기 없다.
  Widget _header() => Align(
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '라이브로그',
          // 웹 공통 목록 홈 타이틀 — extraBold + `webHomeTitleSize`(PC 32 / 24 / 20).
          // 랭킹·라이브톡·라이브크루·중고거래와 같은 조합이다. 목업은 타블렛 20 /
          // 모바일 24로 둘이 뒤집혀 있는데, 공통 가이드를 따른다(사용자 확정).
          style: SDSTextStyle.extraBold.copyWith(
            fontSize: webHomeTitleSize(context),
            // 모바일만 줄 높이를 100%로 — 글상자를 글자 크기(_kMobileTitleH)와 같게
            // 묶어야 아래 고정 바의 기준 y가 맞는다. 기본 행간이면 29로 늘어난다.
            height: _mobile ? 1.0 : null,
            color: DataLabStyle.onPage,
          ),
        ),
        // 체험(목업) 모드: '예시' 배지를 **타이틀 바로 오른쪽**에 붙인다
        // (인앱 웹뷰에서 타이틀과 겹치지 않도록 — 절대위치 대신 같은 줄).
        if (widget.demo) ...[
          const SizedBox(width: 8),
          _demoRibbon(),
        ],
      ],
    ),
  );

  /// '예시 화면' 배지 — 타이틀 우측. 스노우라이브 블루 채움 + 흰 굵은 글씨,
  /// 높이 32 · 좌우 완전히 둥근 알약.
  Widget _demoRibbon() => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: SDSColor.snowliveBlue,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      '예시 화면',
      style: SDSTextStyle.bold.copyWith(
        fontSize: 14,
        height: 1.0,
        color: SDSColor.snowliveWhite,
      ),
    ),
  );

  Widget _chip({
    required Widget child,
    required VoidCallback? onTap,
    EdgeInsets padding = const EdgeInsets.only(left: 14, right: 9),
  }) => dataLabChipShell(child: child, onTap: onTap, padding: padding);

  TextStyle get _chipTextStyle => dataLabChipTextStyle;

  Widget _dateChip() => _chip(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    onTap: _pickRange,
    child: (_sumStart == null || _sumEnd == null)
        // 전체 기간이면 '전체 기간 — 전체 기간'이 되지 않게 한 줄로 둔다.
        ? Text('전체 기간', style: _chipTextStyle)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_ymdDot(_sumStart), style: _chipTextStyle),
              Container(
                width: 8,
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: DataLabStyle.chipBorder,
              ),
              Text(_ymdDot(_sumEnd), style: _chipTextStyle),
            ],
          ),
  );

  Widget _resortChip() {
    final items = <int?, String>{null: '전체 스키장'};
    for (final t in _tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id != null) items[id] = '${t['resort_name'] ?? id}';
    }
    return _dropChip(
      label: items[_resortFilter] ?? '전체 스키장',
      items: items,
      value: _resortFilter,
      onChanged: (v) async {
        await _applyWithLoading(() {
          _resortFilter = v;
          _slopeFilter = null; // 스키장이 바뀌면 슬로프 선택은 초기화한다.
        });
        _loadStats(); // 분포 통계도 선택 스키장 기준으로 갱신.
      },
      title: '스키장',
    );
  }

  /// 스키장을 고른 상태면 그 스키장의 슬로프만, 아니면 **전체 슬로프**를 담는다.
  Widget _slopeChip() {
    final items = <int?, String>{null: '전체 슬로프'};
    for (final t in _tracks) {
      if (_resortFilter != null &&
          (t['resort_id'] as num?)?.toInt() != _resortFilter) {
        continue;
      }
      final id = (t['slope_id'] as num?)?.toInt();
      if (id != null) items[id] = '${t['slope'] ?? id}';
    }
    return _dropChip(
      label: items[_slopeFilter] ?? '전체 슬로프',
      items: items,
      value: _slopeFilter,
      onChanged: (v) => _applyWithLoading(() => _slopeFilter = v),
      title: '슬로프',
    );
  }

  /// 드롭다운은 웹 공통 메뉴를 쓴다 — 중고거래·랭킹 필터와 같은 생김새·동작.

  /// 드롭다운은 웹 공통 메뉴를 쓴다 — 중고거래·랭킹 필터와 같은 생김새·동작.
  /// 트리거는 **별도 위젯**이어야 한다(공통 메뉴가 트리거 context의 RenderBox로
  /// 앵커 폭을 잰다 — 화면 context를 넘기면 패널이 열리지 않는다).
  Widget _dropChip({
    required String label,
    required Map<int?, String> items,
    required int? value,
    required ValueChanged<int?> onChanged,
    required String title,
  }) => DataLabDropChip(
    label: label,
    items: items,
    onChanged: onChanged,
    title: title,
  );

  // ───────────────────────── 통계 카드 ─────────────────────────

  // 카드 하나씩 — PC·타블렛은 가로 2행으로, 모바일은 세로 1열로 같은 걸 쓴다.
  /// 슬로프별 집계 — val(t)>0인 것만 합산하고 값 내림차순 정렬.
  List<MapEntry<String, double>> _slopeAgg(
    double Function(Map<String, dynamic>) val,
  ) {
    final m = <String, double>{};
    for (final t in _filteredTracks) {
      final name = '${t['slope'] ?? '-'}';
      final v = val(t);
      if (v <= 0) continue;
      m[name] = (m[name] ?? 0) + v;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  double _trkKm(Map<String, dynamic> t) =>
      ((t['distance'] as num?)?.toDouble() ?? 0) / 1000.0;
  double _trkSec(Map<String, dynamic> t) =>
      (t['duration_s'] as num?)?.toDouble() ?? 0;

  String _distBarFmt(double v) => '${v.toStringAsFixed(1)}km';
  String _countBarFmt(double v) => '${v.toInt()}회';
  String _timeBarFmt(double v) {
    final m = (v / 60).round();
    if (m < 60) return '$m분';
    final h = m ~/ 60, mm = m % 60;
    return mm == 0 ? '$h시간' : '$h시간$mm분';
  }

  /// 슬로프 횟수 카드 — [요일별 막대] / [슬로프별 횟수 TOP5] 드롭다운 토글.
  Widget _countCard(Map<String, dynamic> s) {
    final slope = _countMode == 1;
    final top5 = slope ? _slopeAgg((t) => 1).take(5).toList() : const [];
    final maxV = top5.isEmpty ? 1.0 : top5.first.value;
    return _statCard(
      label: '슬로프 횟수',
      value: '총 ${_comma(s['count'] as int)}회',
      valueNum: (s['count'] as int).toDouble(),
      valueFmt: (v) => '총 ${_comma(v.round())}회',
      topPctKey: 'count',
      chartFill: true,
      headerControl: _statModeDropdown(
        const ['요일별', '슬로프별'],
        _countMode,
        (v) => setState(() => _countMode = v),
      ),
      caption: slope ? '슬로프별 라이딩 횟수 TOP 5' : '요일별 라이딩 횟수',
      chart: slope
          ? _topSlopeBars(
              top5.cast<MapEntry<String, double>>(),
              maxV,
              fmt: _countBarFmt,
              valueW: 56,
              onMore: () => _openSlopeRankDialog(
                '슬로프별 라이딩 횟수',
                _slopeAgg((t) => 1),
                _countBarFmt,
              ),
            )
          : DataLabTween(
              key: const ValueKey('count-weekday'),
              values: dataLabRatios(_countByWeekday()),
              builder: (_, v) => DataLabCategoryBars(
                values: v,
                max: 1,
                labels: _weekdayLabels,
                gradient: const [Color(0xFF3D83ED), Color(0xFF234B87)],
              ),
            ),
    );
  }

  /// 라이딩 시간 카드 — [시간대별 막대] / [슬로프별 시간 TOP5] 드롭다운 토글.
  Widget _timeCard(Map<String, dynamic> s) {
    final slope = _timeMode == 1;
    final top5 = slope ? _slopeAgg(_trkSec).take(5).toList() : const [];
    final maxV = top5.isEmpty ? 1.0 : top5.first.value;
    return _statCard(
      label: '라이딩 시간',
      value: '총 ${_fmtDurSec(s['dur'] as double)}',
      valueNum: s['dur'] as double,
      valueFmt: (v) => '총 ${_fmtDurSec(v)}',
      topPctKey: 'time',
      chartFill: true,
      headerControl: _statModeDropdown(
        const ['시간대별', '슬로프별'],
        _timeMode,
        (v) => setState(() => _timeMode = v),
      ),
      caption: slope ? '슬로프별 라이딩 시간 TOP 5' : '시간대별 라이딩 횟수',
      chart: slope
          ? _topSlopeBars(
              top5.cast<MapEntry<String, double>>(),
              maxV,
              fmt: _timeBarFmt,
              valueW: 72,
              onMore: () => _openSlopeRankDialog(
                '슬로프별 라이딩 시간',
                _slopeAgg(_trkSec),
                _timeBarFmt,
                valueW: 72,
              ),
            )
          : DataLabTween(
              key: const ValueKey('time-hour'),
              values: dataLabRatios(_durByHour()),
              builder: (_, v) => DataLabHourClock(
                hours: v,
                max: 1,
                gradient: const [Color(0xFF8B5CF6), Color(0xFF5736B7)],
              ),
            ),
    );
  }

  /// '라이딩 거리' 카드 — 슬로프별 누적 거리 TOP5 + 더보기(전체).
  Widget _distCard(Map<String, dynamic> s) {
    final agg = _slopeAgg(_trkKm);
    final top5 = agg.take(5).toList();
    final maxV = top5.isEmpty ? 1.0 : top5.first.value;
    return _statCard(
      label: '라이딩 거리',
      value: '총 ${_fmtDistance(s['dist'] as double)}',
      valueNum: s['dist'] as double,
      valueFmt: (v) => '총 ${_fmtDistance(v)}',
      topPctKey: 'dist',
      chartFill: true,
      caption: '슬로프별 누적 거리 TOP 5',
      chart: _topSlopeBars(
        top5,
        maxV,
        onMore: () => _openSlopeRankDialog('슬로프별 누적 거리', agg, _distBarFmt),
      ),
    );
  }

  /// 카드 보기 전환 알약 — 팝업은 웹 공통([showWebFilterMenu])을 쓴다.
  Widget _statModeDropdown(
    List<String> options,
    int value,
    ValueChanged<int> onChanged,
  ) => DataLabModeChip(options: options, value: value, onChanged: onChanged);

  /// 슬로프 랭킹 막대 한 줄([이름 · 가로 막대 · 값]).
  Widget _slopeBarRow(
    String name,
    double value,
    double maxV,
    String Function(double) fmt,
    double valueW, {

    /// 더보기 팝업은 자리가 넉넉해 글자를 키우고 줄도 벌린다.
    double nameFont = 12,
    double valueFont = 13,
    double vertical = 3,
    double nameW = 56,

    /// 막대 채움 비율(0~1). 비우면 value / maxV — 대시보드는 애니메이션 중인
    /// 비율을 따로 넘긴다.
    double? fraction,
  }) {
    const barGrad = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [Color(0xFF0B6E54), Color(0xFF2BE8B6)],
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: vertical),
      child: Row(
        children: [
          SizedBox(
            width: nameW,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // 바로 위 보조 문구('슬로프별 누적 거리 TOP 5')와 같은 크기·농도.
              // 글줄 16 고정 — 폰트 메트릭에 맡기면 줄 높이가 들쭉날쭉해
              // 5줄이 카드 높이를 넘는다(슬로프별로 바꾸면 자리가 더 좁다).
              style: SDSTextStyle.regular.copyWith(
                fontSize: nameFont,
                height: 16 / nameFont,
                color: DataLabStyle.text.withOpacity(0.5),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(kDataLabBarRadius),
              child: Container(
                // 굵기·라운드는 세로 막대와 같은 상수 — 한 화면에 같이 보여서
                // 값이 따로 놀면 바로 티가 난다.
                height: kDataLabBarW,
                // 안 채운 구간 — 속도 계기판 트랙과 같은 토큰.
                // 흰색을 얹으면 카드보다 밝아져 빈 구간이 떠 보인다.
                color: DataLabStyle.tableLine,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor:
                      (fraction ?? (maxV <= 0 ? 0.0 : (value / maxV))).clamp(
                        0.04,
                        1.0,
                      ),
                  // 세로 막대가 바닥(축)에서 각지고 끝만 둥근 것과 같은 규칙 —
                  // 가로는 왼쪽이 축이라 **오른쪽 끝만** 둥글다.
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: barGrad,
                      borderRadius: BorderRadius.horizontal(
                        right: Radius.circular(kDataLabBarRadius),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: valueW,
            child: Text(
              fmt(value),
              textAlign: TextAlign.right,
              style: SDSTextStyle.regular.copyWith(
                fontSize: valueFont,
                height: 16 / 13,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 슬로프별 TOP5 — [이름 · 가로 막대 · 값] 5줄.
  Widget _topSlopeBars(
    List<MapEntry<String, double>> items,
    double maxV, {
    String Function(double)? fmt,
    double valueW = 52,
    VoidCallback? onMore,
  }) {
    if (items.isEmpty) {
      if (_tracksPending) return const SizedBox.shrink();
      return Center(child: Text('아직 기록이 없어요.', style: _axisLabelStyle));
    }
    final f = fmt ?? _distBarFmt;
    // 캡션 바로 위까지 내려 붙인다 — 줄 자체가 아래로 7을 품고 있어
    // (줄 패딩 3 + 글줄 16과 막대 8의 차이 절반 4) 여백은 조금만 둔다.
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // 더보기를 막대와 한 덩어리로 둔다 — 값 아래 줄에 두면 값 글꼴이
          // 작은 타블렛에서 남는 공간만큼 막대와 멀어진다.
          if (onMore != null) ...[
            Align(
              alignment: Alignment.centerRight,
              child: _smallChip(
                '더보기',
                onMore,
                fontSize: 13,
                vertical: 7,
                background: DataLabStyle.chipBg,
              ),
            ),
            // 모바일은 카드가 전체폭이라 더보기가 막대에 붙어 보인다 —
            // 간격을 넓혀 위로 띄운다. 16이면 5줄일 때 카드(304)를 1px 넘어
            // 12로 둔다(여유 3px).
            SizedBox(height: _mobile ? 12 : 10),
          ],
          // 막대 비율과 값 글자를 같이 움직인다 — 앞 n칸은 비율, 뒤 n칸은 값.
          DataLabTween(
            values: [
              for (final e in items) maxV <= 0 ? 0.0 : e.value / maxV,
              for (final e in items) e.value,
            ],
            builder: (_, v) {
              final n = items.length;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < n; i++)
                    _slopeBarRow(
                      items[i].key,
                      i + n < v.length ? v[i + n] : items[i].value,
                      maxV,
                      f,
                      valueW,
                      fraction: i < v.length ? v[i] : null,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// 더보기 — 내가 라이딩한 전체 슬로프를 값 내림차순 막대 그래프로 보여준다.
  Future<void> _openSlopeRankDialog(
    String title,
    List<MapEntry<String, double>> items,
    String Function(double) fmt, {
    double valueW = 56,
  }) async {
    final maxV = items.isEmpty ? 1.0 : items.first.value;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (ctx) {
        final size = MediaQuery.of(ctx).size;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(ctx).maybePop(),
          },
          child: Focus(
            autofocus: true,
            child: Dialog(
              backgroundColor: DataLabStyle.cardBg,
              insetPadding: const EdgeInsets.all(24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 460,
                  maxHeight: size.height * 0.78,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: SDSTextStyle.bold.copyWith(
                                fontSize: 16,
                                color: SDSColor.snowliveWhite,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.of(ctx).maybePop(),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: DataLabIcon(
                                'close',
                                size: 20,
                                color: SDSColor.snowliveWhite.withOpacity(0.6),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Flexible(
                        child: items.isEmpty
                            ? Center(
                                child: Text(
                                  '아직 기록이 없어요.',
                                  style: _axisLabelStyle,
                                ),
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  children: [
                                    for (final e in items)
                                      _slopeBarRow(
                                        e.key,
                                        e.value,
                                        maxV,
                                        fmt,
                                        valueW,
                                        nameFont: 14,
                                        valueFont: 14,
                                        vertical: 6,
                                        nameW: 68,
                                      ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 1행(PC/타블렛) — 라이딩 종합 스탯 | 슬로프 횟수.
  ///
  /// 이 행만 높다 — 육각형이 값·캡션과 한 카드에 들어가면서 260으로는
  /// 그림이 지금보다 작아진다.
  Widget _statRow1() {
    final s = _summary;
    return SizedBox(
      height: _kWideRowH,
      child: Row(
        children: [
          Expanded(child: _scoreCard(s)),
          const SizedBox(width: 15),
          Expanded(child: _countCard(s)),
        ],
      ),
    );
  }

  /// 모바일 — 같은 카드를 전체폭 **1열**로 쭉 내려놓는다(사용자 확정).
  /// 2열로 묶으면 카드 폭이 반이라 헤더(제목 + 보기 드롭다운 + 상위% 칩)가
  /// 한 줄에 안 들어가고 차트도 눌린다.
  Widget _statColumnMobile() {
    final s = _summary;
    const gap = SizedBox(height: _kMobileCardGap);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 순서는 PC 1~3행을 그대로 편 것 — 종합 → 횟수 → 시간 → 거리 →
        // 속도 → 턴 밸런스 → 턴 평균 반경.
        SizedBox(height: _kMobileCardH, child: _scoreCard(s)),
        gap,
        SizedBox(height: _kMobileSlopeCardH, child: _countCard(s)),
        gap,
        SizedBox(height: _kMobileSlopeCardH, child: _timeCard(s)),
        gap,
        SizedBox(height: _kMobileSlopeCardH, child: _distCard(s)),
        gap,
        SizedBox(
          height: _kMobileCardH,
          child: _speedCard(avg: s['avg'] as double, max: s['max'] as double),
        ),
        gap,
        SizedBox(height: _kMobileCardH, child: _turnBalanceCard()),
        gap,
        SizedBox(height: _kMobileCardH, child: _turnRadiusCard()),
      ],
    );
  }

  /// 2행(PC/타블렛) — 라이딩 시간 | 라이딩 거리.
  Widget _statRow2() {
    final s = _summary;
    return SizedBox(
      height: _kWideRowH,
      child: Row(
        children: [
          Expanded(child: _timeCard(s)),
          const SizedBox(width: 15),
          Expanded(child: _distCard(s)),
        ],
      ),
    );
  }

  /// 3행 — 속도 | 턴 밸런스 | 턴 평균 반경. 여기만 3단이다.
  Widget _statRow3() {
    final s = _summary;
    return SizedBox(
      height: _kTurnRowH,
      child: Row(
        children: [
          Expanded(
            child: _speedCard(avg: s['avg'] as double, max: s['max'] as double),
          ),
          const SizedBox(width: 15),
          Expanded(child: _turnBalanceCard()),
          const SizedBox(width: 15),
          Expanded(child: _turnRadiusCard()),
        ],
      ),
    );
  }

  /// 부채(턴 반경 분포) 그래프 재료 — **이미 받아둔 라이딩 행**만 쓴다
  /// (좌표·추가 API 없음). 턴 밸런스 카드와 턴 평균 반경 카드가 같이 쓴다.
  List<({double radius, int turns, double sym, int id})> _turnFanItems() {
    final items = <({double radius, int turns, double sym, int id})>[];
    for (final t in _filteredTracks) {
      final rad = (t['turn_radius_avg'] as num?)?.toDouble();
      if (rad == null || rad <= 0) continue;
      items.add((
        radius: rad,
        turns: _turnNum(t['turn_count']),
        sym: (t['turn_symmetry'] as num?)?.toDouble() ?? 100,
        id: (t['riding_track_id'] as num?)?.toInt() ?? 0,
      ));
    }
    return items;
  }

  Widget _turnBalanceCard() {
    final d = _distFor('turnBalance');
    // 값은 현재 필터에 걸린 라이딩 평균(필터 반응). 없으면 서버 집계로 폴백.
    final v = _avgField('turn_symmetry') ?? d?.myValue;
    // 처음 불러오는 중엔 '-' 대신 0 — 값이 오면 0부터 올라간다.
    final zero = v == null && (_tracksPending || _statsPending);

    final text = v == null ? (zero ? '0%' : '-') : '${v.toStringAsFixed(0)}%';
    return _statCard(
      label: '턴 밸런스',
      value: text,
      topPctKey: 'turnBalance',
      labelTip: '좌·우 턴의 깊이(반경)가 턴마다 얼마나 고르게 닮았는지(0~100%).',
      chartFill: true,
      // 그래프는 턴 평균 반경 카드로 옮겼다 — 빈 자리에 값을 크게 세운다.
      // 값 줄은 접고(hideValue) 그래프 자리 한가운데에 띄운다.
      hideValue: true,
      chartTopGap: 0,
      chart: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DataLabTween(
            values: [v ?? 0],
            builder: (_, a) => Text(
              v == null && !zero ? '-' : '${a[0].toStringAsFixed(0)}%',
              style: SDSTextStyle.bold.copyWith(
                fontSize: _kTurnBalanceBigFont,
                height: 1,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ),
      ),
      caption: () {
        final peer = _stats?.turnBalancePeer;
        final label = _stats?.peerLabel ?? '전체';
        return peer != null
            ? '$label 전체 평균 ${peer.toStringAsFixed(0)}%'
            : '좌우 턴 대칭도';
      }(),
    );
  }

  /// 턴 평균 반경 — 기본은 좌/우 평균 턴반경을 **S자 두 호**로.
  /// 드롭다운으로 턴 밸런스의 부채 그래프로 바꿔 볼 수 있다(그래프만 바뀐다 —
  /// 값·라벨은 반경 그대로). 큰 값 = 좌·우 평균의 평균, 전체 평균은 캡션으로.
  Widget _turnRadiusCard() {
    const c = Color(0xFF38BDF8); // 턴 반경 카드 고유 파란 톤.
    final tr = _stats?.turnRadius;
    final l = _stats?.turnBalLeft;
    final r = _stats?.turnBalRight;
    final avg = tr?.avg ?? 0; // 전체 유저 평균 반경(참고).
    // 내 평균 턴반경 — 현재 필터에 걸린 라이딩 평균(필터 반응). 없으면 서버 폴백.
    final double? myMean =
        _avgField('turn_radius_avg') ??
        ((l != null && r != null) ? (l + r) / 2 : tr?.my);
    final peer = _stats?.turnRadiusPeer;
    final peerLabel = _stats?.peerLabel ?? '전체';

    final fan = _turnMode == 1;
    final items = fan ? _turnFanItems() : const [];
    final fanColor = _distColors['turnBalance'] ?? SDSColor.snowliveBlue;

    return _statCard(
      label: '턴 평균 반경',
      value: myMean == null ? '-' : '${myMean.toStringAsFixed(1)}m',
      valueNum: myMean ?? (_tracksPending || _statsPending ? 0 : null),
      valueFmt: (v) => '${v.toStringAsFixed(1)}m',
      chartFill: true,
      headerControl: _statModeDropdown(
        const ['턴 평균 반경', '턴 분포도'],
        _turnMode,
        (v) => setState(() => _turnMode = v),
      ),
      // 부채는 반원이라 아래 여백을 줄여 그림을 키운다. 그만큼 기준선이
      // 내려와 왼쪽 속도 계기판의 기준선과 높이가 맞는다. 축 글줄을 아래로
      // 띄우면 기준선이 다시 올라가므로 차트 위 여백을 없애 상쇄한다(합 0).
      captionGap: 6,
      chartTopGap: fan ? 0 : 4,
      caption: peer != null
          ? '$peerLabel 전체 평균 ${peer.toStringAsFixed(1)}m'
          : (avg > 0 ? '전체 평균 ${avg.toStringAsFixed(1)}m' : null),
      chart: fan
          ? (items.isEmpty
                ? null
                : DataLabTween(
                    // 부채가 중심에서 바깥으로 퍼진다. 보기 전환 때만 0부터.
                    key: const ValueKey('turn-fan'),
                    values: const [1],
                    builder: (_, p) => CustomPaint(
                      size: Size.infinite,
                      painter: _TurnFanPainter(
                        items: items
                            .cast<
                              ({double radius, int turns, double sym, int id})
                            >(),
                        weighted: true,
                        mockSplit: true,
                        color: fanColor,
                        axisH: _kFanAxisGap + _kFanAxisLineH,
                        progress: p[0],
                      ),
                    ),
                  ))
          : (l == null && r == null)
          ? (_statsPending
                ? null
                : Center(
                    child: Text('턴 데이터가 아직 없어요', style: _axisLabelStyle),
                  ))
          : DataLabTween(
              // [그리기 진행도, 좌, 우] — 진행도는 보기 전환 때만 0부터,
              // 좌·우 반경은 필터가 바뀌면 이어서 움직인다.
              key: const ValueKey('turn-s'),
              values: [1, l ?? 0, r ?? 0],
              builder: (_, a) => CustomPaint(
                size: Size.infinite,
                painter: _TurnBalanceSPainter(
                  value: 100, // 좌/우 반경으로만 호 크기 결정.
                  left: l == null ? null : a[1],
                  right: r == null ? null : a[2],
                  color: c,
                  progress: a[0],
                ),
              ),
            ),
    );
  }

  /// 접히는 열 — 폭을 줄이면서 **오른쪽을 붙잡아** 글자가 왼쪽으로 빠져
  /// 나가게 자르고, 같이 흐려진다. [fold] 0이면 손대지 않는다.
  Widget _foldable(_GridCol c, Widget child, {required double fold}) {
    if (fold <= 0) return child;
    final full = _colW(c);
    return SizedBox(
      width: full * (1 - fold),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerRight,
          minWidth: 0,
          maxWidth: full,
          child: Opacity(opacity: 1 - fold, child: child),
        ),
      ),
    );
  }

  /// 범례 표식 — 실선(나) / 점선(전체평균)을 16px 가로선으로.
  Widget _legendLine(Color c, {bool dashed = false}) => SizedBox(
    width: 16,
    height: 8,
    child: CustomPaint(painter: _LegendLinePainter(c, dashed: dashed)),
  );

  /// 속도 카드 — 상단에 **평균/최고 탭**. 선택한 속도의 값 + (분포 토글 시
  /// 그 속도의 전체유저 분포/상위%)를 보여준다. 분포 버튼은 다른 카드와 동일 크기.
  Widget _speedCard({required double avg, required double max}) {
    final isMax = _speedTab == 1;
    final key = isMax ? 'max' : 'avg';
    final d = _distFor(key);
    // 값은 **현재 필터(날짜·스키장·슬로프)에 걸린 라이딩**으로 계산한 avg/max.
    // (서버 집계 myValue는 전체 기간이라 필터에 반응하지 않음)
    final val = isMax ? max : avg;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
        boxShadow: DataLabStyle.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 머리줄: [평균 속도 | 최고 속도] 탭 + 우상단 상위% 칩.
          Row(
            children: [
              _speedTabBtn('평균 속도', 0, short: '평균'),
              // 목업 선은 검정 불투명도지만, 카드(#222) 위에서는 **어두워지기만**
              // 해서 선이 거의 안 보인다. 같은 농도를 흰색으로 올려 #3A3A3A쯤에
              // 맞춘다 — 필터칩 테두리(#444)보다는 한 단계 약하다.
              // 글자(|)가 아니라 선이라 폰트에 따라 굵기·높이가 안 흔들린다.
              Container(
                width: 1,
                height: _tablet ? 10 : 12,
                // 타블렛은 카드가 3장이라 좁다 — 탭·배지가 한 줄에 들어가게 줄인다.
                margin: EdgeInsets.symmetric(
                  horizontal: _mobile ? 8 : (_tablet ? 6 : 12),
                ),
                color: SDSColor.snowliveWhite.withOpacity(0.12),
              ),
              _speedTabBtn('최고 속도', 1, short: '최고'),
              const Spacer(),
              _topPctChip(key),
            ],
          ),
          SizedBox(height: _labelValueGap),
          // 평균/최고 탭을 바꾸면 0부터 다시 찬다(key).
          DataLabTween(
            key: ValueKey('speed-text-$isMax'),
            values: [val],
            builder: (_, a) => Text(
              '${a[0].toStringAsFixed(2)} km/h',
              style: SDSTextStyle.bold.copyWith(
                fontSize: _statValueFont,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
          const SizedBox(height: 10),
          // 자동차 계기판(반원 게이지) — 전체 유저 최고치를 눈금 끝으로 두고
          // 내 값을 바늘로 가리킨다. 눈금 최대는 모집단 max 기준(없으면 내 값).
          Expanded(
            child: DataLabTween(
              key: ValueKey('speed-gauge-$isMax'),
              values: [val],
              builder: (_, a) => CustomPaint(
              size: Size.infinite,
              painter: _SpeedGaugePainter(
                value: a[0],
                scaleMax: () {
                  final pm = d?.max ?? 0;
                  final base = ((pm > val ? pm : val) * 1.1);
                  if (base <= 0) return 10.0;
                  return (base / 10).ceil() * 10.0; // 10단위 올림
                }(),
                color: _distColors[key]!,
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  /// 속도 카드 상단 탭 버튼(선택=흰색 강조).
  ///
  /// 타블렛(카드 3장이라 좁다)에서는 선택 안 된 탭을 [short]('평균'/'최고')로
  /// 줄여 상위% 배지와 한 줄에 들어가게 한다. 선택된 탭은 '속도'를 유지한다.
  Widget _speedTabBtn(String label, int tab, {String? short}) {
    final sel = _speedTab == tab;
    final text = (!sel && _tablet && !_mobile && short != null) ? short : label;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _speedTab = tab),
      child: Text(
        text,
        style: (sel ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
          fontSize: _kStatLabelFont,
          color: SDSColor.snowliveWhite.withOpacity(sel ? 1.0 : 0.4),
        ),
      ),
    );
  }

  /// 라벨·값 크기는 다른 통계 카드와 똑같이 간다(목업은 값이 18이지만
  /// 카드끼리 글자 크기가 달라 보이는 게 더 어색하다).
  Widget _speedPart(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: SDSTextStyle.regular.copyWith(
          fontSize: _kStatLabelFont,
          color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: SDSTextStyle.bold.copyWith(
          fontSize: _statValueFont,
          color: SDSColor.snowliveWhite,
        ),
      ),
    ],
  );

  /// 분포가 덮는 속도 범위(목업 18~88km/h).
  static const double _kSpeedMin = 18;
  static const double _kSpeedMax = 88;

  /// **더미 분포** — 전체 라이더 속도 집계 API가 없어서 종 모양을 만들어 쓴다.
  /// API가 생기면 이 getter만 실제 버킷 배열로 바꾸면 된다.
  static final List<double> _dummySpeedBuckets = () {
    const n = 52;
    const mu = 24.0, sigma = 9.0;
    return [
      for (var i = 0; i < n; i++)
        math.exp(-math.pow(i - mu, 2) / (2 * sigma * sigma)),
    ];
  }();

  /// 라이딩 종합 스탯 — 6축 레이더(내 버전). 각 축은 전체유저 대비 내 **백분위**,
  /// 좌측 하단엔 6축 상위%의 평균(종합 상위%)을 보여준다.
  /// 불러오기 전 빈 육각형의 축 수. 축 이름은 서버가 정하므로 비워 둔다
  /// (다른 이름이 잠깐 떴다 바뀌지 않게).
  static const int _kRadarAxisCount = 6;

  Widget _scoreCard(Map<String, dynamic> s) {
    final axes = _stats?.radar ?? const <RadarAxis>[];
    final topPct = _stats?.radarTopPct;
    // 처음 불러오는 중엔 빈 육각형(값 0, 축 이름 없음)을 미리 그려 둔다 —
    // 값이 오면 같은 자리에서 0부터 퍼진다.
    final placeholder = axes.isEmpty && _statsPending;
    final values = placeholder
        ? List<double>.filled(_kRadarAxisCount, 0)
        : axes.map((a) => a.value.clamp(0.0, 1.0)).toList();
    final labels = placeholder
        ? List<String>.filled(_kRadarAxisCount, '')
        : axes.map((a) => a.label).toList();
    return _statCard(
      label: '라이딩 종합 스탯',
      labelTip:
          '거리 : 슬로프 순 활강 거리\n시간 : 슬로프 순 활강 시간\n'
          '횟수 : 슬로프 라이딩 횟수\n밸런스 : 좌우 턴 균형\n'
          '경사 : 평균 경사도\n속도 : 평균 속도',
      value: topPct == null ? '종합 상위 --%' : '종합 ${topPctLabel(topPct)}',
      chartFill: true,
      // 축 라벨이 그림 안쪽 여백을 이미 품고 있어 위 여백은 안 쓴다.
      chartTopGap: 0,
      captionGap: 6,
      caption: '6개 지표 상위 백분위의 평균이에요',
      chart: values.isEmpty
          ? null
          : LayoutBuilder(
              builder: (context, c) {
                // 육각형을 카드 **가운데**에 두고 남은 높이를 꽉 채운다.
                // 반지름을 못 박으면 카드 높이가 바뀔 때 잘리거나 떠 버린다.
                final pad = _tablet ? 22.0 : 26.0;
                final r = (math.min(c.maxHeight, c.maxWidth) / 2 - pad)
                    .clamp(28.0, 120.0)
                    .toDouble();
                return Center(
                  child: DataLabTween(
                    values: values,
                    builder: (_, v) => DataLabRadarChart(
                      values: v,
                      labels: labels,
                      radius: r,
                      labelPad: pad,
                      labelSize: 12,
                    ),
                  ),
                );
              },
            ),
    );
  }

  /// 작은 i 버튼 — 탭하면 설명이 오버레이로 뜨고, 화면 아무데나 다시 터치하면 닫힌다.
  Widget _statInfoDot(String tip) => _InfoDot(tip: tip);

  /// 통계 카드 한 장 — 라벨 + 값 + (차트 자리).
  /// 차트는 분포·백분위 데이터가 생기면 이 빈 영역에 들어간다.
  Widget _statCard({
    required String label,
    required String value,
    // 있으면 값 글자를 이 숫자로 0부터(필터 변경 땐 이어서) 올리며 [valueFmt]로
    // 찍는다. 없으면 [value] 글자 그대로.
    double? valueNum,
    String Function(double)? valueFmt,
    bool valueOnRight = false,
    double? valueSize,
    Widget? chart,
    String? distKey,
    // 전체유저 분포(히스토그램)는 숨기고 '상위 X%'만 헤더에 띄우는 카드
    // (횟수·거리·시간 — 앱 사용량 분포 노출 방지). distKey와 배타적으로 쓴다.
    String? topPctKey,
    List<String>? axisLabels,
    // true면 라벨을 막대 칸마다 가운데 정렬(요일 7칸처럼 라벨 수=막대 수일 때).
    // false면 spaceBetween으로 양끝·중간 눈금만(시간대 00/06/12/18/24).
    bool axisLabelsPerBar = false,
    // x축이 뭘 뜻하는지 가운데 작은 캡션(예: 거리 분포의 '라이딩 1회당 거리').
    String? axisCaption,
    // true면 차트가 축 라벨 없이 남은 공간을 꽉 채운다(예: 슬로프 Top5 리스트).
    bool chartFill = false,
    // 그래프 맨 아래 가운데에 다는 그래프 제목(예: '요일별 라이딩 횟수').
    String? caption,
    double captionGap = 14,
    double chartTopGap = 10,
    // 캡션 옆에 붙이는 i 버튼 툴팁(지표 설명). 있으면 캡션 오른쪽에 i 표시.
    String? captionTip,
    // 라벨(제목) 옆에 붙이는 i 버튼 툴팁.
    String? labelTip,
    // true면 값(숫자) 텍스트를 아예 렌더하지 않는다(차트로 대체하는 카드).
    bool hideValue = false,
    // 라벨 줄 오른쪽(상위% 칩 왼쪽)에 붙이는 보기 전환 드롭다운.
    // 값 아래 한 줄을 안 쓰므로 그만큼 그래프가 커진다.
    Widget? headerControl,
  }) {
    final showDist = distKey != null && _distOn.contains(distKey);
    final labelText = Text(
      label,
      style: SDSTextStyle.regular.copyWith(
        fontSize: _kStatLabelFont,
        color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
      ),
    );
    final labelWidget = labelTip == null
        ? labelText
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: labelText),
              const SizedBox(width: 5),
              _statInfoDot(labelTip),
            ],
          );
    final valueStyle = SDSTextStyle.bold.copyWith(
      fontSize: valueSize ?? _statValueFont,
      color: SDSColor.snowliveWhite,
    );
    final Widget valueWidget = (valueNum != null && valueFmt != null)
        ? DataLabTween(
            values: [valueNum],
            builder: (_, a) => Text(valueFmt(a[0]), style: valueStyle),
          )
        : Text(value, style: valueStyle);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
        boxShadow: DataLabStyle.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (valueOnRight)
            // 라벨을 값과 같은 줄에 두되 **위로 붙인다** — 가운데 정렬로 두면
            // 값(24)이 커서 라벨이 다른 카드보다 아래로 내려간다.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: labelWidget),
                if (distKey != null) ...[
                  _distToggleBtn(distKey),
                  const SizedBox(width: 8),
                ] else if (topPctKey != null) ...[
                  _topPctChip(topPctKey),
                  const SizedBox(width: 8),
                ],
                // 24px 글자는 글줄 위 여백이 커서 top을 맞춰도 아래로 내려
                // 보인다 → 그만큼 끌어올려 라벨과 눈높이를 맞춘다.
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: valueWidget,
                ),
              ],
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: labelWidget),
                if (headerControl != null) ...[
                  headerControl,
                  if (distKey != null || topPctKey != null)
                    const SizedBox(width: 8),
                ],
                if (distKey != null)
                  _distToggleBtn(distKey)
                else if (topPctKey != null)
                  _topPctChip(topPctKey),
              ],
            ),
            if (!hideValue) SizedBox(height: _labelValueGap),
            if (!hideValue) valueWidget,
          ],
          // 값과의 간격은 컨트롤 줄이 직접 품는다([_aggControlRow]) —
          // 드롭다운 칩이냐 글이냐에 따라 필요한 여백이 다르다.
          // 분포 보기가 켜진 카드는 차트 자리를 전체유저 분포로 교체한다.
          if (showDist)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _distView(distKey),
              ),
            )
          else if (chartFill && chart != null)
            // 축 라벨 없이 남은 공간을 꽉 채우는 차트(슬로프 Top5 등).
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: chartTopGap),
                child: chart,
              ),
            )
          else ...[
            const Spacer(),
            if (chart != null) ...[
              chart,
              const SizedBox(height: 12),
              if (axisLabels != null && axisLabelsPerBar)
                // 요일 7칸처럼 라벨 수=막대 수 → 각 막대 칸 가운데에 라벨.
                Row(
                  children: [
                    for (final l in axisLabels)
                      Expanded(
                        child: Center(child: Text(l, style: _axisLabelStyle)),
                      ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: axisLabels != null
                      // 시간대(00/06/12/18/24)는 양끝·중간 눈금만 분산 표기.
                      ? [
                          for (final l in axisLabels)
                            Text(l, style: _axisLabelStyle),
                        ]
                      // 기본(날짜축)은 양끝 기간 라벨.
                      : [
                          Text(_rangeStartLabel, style: _axisLabelStyle),
                          Text(_rangeEndLabel, style: _axisLabelStyle),
                        ],
                ),
              if (axisCaption != null) ...[
                const SizedBox(height: 2),
                Center(
                  child: Text(
                    axisCaption,
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: _kChartAxisFont,
                      color: SDSColor.snowliveWhite.withOpacity(0.35),
                    ),
                  ),
                ),
              ],
            ],
          ],
          if (caption != null) ...[
            // 차트 축 라벨(월~일)과 붙지 않게 넉넉히 띄운다 —
            // 가까우면 축의 일부로 읽힌다.
            SizedBox(height: captionGap),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  caption,
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: _kChartCaptionFont,
                    color: SDSColor.snowliveWhite.withOpacity(0.3),
                  ),
                ),
                if (captionTip != null) ...[
                  const SizedBox(width: 5),
                  _statInfoDot(captionTip),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 차트 축·보조 문구 — 목업 PC 10 / 타블렛 10에서 **둘 다 +2**.
  TextStyle get _axisLabelStyle => SDSTextStyle.regular.copyWith(
    fontSize: 12,
    color: SDSColor.snowliveWhite.withOpacity(0.2),
  );

  // ───────────────────────── 내 라이딩 ─────────────────────────

  /// 그리드 열 정의(왼→오, 사용자 확정 순서). 앞 3열(번호·슬로프·시간)은
  /// 가로 스크롤 때 왼쪽에 **고정**된다. 나머지는 가로로 스크롤된다. [key]가 있는 열만 '데이터' 필드 필터로 끌 수
  /// 있고, 번호·슬로프·시간·스키장은 '제목열'이라 항상 보인다.
  List<_GridCol> get _cols => [
    _GridCol(
      '번호',
      null,
      _noColW,
      pinned: true,
      text: (t) => '${t['_seq'] ?? ''}',
    ),
    _GridCol(
      '슬로프',
      'slope',
      _slopeColW,
      pinned: true,
      text: (t) => '${t['slope'] ?? '-'}',
    ),
    _GridCol('시간', null, _timeColW, pinned: true, text: (t) => _hm(_when(t))),
    _GridCol(
      '스키장',
      'resort_name',
      _resortColW,
      text: (t) => '${t['resort_name'] ?? '-'}',
    ),
    _GridCol(
      '총점',
      'score',
      60,
      strong: true,
      text: (t) => '${t['score'] ?? 0}',
    ),
    _GridCol('경로', null, _routeColW, route: true),
    _GridCol('거리(m)', 'distance', 76, text: (t) => '${t['distance'] ?? 0}'),
    _GridCol(
      '최고속도',
      'max_speed',
      92,
      text: (t) => '${t['max_speed'] ?? 0}km/h',
    ),
    _GridCol(
      '평균속도',
      'avg_speed',
      92,
      text: (t) => '${t['avg_speed'] ?? 0}km/h',
    ),
    _GridCol('경사도', 'gradient', 66, text: (t) => '${t['gradient'] ?? 0}%'),
    _GridCol(
      '진행률',
      'coverage',
      66,
      text: (t) {
        final c = t['coverage'];
        return c == null ? '-' : '$c%';
      },
    ),
    _GridCol('거리점수', 'score_dist', 76, text: (t) => _numStr(t['score_dist'])),
    _GridCol('경사점수', 'score_grad', 76, text: (t) => _numStr(t['score_grad'])),
    _GridCol('속도점수', 'score_speed', 76, text: (t) => _numStr(t['score_speed'])),
    _GridCol('턴', 'turn_count', 56, text: (t) => _turnBeon(t['turn_count'])),
    _GridCol('숏턴', 'turn_short', 56, text: (t) => _turnBeon(t['turn_short'])),
    _GridCol(
      '미들턴',
      'turn_medium',
      62,
      text: (t) => _turnBeon(t['turn_medium']),
    ),
    _GridCol('롱턴', 'turn_long', 56, text: (t) => _turnBeon(t['turn_long'])),
    _GridCol(
      '평균반경',
      'turn_radius_avg',
      82,
      text: (t) => _radiusStr(t['turn_radius_avg']),
    ),
    _GridCol(
      '턴밸런스',
      'turn_symmetry',
      82,
      text: (t) => _turnBalStr(t['turn_symmetry']),
    ),
  ];

  /// 번호 열 폭 — "번호" 머리글과 가장 큰 번호가 모두 안 잘리게 글자 폭을
  /// 실측해 자동으로 맞춘다(말줄임 방지).
  static const double _kNoColMin = 44;
  static const double _kNoColMinMobile = 40;
  double get _noColW {
    var maxSeq = 0;
    for (final t in _tracks) {
      final s = t['_seq'];
      if (s is num && s.toInt() > maxSeq) maxSeq = s.toInt();
    }
    final style = SDSTextStyle.regular.copyWith(fontSize: _cellFont);
    double textW(String s) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      return tp.width;
    }

    final content = math.max(textW('번호'), textW('$maxSeq'));
    // 여기서 돌려주는 값은 **PC 기준 폭**이다 — 모바일 몫은 [_colW]가 다시
    // 깎으므로 여기서 _cellPad를 쓰면 두 번 깎여 머리글이 잘린다.
    // 모바일은 측정 여유만 줄여 번호와 슬로프명을 붙인다.
    final w = content + _kCellPad * 2 + (_mobile ? 2 : 6);
    final min = _mobile ? _kNoColMinMobile : _kNoColMin;
    return w < min ? min : w;
  }

  /// '경로' 열 폭(버튼 + 좌우 여백).
  static const double _kRouteColW = 97;
  static const double _kRouteColWMobile = 74;

  double get _routeColW => _mobile ? _kRouteColWMobile : _kRouteColW;

  /// 숨김 필드를 뺀, 실제로 그릴 열.
  List<_GridCol> get _visibleCols => [
    for (final c in _cols)
      if (c.key == null || !_hiddenFields.contains(c.key)) c,
  ];

  /// 왼쪽 고정 열(번호~총점) / 가로 스크롤 열(경로~).
  List<_GridCol> get _pinnedCols {
    final pinned = [
      for (final c in _visibleCols)
        if (c.pinned) c,
    ];
    // 모바일은 폭이 좁아 고정 열이 많으면 볼 수 있는 자리가 안 남는다 —
    // 앞의 둘(번호·슬로프)까지만 세우고 시간부터는 같이 스크롤한다.
    return _mobile && pinned.length > 2 ? pinned.take(2).toList() : pinned;
  }

  /// 고정 열에서 빠진 열은 **여기로 와야 한다** — `!c.pinned`로 두면
  /// 모바일에서 고정을 줄였을 때 그 열(시간)이 어디에도 안 그려지고,
  /// 표 폭 계산에는 들어가 끝에 그만큼 빈칸이 남는다.
  List<_GridCol> get _scrollCols {
    final pinned = {for (final c in _pinnedCols) c.label};
    return [
      for (final c in _visibleCols)
        if (!pinned.contains(c.label)) c,
    ];
  }

  /// 셀 좌우 여백 = 열 사이 간격의 절반. 모바일만 좁힌다.
  static const double _kCellPad = 10;
  static const double _kCellPadMobile = 8;
  double get _cellPad => _mobile ? _kCellPadMobile : _kCellPad;

  /// 열 폭. 모바일은 **줄어든 여백만큼만** 폭을 깎는다 — 글자가 쓰는 자리
  /// (폭 - 여백 2개)는 그대로라 말줄임이 새로 생기지 않는다. 경로 열은
  /// 여백 없이 버튼만 들어가 있어 손대면 버튼이 두 줄이 된다 → 제외.
  double _colW(_GridCol c) => (_mobile && !c.route)
      ? c.width - (_kCellPad - _kCellPadMobile) * 2
      : c.width;

  double _sumW(List<_GridCol> cs) => cs.fold<double>(0, (a, x) => a + _colW(x));

  Widget _ridingCard() => _mobile ? _mobileRidingSection() : _wideRidingCard();

  /// 모바일(목업 197:74580 · 201:91372) — PC처럼 한 카드에 다 담지 않는다.
  /// `내 라이딩` 줄이 자기 카드를 갖고, 그 아래로 날짜별 카드가 이어진다.
  /// 표 보기는 날짜가 **카드 안** 상단, 카드 보기는 날짜가 **카드 밖**이다.
  Widget _mobileRidingSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        height: _kMobileListHeadH,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: DataLabStyle.cardBg,
          borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '내 라이딩',
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 16,
                  color: SDSColor.snowliveWhite,
                ),
              ),
            ),
            _fieldChip(fontSize: 13),
            const SizedBox(width: 6),
            _smallChip('여러 경로 보기', _openMultiRoute, fontSize: 13),
          ],
        ),
      ),
      const SizedBox(height: _kMobileListHeadGap),
      if (_loadingTracks)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 60),
          // 틀 모드는 페이지 가운데 아이콘 하나만 — 여기서 또 띄우지 않는다.
          child: widget.skeleton
              ? const SizedBox(height: 90)
              : const Center(child: DataLabLoadingBox()),
        )
      else if (_byDate.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text(
              _tracks.isEmpty
                  ? '아직 기록된 라이딩이 없어요. 폴리곤 라이딩 후 확인해주세요.'
                  : '조건에 맞는 라이딩이 없어요.',
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
              ),
            ),
          ),
        )
      else if (_mobileCardView)
        _mobileRideCards()
      else
        // 표 보기는 PC와 **똑같은 단일 스크롤 표**(_scrollableTable)를 쓴다.
        // 날짜별 카드로 쪼개면 스티키 오버레이(_stickyGroupHeader)가 측정할
        // 표(_tableKey)가 없어 날짜·헤더 고정이 안 걸린다 — 반드시 한 덩어리로.
        Container(
          // 왼쪽은 카드가 여백을 갖고(좁게), 오른쪽은 0이라 표가 카드 끝까지
          // 닿는다 — 끝까지 밀었을 때 나올 여백은 표가 쓴다([_tableInset]).
          padding: const EdgeInsets.fromLTRB(12, 16, 0, 16),
          decoration: BoxDecoration(
            color: DataLabStyle.cardBg,
            borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
          ),
          clipBehavior: Clip.antiAlias,
          child: KeyedSubtree(key: _tableKey, child: _scrollableTable()),
        ),
    ],
  );

  Widget _wideRidingCard() => Container(
    // 타이틀·버튼 행이 커진 만큼 위 여백도 같이 늘린다.
    padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
    decoration: BoxDecoration(
      color: DataLabStyle.cardBg,
      // 리스트 카드만 라운드가 20이다(통계 카드는 12).
      borderRadius: BorderRadius.circular(DataLabStyle.listCardRadius),
      boxShadow: DataLabStyle.cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '내 라이딩',
                style: SDSTextStyle.bold.copyWith(
                  // 목업은 PC 16 / 타블렛 16 → 둘 다 +2.
                  fontSize: 18,
                  color: SDSColor.snowliveWhite,
                ),
              ),
            ),
            _fieldChip(),
            const SizedBox(width: 16),
            _smallChip('여러 경로 한 번에 보기', _openMultiRoute, fontSize: 14),
          ],
        ),
        const SizedBox(height: 20),
        if (_loadingTracks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: widget.skeleton
                ? const SizedBox(height: 36)
                : const Center(child: CircularProgressIndicator()),
          )
        else if (_byDate.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                _tracks.isEmpty
                    ? '아직 기록된 라이딩이 없어요. 폴리곤 라이딩 후 확인해주세요.'
                    : '조건에 맞는 라이딩이 없어요.',
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 14,
                  color: SDSColor.snowliveWhite.withOpacity(
                    DataLabStyle.subText,
                  ),
                ),
              ),
            ),
          )
        else if (_mobile && _mobileCardView)
          _mobileRideCards()
        else
          // 표 영역을 **정상 빌드 단계**에서 측정 키로 감싼다. (키를 표 내부의
          // 중첩 LayoutBuilder 안에 두면 스티키 오버레이 빌드 시점에 안 잡힘)
          KeyedSubtree(key: _tableKey, child: _scrollableTable()),
      ],
    ),
  );

  /// 모바일 카드 보기(목업 201:91372) — 라이딩 1건이 카드 1장.
  /// 표와 같은 데이터·같은 묶음(날짜별)을 쓰고 배치만 다르다.
  Widget _mobileRideCards() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final g in _byDate) ...[
        const SizedBox(height: _kMobileDateTopGap),
        // 카드 보기는 날짜가 카드 **밖**(어두운 페이지 배경)에 선다
        // (목업 201:91372) → 글자는 흰색이다.
        Text(
          g.key,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 15,
            color: DataLabStyle.onPage,
          ),
        ),
        const SizedBox(height: 10),
        for (final t in g.value) ...[
          _mobileRideCard(t),
          const SizedBox(height: _kMobileListCardGap),
        ],
        const SizedBox(height: _kGroupGap - _kMobileListCardGap),
      ],
    ],
  );

  Widget _mobileRideCard(Map<String, dynamic> t) {
    // 제목 = 스키장 · 슬로프 · 시간 · 점수(모두 **좌측 정렬**, 사용자 확정).
    final resort = '${t['resort_name'] ?? ''}'.trim();
    final slope = '${t['slope'] ?? '-'}';
    final head = resort.isEmpty ? slope : '$resort $slope';
    // 제목에 든 필드(번호·시간·스키장·슬로프·총점·경로)는 아래 목록에서 뺀다.
    const inTitle = {'resort_name', 'slope', 'score'};
    final listCols = [
      for (final c in _visibleCols)
        if (!c.route &&
            c.text != null &&
            c.key != null &&
            !inTitle.contains(c.key))
          c,
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 제목 = 스키장·슬로프(좌) + 점수(우측 정렬).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  head,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${t['score'] ?? 0}점',
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 16,
                  color: SDSColor.snowliveWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          // 시간은 스키장 아랫줄에 작은 회색 글씨로(오전/오후 = am/pm).
          Text(
            _hmAmPm(_hm(_when(t))),
            style: SDSTextStyle.regular.copyWith(
              fontSize: 13,
              color: SDSColor.snowliveWhite.withOpacity(0.45),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: DataLabStyle.tableLine),
          const SizedBox(height: 12),
          // 제목에 없는 **전체 필드**를 라벨/값으로 나열(숨김 필드는 제외).
          _mobileRideGrid(t, listCols),
          if (t['viewable'] == true) ...[
            const SizedBox(height: 20),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openRideDialog(
                (t['riding_track_id'] as num).toInt(),
                '${t['slope'] ?? ''}',
                '${t['resort_name'] ?? ''}',
              ),
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DataLabStyle.rowButtonBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '경로 보기',
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 14,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 모바일 카드 본문 줄 목록 — 턴 4열은 '턴 횟수(숏/미들/롱)' 한 줄로 합치고,
  /// 반경/밸런스 라벨은 띄어쓰기해서 보여준다.
  /// 카드 안 항목 — 라벨 위, 값 아래로 쌓아 한 줄에 [_kRideGridPerRow]개씩.
  /// 좌우로 벌려 두면 라벨과 값이 멀어 어느 값이 뭔지 눈이 따라가기 어렵다.
  static const int _kRideGridPerRow = 3;

  Widget _mobileRideGrid(Map<String, dynamic> t, List<_GridCol> listCols) {
    final items = [
      for (final c in listCols) (label: c.label, value: c.text!(t)),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += _kRideGridPerRow) {
      final chunk = items.skip(i).take(_kRideGridPerRow).toList();
      final last = i + _kRideGridPerRow >= items.length;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : _kRideGridRowGap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var j = 0; j < _kRideGridPerRow; j++)
                Expanded(
                  // 칸을 똑같이 나누면 마지막 값이 일찍 끝나 오른쪽이 늘 비어
                  // 보인다 — 앞 칸을 넓혀 마지막 값의 **시작점**을 오른쪽으로
                  // 민다. 마지막 칸은 가장 긴 값('27.8km/h')이 들어갈 만큼만.
                  flex: _kRideGridFlex[j],
                  child: j < chunk.length
                      ? _mobileRideCell(chunk[j].label, chunk[j].value)
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  static const double _kRideGridRowGap = 14;
  static const List<int> _kRideGridFlex = [3, 3, 2];

  Widget _mobileRideCell(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SDSTextStyle.regular.copyWith(
          fontSize: 13,
          color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SDSTextStyle.bold.copyWith(
          fontSize: 15,
          color: SDSColor.snowliveWhite.withOpacity(0.85),
        ),
      ),
    ],
  );

  /// "HH:MM"(24시간) → "h:MM am/pm".
  String _hmAmPm(String hm) {
    final parts = hm.split(':');
    if (parts.length < 2) return hm;
    final h = int.tryParse(parts[0]);
    if (h == null) return hm;
    final ap = h < 12 ? 'am' : 'pm';
    var hh = h % 12;
    if (hh == 0) hh = 12;
    return '$hh:${parts[1]} $ap';
  }

  int _turnNum(dynamic v) => (v is num) ? v.toInt() : 0;

  /// 표의 최소 폭 = 좌우 여백 + 보이는 열 폭 합. 자리가 이보다 좁으면 **가로로
  /// 스크롤**한다(고정 열은 왼쪽에 붙어 있고 나머지만 스크롤). 숨김 필드로 열이
  /// 줄면 그만큼 기준 폭도 같이 줄어든다.
  double get _tableMinW => _tableInset.horizontal + _sumW(_visibleCols);

  /// 표가 제 폭([_kTableMinW])보다 좁은 자리에 들어가면 **가로로 스크롤**한다.
  /// 열이 13개라 타블렛에서는 그대로는 다 안 들어간다.
  ///
  /// 열을 왼쪽에 고정하지 않는다 — 고정하면 경계에서 내용이 잘려 표가 둘로
  /// 나뉘어 보인다(사용자 확정). 대신 `경로 보기`를 **맨 앞 열**에 둬서
  /// 기본 상태에서 바로 누를 수 있게 했다.
  /// 행이 `Expanded`로 폭을 나누므로 스크롤 안에서는 폭을 고정해 줘야 한다
  /// (무한 폭이면 터진다).
  Widget _scrollableTable() => LayoutBuilder(
    builder: (context, c) {
      final full = math.max(c.maxWidth, _tableMinW);
      // 다 들어가면 쪼갤 필요가 없다 — 한 덩어리로 그린다.
      if (full <= c.maxWidth) {
        _tableIsHScroll = false;
        final groups = _byDate;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var gi = 0; gi < groups.length; gi++) ...[
              KeyedSubtree(
                key: _groupKey(gi),
                child: _dateHead(groups[gi].key),
              ),
              _tableHeader(),
              for (var i = 0; i < groups[gi].value.length; i++)
                _tableRow(
                  groups[gi].value[i],
                  index: i,
                  last: i == groups[gi].value.length - 1,
                ),
              const SizedBox(height: _kGroupGap),
            ],
          ],
        );
      }
      // 좁으면 가로로 스크롤하되 고정 열은 왼쪽에 붙여 둔다.
      // 스크롤은 **날짜 묶음마다 따로** 돈다.
      _tableIsHScroll = true;
      final groups = _byDate;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var gi = 0; gi < groups.length; gi++)
            KeyedSubtree(
              key: _groupKey(gi),
              child: _groupTable(gi, groups[gi], full),
            ),
        ],
      );
    },
  );

  /// 날짜 묶음 하나 = [고정 열 | 가로 스크롤 열] 한 덩어리.
  /// 고정 열을 Stack 위에 올려야 스크롤 내용이 그 뒤로 지나간다.
  Widget _groupTable(
    int gi,
    MapEntry<String, List<Map<String, dynamic>>> g,
    double full,
  ) {
    final ctrl = _hCtrl(gi);
    final rows = g.value;
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final off = ctrl.hasClients ? ctrl.offset : 0.0;
        // 번호 열이 접힌 만큼 고정 영역이 좁아지고, 그 자리를 스크롤 열이
        // 메운다. 스크롤 콘텐츠 폭은 그대로라 열 정렬은 흐트러지지 않는다.
        final fold = _foldT(off);
        final stickyW = _stickyW(fold);
        final fade = (off / _kStickyFadeW).clamp(0.0, 1.0);
        return Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(left: stickyW),
              child: ScrollConfiguration(
                // 웹 기본값에는 마우스 드래그가 없어 손으로 끌 수 없다.
                behavior: const _TableScrollBehavior(),
                child: SingleChildScrollView(
                  controller: ctrl,
                  scrollDirection: Axis.horizontal,
                  // 끝에서 튕기지 않고 딱 멈춘다 — macOS/iOS 기본은 Bouncing이라
                  // 오른쪽 끝을 지나쳤다 되돌아온다.
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                    width: full - _stickyContentW,
                    // 끝 여백은 행 **바깥**이어야 한다 — 행 안쪽 패딩으로 두면
                    // 줄무늬 배경이 거기까지 칠해져 여백으로 안 보인다(왼쪽은
                    // 카드 패딩이라 배경 밖이다).
                    child: Padding(
                      padding: EdgeInsets.only(right: _tableInset.right),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: _kDateHeadH),
                          _tableHeader(skipSticky: true),
                          for (var i = 0; i < rows.length; i++)
                            _tableRow(
                              rows[i],
                              index: i,
                              skipSticky: true,
                              last: i == rows.length - 1,
                            ),
                          const SizedBox(height: _kGroupGap),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: stickyW + _kStickyFadeW,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dateHead(g.key, pinned: true),
                  _stickyCell(header: true, fade: fade, fold: fold),
                  for (var i = 0; i < rows.length; i++)
                    _stickyCell(
                      track: rows[i],
                      index: i,
                      last: i == rows.length - 1,
                      fade: fade,
                      fold: fold,
                    ),
                  const ColoredBox(
                    color: DataLabStyle.cardBg,
                    child: SizedBox(height: _kGroupGap, width: double.infinity),
                  ),
                ],
              ),
            ),
            _endFade(ctrl),
          ],
        );
      },
    );
  }

  /// 오른쪽 끝 페이드 — "이쪽에 더 있다"를 알린다. **끝까지 밀면 사라진다**
  /// — 남아 있으면 더 있는 줄 알고 계속 밀게 된다.
  Widget _endFade(ScrollController ctrl) => Positioned(
    top: 0,
    bottom: _kGroupGap, // 묶음 사이 빈칸까지 덮지 않는다
    right: 0,
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: ctrl,
        builder: (context, _) {
          // 첫 프레임엔 컨트롤러가 아직 안 붙었거나, 붙었어도 **크기가 아직
          // 안 잡혀** maxScrollExtent가 null이다(hasClients만 보면 터진다).
          // 그때는 '아직 더 있다'로 보고 페이드를 그대로 둔다 — '남은 거리
          // 0'으로 두면 페이드가 깜빡 사라졌다 돌아온다.
          final ready = ctrl.hasClients && ctrl.position.hasContentDimensions;
          final left = ready
              ? ctrl.position.maxScrollExtent - ctrl.offset
              : _kEndFadeW;
          // 끝 _kEndFadeW 구간에서 서서히 걷힌다(뚝 끊기지 않게).
          final t = (left / _kEndFadeW).clamp(0.0, 1.0);
          if (t <= 0) return const SizedBox.shrink();
          return Opacity(
            opacity: t,
            child: Container(
              width: _kEndFadeW,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  // 끝 1/4은 완전히 덮는다 — 거기까지 반투명이면 마지막
                  // 글자가 어중간하게 비쳐 더 지저분하다.
                  stops: const [0, 0.75, 1],
                  colors: [
                    DataLabStyle.cardBg.withOpacity(0),
                    DataLabStyle.cardBg,
                    DataLabStyle.cardBg,
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  /// 고정 열(번호~총점)이 글자를 그리는 폭. 표 왼쪽 여백은 타블렛 10 / PC 20이라
  /// const가 될 수 없다.
  double get _stickyContentW => _tableInset.left + _sumW(_pinnedCols);

  /// 모바일만 — 가로로 밀면 고정 열 중 **첫 열(번호)**을 접어 넣는다.
  /// 슬로프명은 그대로 왼쪽에 남아 어느 줄인지 계속 알 수 있다.
  double get _leadFoldW {
    if (!_mobile) return 0;
    final p = _pinnedCols;
    return p.length > 1 ? _colW(p.first) : 0;
  }

  /// 가로 스크롤 양 → 접힘 정도(0 펼침 ~ 1 완전히 접힘).
  double _foldT(double offset) {
    final f = _leadFoldW;
    return f <= 0 ? 0 : (offset / f).clamp(0.0, 1.0);
  }

  /// 접힌 만큼 좁아진 고정 열 폭.
  double _stickyW(double t) => _stickyContentW - _leadFoldW * t;
  static const double _kTimeColW = 78;
  static const double _kTimeColWMobile = 64;

  double get _timeColW => _mobile ? _kTimeColWMobile : _kTimeColW;

  /// 고정 열 오른쪽에 덧대는 페이드 — 스크롤되는 글자가 경계에서 뚝 잘리지
  /// 않고 흐려지며 뒤로 들어가게 한다.
  static const double _kStickyFadeW = 16;

  /// 표 오른쪽 끝 페이드 폭. 끝까지 민 뒤에는 걷힌다.
  /// 40으로는 글자 한 칸도 못 덮어 "잘렸다"로 보인다 — 열 하나는 가릴 폭.
  static const double _kEndFadeW = 40;

  /// 날짜 머리글 한 덩어리(글줄 18 + 아래 간격)와 그룹 사이 간격.
  static const double _kDateHeadH = 45;
  static const double _kGroupGap = 36;

  /// 날짜 머리글. 고정 열 쪽은 폭이 좁아 [OverflowBox]로 넘겨 그린다
  /// (스크롤되는 표 위에 겹쳐 그려지므로 가려지지 않는다).
  Widget _dateHead(String key, {bool pinned = false}) {
    final text = Text(
      _ymdDotStr(key),
      maxLines: 1,
      softWrap: false,
      style: SDSTextStyle.bold.copyWith(
        fontSize: 16,
        color: SDSColor.snowliveWhite,
      ),
    );
    if (!pinned) {
      return SizedBox(
        height: _kDateHeadH,
        child: Align(alignment: Alignment.centerLeft, child: text),
      );
    }
    return ColoredBox(
      color: DataLabStyle.cardBg,
      child: SizedBox(
        height: _kDateHeadH,
        child: Align(
          alignment: Alignment.centerLeft,
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: 300,
            child: text,
          ),
        ),
      ),
    );
  }

  /// 고정 열 한 줄(번호·시간·스키장·슬로프·총점) — 뒤로 표가 지나가므로 바탕을
  /// 꼭 칠한다. 열은 [_pinnedCols]를 그대로 그린다.
  Widget _stickyCell({
    Map<String, dynamic>? track,
    int index = 0,
    bool header = false,
    bool last = false,
    double fade = 1,
    double fold = 0,
  }) {
    final bg = header ? DataLabStyle.chipBg : _rowBg(index);
    const line = Border(bottom: BorderSide(color: DataLabStyle.tableLine));
    return SizedBox(
      height: _rowH,
      child: Row(
        children: [
          Container(
            width: _stickyW(fold),
            padding: EdgeInsets.only(left: _tableInset.left),
            decoration: BoxDecoration(
              color: bg,
              border: (header || last) ? null : line,
            ),
            child: Row(
              children: [
                for (var i = 0; i < _pinnedCols.length; i++)
                  _foldable(
                    _pinnedCols[i],
                    header
                        ? _gHeadCell(_pinnedCols[i])
                        : _gDataCell(_pinnedCols[i], track!),
                    fold: i == 0 ? fold : 0,
                  ),
              ],
            ),
          ),
          // 페이드 — 행 구분선은 여기까지 이어 그려야 선이 끊겨 보이지 않는다.
          // 맨 왼쪽(밀기 전)에는 가릴 게 없어 투명하게 둔다.
          Container(
            width: _kStickyFadeW,
            decoration: BoxDecoration(
              border: header ? null : line,
              gradient: LinearGradient(
                colors: [bg.withOpacity(fade), bg.withOpacity(0)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 열 머리글 셀 — 고정폭, 좌측 정렬(사용자 확정).
  Widget _gHeadCell(_GridCol c) => SizedBox(
    width: _colW(c),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: _cellPad),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          c.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SDSTextStyle.bold.copyWith(
            fontSize: _cellFont,
            color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
          ),
        ),
      ),
    ),
  );

  /// 데이터 셀 하나 — '경로'는 버튼, 나머지는 텍스트(총점은 진하게).
  Widget _gDataCell(_GridCol c, Map<String, dynamic> t) {
    if (c.route) {
      return SizedBox(
        width: _colW(c),
        child: Align(
          alignment: Alignment.centerLeft,
          child: t['viewable'] == true
              ? _smallChip(
                  '경로 보기',
                  () => _openRideDialog(
                    (t['riding_track_id'] as num).toInt(),
                    '${t['slope'] ?? ''}',
                    '${t['resort_name'] ?? ''}',
                  ),
                  fontSize: _mobile ? 12 : 14,
                  vertical: _mobile ? 6 : 9,
                  background: DataLabStyle.rowButtonBg,
                )
              : const SizedBox.shrink(),
        ),
      );
    }
    return SizedBox(
      width: _colW(c),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: _cellPad),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            c.text!(t),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SDSTextStyle.regular.copyWith(
              fontSize: _cellFont,
              color: c.strong
                  ? SDSColor.snowliveWhite
                  : SDSColor.snowliveWhite.withOpacity(0.8),
            ),
          ),
        ),
      ),
    );
  }

  /// PC·타블렛은 좌우 10. 모바일은 왼쪽 여백을 카드가 갖고 있어 0이고,
  /// 오른쪽은 **끝까지 밀었을 때** 마지막 열 뒤에 남는 여백이다.
  EdgeInsets get _tableInset => _mobile
      ? const EdgeInsets.only(right: 12)
      : const EdgeInsets.symmetric(horizontal: 10);

  /// 표 행·헤더 높이와 글자 — PC 54/14, 타블렛 41/13(목업).
  /// 목업 타블렛은 41이지만 좁은 화면에서 답답해 48로 키웠다(사용자 확정).
  double get _rowH => _mobile ? 48 : (_tablet ? 48 : 54);

  /// 통계 카드 값 — PC 24 / 타블렛 20(목업).
  /// 제목↔큰 숫자 간격. 모바일은 카드가 전체폭이라 둘이 붙어 보인다.
  double get _labelValueGap =>
      _mobile ? _kLabelValueGapMobile : _kLabelValueGap;

  /// 카드 제목 밑 큰 수치 — 폭에 상관없이 **24**로 통일한다(사용자 확정).
  /// 좁은 화면에서 20으로 줄이면 카드마다 숫자 크기가 달라 보인다.
  double get _statValueFont => 24;

  /// 목업은 PC 12 / 타블렛 13이지만 화면에서 작아 **둘 다 +2** 했다(사용자 확정).
  double get _cellFont => _mobile ? 13 : (_tablet ? 15 : 14);

  /// 열 머리글 한 줄. [skipSticky]면 고정 열(번호~총점)을 빼고 스크롤 열만.
  Widget _tableHeader({bool skipSticky = false}) => Container(
    height: _rowH,
    padding: skipSticky ? EdgeInsets.zero : _tableInset,
    decoration: const BoxDecoration(color: DataLabStyle.chipBg),
    child: Row(
      children: [
        for (final c in (skipSticky ? _scrollCols : _visibleCols))
          _gHeadCell(c),
      ],
    ),
  );

  /// 한 줄 걸러 바탕을 아주 옅게 밝힌다 — 열이 많아 눈이 줄을 놓치기 쉽다.
  /// 고정 열([_stickyCell])은 바탕을 직접 칠하므로 같은 색을 섞어 쓴다.
  static const Color _kRowStripe = Color(0x08FFFFFF);
  Color _rowBg(int index) => index.isOdd
      ? Color.alphaBlend(_kRowStripe, DataLabStyle.cardBg)
      : DataLabStyle.cardBg;

  /// [last]면 아래 구분선을 그리지 않는다 — 묶음 끝에 선이 떠 있어 보인다.
  /// [skipSticky]면 고정 열(번호~총점)을 빼고 스크롤 열만 그린다.
  Widget _tableRow(
    Map<String, dynamic> t, {
    int index = 0,
    bool skipSticky = false,
    bool last = false,
  }) {
    return Container(
      height: _rowH,
      padding: skipSticky ? EdgeInsets.zero : _tableInset,
      decoration: BoxDecoration(
        color: index.isOdd ? _kRowStripe : null,
        border: last
            ? null
            : const Border(bottom: BorderSide(color: DataLabStyle.tableLine)),
      ),
      child: Row(
        children: [
          for (final c in (skipSticky ? _scrollCols : _visibleCols))
            _gDataCell(c, t),
        ],
      ),
    );
  }

  /// 턴 셀 포맷(변경버전 재이식). 값 없으면 '-'.
  String _turnBeon(dynamic v) => v == null ? '-' : '$v번';
  String _radiusStr(dynamic v) => (v is num) ? '${v.toStringAsFixed(1)}m' : '-';
  String _turnBalStr(dynamic v) => v == null ? '-' : '$v%';

  /// 보조 알약 버튼(여러 경로 보기 · 경로 보기).
  /// 네모 버튼. 높이 = 글줄 16 + 위아래 [vertical] → 기본 36으로
  /// 필터 칩([_kChipHeight])과 같다.
  Widget _smallChip(
    String label,
    VoidCallback onTap, {
    double fontSize = 15,
    double vertical = (_kChipHeight - 16) / 2,
    Color background = SDSColor.gray900,
  }) => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: vertical),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        // 글줄 16 고정 — 폰트 메트릭에 따라 버튼 높이가 들쭉날쭉하지 않게.
        // 경로 보기는 16 + 패딩 9*2 = 34. 행 54 안에서 위아래 여백이 정확히 10이 된다.
        child: Text(
          label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: fontSize,
            height: 16 / fontSize,
            // 어두운 바탕이라 바탕 대신 글자를 죽여 hover를 표시한다.
            color: SDSColor.snowliveWhite.withOpacity(
              hovered ? DataLabStyle.hoverContentOpacity : 1,
            ),
          ),
        ),
      ),
    ),
  );

  // ───────────────────────── 팝업·액션 ─────────────────────────

  /// 기간 선택 — 목업의 연·월·일 휠 팝업.
  /// `전체 기간 보기`를 고르면 start·end가 null로 와서 기간 제한이 사라진다.
  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDataLabDatePopup(
      context,
      start: _sumStart,
      end: _sumEnd,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      // 모바일은 목업(201:92039)대로 바텀시트.
      sheet: _mobile,
    );
    if (picked == null) return;
    await _applyWithLoading(() {
      _sumStart = picked.start;
      _sumEnd = picked.end;
    });
  }

  /// 궤적 팝업 — 목업의 탭 구성(3D·추적·맵·2D·그래프).
  Future<void> _openRideDialog(
    int trackId,
    String slopeName, [
    String resortName = '',
  ]) async {
    // 모바일·타블렛은 팝업에 담기엔 좁아 **화면으로 넘어간다**(목업 198:81026,
    // 타블렛도 모바일과 같게 — 사용자 확정). 궤적은 그 화면이 다시 불러오므로
    // 여기서는 주소만 넘긴다.
    if (_tablet) {
      await Get.toNamed(
        '${WebRoutes.rideRoute}?id=$trackId'
        '&slope=${Uri.encodeComponent(slopeName)}'
        '&resort=${Uri.encodeComponent(resortName)}',
      );
      return;
    }
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = DataLabDemo.userIdOr(
      (uid is int) ? uid : int.tryParse('$uid'),
    );
    if (userId == null) return;
    final res = await _rideApi.fetchRideDetail(
      userId: userId,
      trackId: trackId,
    );
    if (!mounted) return;
    if (!res.success || res.data is! Map) {
      showWebToast(context, '궤적을 불러오지 못했어요.');
      return;
    }
    final detail = RideDetail.fromJson(Map<String, dynamic>.from(res.data));
    if (!mounted) return;
    await showDataLabRoutePopup(
      context,
      detail: detail,
      slopeName: slopeName,
      resortName: resortName,
    );
  }

  /// 여러 경로 한 번에 보기 — 지금 화면의 **필터가 걸린 목록**을 그대로 넘긴다.
  Future<void> _openMultiRoute() async {
    // 모바일·타블렛은 화면으로 넘어간다(목업 201:91044). 목록을 통째로 넘기면
    // 새로고침에서 빈 화면이 되므로 **필터 조건만** 주소에 싣는다.
    if (_tablet) {
      String d(DateTime? v) =>
          v == null ? '' : v.toIso8601String().substring(0, 10);
      await Get.toNamed(
        '${WebRoutes.rideMulti}?from=${d(_sumStart)}&to=${d(_sumEnd)}'
        '&resort=${_resortFilter ?? ''}&slope=${_slopeFilter ?? ''}',
      );
      return;
    }
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = DataLabDemo.userIdOr(
      (uid is int) ? uid : int.tryParse('$uid'),
    );
    if (userId == null) return;
    await showDataLabMultiRoutePopup(
      context,
      tracks: _filteredTracks,
      userId: userId,
    );
  }

  /// 필터칩 + 시즌권 배지 — **스크롤과 무관하게 화면 위에 떠 있다.**
  /// 우측 하단은 오픈채팅 버튼과 겹쳐서 우측 상단에 둔다.
  static const double _kBadgeSize = 72;

  /// 배지와 필터칩 사이 간격.
  static const double _kBadgeGap = 30;

  /// PC 상단 고정 바 높이 — 필터칩·뱃지를 떠 있는 오버레이가 아니라
  /// 화면 상단에 **배경 있는 바로 고정**한다(사용자 요청). 배지(72)+상하 여백.
  static const double _kPcTopBarH = 96;
  static const double _kPcTopBarPadV = 12;

  /// 표 날짜 머리글이 **고정될 때만** 날짜줄 위에 두는 여백.
  static const double _kPinTopPad = 10;

  /// 바 밑단 선이 다 짙어지는 스크롤 거리(타이틀이 안 움직이는 타블렛용).
  static const double _kTopBarLineIn = 24;

  /// 타이틀 글상자 절반 높이 — PC 32pt / 타블렛 24pt 기준.
  double get _titleHalf => _tablet ? 17.0 : 22.5;

  /// 타이틀 상단 여백 — 웹 공통 홈 값(PC 58 / 타블렛 20).
  double get _titleTop =>
      _tablet ? webHomePagePadding(context).top : _kPcTitleTop;

  /// 바 안 콘텐츠 윗여백. 줄 높이는 배지(72)가 정하므로, 타블렛은 타이틀이
  /// 제 여백(20)에 놓이도록 역산한다.
  double get _topBarPadV =>
      _tablet ? _titleTop + _titleHalf - _kBadgeSize / 2 : _kPcTopBarPadV;

  /// 맨 위에서 줄이 제자리보다 아래에 놓이는 거리. 타블렛은 타이틀 여백이
  /// 작아 내려갈 자리가 없다.
  double get _filterDrop => _tablet ? 0.0 : _kPcFilterDrop;

  /// PC 타이틀 상단 여백 — 웹 공통 홈(webHomePagePadding) 58과 같은 값.
  static const double _kPcTitleTop = 58;

  /// 맨 위에서 타이틀·필터·배지가 바 안 제자리보다 아래에 놓이는 거리.
  /// 스크롤을 이만큼 내리면 제자리에 닿아 고정된다.
  static const double _kPcFilterDrop = _kPcTitleTop - _kPcTopBarH / 2 + 22.5;

  /// PC — 필터칩 + 배지를 한 줄로 묶어 **카드 우측 끝**에 맞춰 띄운다.
  /// 타블렛 — 목업대로 **필터칩은 바닥 가운데**, 배지는 우측 상단에 따로 띄운다.
  List<Widget> _floatingControls(double avail) {
    if (_mobile) {
      return [
        _mobileStickyBar(),
        // 모바일(데이터랩 웹뷰)은 오픈채팅 버튼이 없으므로 배지를 **그 원래
        // 자리(우하단)**에 둔다. 크기도 그 버튼(53)에 맞춘다.
        Positioned(
          right: _kOpenChatRight,
          // 하단 safe area(앱 웹뷰 홈 인디케이터 등)가 있으면 그 위로.
          bottom: _kOpenChatBottom + MediaQuery.of(context).padding.bottom,
          child: _badge(size: _kOpenChatSize),
        ),
      ];
    }
    // PC·타블렛 — 떠 있는 오버레이가 아니라 **화면 상단에 배경 있는 바로
    // 고정**(사용자 요청). 바는 블록 폭 안에서 타이틀을 왼쪽, 필터칩+뱃지를
    // 우측 끝(카드 우측선)에 맞춘다.
    final maxDrop = _filterDrop;
    return [
      AnimatedBuilder(
        animation: _scrollCtrl,
        builder: (context, child) {
          final offset = _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;
          // 맨 위에서는 필터·배지를 타이틀 줄에 나란히 두고, 스크롤을 내리면
          // 그만큼 끌어올려 바 안 제자리에 멈춘다. 타블렛은 타이틀 여백이
          // 작아 내려갈 자리가 없다(maxDrop 0) → 처음부터 제자리다.
          final drop = maxDrop <= 0
              ? 0.0
              : (maxDrop - offset).clamp(0.0, maxDrop);
          // 선은 타이틀이 올라붙는 흐름에 맞춰 같이 짙어진다 —
          // 제자리(drop 0)에 닿는 순간 100%. 내려갈 자리가 없으면 스크롤
          // 자체를 기준으로 삼는다.
          final lineOp = maxDrop > 0
              ? 1 - drop / maxDrop
              : (offset / _kTopBarLineIn).clamp(0.0, 1.0);
          return Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: _kPcTopBarH,
              decoration: BoxDecoration(
                color: DataLabStyle.barBg,
                border: Border(
                  bottom: BorderSide(
                    color: SDSColor.snowliveWhite.withOpacity(0.08 * lineOp),
                  ),
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: _blockSideGap(avail),
                vertical: _topBarPadV,
              ),
              // 바 밖(타이틀 줄)까지 내려가므로 잘리지 않게 그대로 넘긴다.
              child: Transform.translate(offset: Offset(0, drop), child: child),
            ),
          );
        },
        child: Row(
          children: [
            // 타이틀도 한 줄에 묶는다 — 맨 위에서는 제자리에 있고 스크롤하면
            // 필터·배지와 함께 바로 끌려 올라간다.
            Expanded(child: _header()),
            _filterChips(),
            const SizedBox(width: _kBadgeGap),
            _badge(),
          ],
        ),
      ),
    ];
  }

  Widget _filterChips() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _dateChip(),
      const SizedBox(width: 6),
      _resortChip(),
      const SizedBox(width: 6),
      // 스키장을 안 골라도 슬로프만 따로 고를 수 있다 → 항상 꺼내 둔다.
      _slopeChip(),
    ],
  );

  /// '데이터' 알약필터(변경버전 재이식) — 그리드·모바일 카드에서 어떤 필드를
  /// 보여줄지 체크로 고른다. 번호·시간·스키장·슬로프는 항상 보이는 열이라 빠진다.
  /// '데이터' 필드 토글 — 하는 일이 상단 스키장·슬로프 필터와 같아서
  /// 생김새도 같은 알약으로 간다(왼쪽에 필터 아이콘). 전용 에셋이 없어
  /// 구글 Material 아이콘을 쓴다.
  Widget _fieldChip({double fontSize = 15}) => dataLabChipShell(
    onTap: _openFieldMenu,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    shadow: false,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 아래로 갈수록 짧아지는 3줄(Material `filter_list_rounded` 모양).
        // (에셋 `icon_datalab_view_list`는 길이가 같은 3줄이라 '리스트 보기'다)
        const DataLabIcon('filter', size: 16),
        const SizedBox(width: 5),
        Text(_fieldChipLabel, style: dataLabChipTextStyle),
      ],
    ),
  );

  /// 끈 항목이 없으면 '전체 데이터', 있으면 켜진 개수를 센다 —
  /// 항목 이름을 다 늘어놓으면 칩이 표보다 길어진다.
  String get _fieldChipLabel {
    final total = _toggleFields.length;
    final on = total - _hiddenFields.length;
    return on >= total ? '전체 데이터' : '데이터 $on개';
  }

  /// 토글 가능한 필드(키가 있는 열). 번호·시간·스키장·슬로프는 키가 없어 제외.
  List<MapEntry<String, String>> get _toggleFields => [
    for (final c in _cols)
      if (c.key != null) MapEntry(c.key!, c.label),
  ];

  /// 표시할 필드 고르기 — 껍데기·버튼은 날짜 선택 팝업과 같은 공통 스타일로
  /// 간다(흰 카드 · 라운드 16 · 우상단 X · 하단 확인). 모바일은 바텀시트.
  Future<void> _openFieldMenu() async {
    final sheet = _mobile;
    await showWebOverlayModal<void>(
      context: context,
      alignment: sheet ? Alignment.bottomCenter : Alignment.center,
      padding: sheet ? EdgeInsets.zero : const EdgeInsets.all(24),
      builder: (_, close) => StatefulBuilder(
        builder: (ctx, setLocal) => Material(
          color: SDSColor.snowliveWhite,
          borderRadius: sheet
              ? const BorderRadius.vertical(top: Radius.circular(16))
              : BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: sheet ? double.infinity : _kFieldMenuW,
              maxHeight: 560,
            ),
            // 닫기 X는 두지 않는다 — 바로 아래 '전체' 줄과 겹치고, 하단
            // 확인 버튼이 같은 일을 한다(바깥을 눌러도 닫힌다).
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                  child: Text(
                    '표시할 필드',
                    textAlign: TextAlign.center,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 16,
                      height: 24 / 16,
                      color: SDSColor.gray900,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 맨 위 '전체' — 하나라도 꺼져 있으면 꺼진 모양이고,
                        // 누르면 전부 켠다. 다 켜져 있으면 전부 끈다.
                        _fieldMenuAllRow(setLocal),
                        for (final f in _toggleFields)
                          _fieldMenuRow(f, setLocal),
                      ],
                    ),
                  ),
                ),
                Padding(
                  // 시트면 하단 safe area 위로(배경은 바닥까지 이어진다).
                  padding: EdgeInsets.fromLTRB(
                    10,
                    20,
                    10,
                    10 + (sheet ? MediaQuery.of(ctx).padding.bottom : 0),
                  ),
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => close(),
                      style:
                          ElevatedButton.styleFrom(
                            backgroundColor: SDSColor.snowliveBlue,
                            elevation: 0,
                            splashFactory: NoSplash.splashFactory,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ).copyWith(
                            overlayColor: const WidgetStatePropertyAll(
                              DataLabStyle.hoverScrim,
                            ),
                          ),
                      child: Text(
                        '확인',
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 16,
                          color: SDSColor.snowliveWhite,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 전체 켜기/끄기 한 줄.
  Widget _fieldMenuAllRow(StateSetter setLocal) {
    final allOn = _hiddenFields.isEmpty;
    return _fieldMenuTile(
      label: '전체',
      checked: allOn,
      bold: true,
      onTap: () {
        setLocal(() {
          _hiddenFields.clear();
          if (allOn) {
            // 다 켜진 상태에서 누르면 전부 끈다.
            _hiddenFields.addAll(_toggleFields.map((f) => f.key));
          }
        });
        setState(() {});
        _persistToggles();
      },
    );
  }

  /// 필드 한 줄 — 체크 에셋은 앱과 같은 것을 쓴다(머티리얼 아이콘 금지).
  Widget _fieldMenuRow(MapEntry<String, String> f, StateSetter setLocal) {
    final shown = !_hiddenFields.contains(f.key);
    return _fieldMenuTile(
      label: f.value,
      checked: shown,
      onTap: () {
        setLocal(() {
          if (!_hiddenFields.remove(f.key)) _hiddenFields.add(f.key);
        });
        setState(() {});
        _persistToggles();
      },
    );
  }

  Widget _fieldMenuTile({
    required String label,
    required bool checked,
    required VoidCallback onTap,
    bool bold = false,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      child: Row(
        children: [
          Image.asset(
            checked
                ? 'assets/imgs/icons/icon_check_filled.png'
                : 'assets/imgs/icons/icon_check_unfilled.png',
            width: 20,
            height: 20,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: (bold ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
              fontSize: 14,
              // 꺼진 항목도 글자는 또렷하게 — 상태는 체크 아이콘으로만 구분한다.
              color: SDSColor.gray900,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _badge({double size = _kBadgeSize}) => DataLabHover(
    builder: (hovered) => Opacity(
      opacity: hovered ? DataLabStyle.hoverContentOpacity : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openSeasonPassPopup,
        child: SizedBox(
          width: size,
          height: size,
          child: ClipRect(
            child: OverflowBox(
              maxWidth: size * DataLabStyle.badgeZoom,
              maxHeight: size * DataLabStyle.badgeZoom,
              child: DataLabStyle.badgeImage(
                width: size * DataLabStyle.badgeZoom,
                height: size * DataLabStyle.badgeZoom,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openSeasonPassPopup() async {
    // 체험(목업) 모드: 배지 탭 → 이용 안내 + '이용하기'(결제 안내로).
    if (widget.demo) {
      await showWebBoxPopup(
        context: context,
        title: '스노우라이브 라이브로그',
        message: '시즌권으로 내 라이딩 상세 데이터를 확인해보세요.\n'
            '지금 보시는 화면은 예시 데이터예요.',
        primaryLabel: '닫기',
        filledPrimary: false,
        extraLabel: '이용하기',
        onExtra: widget.onUse,
      );
      return;
    }
    // 앱 인앱 웹뷰(inapp=1)에서는 결제/환불 동선을 노출하지 않는다(스토어 정책).
    // '결제 내역' 진입(환불 포함)을 숨기고 상태 안내만 남긴다.
    final inApp = webIsInApp();
    await showWebBoxPopup(
      context: context,
      title: '스노우라이브 라이브로그',
      message: '26/27 시즌권 이용중',
      primaryLabel: '확인',
      filledPrimary: false,
      extraLabel: inApp ? null : '결제 내역',
      onExtra: inApp ? null : () => showDataLabPaymentInfoPopup(context, _vm),
    );
  }

  /// 구매 내역 — 목업(197:59142)은 표의 '경로 보기'와 같은 어두운 알약이다
  /// (#111 · 라운드 6 · 좌우 12 / 상하 10 · bold 13 → 87×36).
  Widget _paymentInfoButton() {
    // 앱 인앱 웹뷰(inapp=1)에서는 결제/환불 동선을 노출하지 않는다(스토어 정책).
    // 체험(목업) 모드도 결제내역이 없으므로 숨긴다(하단 CTA로 안내).
    if (webIsInApp() || widget.demo || widget.skeleton) {
      return const SizedBox.shrink();
    }
    return Center(
      // 글자는 목업 13이지만 바로 위 '여러 경로 한 번에 보기' 알약과 맞춰 15다.
      // 높이는 40(= 글줄 16 + 상하 12) — 목업 36보다 한 단계 크다.
      child: _smallChip(
      '내 결제 정보',
      () => showDataLabPaymentInfoPopup(context, _vm),
      vertical: 12,
      ),
    );
  }

  // ───────────────────────── 포맷 ─────────────────────────

  String _when(Map<String, dynamic> t) =>
      (t['pass_time'] ?? t['created_at'] ?? '').toString();

  String _datePart(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  /// "2026-11-24T16:50:12" → "16:50".
  String _hm(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 16 ? s.substring(11, 16) : '-';
  }

  String _ymdDot(DateTime? d) => d == null
      ? '전체 기간'
      : '${d.year}. ${d.month.toString().padLeft(2, '0')}. '
            '${d.day.toString().padLeft(2, '0')}';

  String _ymdDotStr(String ymd) => _ymdDot(DateTime.tryParse(ymd)) == '전체 기간'
      ? ymd
      : _ymdDot(DateTime.parse(ymd));

  String _fmtDistance(double m) =>
      m < 1000 ? '${m.round()}m' : '${(m / 1000).toStringAsFixed(2)}km';

  /// 분포 x축(min·max) 단위 포맷 — 생숫자 오해(예: 14950을 '시간'으로) 방지.
  String _distAxisFmt(String key, double v) {
    switch (key) {
      case 'time': // 초 → 시간/분
        return v >= 3600
            ? '${(v / 3600).toStringAsFixed(1)}시간'
            : '${(v / 60).round()}분';
      case 'dist': // m → km
        return _fmtDistance(v);
      case 'avg':
      case 'max':
        return '${v.round()}km/h';
      case 'count':
        return '${v.round()}회';
      case 'turnBalance':
        return '${v.round()}%';
      case 'score':
      default:
        return _comma(v);
    }
  }

  String _fmtDurSec(double sec) {
    final s = sec.round();
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
    if (h > 0) return '$h시간 $m분';
    if (m > 0) return '$m분 $ss초';
    return '$ss초';
  }

  String _numStr(dynamic v) => v == null ? '-' : '$v';

  String _comma(num v) => v.toInt().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
}

/// 상단 필터칩 공통 셸 — 바탕 #111 · 테두리 #444 · 라운드 29 · **높이 36**(목업).
/// 높이를 고정하지 않으면 글줄·테두리 때문에 37 안팎으로 흔들린다.
const double _kChipHeight = 36;

TextStyle get dataLabChipTextStyle => SDSTextStyle.bold.copyWith(
  fontSize: 13,
  height: 16 / 13,
  color: SDSColor.snowliveWhite,
);

Widget dataLabChipShell({
  required Widget child,
  required VoidCallback? onTap,
  EdgeInsets padding = const EdgeInsets.only(left: 14, right: 9),

  /// 상단 필터 바는 콘텐츠 위에 떠 있어 그림자가 필요하다.
  /// 카드 안에 있는 칩은 띄울 이유가 없어 끈다.
  bool shadow = true,
}) => DataLabHover(
  builder: (hovered) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      height: _kChipHeight,
      alignment: Alignment.center,
      padding: padding,
      decoration: BoxDecoration(
        color: SDSColor.gray900,
        border: Border.all(color: DataLabStyle.chipBorder),
        borderRadius: BorderRadius.circular(29),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: SDSColor.snowliveBlack.withOpacity(0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      // 바탕이 #111이라 더 어두워질 수 없다 → 내용을 죽여 hover를 표시한다.
      child: Opacity(
        opacity: hovered ? DataLabStyle.hoverContentOpacity : 1,
        child: child,
      ),
    ),
  ),
);

/// 카드 보기 전환 알약(요일별/슬로프별 등) — 상단 필터 칩과 같은 공통 메뉴를
/// 쓴다(PC는 앵커 드롭다운, 타블렛·모바일은 딤 패널). 알약 생김새만 카드용으로
/// 작게 간다.
class DataLabModeChip extends StatefulWidget {
  final List<String> options;
  final int value;
  final ValueChanged<int> onChanged;

  const DataLabModeChip({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  State<DataLabModeChip> createState() => _DataLabModeChipState();
}

class _DataLabModeChipState extends State<DataLabModeChip> {
  final LayerLink _link = LayerLink();

  Future<void> _open() async {
    final picked = await showWebFilterMenu<int>(
      context: context,
      link: _link,
      values: [for (var i = 0; i < widget.options.length; i++) i],
      labelOf: (i) => widget.options[i],
      centerSheetOnTablet: true,
    );
    if (picked == null) return;
    widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
    link: _link,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _open,
      child: Container(
        // 셰브론은 글리프 양옆에 자체 여백이 있어, 오른쪽을 왼쪽과 같이 주면
        // 눈으로는 더 벌어져 보인다 → 오른쪽만 줄인다.
        height: _kHeaderChipH,
        alignment: Alignment.center,
        padding: const EdgeInsets.only(left: 10, right: 6),
        decoration: BoxDecoration(
          color: DataLabStyle.chipBg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.options[widget.value],
              style: SDSTextStyle.regular.copyWith(
                fontSize: 12,
                color: SDSColor.snowliveWhite.withOpacity(0.8),
              ),
            ),
            // 화살표·간격은 상단 필터 칩([DataLabDropChip])과 같은 값.
            const SizedBox(width: 1),
            const DataLabArrowDown(size: 16, color: SDSColor.snowliveWhite),
          ],
        ),
      ),
    ),
  );
}

/// 스키장·슬로프 필터 칩 — **트리거만 담은 위젯**이어야 공통 메뉴 앵커가 맞는다.
class DataLabDropChip extends StatefulWidget {
  final String label;
  final Map<int?, String> items;
  final ValueChanged<int?> onChanged;
  final String title;

  const DataLabDropChip({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    required this.title,
  });

  @override
  State<DataLabDropChip> createState() => _DataLabDropChipState();
}

class _DataLabDropChipState extends State<DataLabDropChip> {
  final LayerLink _link = LayerLink();

  /// 공통 메뉴는 null을 '선택 안 함'으로 보므로 전체(null)를 센티넬로 바꿔 넘긴다.
  static const int _all = -1;

  Future<void> _open() async {
    final keys = [for (final k in widget.items.keys) k ?? _all];
    final picked = await showWebFilterMenu<int>(
      context: context,
      link: _link,
      values: keys,
      labelOf: (v) => widget.items[v == _all ? null : v] ?? '',
      title: widget.title,
      centerSheetOnTablet: true,
    );
    if (picked == null) return;
    widget.onChanged(picked == _all ? null : picked);
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
    link: _link,
    child: dataLabChipShell(
      onTap: _open,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 라벨을 알약 가운데에 두려고 오른쪽 화살표만큼 왼쪽을 비웠었는데,
          // 왼쪽에 빈 공간이 생겨 보여 없앴다 — 라벨은 좌측 패딩에 붙는다.
          Text(widget.label, style: dataLabChipTextStyle),
          const SizedBox(width: 1),
          const DataLabArrowDown(size: 16, color: SDSColor.snowliveWhite),
        ],
      ),
    ),
  );
}

/// 표 가로 스크롤 — 웹 기본 [ScrollBehavior]는 dragDevices에 마우스가 없어
/// 손으로 끌 수 없다. 휠 스크롤만으로는 가로 이동이 어려워 마우스를 넣는다.
class _TableScrollBehavior extends MaterialScrollBehavior {
  const _TableScrollBehavior();

  /// 끝에서 튕기지 않게(= 딱 멈추게) 고정한다.
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

/// 턴 밸런스(대칭도 0~100) — **원형 링 게이지**. 12시에서 시계방향으로 내 대칭도만큼
/// 색으로 채우고, 종목 또래 평균은 회색 점선 눈금으로 링 위에 표시한다. 가운데 %표기.
/// 턴 밸런스(대칭도) — 좌·우 턴을 두 개의 원으로 보고 **겹치는 정도**로
/// 닮음을 표현한다. 100%면 두 원이 완전히 포개져 하나가 되고(= 좌·우가 똑같이
/// 닮음), 낮을수록 두 원이 벌어진다. 겹친 렌즈 영역이 밝을수록 대칭적.
class _BalanceMirrorPainter extends CustomPainter {
  final double value; // 대칭도 0~100
  final Color color;
  const _BalanceMirrorPainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final frac = (value / 100.0).clamp(0.0, 1.0);
    final cx = size.width / 2;
    final cy = size.height / 2 - 2;

    // 원 반지름 — 폭/높이에 맞춰. 최대 벌어짐은 반지름의 1.25배.
    final maxGap = 1.25;
    final r = math
        .min((size.width - 12) / (2 + maxGap), (size.height - 26) / 2)
        .clamp(16.0, size.width);

    // 대칭도가 높을수록 두 원이 포개진다(gap: 1→0, 0→1.25r).
    final gap = r * maxGap * (1 - frac);
    final leftC = Offset(cx - gap / 2, cy);
    final rightC = Offset(cx + gap / 2, cy);

    // 좌/우 원 — 반투명 채움(겹치면 알파가 쌓여 렌즈가 밝아짐) + 외곽선.
    final fillL = Paint()..color = color.withOpacity(0.22);
    final fillR = Paint()..color = color.withOpacity(0.22);
    canvas.drawCircle(leftC, r, fillL);
    canvas.drawCircle(rightC, r, fillR);

    // 겹친 렌즈를 한 번 더 강조 — 한 원으로 클립하고 다른 원을 덧칠.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: leftC, radius: r)));
    canvas.drawCircle(rightC, r, Paint()..color = color.withOpacity(0.30));
    canvas.restore();

    final strokeL = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color.withOpacity(0.85);
    canvas.drawCircle(leftC, r, strokeL);
    canvas.drawCircle(rightC, r, strokeL);

    // 가운데 % 표기(겹친 영역 위).
    final tp = TextPainter(
      text: TextSpan(
        text: '${value.toStringAsFixed(0)}%',
        style: SDSTextStyle.bold.copyWith(
          fontSize: (r * 0.62).clamp(14.0, 30.0),
          color: SDSColor.snowliveWhite,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));

    // 좌/우 라벨 — 각 원 아래.
    void label(String t, double x) {
      final lp = TextPainter(
        text: TextSpan(
          text: t,
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kChartCaptionFont,
            color: SDSColor.snowliveWhite.withOpacity(0.6),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      lp.paint(canvas, Offset(x - lp.width / 2, cy + r + 4));
    }

    label('좌', leftC.dx);
    label('우', rightC.dx);
  }

  @override
  bool shouldRepaint(covariant _BalanceMirrorPainter old) =>
      old.value != value || old.color != color;
}

/// 자동차 계기판(반원 게이지) — 0~scaleMax 눈금을 반원으로 그리고,
/// 내 값(value)을 바늘로 가리킨다. 채운 호는 왼쪽 어둡게→오른쪽 밝게.
/// 기준선 ↔ 축 글줄 간격과 그 글줄 높이.
/// 글상자 높이를 못 박아야 '0 5m 10m'(숫자)과 '154런 · 3481턴'(한글)이
/// 폰트 메트릭 차이로 어긋나지 않는다.
const double _kFanAxisGap = 7;
const double _kFanAxisLineH = 14;

/// 두께가 꽉 차는(8) 기준 턴 개수. 한 시즌쯤 타면 중심 칸이 여기에 닿도록
/// 잡았다 — 이 값이 작으면 몇 런만으로도 꽉 차 보여 표본 차이가 안 드러난다.
const double _kFanSatTurns = 300;

/// 턴 반경 분포 — 중심에서 멀어질수록 턴이 깊다. 0.5m 칸마다 **턴 개수**를
/// 모아 농도로 칠해, 어느 깊이의 턴을 주로 도는지 보여준다.
///
/// ⚠️ 좌/우 분기는 **아직 목업**이다. 라이딩별 좌·우 반경이 안 내려와서
/// [mockSplit]이 그 런의 대칭도로 벌어짐을 흉내 낸다. 서버가
/// `turn_balance_lr`을 라이딩 행에 얹어주면 그 값으로 바꾼다.
class _TurnFanPainter extends CustomPainter {
  final List<({double radius, int turns, double sym, int id})> items;

  /// true면 0.5m 칸으로 묶고 **턴 개수로 가중**(안 B),
  /// false면 런마다 가는 선 하나를 같은 무게로 겹친다(안 A).
  final bool weighted;

  /// ⚠️ 목업 — 라이딩별 좌/우 반경은 실제로 안 내려온다. 그 런의 대칭도로
  /// 벌어짐 폭을 잡고(대칭도가 낮을수록 크게), id로 치우치는 쪽을 정해
  /// "좌우가 갈릴 때 어떻게 보이는지"만 흉내 낸다.
  final bool mockSplit;
  final Color color;

  /// 기준선을 그림 바닥에서 얼마나 띄울지. 왼쪽 속도 계기판의 기준선과
  /// 높이를 맞추려고 쓴다 — 이 카드만 아래에 캡션이 있어 그만큼 다르다.
  final double axisH;
  const _TurnFanPainter({
    required this.items,
    required this.weighted,
    required this.color,
    this.mockSplit = false,
    this.axisH = _kFanAxisGap + _kFanAxisLineH,
    this.progress = 1,
  });

  /// 펼침 진행도(0~1) — 띠·호의 반지름에 곱해 중심에서 바깥으로 퍼진다.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - axisH;
    // 좌·우 턴 라벨은 부채 꼭대기 **위**에 세운다 — 호 위에 겹치면 안 읽힌다.
    // 그만큼 위를 비워 두고 반지름을 잡는다.
    final labelReserve = mockSplit ? _kFanSideLabelH + _kFanSideLabelGap : 0.0;
    final rPx = math.min(cx - 2, cy - labelReserve);
    if (rPx <= 0) return;

    // 미터 축 — **95백분위**를 2m 단위로 올린다. 최댓값에 맞추면 이상치
    // 하나에 축이 끌려가 분포가 안쪽에 뭉치고 바깥이 텅 빈다.
    // 넘치는 값은 아래 clamp로 마지막 칸에 들어간다.
    final sorted = items.map((e) => e.radius).toList()..sort();
    final p95 = sorted[((sorted.length - 1) * 0.95).round()];
    final maxM = math.max(2.0, (p95 / 2).ceil() * 2.0);
    double toPx(double m) => m / maxM * rPx;
    Rect ring(double m) =>
        Rect.fromCircle(center: Offset(cx, cy), radius: m * progress);
    const start = math.pi, sweep = math.pi;

    if (weighted) {
      // 0.5m 칸마다 턴 개수를 모아 **농도**로 칠한다.
      const binM = 0.5;
      final n = (maxM / binM).ceil();
      final wl = List<double>.filled(n, 0); // 왼쪽 절반
      final wr = List<double>.filled(n, 0); // 오른쪽 절반
      for (final e in items) {
        final cnt = e.turns > 0 ? e.turns.toDouble() : 1;
        double lv = e.radius, rv = e.radius;
        if (mockSplit) {
          // 대칭도가 낮을수록 좌·우가 크게 벌어진다.
          final spread = e.radius * (1 - (e.sym / 100).clamp(0.0, 1.0));
          // 한쪽으로 치우치게(목업) — 65%는 왼쪽이 더 깊다고 본다.
          final leanLeft = e.id % 100 < 65;
          lv = e.radius + (leanLeft ? spread : -spread) / 2;
          rv = e.radius - (leanLeft ? spread : -spread) / 2;
        }
        wl[(lv / binM).floor().clamp(0, n - 1)] += cnt;
        wr[(rv / binM).floor().clamp(0, n - 1)] += cnt;
      }
      final maxW = math.max(wl.reduce(math.max), wr.reduce(math.max));
      if (maxW <= 0) return;
      void band(List<double> w, double from, double span) {
        for (var i = 0; i < n; i++) {
          if (w[i] <= 0) continue;
          // 농도는 **상대값** — 기간이 짧아도 분포 모양은 읽혀야 한다.
          // 가장 많은 칸을 0.95로 두고 선형으로 내린다. 아주 적은 칸도
          // 0.08은 남겨 "여기에도 있다"가 보이게.
          final a = 0.08 + 0.87 * (w[i] / maxW);
          // 두께는 **절대 턴 개수** — 여기까지 상대값으로 두면 1런짜리도
          // 자기가 최댓값이라 가장 두껍게 나와, 표본이 적다는 게 안 보인다.
          final t = (w[i] / _kFanSatTurns * kDataLabBarW)
              .clamp(1.5, kDataLabBarW)
              .toDouble();
          canvas.drawArc(
            ring(toPx(i * binM + binM / 2)),
            from,
            span,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = t
              ..color = color.withOpacity(a),
          );
        }
      }

      if (mockSplit) {
        band(wl, start, sweep / 2); // 왼쪽 90°
        band(wr, start + sweep / 2, sweep / 2); // 오른쪽 90°
        // 좌·우를 가르는 12시 기준선.
        canvas.drawLine(
          Offset(cx, cy - rPx),
          Offset(cx, cy - toPx(0)),
          Paint()
            ..color = DataLabStyle.chartLine
            ..strokeWidth = 1,
        );
        void sideLabel(String t, bool right_) {
          final tp = TextPainter(
            text: TextSpan(
              text: t,
              style: SDSTextStyle.bold.copyWith(
                fontSize: _kChartAxisFont,
                color: SDSColor.snowliveWhite.withOpacity(0.6),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(
            canvas,
            Offset(
              right_ ? cx + 6 : cx - 6 - tp.width,
              cy - rPx - _kFanSideLabelGap - tp.height,
            ),
          );
        }

        sideLabel('좌 턴', false);
        sideLabel('우 턴', true);
      } else {
        band(wl, start, sweep);
      }
    } else {
      // 런마다 가는 호 하나. 겹친 만큼 알파가 쌓여 진해진다.
      for (final e in items) {
        canvas.drawArc(
          ring(toPx(e.radius)),
          start,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = color.withOpacity(0.10),
        );
      }
    }

    // 표본 수 — 그림만으로는 1런인지 155런인지 알 수 없어 숫자로 밝힌다.
    final totalTurns = items.fold<int>(0, (p, e) => p + math.max(e.turns, 1));
    final nTp = TextPainter(
      text: TextSpan(
        text: '${items.length}런 · $totalTurns턴',
        style: SDSTextStyle.regular.copyWith(
          fontSize: _kChartAxisFont,
          height: _kFanAxisLineH / 10,
          color: SDSColor.snowliveWhite.withOpacity(0.35),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    nTp.paint(canvas, Offset(cx - rPx, cy + _kFanAxisGap));

    // 바닥 눈금 — 0 / 중간 / 최대(m).
    // 선 농도는 그래프 공통 보조선([DataLabStyle.chartLine])과 같다.
    final tickPaint = Paint()
      ..color = DataLabStyle.chartLine
      ..strokeWidth = 1;
    canvas.drawLine(Offset(cx - rPx, cy), Offset(cx + rPx, cy), tickPaint);
    for (final m in [0.0, maxM / 2, maxM]) {
      final tp = TextPainter(
        text: TextSpan(
          text: m == 0 ? '0' : '${m.toStringAsFixed(0)}m',
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kChartAxisFont,
            height: _kFanAxisLineH / 10,
            color: SDSColor.snowliveWhite.withOpacity(0.5),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx + toPx(m) - tp.width / 2, cy + _kFanAxisGap));
    }
  }

  @override
  bool shouldRepaint(covariant _TurnFanPainter old) =>
      old.items != items ||
      old.weighted != weighted ||
      old.color != color ||
      old.axisH != axisH ||
      old.progress != progress;
}

class _TurnBalanceBarsPainter extends CustomPainter {
  final double? left;
  final double? right;
  final Color color;
  const _TurnBalanceBarsPainter({
    required this.left,
    required this.right,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final l = left ?? 0, r = right ?? 0;
    // 양쪽을 **같은 자로** 잰다 — 각자 최대에 맞추면 길이 차가 사라져
    // 불균형이 안 보인다.
    final maxV = math.max(l, r);
    if (maxV <= 0) return;

    const gap = 6.0; // 기준선 좌우 여백
    const labelH = 16.0; // 좌 n.nm / 우 n.nm 글줄
    const labelGap = 6.0;
    final cx = size.width / 2;
    final half = cx - gap;
    final by = (size.height - labelH - labelGap) / 2; // 막대 중심 y
    final top = by - kDataLabBarW / 2;

    void bar(bool right_) {
      final v = right_ ? r : l;
      final w = (v / maxV).clamp(0.0, 1.0) * half;
      // 트랙(빈 구간) → 채움 순. 바깥쪽 끝만 둥글다(가로 막대와 같은 규칙).
      final trackRect = right_
          ? Rect.fromLTWH(cx + gap, top, half, kDataLabBarW)
          : Rect.fromLTWH(cx - gap - half, top, half, kDataLabBarW);
      final fillRect = right_
          ? Rect.fromLTWH(cx + gap, top, w, kDataLabBarW)
          : Rect.fromLTWH(cx - gap - w, top, w, kDataLabBarW);
      const radius = Radius.circular(kDataLabBarRadius);
      BorderRadius br(bool rightSide) => rightSide
          ? const BorderRadius.horizontal(right: radius)
          : const BorderRadius.horizontal(left: radius);
      canvas.drawRRect(
        br(right_).toRRect(trackRect),
        Paint()..color = DataLabStyle.tableLine,
      );
      if (w <= 0) return;
      canvas.drawRRect(
        br(right_).toRRect(fillRect),
        Paint()
          ..shader = LinearGradient(
            begin: right_ ? Alignment.centerLeft : Alignment.centerRight,
            end: right_ ? Alignment.centerRight : Alignment.centerLeft,
            colors: [Color.lerp(color, Colors.black, 0.45)!, color],
          ).createShader(fillRect),
      );
    }

    bar(false);
    bar(true);

    // 기준선 — 좌·우가 갈리는 가운데. 막대보다 살짝 길게 빼 축처럼 보이게.
    canvas.drawLine(
      Offset(cx, top - 4),
      Offset(cx, top + kDataLabBarW + 4),
      Paint()
        ..color = SDSColor.snowliveWhite.withOpacity(0.22)
        ..strokeWidth = 1,
    );

    // 값 라벨 — 막대 아래 바깥쪽 끝에 붙인다.
    void label(String t, bool right_) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kChartCaptionFont,
            height: labelH / 11,
            color: SDSColor.snowliveWhite.withOpacity(0.5),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final y = top + kDataLabBarW + labelGap;
      tp.paint(canvas, Offset(right_ ? cx + gap : cx - gap - tp.width, y));
    }

    label('좌 ${l.toStringAsFixed(1)}m', false);
    label('우 ${r.toStringAsFixed(1)}m', true);
  }

  @override
  bool shouldRepaint(covariant _TurnBalanceBarsPainter old) =>
      old.left != left || old.right != right || old.color != color;
}

class _SpeedGaugePainter extends CustomPainter {
  final double value; // 현재 값(km/h)
  final double scaleMax; // 눈금 최대
  final Color color;
  const _SpeedGaugePainter({
    required this.value,
    required this.scaleMax,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final frac = (scaleMax <= 0 ? 0.0 : value / scaleMax).clamp(0.0, 1.0);
    const sw = 8.0; // 호 두께 — 막대 굵기와 같다.
    const tickTextGap = 4.0; // 눈금 ↔ 눈금 값
    const tickGap = 4.0; // 호 안쪽 끝 ↔ 눈금
    const tickLen = 7.0;
    // 반원 반지름 — 눈금 값이 호 **안쪽**에 들어가 바깥은 여유가 필요 없다.
    final r = math
        .min(size.width / 2 - 20, size.height - 34)
        .clamp(36.0, size.width);
    final cx = size.width / 2;
    final cy = r + 10; // 바늘 피벗(반원 하단 중심)
    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);
    const start = math.pi; // 왼쪽
    const sweep = math.pi; // 반원(위로 돌아 오른쪽)

    // 바탕 트랙 — 흰색을 얹으면 카드보다 **밝아져** 안 채운 쪽이 떠 보인다.
    // 검정을 깔아 카드 아래로 파인 홈처럼 보이게 한다(표 구분선과 같은 토큰).
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeCap = StrokeCap.butt
        ..color = DataLabStyle.tableLine,
    );
    // 채운 호(0→내 값).
    canvas.drawArc(
      rect,
      start,
      sweep * frac,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        // 막대 끝과 같은 각진 마감. round는 반지름이 두께의 절반(4)이라
        // 막대(2)보다 훨씬 둥글어 따로 논다.
        ..strokeCap = StrokeCap.butt
        ..shader = SweepGradient(
          startAngle: start,
          endAngle: start + sweep,
          colors: [Color.lerp(color, Colors.black, 0.45)!, color],
        ).createShader(rect),
    );

    // 눈금(5등분) + 끝 라벨.
    // 눈금 — 흰색 계열로 두되 농도를 낮춘다. 트랙과 같은 검정으로 두면
    // 트랙 위(안 채운 구간)의 눈금이 같은 색에 묻혀 안 보인다.
    final tickPaint = Paint()
      ..color = SDSColor.snowliveWhite.withOpacity(0.22)
      ..strokeWidth = 2;
    Offset? zeroRight; // 눈금 '0'의 오른쪽 끝(세로 가운데)
    for (var i = 0; i <= 5; i++) {
      final a = start + sweep * (i / 5);
      final dir = Offset(math.cos(a), math.sin(a));
      final tickOuter = r - sw / 2 - tickGap;
      // 양 끝 눈금은 가로로 눕는다 — 두께 2의 절반이 기준선(cy) 아래로
      // 삐져나와 트랙 끝면과 밑선이 어긋난다. 호·허브와 같이 cy에서 자른다.
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width, cy));
      canvas.drawLine(
        Offset(cx, cy) + dir * tickOuter,
        Offset(cx, cy) + dir * (tickOuter - tickLen),
        tickPaint,
      );
      canvas.restore();

      // 눈금 값 — 가로로 세운다(돌리면 양 끝 숫자가 누워 읽기 어렵다).
      final tp = TextPainter(
        text: TextSpan(
          text: (scaleMax * i / 5).round().toString(),
          // 같은 카드의 km/h와 같은 크기.
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kChartAxisFont,
            color: SDSColor.snowliveWhite.withOpacity(0.5),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final tr = tickOuter - tickLen - tickTextGap - tp.height / 2;
      final c = Offset(cx, cy) + dir * tr;
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      // 단위는 눈금 '0' 바로 옆에 붙인다 — 그 자리를 여기서 잡아 둔다.
      if (i == 0) zeroRight = Offset(c.dx + tp.width / 2, c.dy);
    }

    // 바늘 — 밑동이 굵고 눈금 쪽으로 갈수록 가늘어진다.
    //
    // 양 끝을 **둥글게** 마감한다. 평평한 밑변을 기준선에 걸치면 바늘이
    // 싹둑 잘린 것처럼 보인다. 대신 밑동 원을 반지름만큼 올려 그 원의
    // 아래 끝이 기준선(cy)에 **닿게** 해, 잘리지 않으면서 밑선은 맞춘다.
    final na = start + sweep * frac;
    final nd = Offset(math.cos(na), math.sin(na));
    const baseHalf = 2.0, tipHalf = 0.75;
    final np = Offset(-nd.dy, nd.dx); // 바늘에 수직
    final hub = Offset(cx, cy - baseHalf);
    final tip = Offset(cx, cy) + nd * (r - sw - 2);
    final needle = Paint()..color = SDSColor.snowliveWhite;
    canvas.drawPath(
      Path()
        ..moveTo(hub.dx + np.dx * baseHalf, hub.dy + np.dy * baseHalf)
        ..lineTo(tip.dx + np.dx * tipHalf, tip.dy + np.dy * tipHalf)
        ..lineTo(tip.dx - np.dx * tipHalf, tip.dy - np.dy * tipHalf)
        ..lineTo(hub.dx - np.dx * baseHalf, hub.dy - np.dy * baseHalf)
        ..close(),
      needle,
    );
    canvas.drawCircle(hub, baseHalf, needle);
    canvas.drawCircle(tip, tipHalf, needle);

    // 단위(km/h) — 눈금 '0' 바로 옆. 허브 아래 가운데에 두면 바늘이
    // 아래로 내려올 때 글자를 가린다.
    if (zeroRight != null) {
      final unit = TextPainter(
        text: TextSpan(
          text: 'km/h',
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kChartAxisFont,
            color: SDSColor.snowliveWhite.withOpacity(0.5),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp2Paint(canvas, unit, zeroRight!);
    }
  }

  /// '0' 오른쪽에 4px 띄워, 글줄 가운데를 맞춰 찍는다.
  void tp2Paint(Canvas canvas, TextPainter tp, Offset zeroRight) =>
      tp.paint(canvas, Offset(zeroRight.dx + 4, zeroRight.dy - tp.height / 2));

  @override
  bool shouldRepaint(covariant _SpeedGaugePainter old) =>
      old.value != value || old.scaleMax != scaleMax || old.color != color;
}

/// 턴 밸런스 S자 — 세로 중심선에 S를 그리되, 위·아래 두 호의 크기를
/// 좌/우 턴 균형(symmetry 0~100 = 작은쪽/큰쪽 비율)만큼 상대적으로 그린다.
/// 100%면 두 호가 같은 대칭 S, 낮을수록 한 호가 작아진다.
class _TurnBalanceSPainter extends CustomPainter {
  final double value; // 대칭도 0~100 (좌/우 없을 때 폴백)
  final double? left; // 좌회전 평균 반경(m)
  final double? right; // 우회전 평균 반경(m)
  final Color color;
  const _TurnBalanceSPainter({
    required this.value,
    this.left,
    this.right,
    required this.color,
    this.progress = 1,
  });

  /// S자를 위 끝에서부터 그려 나가는 진행도(0~1).
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // 위 호는 오른쪽으로 부풀어 → '우', 아래 호는 왼쪽으로 부풀어 → '좌'(공간 일치).
    // 호 크기 = 좌/우 평균 턴반경 비율(큰 쪽=1.0).
    double topFrac, botFrac;
    final lv = left ?? 0, rv = right ?? 0;
    if (left != null && right != null && (lv > 0 || rv > 0)) {
      final mx = math.max(lv, rv);
      topFrac = (rv / mx).clamp(0.12, 1.0); // 위=우
      botFrac = (lv / mx).clamp(0.12, 1.0); // 아래=좌
    } else {
      topFrac = 1.0;
      botFrac = (value / 100.0).clamp(0.12, 1.0);
    }

    final availH = size.height * 0.95;
    final availW = size.width * 0.9;
    var base = availH / (2 * (topFrac + botFrac));
    if (base > availW / 2) base = availW / 2;
    final rTop = base * topFrac;
    final rBot = base * botFrac;

    final totalH = 2 * (rTop + rBot);
    final topY = cy - totalH / 2;
    final midY = topY + 2 * rTop;

    // 중심선(옅게).
    canvas.drawLine(
      Offset(cx, topY),
      Offset(cx, topY + totalH),
      Paint()
        ..color = DataLabStyle.chartLine
        ..strokeWidth = 1,
    );

    // S 경로: 위 호는 오른쪽으로, 아래 호는 왼쪽으로 부풀린다.
    final path = Path()..moveTo(cx, topY);
    path.arcTo(
      Rect.fromCircle(center: Offset(cx, topY + rTop), radius: rTop),
      -math.pi / 2,
      math.pi,
      false,
    );
    path.arcTo(
      Rect.fromCircle(center: Offset(cx, midY + rBot), radius: rBot),
      -math.pi / 2,
      -math.pi,
      false,
    );

    // 위(밝음)→아래(어둠) 그라데이션 스트로크.
    final light = Color.lerp(color, SDSColor.snowliveWhite, 0.35)!;
    final dark = Color.lerp(color, SDSColor.snowliveBlack, 0.35)!;
    final rect = Rect.fromLTWH(0, topY, size.width, totalH);
    // 진행도만큼 경로 앞부분만 잘라 그린다.
    Path drawn = path;
    if (progress < 1) {
      drawn = Path();
      final total = path
          .computeMetrics()
          .fold<double>(0, (p, m) => p + m.length);
      var left = total * progress.clamp(0.0, 1.0);
      for (final m in path.computeMetrics()) {
        if (left <= 0) break;
        final take = math.min(left, m.length);
        drawn.addPath(m.extractPath(0, take), Offset.zero);
        left -= take;
      }
    }
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        // 굵기는 다른 그래프와 같은 상수(막대·부채 밴드와 동일).
        ..strokeWidth = kDataLabBarW
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, dark],
        ).createShader(rect),
    );
    // 점은 선이 그 자리에 닿았을 때 찍는다(시작 · 가운데 · 끝).
    final dots = [
      (Offset(cx, topY), 0.0),
      (Offset(cx, midY), rTop / (rTop + rBot)),
      (Offset(cx, midY + 2 * rBot), 1.0),
    ];
    for (final (p, at) in dots) {
      if (progress + 1e-6 >= at) {
        canvas.drawCircle(p, 3, Paint()..color = color);
      }
    }

    // 각 호 정점에 좌/우 반경 라벨(위 호=좌, 아래 호=우).
    void label(String t, Offset at, {required bool toRight}) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: SDSTextStyle.bold.copyWith(
            fontSize: _kChartCaptionFont,
            color: SDSColor.snowliveWhite.withOpacity(0.85),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // at은 호의 **중심선**이다. 선이 kDataLabBarW 두께라 좌우로 그 절반씩
      // 퍼지므로, 눈에 보이는 틈만큼 더 밀어야 한다.
      const gap = kDataLabBarW / 2 + 8;
      final dx = toRight ? at.dx + gap : at.dx - gap - tp.width;
      tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
    }

    String fmt(double? v) => v == null ? '-' : '${v.toStringAsFixed(1)}m';
    // 위 호=우(오른쪽으로 부풀어 정점이 우측) → 라벨은 정점 오른쪽.
    label('우 ${fmt(right)}', Offset(cx + rTop, topY + rTop), toRight: true);
    // 아래 호=좌(왼쪽으로 부풀어 정점이 좌측) → 라벨은 정점 왼쪽.
    label('좌 ${fmt(left)}', Offset(cx - rBot, midY + rBot), toRight: false);
  }

  @override
  bool shouldRepaint(covariant _TurnBalanceSPainter old) =>
      old.value != value ||
      old.left != left ||
      old.right != right ||
      old.color != color ||
      old.progress != progress;
}

/// 턴 평균 반경 비교 반원 — 내 반경(파란 채움) 위에 전체평균(점선 호)을 겹쳐
/// 그린다. 변경버전에서 재이식(다크 카드용으로 바닥선만 흰색으로).
class _LegendLinePainter extends CustomPainter {
  final Color color;
  final bool dashed;
  const _LegendLinePainter(this.color, {this.dashed = false});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      return;
    }
    const dash = 3.0, gap = 2.5;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, size.width), y),
        p,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _LegendLinePainter old) =>
      old.color != color || old.dashed != dashed;
}

class _RadiusSemiPainter extends CustomPainter {
  final double my;
  final double avg;
  final Color myColor;
  final double scale;
  const _RadiusSemiPainter({
    required this.my,
    required this.avg,
    required this.myColor,
    this.scale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = [my, avg].reduce((a, b) => a > b ? a : b);
    if (maxVal <= 0) return;
    final cx = size.width / 2;
    final cy = size.height;
    final maxR = (math.min(size.width / 2, size.height) - 2) * scale;
    if (maxR <= 2) return;
    final factor = maxR / (maxVal * 1.08);
    final myR = (my * factor).clamp(0.0, maxR);
    final avgR = (avg * factor).clamp(0.0, maxR);

    if (myR > 0) {
      final rect = Rect.fromCircle(center: Offset(cx, cy), radius: myR);
      final path = Path()
        ..moveTo(cx - myR, cy)
        ..arcTo(rect, math.pi, math.pi, false)
        ..close();
      canvas.drawPath(path, Paint()..color = myColor);
    }
    if (avgR > 0) {
      final dash = Paint()
        ..color = SDSColor.snowliveWhite.withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      const seg = 56;
      for (var i = 0; i < seg; i++) {
        if (i.isOdd) continue;
        final a0 = math.pi + math.pi * (i / seg);
        final a1 = math.pi + math.pi * ((i + 1) / seg);
        canvas.drawLine(
          Offset(cx + avgR * math.cos(a0), cy + avgR * math.sin(a0)),
          Offset(cx + avgR * math.cos(a1), cy + avgR * math.sin(a1)),
          dash,
        );
      }
    }
    canvas.drawLine(
      Offset(cx - maxR, cy),
      Offset(cx + maxR, cy),
      Paint()
        ..color = SDSColor.snowliveWhite.withOpacity(0.15)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _RadiusSemiPainter old) =>
      old.my != my ||
      old.avg != avg ||
      old.myColor != myColor ||
      old.scale != scale;
}

/// 작은 i 버튼 + 설명 툴팁. 탭하면 오버레이로 뜨고, 화면 아무 곳이나 다시
/// 터치하면 닫힌다(터치 전까지 계속 유지).
class _InfoDot extends StatefulWidget {
  final String tip;
  const _InfoDot({required this.tip});
  @override
  State<_InfoDot> createState() => _InfoDotState();
}

class _InfoDotState extends State<_InfoDot> {
  OverlayEntry? _entry;

  void _dismiss() {
    _entry?.remove();
    _entry = null;
  }

  void _toggle() {
    if (_entry != null) {
      _dismiss();
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context, rootOverlay: true);
    if (box == null) return;
    final offset = box.localToGlobal(Offset.zero);
    final screenW = MediaQuery.of(context).size.width;
    const bubbleW = 240.0;
    final dotCx = offset.dx + box.size.width / 2;
    final top = offset.dy + box.size.height + 6;
    var left = dotCx - bubbleW / 2;
    final maxLeft = math.max(8.0, screenW - bubbleW - 8);
    left = left.clamp(8.0, maxLeft);
    _entry = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          // 화면 아무 곳이나 터치 → 닫힘.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismiss,
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: bubbleW,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SDSColor.snowliveBlack.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.tip,
                  style: SDSTextStyle.regular.copyWith(
                    // 카드 제목(_kStatLabelFont)과 같은 14 — 좁은 화면에서
                    // 12면 설명이 읽기 불편하다.
                    fontSize: _kStatLabelFont,
                    color: SDSColor.snowliveWhite,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    overlay.insert(_entry!);
  }

  @override
  void dispose() {
    _dismiss();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: Container(
        width: 15,
        height: 15,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: SDSColor.snowliveWhite.withOpacity(0.4),
            width: 1,
          ),
        ),
        child: Text(
          'i',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 10,
            height: 1.0,
            color: SDSColor.snowliveWhite.withOpacity(0.6),
          ),
        ),
      ),
    );
  }
}

