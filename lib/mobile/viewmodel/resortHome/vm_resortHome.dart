import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/api/ApiResponse.dart';
import 'package:com.snowlive/core/api/api_friend.dart';
import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/core/api/api_resortHome.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:com.snowlive/core/api/api_snowball.dart';
import 'package:com.snowlive/core/api/api_user.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_bestFriendListModel.dart';
import 'package:com.snowlive/core/model/m_liveOffSummary.dart';
import 'package:com.snowlive/mobile/test_polygon/polygon_riding_controller.dart';
import 'package:com.snowlive/core/model/m_treasure_record.dart';
import 'package:com.snowlive/core/model/m_ridingRecordCard.dart';
import 'package:com.snowlive/core/model/m_weatherModel.dart';
import 'package:com.snowlive/mobile/widget/w_liveOffSummaryDialog.dart';
import 'package:com.snowlive/mobile/util/image_cache_tuner.dart';
import 'package:com.snowlive/mobile/widget/w_reviewPromptDialog.dart';
import 'package:com.snowlive/mobile/native/live_activity_service.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/mobile/viewmodel/ranking/vm_snowball.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_liveOnAlarm.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:com.snowlive/mobile/service/ride_native_probe.dart';
import 'package:com.snowlive/mobile/service/ride_guard_monitor.dart';
import 'package:com.snowlive/mobile/service/auto_ride_task.dart' show AutoRideOwnership;
import 'package:com.snowlive/mobile/util/ride_log_recorder.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_splashController.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:com.snowlive/mobile/widget/w_popUp_bottomSheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/core/model/m_resortHome.dart';
import 'package:get/get_rx/get_rx.dart';
import 'package:get/get_rx/src/rx_types/rx_types.dart';
import 'package:get/state_manager.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:synchronized/synchronized.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;
import 'package:android_intent_plus/android_intent.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:com.snowlive/main.dart' show backgroundGeolocationHeadlessTask;

final ref = FirebaseFirestore.instance;

/// 🔋 디버그 전용 로그. 릴리스 빌드에선 완전히 no-op이라 매 GPS fix(≈1Hz)마다 돌던
/// print 문자열 조합·logcat I/O가 사라진다(라이브 중 배터리/CPU 절감). 기존 print를 일괄 치환.
void _dlog(Object? m) { if (kDebugMode) print(m); }

class ResortHomeViewModel extends GetxController with WidgetsBindingObserver {
  var _resortHomeModel = ResortHomeModel().obs;
  var isLoading = true.obs;
  var isLoading_bestFriend = true.obs;
  var isLoading_weather = true.obs;
  final Lock _lock = Lock();
  RxString _rankingGuideUrl_ios = ''.obs;
  RxString _rankingGuideUrl_aos = ''.obs;
  RxString _rankingComingSoonUrl = ''.obs;
  RxString _rankingGuideUrl_main = ''.obs;
  RxDouble _latitude = 0.0.obs;
  RxDouble _longitude = 0.0.obs;
  double _currentSpeed = 0.0; // 현재 속도 (m/s)
  double _currentAltitude = 0.0; // 현재 고도 (m)
  double? _lastHeartbeatLat; // 마지막 heartbeat 위치 (거리 계산용)
  double? _lastHeartbeatLon;
  double? _lastHeartbeatAltitude; // 마지막 heartbeat 고도 (리프트/슬로프 판별용)
  double? _lastStreamAltitude; // 마지막 position stream 고도 (리프트/슬로프 판별용)
  RxDouble _initialHeightFriend = 0.0.obs;
  RxMap _resort_info = {}.obs;
  RxMap _weatherInfo = {}.obs;
  RxList<Map<String, dynamic>> _snowball_info = <Map<String, dynamic>>[].obs;
  RxList<FriendListModel> _bestFriendList = <FriendListModel>[].obs;
  RxBool _isSnackbarShown = false.obs;
  RxBool _isWeatherInfoExpanded = false.obs;
  RxBool _isVisible_resortHome_openchat = false.obs;
  RxBool _showRecentButton_resortHome_openchat = true.obs;
  RxBool _isParticipate_treasure_hunt = false.obs;
  RxList<TreasureRecord> _treasureRecordList = <TreasureRecord>[].obs;
  RxBool isLoadingTreasureRecords = false.obs;
  RxBool isLoadingTreasureRecordUpdate = false.obs;
  RxInt _treasureHuntNum = 0.obs;

  RxBool _hasFriendInBoundaryAndRevealWb = false.obs;
  bool get hasFriendInBoundaryAndRevealWb => _hasFriendInBoundaryAndRevealWb.value;

  // 경계 외부 debounce를 위한 변수 (GPS 오차로 인한 오탐 방지)
  int _outOfBoundaryCount = 0;
  static const int _outOfBoundaryThreshold = 3; // 3회 연속 경계 외부일 때만 종료
  DateTime? _lastOutOfBoundaryTime;
  bool _isLiveOffInProgress = false; // 🛡️ 경계 외부 확정 후 liveOff 진행 중 플래그 (race condition 방지)
  bool _isRestoringLiveOn = false;   // 🛡️ 복구(restoreLiveOn) 진행 중 플래그 — 중복 복구 레이스 방지

  // 백그라운드 서비스 재시작을 위한 변수
  int _locationErrorCount = 0;
  static const int _maxLocationErrorRetry = 3;
  bool _isRestartingService = false;

  // 배터리 최적화 시스템 팝업 후 자동 라이브온을 위한 변수
  int? _pendingLiveOnUserId;
  bool _isWaitingForBatteryOptimization = false;

  // 에러 로그 전송을 위한 변수
  final RankingAPI _rankingAPI = RankingAPI();

  // 🟦 폴리곤 라이딩(신 방식) 컨트롤러 — check-wb의 write_polygon 플래그로 자기 게이팅.
  // null-safe로 호출하므로 미설정/구버전이면 아무 동작 안 함(기존 로직 무영향).
  PolygonRidingController? _polygonRiding;
  bool _isLoggingOn = false; // 로깅 활성화 여부
  StreamSubscription<DocumentSnapshot>? _errorLogSubscription;
  Timer? _heartbeatTimer; // Heartbeat 타이머
  int? _currentLiveUserId; // 현재 라이브온 중인 사용자 ID

  String? _liveActivityId;
  DateTime? _liveOnStartedAt; // 시작 시각 표시용 (LockScreen에 타이머로 쓰는 값)
  Worker? _liveFriendsWorker; // 친구 라이브 상태 변경 감지 워커

  // Live Activity 상태 관리 변수
  int _sessionRideCount = 0;          // 현재 세션 라이딩 횟수
  String _lastSlopeName = '';          // 마지막 라이딩 슬로프명
  DateTime? _lastRideAt;               // 마지막 라이딩 시간
  // 🎯 LA '오늘 라이딩 수' 서버-진실값. 커밋/라이브로그 응답(today_ride_count)으로 갱신.
  //   어느 기록기(Dart 병렬/네이티브 단독/섀도우)든 이 값으로 LA를 맞춰, 기록기 플래그에
  //   따라 LA 카운트가 어긋나던 문제의 단일 진실원. null이면 기존 폴백(dailyTotalCount).
  int? _serverTodayRideCount;
  // 세션(현재 라이브) 시작 시점의 서버 오늘 카운트 — 세션 카운트도 서버값에서 파생해
  //   기록기 플래그 무관하게 맞춘다(session = max(0, 서버오늘 - 베이스라인)).
  int? _sessionBaselineTodayCount;
  // [HL-6] 포어 복귀 시 네이티브 기록기 라이브 상태를 채택했는가(OS킬 생존 후 라이딩중 즉시표시).
  bool _isAdoptedNativeLive = false;

  // GPS 튐 탐지용 변수 (정확도/속도 필터링)
  Position? _lastValidationPosition;
  DateTime? _lastValidationTime;
  double? _lastValidatedSpeed; // 가속도 필터용 이전 속도 (m/s)

  // GPS 보간용 변수 (이전 유효 위치 저장)
  Position? _previousValidPosition;

  // API 타임아웃 설정 (데드락 방지)
  static const Duration _apiTimeout = Duration(seconds: 10);
  static const Duration _futureWaitTimeout = Duration(seconds: 5);
  static const int _staleRequestThresholdSeconds = 5; // 🔥 오래된 요청 스킵 기준

  // RxList 데이터 보호 (메모리 압박으로 비워졌을 때 자동 재로드)
  bool _isReloadingAreaData = false;
  DateTime? _lastAreaDataReload;

  // 백그라운드 위치 요청 중복 방지 플래그 (getCurrentPosition 무한 루프 방지)
  bool _isGettingBackgroundPosition = false;

  // onLocation 디바운싱 (메모리 누수 방지)
  DateTime? _lastOnLocationTime;

  // 앱 포그라운드/백그라운드 상태 추적 (위치 스트림 충돌 방지)
  bool _isAppInForeground = true;

  bool _isMockDetectedLiveOffTriggered = false; // 🛡️ GPS 조작 감지 중복 호출 방지

  // 🔥 백그라운드에서 liveOn 시 Live Activity 시작 지연용
  Map<String, dynamic>? _pendingLiveActivityData;

  dynamic weatherTextColors;
  dynamic weatherColors;
  dynamic weatherIcons;

  // 🛡️ 메모리 누수 방지: StreamSubscription 패턴으로 변경
  // 배너 데이터 (reactive)
  Rxn<Map<String, dynamic>> bannerData_home = Rxn<Map<String, dynamic>>();
  Rxn<Map<String, dynamic>> bannerData_fleaMarket = Rxn<Map<String, dynamic>>();
  Rxn<Map<String, dynamic>> bannerData_moreTab = Rxn<Map<String, dynamic>>();
  Rxn<Map<String, dynamic>> bannerData_community = Rxn<Map<String, dynamic>>();
  Rxn<Map<String, dynamic>> bannerData_community_detail = Rxn<Map<String, dynamic>>();
  Rxn<Map<String, dynamic>> bannerData_ranking = Rxn<Map<String, dynamic>>();

  // 배너 스트림 구독
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_home;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_fleaMarket;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_moreTab;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_community;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_community_detail;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bannerSub_ranking;

  StreamSubscription<Position>? _positionStreamSubscription;
  // 🟦 눈송이 수집(2026-12 개편): '같은 좌표(snowball_id)' 쿨다운제.
  //   · 하얀 눈송이: id당 5분에 1개   · 황금 눈송이: id당 하루 1개
  //   라이브온 세션 1회 제한은 폐지 — 내려올 때마다 쿨다운만 지나면 재획득. 서버가 최종 판정.
  //   클라는 이 맵(id→다시 수집 가능 시각)으로 쿨다운 중 중복 전송만 막는다.
  final Map<int, DateTime> _snowballCooldownUntil = <int, DateTime>{};
  // 이번 라이브(세션) 동안 획득한 눈송이 수(라이브액티비티 표시용). 반복 획득 시 계속 증가.
  int _snowballEarnedCount = 0;      // 전체(하얀+황금)
  int _goldSnowballEarnedCount = 0;  // 황금만
  String? _snowballSessionKey;   // = liveOn 시작시각 ms (세션 식별, 서버 기록 메타)
  String? _deviceId;             // 현재 로그인 기기 식별(눈송이 교차기기 중복수집 방지)

  // 로그 버퍼링 관련 변수
  final List<Map<String, dynamic>> _logBuffer = [];
  Timer? _logFlushTimer;
  static const int _logFlushIntervalSeconds = 60; // 1분마다 일괄 전송
  static const int _maxBufferSize = 500; // 최대 버퍼 크기
  String? _lastLogRequestType; // 직전 로그의 request_type (속도 기록 조건용)

  // ── 🔋 GPS 절전(비활강 다운시프트) 상태 ─────────────────────────────
  // 서버 check-wb(riding_config.gps_downshift)가 유저별로 해석해 내려주는 값.
  // enabled=false(기본)면 아래 로직은 전부 no-op → 현행(ACTIVE 상시)과 100% 동일.
  bool _gpsDownshiftEnabled = false;         // 적용 여부(서버 해석 bool)
  String _gpsIdleAccuracy = 'medium';        // IDLE 정확도 프리셋(high 한 단계↓)
  int _gpsIdleDistanceFilterM = 10;          // IDLE 거리필터(m)
  int _gpsIdleIntervalS = 5;                 // IDLE 위치 간격(초, Android)
  int _gpsIdleErrorlogMinIntervalS = 30;     // IDLE 중 error_log 브레드크럼 최소 간격(초)
  int _gpsEnterDwellS = 75;                  // 비활강 연속 유지 ≥이 초면 IDLE 진입
  // 런타임 상태
  String _gpsProfile = 'active';             // 현재 프로파일: 'active' | 'idle'
  DateTime? _nonDescentSince;                // 비활강(리프트/정지) 연속 시작 시각
  DateTime? _lastIdleLogAt;                  // IDLE 중 마지막 브레드크럼 로그 시각
  int? _fgUserId;                            // 포그라운드 스트림 user_id(재구독용)
  void Function(Position)? _fgPositionHandler; // 저장된 포그라운드 위치 핸들러
  void Function(Object)? _fgOnError;         // 저장된 포그라운드 onError
  bool _gpsResubscribing = false;            // 재구독 진행중 재진입 가드

  String get rankingGuideUrl_ios => _rankingGuideUrl_ios.value;
  String get rankingGuideUrl_aos => _rankingGuideUrl_aos.value;
  String get rankingComingSoonUrl => _rankingComingSoonUrl.value;
  String get rankingGuideUrl_main => _rankingGuideUrl_main.value;
  dynamic get resortHomeModel => _resortHomeModel.value;
  double get latitude => _latitude.value;
  double get longitude => _longitude.value;
  double get initialHeightFriend => _initialHeightFriend.value;
  Map get resort_info => _resort_info;
  // 🏂 실시간현황 사진 캡션용 — 촬영 시점 라이딩 슬로프 컨텍스트
  int? get currentRidingSlopeId => _polygonRiding?.currentSlopeId;
  String? get currentRidingSlopeName => _polygonRiding?.currentSlopeName;
  // 🏂 실시간현황 캡션 표기용 — 현재 좌표가 든 슬로프의 닉네임
  String? get currentRidingSlopeNickname => _polygonRiding?.currentSlopeNickname;
  bool get isRidingSlope => _polygonRiding?.isRiding ?? false;
  // 🏂 실시간현황 사진 캡션용 — 라이브온 스키장 이름/id (check-wb resort_info)
  String? get currentResortName {
    final n = _resort_info['fullname'];
    return (n is String && n.isNotEmpty) ? n : null;
  }
  // 🏂 실시간현황 캡션 표기용 — 라이브온 스키장 닉네임(없으면 fullname)
  String? get currentResortNickname {
    final nn = _resort_info['nickname'];
    if (nn is String && nn.isNotEmpty) return nn;
    final fn = _resort_info['fullname'];
    return (fn is String && fn.isNotEmpty) ? fn : null;
  }
  int? get currentResortId {
    final id = _resort_info['resort_id'];
    return id is int ? id : null;
  }
  Map get weatherInfo => _weatherInfo;
  bool get isSnackbarShown => _isSnackbarShown.value;
  bool get isWeatherInfoExpanded => _isWeatherInfoExpanded.value;
  List<Map<String, dynamic>> get snowball_info => _snowball_info;
  List<FriendListModel> get bestFriendList => _bestFriendList;
  List<TreasureRecord> get treasureRecordList => _treasureRecordList;
  bool get isVisible_resortHome_openchat  => _isVisible_resortHome_openchat .value;
  bool get showRecentButton_resortHome_openchat => _showRecentButton_resortHome_openchat.value;
  bool get isParticipate_treasure_hunt => _isParticipate_treasure_hunt.value;
  int get treasureHuntNum => _treasureHuntNum.value;
  bool get isPositionStreamActive => _positionStreamSubscription != null;

  UserViewModel _userViewModel = Get.find<UserViewModel>();
  ScrollController scrollController_resortHome_openchat = ScrollController();
  SplashController _splashController = Get.find<SplashController>();
  SnowballShopViewModel _snowballShopViewModel = Get.find<SnowballShopViewModel>();


  @override
  void onInit() async {
    super.onInit();
    // 앱 lifecycle 감지를 위한 observer 등록
    WidgetsBinding.instance.addObserver(this);

    // 현재 로그인 기기 id 캐시(눈송이 커밋 교차기기 중복수집 방지용)
    try {
      _deviceId = await getSecureStorage().read(key: 'device_id');
    } catch (_) {
      _deviceId = null;
    }

    // 🧹 앱 시작 시 이전 세션에서 남은 라이브 액티비티 정리 (강제 종료 대응)
    // 라이브 복구나 자동 라이브온 시 새로 시작하므로 먼저 정리
    await LiveActivityService.endAll();

    final UserViewModel _userViewModel = Get.find<UserViewModel>();
    final userId = _userViewModel.user.user_id;

    // user_id가 없으면 초기화 중단 (로그인 전 상태)
    if (userId == null) {
      _dlog('⚠️ user_id가 null - 초기화 스킵');
      isLoading_weather(false);
      return;
    }

    // 🟦 iOS Live Activity push 토큰(네이티브→Dart) 수신 → 백엔드 등록.
    //    완전종료 자동라이브온에서 LA를 '띄우려면'(push-to-start) 이 토큰이 서버에 있어야 한다.
    if (Platform.isIOS) {
      LiveActivityService.onPushToStartToken = (t) {
        RankingAPI().laRegisterToken({'user_id': userId, 'pts_token': t});
      };
      LiveActivityService.onUpdateToken = (actId, t) {
        RankingAPI().laRegisterToken(
            {'user_id': userId, 'update_token': t, 'activity_id': actId});
      };
      LiveActivityService.ensureTokenListener();
    }

    // 독립적인 작업들 병렬 처리 (약 60% 시간 단축)
    // 에러가 발생해도 다른 작업은 계속 진행
    await Future.wait([
      _safeCall('fetchBestFriendList', () => fetchBestFriendList(user_id: userId)),
      _safeCall('getRankingGuideUrl', () => getRankingGuideUrl()),
      _safeCall('fetchResortHome', () => fetchResortHome(userId)),
      _safeCall('checkForPopUp', () => checkForPopUp()),
      _safeCall('loadSplashImage', () => _splashController.loadSplashImage()),
    ]);

    // fetchResortHome 완료 후 날씨 정보 fetch (nx, ny 값 필요)
    // 에러 발생해도 반드시 호출 (isLoading_weather를 false로 설정)
    await fetchWeatherModel();

    // 앱 비정상 종료 후 복구 체크 (서버는 liveOn인데 앱은 추적 안 하는 경우)
    // 🔥 await 추가 - pending 지오펜스 처리 완료 후 실행
    await _checkAndRecoverFromAbnormalTermination();
  }

  /// 개별 작업 에러 로깅 헬퍼
  Future<void> _safeCall(String name, Future<void> Function() fn) async {
    try {
      await fn();
      _dlog('✅ [onInit] $name 완료');
    } catch (e, stackTrace) {
      _dlog('❌ [onInit] $name 실패: $e');
      _dlog('📍 스택트레이스: $stackTrace');
    }
  }

  /// 앱이 포그라운드로 돌아왔을 때 호출 (배터리 최적화 시스템 팝업 후 자동 라이브온)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 앱 상태 추적 (위치 스트림 충돌 방지)
    if (state == AppLifecycleState.resumed) {
      _isAppInForeground = true;
      _dlog('📱 앱 상태: 포그라운드');

      // 🔥 백그라운드에서 지연된 Live Activity 시작
      _startPendingLiveActivity();

      // 🔄 포그라운드 복귀 시 라이브 상태 재조정.
      //    자동 라이브온(지오펜스)은 UI 루프 밖에서 켜질 수 있어, 서버는 라이브인데
      //    로컬 within_boundary/스트림이 안 맞을 수 있다 → 여기서 UI와 일치시킨다.
      _reconcileLiveStateOnResume();

      // 📍 [필드로그] resume마다 지오펜스 '무장 상태'를 무조건 1줄 남기고(켜져있으면 재등록).
      //    토글 켠 채 백그라운드 테스트하면 로그가 하나도 안 남던 문제를 막기 위함.
      try {
        if (Get.isRegistered<AutoLiveOnService>()) {
          AutoLiveOnService.to.logArmedStateOnResume();
        }
      } catch (_) {}
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _isAppInForeground = false;
      _dlog('📱 앱 상태: 백그라운드');
    }

    if (state == AppLifecycleState.resumed && _isWaitingForBatteryOptimization) {
      _isWaitingForBatteryOptimization = false;
      _checkBatteryOptimizationAndStartLive();
    }
  }

  /// 포그라운드 복귀 시 라이브 상태 재조정.
  ///
  /// 문제: iOS 자동 라이브온(지오펜스)은 앱이 백그라운드(생존)일 때 `startLiveLocationService`로
  /// 서버를 라이브(within_boundary=true)로 만들지만, 로컬 `_userViewModel.user.within_boundary`를
  /// 갱신하지 않는다. 홈 UI는 이 로컬 값으로 라이브 표시를 판정하므로 앱을 켜도 "라이브 중"이
  /// 안 뜬다. 또 백그라운드에서 위치 스트림이 끊겼으면 UI가 그 세션을 종료할 수도 없다.
  ///
  /// 해결: resume마다 서버 기준으로 로컬 유저모델을 최신화한다(= UI가 자동 라이브온 반영).
  /// 서버는 라이브인데 이 VM이 추적 중이 아니면(스트림 비활성) 포그라운드 라이브 루프를
  /// 조용히 이어받아, 화면도 켜지고 수동 종료로도 끌 수 있게 한다.
  bool _reconcilingLive = false;
  Future<void> _reconcileLiveStateOnResume() async {
    if (_reconcilingLive) return;
    _reconcilingLive = true;
    try {
      final userId = _userViewModel.user.user_id;
      if (userId == null) return;

      // 0) 🟢 [HL-6] 네이티브 기록기 채택 — OS가 Flutter 엔진을 메모리킬했어도 네이티브 FG 기록기는
      //    살아서 라이딩을 기록·커밋 중일 수 있다. 포어 복귀 즉시 그 상태를 받아 '라이딩중'으로 띄운다.
      //    (서버 within_boundary 는 헤드리스에선 안 켜질 수 있어 그걸 기다리지 않고 네이티브를 직접 신뢰)
      try {
        final nativeRunning = await RideNativeProbe.running();
        if (nativeRunning) {
          final ns = await RideNativeProbe.liveState();
          // 버튼/표시 즉시 라이브로 — 홈 UI는 within_boundary 로 판정하므로 로컬을 라이브로 세운다.
          _userViewModel.user.within_boundary = true;
          _userViewModel.update();
          _isAdoptedNativeLive = true;
          // 오늘 라이딩 수 = 서버 DB 확정값(네이티브 커밋 응답에서 수신한 today_ride_count)으로 통일.
          //   → 서버 = LA(네이티브가 갱신) = 홈 모두 동일. 네이티브가 아직 커밋 전이면(-1) 홈 fetch로 대체.
          final nt = (ns?['today_ride_count'] is int)
              ? ns!['today_ride_count'] as int
              : int.tryParse('${ns?['today_ride_count']}') ?? -1;
          if (nt >= 0) {
            _serverTodayRideCount = nt;
            _sessionBaselineTodayCount ??= nt;
          }
          final sn = ns?['slope_name'];
          if (sn is String && sn.isNotEmpty) _lastSlopeName = sn;
          // 홈 '오늘의 라이딩' 통계도 서버값으로 새로고침(= 네이티브가 올린 DB 그대로).
          await fetchResortHome(userId);
          _dlog('🟢 [resume 네이티브채택] running=true today=$nt slope=$sn → 라이딩중 표시');
          return; // 네이티브가 기록 소유 → Dart 루프/서버플래그 경로는 타지 않는다(이중기록 방지).
        }
      } catch (e) {
        _dlog('⚠️ [resume 네이티브채택] 조회 실패: $e');
      }

      // 1) 서버 기준 라이브 상태를 로컬에 최신화 → UI(within_boundary 기반) 즉시 반영.
      await _userViewModel.updateUserModel_api(userId);
      final serverLive = _userViewModel.user.within_boundary == true;
      if (!serverLive) return;

      // 2) 서버는 라이브인데 이 VM이 위치추적을 안 하고 있으면(백그라운드 자동 라이브온이
      //    UI 루프 밖에서 시작됨) 포그라운드 루프를 조용히 이어받는다.
      //    (iOS 전용: Android의 bg 헤드리스 기록기는 AutoLiveOnService가 owner='bg'로 인계)
      if (Platform.isIOS && !isPositionStreamActive && !_isLiveOffInProgress) {
        _dlog('🔄 [resume 재조정] 서버 live & 스트림 비활성 → UI 라이브 루프 인계');
        await startLiveLocationService(user_id: userId, isRestart: true);
        await _userViewModel.updateUserModel_api(userId);
      }
    } catch (e) {
      _dlog('❌ [resume 재조정] 오류: $e');
    } finally {
      _reconcilingLive = false;
    }
  }

  /// 백그라운드에서 지연된 Live Activity 시작 (포그라운드 복귀 시 호출)
  /// iOS 전용: Android는 백그라운드에서도 ForegroundService 시작 가능
  Future<void> _startPendingLiveActivity() async {
    if (_pendingLiveActivityData == null) return;
    if (_liveActivityId != null) {
      // 이미 Live Activity가 실행 중이면 스킵
      _pendingLiveActivityData = null;
      return;
    }

    try {
      _dlog('📱 [LA] iOS 지연된 Live Activity 시작');
      final data = _pendingLiveActivityData!;
      _pendingLiveActivityData = null;

      _liveActivityId = await LiveActivityService.start(
        liveOnStartAt: data['liveOnStartAt'] as DateTime,
        todayRideCount: data['todayRideCount'] as int,
        sessionRideCount: data['sessionRideCount'] as int,
        lastSlopeName: data['lastSlopeName'] as String,
        resortName: data['resortName'] as String,
        liveFriendCount: data['liveFriendCount'] as int,
        snowballCount: _snowballCountForLA(),
        goldSnowballCount: _goldSnowballCountForLA(),
      );
      await AutoRideOwnership.setLiveActivityId(_liveActivityId);
      _dlog('📱 [LA] 지연된 Live Activity 시작 완료: $_liveActivityId');
    } catch (e) {
      _dlog('❌ [LA] 지연된 Live Activity 시작 실패: $e');
      _pendingLiveActivityData = null;
    }
  }

  /// 시스템 팝업 후 배터리 최적화 상태 확인하고 라이브온 자동 진행
  Future<void> _checkBatteryOptimizationAndStartLive() async {
    if (_pendingLiveOnUserId == null) return;

    final isIgnoring = await isIgnoringBatteryOptimizations();
    if (isIgnoring) {
      // 배터리 최적화 허용됨 → 라이브온 자동 진행
      final userId = _pendingLiveOnUserId!;
      _pendingLiveOnUserId = null;
      await startLiveLocationService(user_id: userId);
    } else {
      // 사용자가 거부함
      _pendingLiveOnUserId = null;
      Get.snackbar('알림', '배터리 최적화 설정이 거부되어 라이브 기능을 사용할 수 없습니다.');
    }
  }

  /// 앱 비정상 종료 후 복구 체크
  /// 서버에서는 within_boundary=true (liveOn 상태)인데 앱에서 위치 추적이 안 되고 있으면 복구 다이얼로그 표시
  Future<void> _checkAndRecoverFromAbnormalTermination() async {
    try {
      final userId = _userViewModel.user.user_id;
      if (userId == null) return;

      // 🛡️ 이미 복구가 돌고 있으면 또 시작하지 않는다(중복 복구 레이스 방지).
      if (_isRestoringLiveOn) {
        _dlog('⏭️ [복구 체크] 복구 진행 중 → 건너뜀');
        return;
      }

      // 서버 상태: within_boundary가 true면 liveOn 상태
      final isServerLiveOn = _userViewModel.user.within_boundary == true;

      // 앱 상태: 위치 스트림이 활성화되어 있는지
      final isAppTracking = isPositionStreamActive || _liveActivityId != null;

      _dlog('🔍 [복구 체크] 서버 liveOn: $isServerLiveOn, 앱 추적 중: $isAppTracking');

      // 서버는 liveOn인데 앱은 추적 안 하는 경우 → 비정상 종료됨.
      // 확인 다이얼로그/라이딩 요약카드 없이 '조용히' 라이브온만 재시작한다.
      // (복구 중 다이얼로그·카드가 스피너 위에 쌓여 cancelDialog가 바닥 스피너를
      //  못 닫고 무한회전하던 문제 제거. restoreLiveOn은 liveOff showSummary:false라
      //  카드가 안 뜨고, 로딩 스피너만 깔끔히 열고 닫는다.)
      if (isServerLiveOn && !isAppTracking) {
        _dlog('⚠️ [복구 체크] 비정상 종료 감지! 라이브온 자동 재시작(조용히)');
        // 🧾 복구(kill→재시작)를 업로드 로그에 남긴다 — 복구 이중커밋 원인추적용.
        try {
          RideLogRecorder.instance.log(
              '[Session] restore 라이브온 복구(비정상종료 후 재시작) user=$userId');
        } catch (_) {}
        await restoreLiveOn(userId);
      }
    } catch (e) {
      _dlog('❌ [복구 체크] 오류: $e');
    }
  }

  //TODO: 라이브온 관련 메소드****************************************************

  /// Firebase error_log 컬렉션 스트림 구독 시작
  void _startErrorLogSubscription(int userId) {
    _errorLogSubscription?.cancel();

    _errorLogSubscription = FirebaseFirestore.instance
        .collection('error_log')
        .doc('user_id')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data();
        _isLoggingOn = data?['logging_on'] ?? false;
        _dlog('🔍 로깅 활성화 상태: $_isLoggingOn');
      } else {
        _isLoggingOn = false;
      }
    }, onError: (e) {
      _dlog('❌ 에러 로그 스트림 구독 오류: $e');
      _isLoggingOn = false;
    });
  }

  /// 항상 기록해야 하는 중요 로그 타입 (라이브 세션 시작/종료, 보안 관련)
  static const Set<String> _criticalLogTypes = {
    'liveOn_success',
    'liveOn_restart',
    'liveOn_restored',
    'liveOn_restore_error',
    'liveOn_fail_not_in_resort',
    'liveOff_success',
    'fg_mock_detected',
    'bg_mock_detected',
    'dev_options_mock_detected',
    'dev_options_mock_detected_at_start',
    // 🟦 폴리곤(신 방식) 에러 — 로깅 상태와 무관하게 항상 기록(디버깅 중요).
    'poly_commit_failed',
    'poly_commit_error',
    'poly_onpoint_error',
    'poly_flush_error',
    'poly_config_error',
  };

  /// 서버 로그로 남길 가치가 없는 '노이즈' 에러인지 판정(앱 버그 아님).
  ///  ① 위치 권한/정확도 상태 — showSettingsPopup으로 별도 안내(사용자 설정 문제)
  ///  ② 일시적 네트워크/GPS 오류 — 타임아웃·소켓·주소할당실패·연결끊김·LOCATION_ERROR.
  ///     commit-ride는 재시도+오프라인 큐로, 영역데이터는 다음 틱에 자동 복구되므로
  ///     매번 올리면 어드민 로그만 더럽힌다.
  bool _isNoiseError(String? error) {
    if (error == null) return false;
    final e = error.toLowerCase();
    // ① 권한/정확도 상태
    if (e.contains('whileinuse') ||
        e.contains('not always') ||
        e.contains('permission') ||       // denied / permanently denied 포함
        e.contains('location services are disabled') ||
        e.contains('accuracy is reduced') ||
        e.contains('not precise')) {
      return true;
    }
    // ② 일시적 네트워크/GPS 오류(자동 복구됨)
    return e.contains('timeoutexception') ||
        e.contains('socketexception') ||
        e.contains("can't assign requested address") ||
        e.contains('operation timed out') ||
        e.contains('connection closed') ||
        e.contains('clientexception') ||
        e.contains('location_error') ||   // bg geolocation 일시 GPS 불가
        e.contains('future not completed');
  }

  /// 서버로 라이브온 로그 전송 (버퍼에 추가 후 1분마다 일괄 전송)
  void _sendLiveLog({
    required int userId,
    required String requestType,
    String? error,
    double? lat,
    double? lon,
    double? speed,
    double? distance,
    double? altitude,
    double? accuracy,
    String? locationType,
  }) {
    // 중요 로그는 _isLoggingOn 상태와 관계없이 항상 기록
    final isCritical = _criticalLogTypes.contains(requestType);
    if (!isCritical && !_isLoggingOn) return;

    // 🔇 노이즈 차단: 위치 '권한/정확도' 상태(whileInUse·권한거부·위치서비스 꺼짐·정확도 낮음)는
    //    앱 버그가 아니라 사용자 설정 안내 대상이다(팝업으로 별도 안내). GPS 로그(Error_log)
    //    적재도, 기기 로그 업로드(RideDebugLog)도 하지 않아 어드민 로그를 깨끗하게 유지한다.
    if ((requestType.contains('error') || requestType.contains('fail')) &&
        _isNoiseError(error)) {
      _dlog('🔇 노이즈 로그 생략(권한/일시 네트워크·GPS): $requestType / $error');
      return;
    }

    final coordinates = (lat != null && lon != null)
        ? 'POINT($lon $lat)'
        : null;

    // 🔀 [HL-5 듀얼] 네이티브 단독기록(native_recorder && !dart_parallel) 모드에선 현재위치
    //    (User_live_position 을 움직이는 좌표 로그)를 네이티브가 전송한다 → Dart 는 좌표 로그를
    //    보내지 않아 이중 upsert(라이딩중/대기 깜빡임)를 막는다. 어드민 토글을 되돌리면(섀도우·OFF)
    //    nativeSole=false 가 되어 Dart 가 즉시 다시 전송 → 리빌드 없이 라이브 전환. 좌표 없는
    //    진단/에러 로그는 모드와 무관하게 계속 보낸다.
    final bool _nativeSole = (_polygonRiding?.nativeRecorder ?? false) &&
        !(_polygonRiding?.dartParallel ?? false);
    // 네이티브 단독기록이라도 '세션 경계 이벤트'(라이브온/오프/복구)는 Dart 버튼이 계속 보낸다 —
    // 서버 라이브세션 등록·친구 라이브온 알림·어드민 라이브 표시가 이 이벤트에 의존하기 때문.
    // 네이티브가 대체하는 건 '연속 위치 스트림'(fg_position_stream)과 좌표성 진단/하트비트뿐이다.
    const _sessionEventTypes = {
      'liveOn_success', 'liveOff_success', 'liveOn_restored', 'liveOn_restart',
    };
    if (_nativeSole && coordinates != null && !_sessionEventTypes.contains(requestType)) return;

    // 현재 로그가 fg_position_stream이면서, 직전 로그도 fg_position_stream일 때만 속도 기록
    // 추가: 정확도가 10m 이상이면 속도 기록 안 함 (GPS 신호 불안정 시 속도 데이터 신뢰도 낮음)
    final shouldRecordSpeed = requestType == 'fg_position_stream'
        && _lastLogRequestType == 'fg_position_stream'
        && (accuracy == null || accuracy < 10);

    final logEntry = {
      'user_id': userId,
      if (coordinates != null) 'coordinates': coordinates,
      if (error != null) 'error': error,
      'request_type': requestType,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      if (speed != null && shouldRecordSpeed) 'speed': speed,
      if (distance != null) 'distance': distance,
      if (altitude != null) 'altitude': altitude,
      'location_type': locationType ?? 'unknown',
    };

    // 🏂 어드민 실시간현황의 '라이딩중/대기' 판별용 — 좌표가 있는 로그에만 현재 하강세션
    //    여부(is_riding)와 슬로프(slope_id)를 실어 보낸다. 백엔드(error-log-bulk)는 유저별
    //    '마지막 좌표 로그'의 is_riding/slope_id로 User_live_position을 upsert하므로, 하강 중엔
    //    true·현재 슬로프로, 리프트/대기 중엔 false로 즉시 갱신된다. 좌표 없는(에러성) 로그는
    //    상태를 건드리지 않도록 뺀다.
    if (coordinates != null) {
      logEntry['is_riding'] = _polygonRiding?.isRiding ?? false;
      final int? _ridingSlopeId = _polygonRiding?.currentSlopeId;
      if (_ridingSlopeId != null) logEntry['slope_id'] = _ridingSlopeId;
    }

    _logBuffer.add(logEntry);
    _dlog('📝 로그 버퍼에 추가: $requestType (버퍼 크기: ${_logBuffer.length})');

    // 🛡️ GPS 조작/에러성 로그가 발생하면 기기 라이딩 로그도 서버로 올린다
    //    (로그 수집 대상 등록 여부와 무관 — 문제 세션을 바로 확보). 스로틀은 레코더가 처리.
    //    단, 리조트 밖에서 라이브온을 누른 경우(liveOn_fail_not_in_resort)는 분석 가치가
    //    없으므로 업로드하지 않는다.
    if (requestType != 'liveOn_fail_not_in_resort' &&
        (requestType.contains('mock') ||
            requestType.contains('error') ||
            requestType.contains('fail'))) {
      RideLogRecorder.instance.uploadOnEvent(requestType);
    }

    // 직전 로그 타입 저장
    _lastLogRequestType = requestType;

    // 버퍼가 최대 크기에 도달하면 즉시 전송
    if (_logBuffer.length >= _maxBufferSize) {
      _flushLogBuffer();
    }
  }

  /// Heartbeat 로그 즉시 전송 (버퍼 사용 안함)
  Future<void> _sendHeartbeatLogDirect({
    required int userId,
    required String requestType,
    double? lat,
    double? lon,
    double? speed,
    double? distance,
    double? altitude,
    String? locationType, // 'slope', 'lift', 'unknown'
  }) async {
    if (!_isLoggingOn) return;

    final coordinates = (lat != null && lon != null)
        ? 'POINT($lon $lat)'
        : null;

    // 🔀 [HL-5 듀얼] 네이티브 단독기록(native_recorder && !dart_parallel) 모드에선 현재위치
    //    (User_live_position 을 움직이는 좌표 로그)를 네이티브가 전송한다 → Dart 는 좌표 로그를
    //    보내지 않아 이중 upsert(라이딩중/대기 깜빡임)를 막는다. 어드민 토글을 되돌리면(섀도우·OFF)
    //    nativeSole=false 가 되어 Dart 가 즉시 다시 전송 → 리빌드 없이 라이브 전환. 좌표 없는
    //    진단/에러 로그는 모드와 무관하게 계속 보낸다.
    final bool _nativeSole = (_polygonRiding?.nativeRecorder ?? false) &&
        !(_polygonRiding?.dartParallel ?? false);
    if (_nativeSole && coordinates != null) return;

    final logEntry = {
      'user_id': userId,
      if (coordinates != null) 'coordinates': coordinates,
      'request_type': requestType,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      if (speed != null) 'speed': speed,
      if (distance != null) 'distance': distance,
      if (altitude != null) 'altitude': altitude,
      'location_type': locationType ?? 'unknown',
    };

    try {
      await _rankingAPI.createErrorLog(logEntry);
      _dlog('💓 Heartbeat: $locationType (속도: ${speed?.toStringAsFixed(1)}m/s, 고도: ${altitude?.toStringAsFixed(0)}m, 거리: ${distance?.toStringAsFixed(1)}m)');
    } catch (e) {
      _dlog('❌ Heartbeat 로그 전송 실패: $e');
    }
  }

  /// 로그 버퍼 일괄 전송 타이머 시작
  void _startLogFlushTimer() {
    _stopLogFlushTimer();
    _logFlushTimer = Timer.periodic(
      const Duration(seconds: _logFlushIntervalSeconds),
      (_) => _flushLogBuffer(),
    );
    _dlog('📤 로그 플러시 타이머 시작 (${_logFlushIntervalSeconds}초 주기)');
  }

  /// 로그 버퍼 일괄 전송 타이머 정지
  void _stopLogFlushTimer() {
    _logFlushTimer?.cancel();
    _logFlushTimer = null;
  }

  // 🟦 폴리곤 핫스왑 재조회 동시실행 가드
  bool _hotswapInFlight = false;

  /// 🟦 폴리곤 버전 상승 시 check-wb 재조회 → 슬로프 지오메트리 핫스왑(세션 유지).
  Future<void> _hotswapPolygons(int serverVersion) async {
    if (_hotswapInFlight) return;
    _hotswapInFlight = true;
    try {
      final uid = _currentLiveUserId;
      if (uid == null) return;
      final lat = _latitude.value, lon = _longitude.value;
      final resp = await RankingAPI().check_wb({
        "user_id": uid,
        "coordinates": "POINT ($lon $lat)",
      }).timeout(_apiTimeout);
      if (resp.success && resp.data is Map) {
        _polygonRiding?.hotswapFromCheckWb(Map<String, dynamic>.from(resp.data));
        _dlog('🟦 [HotSwap] 폴리곤 v$serverVersion 반영 완료');
      }
    } catch (e) {
      _dlog('🟦 [HotSwap] 실패: $e');
    } finally {
      _hotswapInFlight = false;
    }
  }

  /// 버퍼에 쌓인 로그를 서버로 일괄 전송
  Future<void> _flushLogBuffer() async {
    if (_logBuffer.isEmpty) return;

    // 버퍼 복사 후 비우기 (전송 중 새 로그 추가 대비)
    final logsToSend = List<Map<String, dynamic>>.from(_logBuffer);
    _logBuffer.clear();

    try {
      final response = await _rankingAPI.createErrorLogBulk(logsToSend);
      if (response.success) {
        _dlog('📤 로그 일괄 전송 완료: ${logsToSend.length}건');
        // 🎯 LA 오늘 라이딩 수 서버-진실 반영(기록기 플래그 무관 단일 진실원).
        _applyServerTodayCount(response.data);
        // 🟦 폴리곤 버전 상승 감지 → 라이브 세션 유지한 채 슬로프 핫스왑
        // (어드민 폴리곤 수정이 하루종일 라이브온 기기에도 다음 활주부터 반영)
        try {
          final pv = (response.data is Map)
              ? (response.data['polygon_version'] as num?)?.toInt()
              : null;
          final ctl = _polygonRiding;
          if (pv != null && ctl != null && ctl.polygonVersion > 0 &&
              pv > ctl.polygonVersion && _currentLiveUserId != null) {
            _hotswapPolygons(pv);
          }
        } catch (_) {}
      } else {
        _dlog('❌ 로그 일괄 전송 실패, 버퍼에 다시 추가');
        _logBuffer.insertAll(0, logsToSend); // 실패 시 다시 버퍼에 추가
      }
    } catch (e) {
      _dlog('❌ 로그 일괄 전송 오류: $e');
      _logBuffer.insertAll(0, logsToSend); // 오류 시 다시 버퍼에 추가
    }
  }

  /// Heartbeat 타이머 시작 (60초마다 서버로 생존 신호 전송)
  /// 이미 위치 스트림에서 _latitude, _longitude, _currentSpeed, _currentAltitude가 갱신되므로 추가 GPS 호출 없이 저장된 값 사용
  void _startHeartbeatTimer() {
    _stopHeartbeatTimer(); // 기존 타이머 정리

    // 첫 heartbeat 위치/고도 초기화
    _lastHeartbeatLat = null;
    _lastHeartbeatLon = null;
    _lastHeartbeatAltitude = null;

    _heartbeatTimer = Timer.periodic(const Duration(seconds: 60), (timer) async {
      if (_currentLiveUserId != null) {
        // 🛡️ GPS 조작은 "개발자 옵션 켜짐"으로 막지 않는다 — 실제 위치 조작은
        //    포그라운드/백그라운드 위치 스트림의 isMocked 검사에서 즉시 처리된다.

        final currentLat = _latitude.value;
        final currentLon = _longitude.value;
        final currentAltitude = _currentAltitude;
        final currentSpeed = _currentSpeed;

        // 이전 heartbeat 위치와의 거리 계산
        double? distanceFromLastHeartbeat;
        if (_lastHeartbeatLat != null && _lastHeartbeatLon != null) {
          distanceFromLastHeartbeat = Geolocator.distanceBetween(
            _lastHeartbeatLat!,
            _lastHeartbeatLon!,
            currentLat,
            currentLon,
          );
        }

        // 🎿 리프트/슬로프 판별 로직
        String locationType = _determineLocationType(
          currentAltitude: currentAltitude,
          lastAltitude: _lastHeartbeatAltitude,
          speed: currentSpeed,
        );

        // Heartbeat는 버퍼 없이 즉시 전송 (고도, 위치타입 포함)
        _sendHeartbeatLogDirect(
          userId: _currentLiveUserId!,
          requestType: 'fg_heartbeat',
          lat: currentLat,
          lon: currentLon,
          altitude: currentAltitude,
          locationType: locationType,
        );

        // 현재 위치/고도를 마지막 heartbeat로 저장
        _lastHeartbeatLat = currentLat;
        _lastHeartbeatLon = currentLon;
        _lastHeartbeatAltitude = currentAltitude;
      }
    });
    _dlog('💓 Heartbeat 타이머 시작 (60초 주기)');
  }

  /// 🎿 리프트/슬로프 판별 (고도 변화 + 속도 조합)
  /// - slope: 고도 하강 또는 빠른 속도 (스키/보드 타는 중)
  /// - lift: 고도 상승 + 속도 느림 (리프트 탑승 중)
  /// - unknown: 판별 불가 (정지, 걷기 등)
  String _determineLocationType({
    required double currentAltitude,
    required double? lastAltitude,
    required double speed,
  }) {
    final speedKmh = speed * 3.6; // m/s → km/h 변환

    // 1️⃣ 속도 기반 우선 판별 (고도 변화 없어도 빠르면 슬로프)
    if (speedKmh >= 15.0) {
      return 'slope'; // 15km/h 이상 = 슬로프 (라이딩 중)
    }

    // 이전 고도 데이터 없으면 속도로만 판별
    if (lastAltitude == null) {
      if (speedKmh >= 5.0) return 'slope'; // 5km/h 이상 = 슬로프 추정
      return 'unknown';
    }

    final altitudeDiff = currentAltitude - lastAltitude; // 양수: 상승, 음수: 하강

    // 2️⃣ 슬로프: 고도가 조금이라도 하강 + 8km/h 이상
    if (altitudeDiff < 0 && speedKmh >= 8.0) {
      return 'slope';
    }

    // 3️⃣ 리프트: 고도 상승 + 느린 속도 (0~15km/h)
    if (altitudeDiff > 0 && speedKmh <= 15.0 && speedKmh > 0) {
      return 'lift';
    }

    // 4️⃣ 중간 속도인데 고도 변화 없음 = 슬로프 추정 (평지 구간)
    if (speedKmh >= 5.0) {
      return 'slope';
    }

    // 그 외: 정지, 걷기 등
    return 'unknown';
  }

  /// Heartbeat 타이머 정지
  void _stopHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _dlog('💔 Heartbeat 타이머 정지');
  }

  /// 라이브온 성공 시 친구들에게 알림 등록
  Future<void> _notifyFriendsLiveOn(int myUserId) async {
    try {
      // bestFriendList에서 친구들의 user_id 추출
      List<int> friendUserIds = _bestFriendList
          .map((friend) => friend.friendInfo.userId)
          .toList();

      if (friendUserIds.isEmpty) {
        _dlog('📢 알림 대상 친구 없음');
        return;
      }

      // LiveOnAlarmViewModel을 통해 알림 등록
      final liveOnAlarmViewModel = Get.find<LiveOnAlarmViewModel>();
      await liveOnAlarmViewModel.notifyFriendsLiveOn(
        myUserId: myUserId,
        friendUserIds: friendUserIds,
      );
    } catch (e) {
      _dlog('❌ 친구 라이브온 알림 등록 실패: $e');
    }
  }

  /// 라이브오프 시 친구들에게서 알림 제거
  Future<void> _removeLiveOnNotification() async {
    try {
      final liveOnAlarmViewModel = Get.find<LiveOnAlarmViewModel>();
      await liveOnAlarmViewModel.removeLiveOnNotification();
    } catch (e) {
      _dlog('❌ 친구 라이브온 알림 제거 실패: $e');
    }
  }

  /// 현재 라이브 중인 친구 수 계산 (Firebase 스트림에서 실시간으로 받음)
  int _getLiveFriendCount() {
    final liveOnAlarmViewModel = Get.find<LiveOnAlarmViewModel>();
    final count = liveOnAlarmViewModel.liveOnFriendIds.length;
    _dlog('👥 [LA] 라이브 친구 수 조회: $count명 (ids: ${liveOnAlarmViewModel.liveOnFriendIds})');
    return count;
  }

  /// 친구 라이브 상태 변경 감지 워커 시작 (실시간 업데이트)
  void _startLiveFriendsWorker() {
    _stopLiveFriendsWorker();
    final liveOnAlarmViewModel = Get.find<LiveOnAlarmViewModel>();

    // 변경 감지 워커 (Firestore 스트림에서 liveOnFriendIds 변경 시 호출)
    _liveFriendsWorker = ever(liveOnAlarmViewModel.liveOnFriendIds, (_) {
      if (_liveActivityId != null) {
        _dlog('🔄 [LA] 친구 수 변경 감지: ${liveOnAlarmViewModel.liveOnFriendIds.length}명');
        _updateLiveActivity();
      }
    });

    // 현재 값이 있으면 즉시 업데이트
    if (liveOnAlarmViewModel.liveOnFriendIds.isNotEmpty && _liveActivityId != null) {
      _dlog('🔄 [LA] 초기 친구 수 반영: ${liveOnAlarmViewModel.liveOnFriendIds.length}명');
      _updateLiveActivity();
    }
  }

  /// 친구 라이브 상태 변경 감지 워커 중지
  void _stopLiveFriendsWorker() {
    _liveFriendsWorker?.dispose();
    _liveFriendsWorker = null;
  }

  void _updateLiveActivity({
    String? lastSlopeName,
    int? todayRideCount,
    int? sessionRideCount,
    DateTime? lastRideAt,
  }) {
    // iOS와 Android 모두 지원
    if (_liveActivityId == null) return;

    // 오늘 라이딩 수: 서버-진실값(_serverTodayRideCount) 우선 → 명시인자 → 홈 폴백.
    //   기록기(Dart/네이티브/섀도우) 무관하게 서버 확정값에 맞춘다.
    final int today = todayRideCount
        ?? _serverTodayRideCount
        ?? (resortHomeModel?.dailyTotalCount ?? 0);
    // 세션 수: 서버 오늘값 - 라이브 시작 시점 베이스라인(둘 다 있을 때). 없으면 기존 클라 카운터.
    int session;
    if (sessionRideCount != null) {
      session = sessionRideCount;
    } else if (_serverTodayRideCount != null && _sessionBaselineTodayCount != null) {
      session = _serverTodayRideCount! - _sessionBaselineTodayCount!;
      if (session < 0) session = 0;
    } else {
      session = _sessionRideCount;
    }
    final String last = lastSlopeName ?? _lastSlopeName;
    final DateTime? rideAt = lastRideAt ?? _lastRideAt;
    final int liveFriends = _getLiveFriendCount();

    LiveActivityService.update(
      activityId: _liveActivityId!,
      todayRideCount: today,
      sessionRideCount: session,
      lastSlopeName: last.isEmpty ? '—' : last,
      lastRideAt: rideAt,
      liveFriendCount: liveFriends,
      snowballCount: _snowballCountForLA(),
      goldSnowballCount: _goldSnowballCountForLA(),
    );

    // 🔀 [HL-5 듀얼/HL-6] 네이티브 단독기록 때, 앱이 죽어 Dart가 못 돌아도 네이티브가
    //   이 LA의 '눈송이 수'만 덮어써 갱신할 수 있도록 현재 LA 상태 스냅샷을 네이티브에 남긴다.
    //   (네이티브는 스냅샷의 라이딩/친구 수는 그대로 보존 → 부분갱신으로 다른 값이 지워지지 않음.
    //    스냅샷이 없으면 네이티브는 LA 갱신을 건너뛴다 = 안전.)
    RideNativeProbe.saveLaSnapshot(
      activityId: _liveActivityId!,
      todayRideCount: today,
      sessionRideCount: session,
      lastSlopeName: last.isEmpty ? '—' : last,
      liveFriendCount: liveFriends,
      snowballCount: _snowballCountForLA(),
      goldSnowballCount: _goldSnowballCountForLA(),
    );
  }

  /// 🎯 서버 응답(커밋/라이브로그)의 today_ride_count를 LA 오늘 라이딩 수로 반영.
  ///   어느 기록기든 이 단일 진실원으로 LA를 맞춘다. 라이브 중이면 즉시 LA 갱신.
  ///   세션 베이스라인이 아직 없으면(라이브 시작 직후 첫 응답) 지금 값을 베이스라인으로.
  void _applyServerTodayCount(dynamic resp) {
    try {
      if (resp is! Map) return;
      final raw = resp['today_ride_count'];
      if (raw == null) return;                 // 서버가 안 실었으면(배치 다중유저 등) 무시
      final v = (raw is int) ? raw : int.tryParse('$raw');
      if (v == null || v < 0) return;
      _serverTodayRideCount = v;
      _sessionBaselineTodayCount ??= v;        // 세션 시작 기준점(라이브온 리셋에서 null화)
      if (_liveActivityId != null) _updateLiveActivity();
    } catch (_) {}
  }

  /// 라이브액티비티에 눈송이를 표시할지 판정.
  /// 상점 공개 게이트(snowball_market: open + to_everyone/크루·유저 화이트리스트)와 동일하게 본다.
  /// → 상점을 '테스터만' 공개해 놓으면 눈송이 표시도 테스터(화이트리스트)에게만 나간다.
  bool _snowballVisibleToMe() {
    final d = _snowballShopViewModel.infoData_snowballShop.value;
    if (d == null) return false;               // 게이트 데이터 없으면 보수적으로 숨김
    if (d['open'] != true) return false;
    if (d['to_everyone'] == true) return true;
    final crewList = (d['crew_list'] as List?) ?? const [];
    final userList = (d['user_list'] as List?) ?? const [];
    final crewId = _userViewModel.user.crew_id;
    final userId = _userViewModel.user.user_id;
    return (crewId != null && crewList.contains(crewId)) || userList.contains(userId);
  }

  /// 라이브액티비티용 눈송이 수(전체). 눈송이 리조트가 아니거나 공개대상이 아니면 -1(표시 안함).
  int _snowballCountForLA() {
    final isSnowballResort = _resort_info.value['snowball'] == true;
    if (!isSnowballResort || !_snowballVisibleToMe()) return -1;
    return _snowballEarnedCount;
  }

  /// 라이브액티비티용 황금 눈송이 수(set_num>=91). 눈송이 리조트가 아니거나 공개대상이 아니면 -1.
  /// 하얀 눈송이 수 = 전체 - 황금 (위젯에서 계산).
  int _goldSnowballCountForLA() {
    final isSnowballResort = _resort_info.value['snowball'] == true;
    if (!isSnowballResort || !_snowballVisibleToMe()) return -1;
    return _goldSnowballEarnedCount;
  }

  /// 눈송이 수집 쿨다운 만료시각: 하얀=5분 뒤, 황금=다음날 자정(그날 1회).
  DateTime _snowballCooldownEnd(DateTime now, bool isGold) {
    if (isGold) return DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    return now.add(const Duration(minutes: 5));
  }

  /// 🧪 [HL-5] 네이티브 기록기가 이 유저에게 켜져 있으면 프로브를 시작한다(그 외엔 no-op).
  ///   게이트 = 서버가 per-user로 해석한 nativeRecorder(섀도우=dart_parallel, 단독=sole 모두 포함).
  ///   ⚠️ 과거엔 isTester로만 켰다 → native_recorder '전체 ON'일 때 비테스터는 Dart 기록이
  ///      억제된 채 네이티브도 안 돌아 라이딩이 통째 누락됐다. nativeRecorder 게이트로 교체해
  ///      테스터만/전체 ON 두 경우 모두 커버한다. 서비스 실패는 삼켜 라이브온을 방해하지 않는다.
  void _maybeStartNativeProbe() {
    try {
      if (_polygonRiding?.nativeRecorder != true) return;
      RideNativeProbe.start();
    } catch (_) {}
  }

  /// 🧪 [HL-4a] 네이티브 생존 프로브 중지(라이브오프 시). 켜져있지 않으면 no-op.
  void _stopNativeProbe() {
    try {
      RideNativeProbe.stop();
    } catch (_) {}
  }

  Future<void> _endLiveActivity(String reason) async {
    _stopNativeProbe();
    try {
      // 종료 호출 위치/사유를 남긴다
      _dlog('🛑 [LA] end requested ($reason), id=$_liveActivityId');

      // iOS: activityId가 있어야 종료 가능
      // Android: activityId 없어도 서비스 종료 시도 (항상 종료)
      if (_liveActivityId != null || Platform.isAndroid) {
        await LiveActivityService.end(activityId: _liveActivityId ?? 'android_live_activity');
      }
      // iOS: 자동 라이브온/푸시(push-to-start)로 시작돼 _liveActivityId를 앱이 모르는
      //      Live Activity가 남아있을 수 있다(수동 라이브오프 후에도 다이나믹아일랜드 잔류).
      //      → 라이브오프 시 기기에 떠 있는 모든 LA를 즉시 종료(Activity.activities 전수).
      if (Platform.isIOS) {
        await LiveActivityService.endAll();
      }
      _liveActivityId = null;
      _liveOnStartedAt = null;
      await AutoRideOwnership.setLiveActivityId(null); // bg 공유 id 비움
      _dlog('✅ [LA] end completed ($reason)');
    } catch (e) {
      _dlog('❌ [LA] end error ($reason): $e');
    }
  }

  Future<void> startLiveLocationService({required user_id, bool isRestart = false}) async {
    // [임시] 어드민에 로그 수집 대상으로 등록된 유저면 라이브온 로그 기록 시작.
    RideLogRecorder.instance.maybeStartForUser(user_id);
    try {
      // 🛡️ GPS 조작 감지 플래그 초기화
      _isMockDetectedLiveOffTriggered = false;
      _isLiveOffInProgress = false; // 🛡️ liveOff 진행 플래그 초기화

      // 현재 라이브온 사용자 ID 저장
      _currentLiveUserId = user_id;

      // 에러 로그 대상 사용자 스트림 구독 시작 (라이브온 시에만)
      _startErrorLogSubscription(user_id);

      // 재시작인 경우 로그 전송
      if (isRestart) {
        _sendLiveLog(userId: user_id, requestType: 'liveOn_restart', error: '오류로인한 재시작');
      }

      // Android: 배터리 최적화 제외 확인 (백그라운드 kill 방지)
      if (Platform.isAndroid) {
        final shouldProceed = await showBatteryOptimizationDialog(userId: user_id);
        if (!shouldProceed) {
          // 시스템 팝업이 뜬 경우 - 앱이 resumed 되면 자동으로 재시도됨
          return;
        }
      }

      // 🛡️ GPS 조작 차단은 "개발자 옵션 켜짐"만으로 막지 않는다. 실제로 위치가
      //    조작(mock)된 경우에만 차단한다 — 시작 시점 검사는 실제 위치를 받는
      //    startForegroundLocationService(currentPosition.isMocked)에서, 세션 중에는
      //    포그라운드/백그라운드 위치 스트림의 isMocked 검사에서 처리한다.

      // 포그라운드 서비스 실행 및 성공 여부 확인
      bool foregroundSuccess = await startForegroundLocationService(user_id: user_id);

      if (foregroundSuccess) {
        _dlog('포그라운드 서비스 실행 성공, 백그라운드 서비스 시작');

        // 🟣 기록 소유권을 UI로 선점(핸드오프 상태머신). bg 헤드리스 기록기가
        //    돌고 있었다면 정지하고(이중기록 방지), 이후 지오펜스가 깨워도 owner=='ui'면 포기한다.
        await AutoRideOwnership.claimForUi();

        // 🔥 liveOn 성공 후에만 타이머 시작 (실패 시 heartbeat 방지)
        _startHeartbeatTimer();
        _startLogFlushTimer();

        // 🟡 백그라운드 위치(Transistorsoft)는 **iOS에서만** 실행한다.
        // Android는 위치 타입 포그라운드 서비스(LiveActivityService) + geolocator 스트림이
        // 화면 꺼짐까지 커버하는 것을 로그·실측으로 확인 → 유료 Android 라이선스 불필요.
        // (iOS는 무료이고 백그라운드 제약이 더 커서 검증된 플러그인을 그대로 유지한다.)
        // 2단계에서 Android 빌드의 Transistorsoft gradle 모듈·라이선스까지 제거 예정.
        if (Platform.isIOS) {
          await startBackgroundLocationService(user_id: user_id);
        }

        // 🔔 라이브온 성공 → 도착 알림(지오펜스) 기본 ON 1회 유도.
        //    뷰 버튼뿐 아니라 '배터리설정→앱복귀 자동 재시도'(Android) 경로에서도
        //    반드시 타도록 여기(공통 성공 지점)에서 호출한다. 내부에서 설치 후 1회만,
        //    available·이미처리 게이팅. (다이얼로그 없이 조용히 토글 ON + 지오펜스 등록)
        try {
          if (Get.isRegistered<AutoLiveOnService>()) {
            AutoLiveOnService.to.promptEnableAfterManualLiveOn();
          }
        } catch (_) {}
      } else {
        _dlog('포그라운드 서비스 실패로 백그라운드 실행 중단');
        // 🔥 liveOn 실패 시 모든 서비스 정리
        _stopHeartbeatTimer();
        _stopLogFlushTimer();
        _currentLiveUserId = null;
      }
    } catch (error) {
      // 포그라운드 실행 실패 및 모든 서비스 정리
      await stopForegroundLocationService();
      await stopBackgroundLocationService();
      _stopHeartbeatTimer();
      _stopLogFlushTimer();
      await liveOff({"user_id": user_id}, user_id, showSummary: false);
      _dlog('라이브 위치 서비스 실행 실패: $error');
    }
  }

// 팝업 표시 함수
  Future<void> showSettingsPopup({
    required String title,
    required String message,
    required VoidCallback action,
  }) async {
    await Get.dialog(
      WillPopScope(
        onWillPop: () async => true, // 뒤로가기 허용 (기본값)
        child: AlertDialog(
          backgroundColor: SDSColor.snowliveWhite,
          contentPadding: EdgeInsets.only(bottom: 28, left: 28, right: 28, top: 30),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(
            mainAxisSize: MainAxisSize.min, // 다이얼로그 크기를 내용에 맞게 조정
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                title,
                style: SDSTextStyle.bold.copyWith(fontSize: 18, height: 1.4, color: SDSColor.gray900),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                message,
                style: SDSTextStyle.regular.copyWith(fontSize: 14, height: 1.4, color: SDSColor.gray600),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 30),
              ElevatedButton(
                onPressed: () {
                  Get.back(); // 팝업 닫기
                  action(); // 기존 기능 유지
                },
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  backgroundColor: SDSColor.snowliveBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                  minimumSize: Size(double.infinity, 48),
                ),
                child: Text(
                  '설정으로 이동',
                  style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.snowliveWhite),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true, // 팝업 외부 클릭으로 닫히게 설정
    );
  }

  Future<bool> startForegroundLocationService({required user_id}) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _sendLiveLog(userId: user_id, requestType: 'foreground_error', error: 'Location services are disabled');
        throw Exception('Location services are disabled.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.deniedForever) {
          _sendLiveLog(userId: user_id, requestType: 'foreground_error', error: 'Location permissions are permanently denied');
          throw Exception('Location permissions are permanently denied.');
        }
        if (permission == LocationPermission.denied) {
          _sendLiveLog(userId: user_id, requestType: 'foreground_error', error: 'Location permissions are denied');
          throw Exception('Location permissions are denied.');
        }
      }

      // "항상 허용" 권한 체크 - 백그라운드 위치 추적에 필수
      // (팝업으로 안내하고 return false하는 정상 가드이므로 에러 로그는 남기지 않는다)
      if (permission == LocationPermission.whileInUse) {
        await showSettingsPopup(
          title: '위치 권한 설정 필요',
          message: '라이브 기능을 사용하려면 위치 권한을\n"항상 허용"으로 설정해주세요.',
          action: () => openAppSettings(),
        );
        return false;
      }

      // "정확한 위치" 권한 체크 (iOS 14+) - GPS 정밀도에 필수
      if (Platform.isIOS) {
        final accuracyStatus = await Geolocator.getLocationAccuracy();
        if (accuracyStatus == LocationAccuracyStatus.reduced) {
          // 팝업으로 안내하고 return false하는 정상 가드이므로 에러 로그는 남기지 않는다
          await showSettingsPopup(
            title: '정확한 위치 설정 필요',
            message: '라이브 기능을 사용하려면 \n"정확한 위치" 옵션을 켜주세요.\n설정 > 스노우라이브 >\n위치 > 정확한 위치 활성화',
            action: () => openAppSettings(),
          );
          return false;
        }
      }

      // 현재 위치 가져오기
      Position currentPosition = await Geolocator.getCurrentPosition();

      // 🛡️ 실제 GPS 조작(위치가 mock)일 때만 라이브 시작을 차단한다.
      //    개발자 옵션이 켜져 있어도 실제 조작이 없으면 허용한다(완화).
      if (Platform.isAndroid && currentPosition.isMocked) {
        _dlog('🚨 [Mock] 시작 위치가 조작됨(isMocked) - 라이브 시작 차단');
        try {
          await _rankingAPI.createErrorLog({
            'user_id': user_id,
            'request_type': 'dev_options_mock_detected_at_start',
            'error': 'Mocked location detected at live start - blocked',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
        } catch (e) {
          _dlog('❌ [Mock] 로그 전송 실패: $e');
        }
        // 기기 라이딩 로그도 서버로 올린다(대상 등록 무관).
        RideLogRecorder.instance.uploadOnEvent('dev_options_mock_detected_at_start');
        await showSettingsPopup(
          title: 'GPS 조작 앱 감지',
          message: '가상 위치(Mock) 앱이 동작 중이에요.\n가상 위치 앱을 비활성화해주세요.',
          action: () => openDeveloperOptions(),
        );
        _currentLiveUserId = null;
        return false;
      }

      _latitude.value = currentPosition.latitude;
      _longitude.value = currentPosition.longitude;

      // 서버와 라이브 상태 동기화
      ApiResponse response = await liveOn({
        "user_id": user_id,
        "coordinates": "POINT (${_longitude.value} ${_latitude.value})"
      });

      if (response.success) {
        _sendLiveLog(userId: user_id, requestType: 'liveOn_success', lat: _latitude.value, lon: _longitude.value);
        // 🧪 [HL-4a] 테스트계정 한정: 라이브온과 함께 네이티브 기록 '생존' 프로브 자동 시작.
        //    기록 로직을 무거운 Flutter 엔진 밖(네이티브 FG 위치 서비스)에 두고, 백그라운드/
        //    화면꺼짐/프로세스 종료에도 위치가 끊김없이 디스크에 쌓이는지 검증한다(순수 로깅).
        //    실패해도 네이티브가 조용히 삼키므로 라이브온에 무영향. 일반유저엔 아무 동작 없음.
        _maybeStartNativeProbe();
        // 라이브온 성공 시 친구들에게 알림 등록
        // 🛡️ 단, '복구(restoreLiveOn)' 경로에서는 친구 재알림을 보내지 않는다.
        //    삼성 등 백그라운드 kill→재시작이 반복되면 매 복구마다 친구 N명에게 라이브온
        //    알림이 중복 발송돼 스팸이 된다. 최초 수동 라이브온에서만 알린다(친구에게 보이는
        //    라이브 상태는 서버 liveOn+위치신선도로 유지되므로 재알림 생략해도 무방).
        if (!_isRestoringLiveOn) {
          _notifyFriendsLiveOn(user_id);
          // 🔔 삼성(One UI) 백그라운드 kill 대응: '제한없음' 설정 1회 안내.
          _maybeGuideSamsungBackgroundLimit();
        }

        // 🔋 위치 스트림 시작 — GPS 프로파일(ACTIVE/IDLE)은 _buildLocationSettings가 생성한다.
        //    라이브온은 항상 ACTIVE(high/2m/1s)로 시작하고, 비활강(리프트/정지) 다운시프트는
        //    핸들러가 판단해 _switchGpsProfile로 재구독한다(서버 플래그 off면 평생 ACTIVE 유지).
        _lastStreamAltitude = null; // position stream 시작 시 초기화
        _gpsProfile = 'active';
        _nonDescentSince = null;
        _lastIdleLogAt = null;
        _fgUserId = user_id;
        _fgOnError = (error) {
          _dlog('위치 스트림 에러: $error');
          _sendLiveLog(userId: _fgUserId ?? 0, requestType: 'fg_stream_error', error: error.toString());
        };
        // 핸들러를 필드에 저장해 프로파일 전환 시 그대로 재사용(동일 user_id 캡처).
        // 실제 구독(선취소 후 재할당)은 _startForegroundPositionStream가 담당 — 고아 스트림 가드 포함.
        _fgPositionHandler = (Position position) async {
            // 🛡️ liveOff 진행 중이면 새 위치 이벤트 무시 (경계 외부 확정 후 race condition 방지)
            if (_isLiveOffInProgress) {
              _dlog('⚠️ liveOff 진행 중 - 위치 이벤트 무시');
              return;
            }

            // 🛡️ 캐시된 오래된 위치 필터링 (iOS GPS 점프 방지)
            final positionAge = DateTime.now().difference(position.timestamp);
            if (positionAge.inSeconds > 10) {
              _dlog('⚠️ 캐시된 위치 무시: ${positionAge.inSeconds}초 전 위치');
              _sendLiveLog(
                userId: user_id,
                requestType: 'fg_cached_position_ignored',
                lat: position.latitude,
                lon: position.longitude,
                error: 'age: ${positionAge.inSeconds}s',
              );
              return;
            }

            // 🛡️ GPS 조작 감지 (Android isMocked)
            if (Platform.isAndroid && position.isMocked) {
              _dlog('🚨 [Mock] 포그라운드 GPS 조작 감지!');
              _handleMockLocationDetected('fg_mock_detected');
              return;
            }

            // 🚨 GPS 튐 탐지: 정확도/속도 필터링 (좌표 갱신 전에 먼저 검증)
            if (!_validatePosition(position, user_id)) {
              return; // 유효하지 않은 위치면 좌표 갱신/로그 없이 즉시 무시
            }

            // 현재 좌표, 속도, 고도 갱신 (검증 통과한 위치만)
            _latitude.value = position.latitude;
            _longitude.value = position.longitude;
            _currentSpeed = position.speed >= 0 ? position.speed : 0.0; // 음수 속도 방지
            _currentAltitude = position.altitude; // 고도 (m)

            // 🔍 위치 스트림 로그 (디버깅용 - 검증 통과한 위치만 기록)
            double? distanceFromLast;
            if (_lastValidationPosition != null) {
              distanceFromLast = Geolocator.distanceBetween(
                _lastValidationPosition!.latitude,
                _lastValidationPosition!.longitude,
                position.latitude,
                position.longitude,
              );
            }
            // 🎿 리프트/슬로프 판별 (직전 position stream 고도와 비교)
            final locationType = _determineLocationType(
              currentAltitude: position.altitude,
              lastAltitude: _lastStreamAltitude,
              speed: position.speed,
            );
            _lastStreamAltitude = position.altitude;

            // 🔋 GPS 절전(IDLE) 중엔 error_log 좌표 브레드크럼을 최소간격으로 솎는다.
            //    (복구 대상은 활강 트랙뿐 → 비활강 구간 희소화는 복구 해상도에 무영향)
            //    boundary/폴리곤/눈송이 처리는 아래에서 매 샘플 그대로 수행된다(로그만 솎음).
            if (_shouldLogBreadcrumb()) {
              _sendLiveLog(
                userId: user_id,
                requestType: 'fg_position_stream',
                lat: position.latitude,
                lon: position.longitude,
                error: Platform.isIOS ? 'iOS' : 'Android',
                speed: position.speed,
                distance: distanceFromLast,
                altitude: position.altitude,
                accuracy: position.accuracy,
                locationType: locationType,
              );
            }

            await _lock.synchronized(() async {
              bool withinBoundary = _checkPositionWithinBoundary(
                position.latitude,
                position.longitude,
                _resort_info['coordinates']['latitude'],
                _resort_info['coordinates']['longitude'],
                _resort_info['radius'],
              );

              DateTime now = DateTime.now();

              if (withinBoundary) {
                // 경계 내부 진입 시 카운터 리셋
                _outOfBoundaryCount = 0;
                _locationErrorCount = 0;
                _dlog('포그라운드 판별중');

                // 🛡️ 영역 데이터 보호: 비어있으면 재로드 (메모리 압박 대응)
                await _reloadAreaDataIfNeeded(user_id, position.latitude, position.longitude);

                // 🟦 폴리곤 라이딩(신 방식) 판별 — 자기 게이팅(write_polygon)
                _polygonRiding?.onPosition(position.latitude, position.longitude, at: position.timestamp, alt: position.altitude);
                _polygonRiding?.feedImu(position.speed >= 0 ? position.speed * 3.6 : 0);
                // 🔋 GPS 절전: 위 onPosition으로 isRiding(활강세션)이 최신화된 뒤 프로파일 판단.
                //    (서버 플래그 off면 _maybeSwitchGpsProfile 내부에서 즉시 반환 — 완전 무영향)
                _maybeSwitchGpsProfile(
                  locationType: locationType,
                  speedKmh: position.speed >= 0 ? position.speed * 3.6 : 0,
                );

                // 눈송이 수집(레거시 체크포인트/리스폰/리셋 제거). write_legacy와 무관하게 항상 스캔.
                List<Map<String, dynamic>> passPointInfos = _snowballAreas(position);

                // 병렬 처리를 위한 Future 리스트
                List<Future<void>> futures = [];

                for (var passPointInfo in passPointInfos) {
                  // 눈송이 처리
                  if (passPointInfo['type'] == 'snowball_info') {
                    if (resort_info['snowball'] == true) {
                      int setNum = passPointInfo['set_num'] ?? 0;
                      bool isGoldenSnowball = setNum >= 91;
                      final int? snowballId = passPointInfo['id'] is int
                          ? passPointInfo['id'] as int
                          : int.tryParse('${passPointInfo['id']}');
                      // 같은 좌표(snowball_id) 쿨다운: 하얀 5분/황금 당일. 쿨다운 중이면 전송 스킵.
                      final DateTime _now = DateTime.now();
                      final DateTime? _cdUntil = _snowballCooldownUntil[snowballId];
                      if (snowballId != null && (_cdUntil == null || _now.isAfter(_cdUntil))) {
                        // 먼저 선점(쿨다운 설정)해 같은 틱/중복 호출 방지. 서버가 최종 판정.
                        _snowballCooldownUntil[snowballId] = _snowballCooldownEnd(_now, isGoldenSnowball);
                        futures.add(() async {
                          try {
                            final response = await SnowballAPI().createSnowballRecord({
                              "user_id": user_id,
                              "snowball_id": snowballId,
                              "coordinates": "POINT (${position.longitude} ${position.latitude})",
                              "event_date": _snowballShopViewModel.eventDate.value,
                              "session_key": _snowballSessionKey,
                              if (_deviceId != null && _deviceId!.isNotEmpty) "device_id": _deviceId,
                            });
                            if (response.success) {
                              _snowballEarnedCount++;
                              if (isGoldenSnowball) _goldSnowballEarnedCount++;
                              _dlog('포그라운드 ${isGoldenSnowball ? "황금" : "하얀"}눈송이 수집 성공(set $setNum)');
                              _updateLiveActivity();  // 라이브액티비티 눈송이 수 갱신
                            } else {
                              // 서버 거절(쿨다운/당일제한 등)이면 쿨다운 유지해 재전송 안 함.
                              // 일시 오류 대비 20초 뒤 재시도 허용으로만 완화.
                              _dlog('포그라운드 눈송이 기록 실패: ${response.error}');
                              _snowballCooldownUntil[snowballId] =
                                  DateTime.now().add(const Duration(seconds: 20));
                            }
                          } catch (e) {
                            _dlog('포그라운드 눈송이 오류: $e');
                            _snowballCooldownUntil.remove(snowballId); // 네트워크 예외 → 다음 틱 재시도
                          }
                        }());
                      }
                    }
                  }

                }

                // 모든 API 호출 병렬 실행 (타임아웃 적용으로 데드락 방지)
                if (futures.isNotEmpty) {
                  try {
                    await Future.wait(futures).timeout(
                      _futureWaitTimeout,
                      onTimeout: () {
                        _dlog('⚠️ [FG] API 호출 타임아웃 (${_futureWaitTimeout.inSeconds}초)');
                        _sendLiveLog(
                          userId: user_id,
                          requestType: 'fg_api_timeout',
                          lat: position.latitude,
                          lon: position.longitude,
                          error: 'Future.wait timeout after ${_futureWaitTimeout.inSeconds}s',
                        );
                        return [];
                      },
                    );
                  } catch (e) {
                    _dlog('⚠️ [FG] Future.wait 오류: $e');
                    _sendLiveLog(
                      userId: user_id,
                      requestType: 'fg_future_wait_error',
                      lat: position.latitude,
                      lon: position.longitude,
                      error: e.toString(),
                    );
                  }
                }
              } else {
                // 경계 외부 debounce 로직: GPS 오차로 인한 오탐 방지
                _outOfBoundaryCount++;
                _lastOutOfBoundaryTime = DateTime.now();
                _dlog('포그라운드 경계 외부 감지 ($_outOfBoundaryCount/$_outOfBoundaryThreshold)');

                // 🔍 디버그: 경계 외부 감지 로그 (3회 미만일 때도 기록)
                final resortLat = _resort_info['coordinates']?['latitude'];
                final resortLon = _resort_info['coordinates']?['longitude'];
                final resortRadius = _resort_info['radius'];
                final distance = Geolocator.distanceBetween(
                  position.latitude, position.longitude,
                  resortLat ?? 0, resortLon ?? 0,
                );
                _sendLiveLog(
                  userId: user_id,
                  requestType: 'fg_boundary_outside_count',
                  lat: position.latitude,
                  lon: position.longitude,
                  error: 'count: $_outOfBoundaryCount/$_outOfBoundaryThreshold, dist: ${distance.toStringAsFixed(0)}m, radius: ${resortRadius}m',
                );

                // 연속 3회 이상 경계 외부일 때만 종료
                if (_outOfBoundaryCount >= _outOfBoundaryThreshold) {
                  _dlog('경계 외부 확정 - 위치 서비스 종료');
                  _sendLiveLog(userId: user_id, requestType: 'fg_out_of_boundary', lat: position.latitude, lon: position.longitude, speed: position.speed, distance: distanceFromLast);
                  _outOfBoundaryCount = 0; // 카운터 리셋
                  // 🔥 스트림 콜백 내에서 자기 subscription cancel 시 이후 코드 실행 안될 수 있음
                  // Future.microtask로 콜백 외부에서 실행하여 liveOff까지 정상 완료되도록 보장
                  Future.microtask(() async {
                    await liveOff({"user_id": user_id}, user_id);
                    await _userViewModel.updateUserModel_api(user_id);
                    _dlog('✅ [FG] 경계 외부 확정 - 라이브 종료 완료');
                  });
                }
              }
            });
          };
        await _startForegroundPositionStream();
        _dlog('포그라운드 서비스 실행 성공');
        return true; // 성공 반환
      } else {
        _dlog('라이브 서비스 불가 지역');
        _sendLiveLog(userId: user_id, requestType: 'liveOn_fail_not_in_resort', lat: _latitude.value, lon: _longitude.value);
        return false; // 실패 반환
      }
    } catch (error) {
      _dlog('포그라운드 서비스 실행 실패: $error');
      _sendLiveLog(userId: user_id, requestType: 'foreground_error', error: error.toString());
      return false; // 실패 반환
    }
  }

  // ── 🔋 GPS 절전(비활강 다운시프트) 헬퍼 ───────────────────────────────
  LocationAccuracy _idleAccuracyEnum() {
    switch (_gpsIdleAccuracy) {
      case 'low': return LocationAccuracy.low;
      case 'high': return LocationAccuracy.high;
      case 'medium':
      default: return LocationAccuracy.medium;
    }
  }

  /// 현재 프로파일에 맞는 LocationSettings. ACTIVE=기존(high/2m/1s),
  /// IDLE=리프트/정지용(정확도 한 단계↓·거리필터↑·간격↑). 플랫폼별 분기.
  LocationSettings _buildLocationSettings(String profile) {
    final bool idle = (profile == 'idle');
    final LocationAccuracy acc = idle ? _idleAccuracyEnum() : LocationAccuracy.high;
    final int df = idle ? _gpsIdleDistanceFilterM : 2;
    if (Platform.isIOS) {
      return AppleSettings(
        accuracy: acc,
        distanceFilter: df,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    } else if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: acc,
        distanceFilter: df,
        forceLocationManager: false,
        intervalDuration: Duration(seconds: idle ? _gpsIdleIntervalS : 1),
      );
    }
    return LocationSettings(accuracy: acc, distanceFilter: df);
  }

  /// 포그라운드 위치 스트림 (재)구독. 저장 핸들러 재사용 + 선취소(고아 스트림 가드).
  /// 라이브오프 중이거나 핸들러가 없으면 아무것도 하지 않는다(재구독 금지).
  Future<void> _startForegroundPositionStream() async {
    if (_fgPositionHandler == null) return;
    if (_isLiveOffInProgress) return;   // 라이브오프 레이스 → 재구독 금지(스트림 부활 방지)
    await _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
    if (_fgPositionHandler == null || _isLiveOffInProgress) return; // await 사이 재확인
    _positionStreamSubscription = Geolocator.getPositionStream(
      locationSettings: _buildLocationSettings(_gpsProfile),
    ).listen(_fgPositionHandler!, onError: _fgOnError);
    // 라이브 중 기록 끊김 위험(위치권한 강등·배터리 절약모드 ON) 감시 시작(세션당 1회 알림).
    // start()는 멱등 — 프로파일 전환 재구독에서 중복 호출돼도 안전.
    unawaited(RideGuardMonitor.instance.start());
  }

  /// 매 포그라운드 위치마다 호출 — 활강(isRiding)·위치타입·속도로 프로파일 판단.
  /// enabled=false면 즉시 반환(완전 no-op). 진입은 보수적(dwell), 복귀는 즉시.
  void _maybeSwitchGpsProfile({required String locationType, required double speedKmh}) {
    if (!_gpsDownshiftEnabled) return;
    if (_gpsResubscribing) return;
    final bool riding = (_polygonRiding?.isRiding == true);
    final now = DateTime.now();
    if (riding) {
      _nonDescentSince = null;
      if (_gpsProfile != 'active') _switchGpsProfile('active', 'riding');
      return;
    }
    // 비활강(리프트/정지/판별중)
    if (_gpsProfile == 'idle') {
      // 활강 '기미' 즉시 복귀: 슬로프 폴리곤 진입 or 유의미한 속도
      // (고도하강은 locationType=='slope' 판별에 이미 반영됨)
      if (locationType == 'slope' || speedKmh >= 8.0) {
        _switchGpsProfile('active', 'descent-hint');
      }
      return;
    }
    // ACTIVE & 비활강 → dwell 누적 후 IDLE 진입(슬로프 판별 중이면 보류·리셋)
    if (locationType == 'slope') { _nonDescentSince = null; return; }
    _nonDescentSince ??= now;
    if (now.difference(_nonDescentSince!).inSeconds >= _gpsEnterDwellS) {
      _switchGpsProfile('idle', 'lift-dwell');
    }
  }

  /// 프로파일 전환 + 재구독. 자기 콜백 안에서 불리므로 Future.microtask로
  /// 콜백 밖에서 재구독(기존 out-of-boundary liveOff 패턴과 동일 — 안전).
  void _switchGpsProfile(String profile, String reason) {
    if (_gpsProfile == profile) return;
    if (_positionStreamSubscription == null) return; // 라이브 중 아님
    _gpsProfile = profile;
    if (profile == 'idle') _lastIdleLogAt = null;
    _dlog('🔋 GPS 프로파일 전환 → $profile ($reason)');
    _sendLiveLog(userId: _fgUserId ?? 0, requestType: 'gps_profile_$profile', error: reason);
    _gpsResubscribing = true;
    Future.microtask(() async {
      try { await _startForegroundPositionStream(); }
      catch (e) { _dlog('GPS 재구독 실패: $e'); }
      finally { _gpsResubscribing = false; }
    });
  }

  /// IDLE 중엔 error_log 브레드크럼을 최소간격으로 솎음. ACTIVE면 항상 true.
  bool _shouldLogBreadcrumb() {
    if (_gpsProfile != 'idle') return true;
    final now = DateTime.now();
    if (_lastIdleLogAt == null ||
        now.difference(_lastIdleLogAt!).inSeconds >= _gpsIdleErrorlogMinIntervalS) {
      _lastIdleLogAt = now;
      return true;
    }
    return false;
  }

  /// check-wb(riding_config.gps_downshift)에서 GPS 절전 설정 반영. 없거나 꺼졌으면
  /// enabled=false(현행 유지). 파싱 실패해도 안전하게 비활성. liveOn마다 호출.
  void _applyGpsDownshiftConfig(dynamic data) {
    try {
      final cfg = ((data is Map) ? data['riding_config'] : null) as Map? ?? const {};
      final g = (cfg['gps_downshift'] as Map?) ?? const {};
      _gpsDownshiftEnabled = (g['enabled'] ?? false) == true;
      final acc = (g['idle_accuracy'] ?? 'medium').toString();
      _gpsIdleAccuracy = (acc == 'low' || acc == 'medium' || acc == 'high') ? acc : 'medium';
      _gpsIdleDistanceFilterM = (g['idle_distance_filter_m'] as num?)?.toInt() ?? 10;
      _gpsIdleIntervalS = (g['idle_interval_s'] as num?)?.toInt() ?? 5;
      _gpsIdleErrorlogMinIntervalS = (g['idle_errorlog_min_interval_s'] as num?)?.toInt() ?? 30;
      _gpsEnterDwellS = (g['enter_dwell_s'] as num?)?.toInt() ?? 75;
    } catch (_) {
      _gpsDownshiftEnabled = false;
    }
  }

  Future<void> startBackgroundLocationService({required user_id}) async {
    await bg.BackgroundGeolocation.ready(bg.Config(
      desiredAccuracy: bg.Config.DESIRED_ACCURACY_HIGH,

      // 🔥 iOS 백그라운드 안정화
      // preventSuspend: false - iOS 14+에서 30초 이상 백그라운드 태스크 유지 시 앱 강제 종료됨
      // iOS 네이티브 백그라운드 위치 모드로 안정적으로 동작
      preventSuspend: false,
      disableMotionActivityUpdates: false,   // 반드시 false (중요)
      stopOnStationary: false,

      // 🔥 Android: 포그라운드 서비스 알림 비활성화 (LiveActivityService가 대신 표시)
      // 주력 추적은 geolocator 스트림 + 네이티브 LiveActivityService(foregroundServiceType=location,
      // startForeground)이며 bg_geo는 백업용이다. bg_geo FG를 켜면 알림이 2개 뜨고,
      // 삼성 kill의 진짜 레버는 '제한없음'이지 FG서비스 추가가 아니므로 false 유지.
      foregroundService: false,
      disableStopDetection: true,            // 🆕 정지 감지 비활성화 (삼성 Doze 대응)

      // 🔥 위치 업데이트 튜닝
      distanceFilter: 3,                     // 3m 이동 시 업데이트 (백그라운드 추적, 배터리 균형)
      stationaryRadius: 25,
      elasticityMultiplier: 1.0,             // disableElasticity 쓰지 않음

      // 🔥 앱 종료 시 위치 추적 중단
      stopOnTerminate: true,
      startOnBoot: false,
      forceReloadOnBoot: false,

      // 🔥 iOS/Android 백그라운드 유지를 위한 heartbeat
      heartbeatInterval: 60,                 // 60초마다 heartbeat
      enableHeadless: false,                 // 앱 종료 시 위치 추적 중단 (iOS 미지원, 안정성 우선)

      // 🔥 위치 업데이트 속도 (삼성 Doze 정책 준수)
      locationUpdateInterval: 5000,           // 5초 (백업용, 포그라운드가 주력)
      fastestLocationUpdateInterval: 3000,    // 3초

      // 🔥 Android 배터리 최적화 안내
      backgroundPermissionRationale: PermissionRationale(
        title: "{applicationName}가 종료되거나 사용하지 않을 때 위치 접근을 허용하시겠습니까?",
        message: "라이브 기능과 랭킹 서비스를 위해 앱이 백그라운드에서도 위치를 수집해야 합니다.",
        positiveAction: '{backgroundPermissionOptionLabel}',
        negativeAction: '취소',
      ),

      showsBackgroundLocationIndicator: true,
      disableLocationAuthorizationAlert: true,
      logLevel: bg.Config.LOG_LEVEL_VERBOSE,

      // 🆕 캐시 방지: 위치 데이터를 SQLite에 저장하지 않음 (bg_heartbeat 캐시 문제 해결)
      persistMode: bg.Config.PERSIST_MODE_NONE,
    ));

    await bg.BackgroundGeolocation.start();

    // 🔥🔥 iOS 백그라운드 연속추적 강제 — 이게 핵심.
    // 플러그인은 기본적으로 자체 모션감지 state machine으로 '정지(stationary)'를 판단하면
    // 백그라운드에서 onLocation을 거의 안 쏜다(iOS). 그 결과 화면 꺼진 채 타는 활강이
    // 세션머신에 한 점도 안 들어와 통째로 유실된다(실제 사례: 호크2·스패 전구간 미기록).
    // changePace(true)는 모션감지를 무시하고 '이동 중(moving)' 상태로 고정해 라이브 내내
    // 연속으로 위치를 쏘게 한다. liveOff에서 bg_geo.stop() 시 자동 해제된다.
    try {
      await bg.BackgroundGeolocation.changePace(true);
      _dlog('📍 [BG] changePace(true) — 백그라운드 연속추적 강제 ON');
    } catch (e) {
      _dlog('📍 [BG] changePace 실패: $e');
    }

    // 🔔 라이브 중 → 네이티브 지오펜스가 '도착 푸시'를 억제하도록 라이브 플래그 ON.
    try {
      if (Get.isRegistered<AutoLiveOnService>()) {
        await AutoLiveOnService.to.setLive(true);
      }
    } catch (_) {}

    // 위치 서비스(GPS) on/off 감지
    bg.BackgroundGeolocation.onProviderChange((bg.ProviderChangeEvent event) {
      _dlog('📍 위치 제공자 상태 변경: enabled=${event.enabled}, status=${event.status}');
      if (!event.enabled) {
        _sendLiveLog(
          userId: user_id,
          requestType: 'location_provider_disabled',
          error: 'GPS/위치 서비스가 꺼졌습니다',
        );
      } else {
        _sendLiveLog(
          userId: user_id,
          requestType: 'location_provider_enabled',
        );
      }
    });

    // 백그라운드 heartbeat 이벤트 (플러그인 내장 heartbeat)
    bg.BackgroundGeolocation.onHeartbeat((bg.HeartbeatEvent event) async {
      // 캐시된 위치 사용 안함 - 항상 새 위치 요청
      try {
        final freshLocation = await bg.BackgroundGeolocation.getCurrentPosition(
          samples: 1,
          timeout: 30,
          maximumAge: 0,
          desiredAccuracy: 10,
        );
        _dlog('💓 백그라운드 Heartbeat: ${freshLocation.coords.latitude}, ${freshLocation.coords.longitude}');
        // Heartbeat는 버퍼 없이 즉시 전송
        _sendHeartbeatLogDirect(
          userId: user_id,
          requestType: 'bg_heartbeat',
          lat: freshLocation.coords.latitude,
          lon: freshLocation.coords.longitude,
        );
      } catch (e) {
        _dlog('💓 백그라운드 Heartbeat: 새 위치 획득 실패, 이벤트 무시 ($e)');
        // 새 위치 획득 실패 시 로그 전송하지 않음
      }
    });

    bg.BackgroundGeolocation.onLocation((bg.Location location) async {
      // 무한 루프 방지: getCurrentPosition 호출 중이면 스킵
      if (_isGettingBackgroundPosition) {
        return;
      }

      // 🛡️ liveOff 진행 중이면 새 위치 이벤트 무시 (경계 외부 확정 후 race condition 방지)
      if (_isLiveOffInProgress) {
        _dlog('⚠️ [백그라운드] liveOff 진행 중 - 위치 이벤트 무시');
        return;
      }

      // 디바운싱: 3초 내 중복 호출 방지 (메모리 누수 방지)
      final now = DateTime.now();
      if (_lastOnLocationTime != null &&
          now.difference(_lastOnLocationTime!).inSeconds < 3) {
        return;
      }
      _lastOnLocationTime = now;

      // 🔋 배터리 최적화: 이벤트가 이미 신선한 좌표(3초 이내)를 실어 주면 그대로 사용하고,
      // 캐시된/오래된 좌표일 때만 getCurrentPosition으로 새로 측위한다.
      // (연속추적 중엔 대부분 신선 → 중복 GPS 측위 제거, 정확도/궤적 품질은 그대로 유지)
      bg.Location freshLocation;
      final eventTs = DateTime.tryParse(location.timestamp);
      final eventAge = eventTs == null ? null : DateTime.now().difference(eventTs);
      if (eventAge != null && eventAge.inSeconds <= 3) {
        // 이벤트 좌표가 충분히 신선 → 추가 측위 없이 그대로 사용
        freshLocation = location;
      } else {
        // 좌표가 없거나(파싱 실패) 오래됨 → 캐시 대신 새 위치 요청
        _isGettingBackgroundPosition = true;
        try {
          freshLocation = await bg.BackgroundGeolocation.getCurrentPosition(
            samples: 1,
            timeout: 30,
            maximumAge: 0,
            desiredAccuracy: 10,
          );
        } catch (e) {
          _dlog('📍 onLocation: 새 위치 획득 실패, 이벤트 무시 ($e)');
          _isGettingBackgroundPosition = false;
          return;
        }
        _isGettingBackgroundPosition = false;
      }

      // 🛡️ GPS 조작 감지 (Android mock)
      if (Platform.isAndroid && (location.mock == true || freshLocation.mock == true)) {
        _dlog('🚨 [Mock] 백그라운드 GPS 조작 감지!');
        _handleMockLocationDetected('bg_mock_detected');
        return;
      }

      // 🛡️ 캐시된 오래된 위치 필터링 (iOS GPS 점프 방지)
      // 타임스탬프 파싱 실패해도(비정형) 세션 피드가 끊기지 않도록 안전 파싱 — 실패 시
      // 신선도 검사만 건너뛰고 좌표는 그대로 세션머신으로 흘려보낸다.
      final locationTimestamp = DateTime.tryParse(freshLocation.timestamp);
      final positionAge = locationTimestamp == null
          ? Duration.zero
          : DateTime.now().difference(locationTimestamp);
      if (positionAge.inSeconds > 10) {
        _dlog('⚠️ [백그라운드] 캐시된 위치 무시: ${positionAge.inSeconds}초 전 위치');
        _sendLiveLog(
          userId: user_id,
          requestType: 'bg_cached_position_ignored',
          lat: freshLocation.coords.latitude,
          lon: freshLocation.coords.longitude,
          error: 'age: ${positionAge.inSeconds}s',
        );
        return;
      }

      double latitude = freshLocation.coords.latitude;
      double longitude = freshLocation.coords.longitude;

      // 🛡️ 포그라운드일 때는 _latitude/_longitude 업데이트 건너뛰기
      // (포그라운드 스트림과 충돌 방지 - heartbeat 위치 튐 현상 해결)
      if (!_isAppInForeground) {
        _latitude.value = latitude;
        _longitude.value = longitude;
      }

      Position position = Position(
        latitude: latitude,
        longitude: longitude,
        accuracy: freshLocation.coords.accuracy,
        altitude: freshLocation.coords.altitude,
        heading: freshLocation.coords.heading,
        speed: freshLocation.coords.speed,
        speedAccuracy: freshLocation.coords.speedAccuracy,
        timestamp: locationTimestamp ?? DateTime.now(),
        altitudeAccuracy: 0,
        headingAccuracy: 0,
      );

      // 🚨 GPS 튐 탐지: 정확도/속도 필터링
      if (!_validatePosition(position, user_id)) {
        return; // 유효하지 않은 위치면 처리 안함
      }

      // 이전 위치와의 거리 계산
      double? distanceFromLast;
      if (_lastValidationPosition != null) {
        distanceFromLast = Geolocator.distanceBetween(
          _lastValidationPosition!.latitude,
          _lastValidationPosition!.longitude,
          position.latitude,
          position.longitude,
        );
      }

      await _lock.synchronized(() async {
        bool withinBoundary = _checkPositionWithinBoundary(
            position.latitude,
            position.longitude,
            _resort_info['coordinates']['latitude'],
            _resort_info['coordinates']['longitude'],
            _resort_info['radius']
        );

        // 🔍 진단 로그: withinBoundary 결과
        if (!withinBoundary) {
          _sendLiveLog(
            userId: user_id,
            requestType: 'bg_outside_boundary',
            lat: latitude,
            lon: longitude,
            speed: position.speed,
            distance: distanceFromLast,
          );
        }

        if (withinBoundary) {
          // 경계 내부 진입 시 카운터 리셋
          _outOfBoundaryCount = 0;
          _locationErrorCount = 0;
          _dlog('백그라운드 판별중');

          // 🛡️ 영역 데이터 보호: 비어있으면 재로드 (메모리 압박 대응)
          await _reloadAreaDataIfNeeded(user_id, position.latitude, position.longitude);

          // 🟦 폴리곤 라이딩(신 방식) 판별 — 자기 게이팅(write_polygon)
          _polygonRiding?.onPosition(position.latitude, position.longitude, at: position.timestamp, alt: position.altitude);
                _polygonRiding?.feedImu(position.speed >= 0 ? position.speed * 3.6 : 0);

          // 눈송이 수집(레거시 체크포인트/리스폰/리셋 제거). write_legacy와 무관하게 항상 스캔.
          List<Map<String, dynamic>> passPointInfos = _snowballAreas(position);

          // 병렬 처리를 위한 Future 리스트
          List<Future<void>> futures = [];

          for (var passPointInfo in passPointInfos) {
            // 눈송이 처리
            if (passPointInfo['type'] == 'snowball_info') {
              if (resort_info['snowball'] == true) {
                int setNum = passPointInfo['set_num'] ?? 0;
                bool isGoldenSnowball = setNum >= 91;
                final int? snowballId = passPointInfo['id'] is int
                    ? passPointInfo['id'] as int
                    : int.tryParse('${passPointInfo['id']}');
                // 같은 좌표(snowball_id) 쿨다운: 하얀 5분/황금 당일.
                final DateTime _now = DateTime.now();
                final DateTime? _cdUntil = _snowballCooldownUntil[snowballId];
                if (snowballId != null && (_cdUntil == null || _now.isAfter(_cdUntil))) {
                  _snowballCooldownUntil[snowballId] = _snowballCooldownEnd(_now, isGoldenSnowball);
                  futures.add(() async {
                    try {
                      final response = await SnowballAPI().createSnowballRecord({
                        "user_id": user_id,
                        "snowball_id": snowballId,
                        "coordinates": "POINT (${position.longitude} ${position.latitude})",
                        "event_date": _snowballShopViewModel.eventDate.value,
                        "session_key": _snowballSessionKey,
                        if (_deviceId != null && _deviceId!.isNotEmpty) "device_id": _deviceId,
                      });
                      if (response.success) {
                        _snowballEarnedCount++;
                        if (isGoldenSnowball) _goldSnowballEarnedCount++;
                        _dlog('백그라운드 ${isGoldenSnowball ? "황금" : "하얀"}눈송이 수집 성공(set $setNum)');
                        _updateLiveActivity();  // 라이브액티비티 눈송이 수 갱신
                      } else {
                        _dlog('백그라운드 눈송이 기록 실패: ${response.error}');
                        _snowballCooldownUntil[snowballId] =
                            DateTime.now().add(const Duration(seconds: 20));
                      }
                    } catch (e) {
                      _dlog('백그라운드 눈송이 오류: $e');
                      _snowballCooldownUntil.remove(snowballId);
                    }
                  }());
                }
              }
            }

          }

          // 모든 API 호출 병렬 실행 (타임아웃 적용으로 데드락 방지)
          if (futures.isNotEmpty) {
            try {
              await Future.wait(futures).timeout(
                _futureWaitTimeout,
                onTimeout: () {
                  _dlog('⚠️ [BG] API 호출 타임아웃 (${_futureWaitTimeout.inSeconds}초)');
                  _sendLiveLog(
                    userId: user_id,
                    requestType: 'bg_api_timeout',
                    lat: position.latitude,
                    lon: position.longitude,
                    error: 'Future.wait timeout after ${_futureWaitTimeout.inSeconds}s',
                  );
                  return [];
                },
              );
            } catch (e) {
              _dlog('⚠️ [BG] Future.wait 오류: $e');
              _sendLiveLog(
                userId: user_id,
                requestType: 'bg_future_wait_error',
                lat: position.latitude,
                lon: position.longitude,
                error: e.toString(),
              );
            }
          }

        } else {
          // 경계 외부 debounce 로직: GPS 오차로 인한 오탐 방지
          _outOfBoundaryCount++;
          _lastOutOfBoundaryTime = DateTime.now();
          _dlog('백그라운드 경계 외부 감지 ($_outOfBoundaryCount/$_outOfBoundaryThreshold)');

          // 연속 3회 이상 경계 외부일 때만 종료
          if (_outOfBoundaryCount >= _outOfBoundaryThreshold) {
            _dlog('경계 외부 확정 - 위치 서비스 종료');
            _sendLiveLog(userId: user_id, requestType: 'bg_out_of_boundary', lat: position.latitude, lon: position.longitude, speed: position.speed, distance: distanceFromLast);
            _outOfBoundaryCount = 0; // 카운터 리셋
            // 🔥 스트림 콜백 내에서 자기 리스너 제거 시 이후 코드 실행 안될 수 있음
            // Future.microtask로 콜백 외부에서 실행하여 liveOff까지 정상 완료되도록 보장
            Future.microtask(() async {
              await liveOff({"user_id": user_id}, user_id);
              await _userViewModel.updateUserModel_api(user_id);
              _dlog('✅ [BG] 경계 외부 확정 - 라이브 종료 완료');
            });
          }
        }
      });

    }, (bg.LocationError error) async {
      // 위치 에러 발생 시 복구 로직
      _locationErrorCount++;
      _dlog('[onLocation] ERROR ($_locationErrorCount/$_maxLocationErrorRetry): $error');
      _sendLiveLog(userId: user_id, requestType: 'bg_location_error', error: error.toString());

      // 최대 재시도 횟수 초과 시 서비스 재시작 시도
      if (_locationErrorCount >= _maxLocationErrorRetry && !_isRestartingService) {
        _isRestartingService = true;
        _dlog('위치 에러 최대 횟수 도달 - 서비스 재시작 시도');

        try {
          await bg.BackgroundGeolocation.stop();
          await Future.delayed(const Duration(seconds: 2));
          await bg.BackgroundGeolocation.start();
          _locationErrorCount = 0;
          _dlog('백그라운드 위치 서비스 재시작 성공');
        } catch (e) {
          _dlog('백그라운드 위치 서비스 재시작 실패: $e');
          // 재시작 실패 시 서비스 완전 정리 (메모리 누수 및 비정상 상태 방지)
          try {
            await stopBackgroundLocationService();
            await stopForegroundLocationService();
            _locationErrorCount = 0;
            _dlog('위치 서비스 정리 완료 - 앱 재시작 필요');
          } catch (cleanupError) {
            _dlog('위치 서비스 정리 실패: $cleanupError');
          }
        } finally {
          _isRestartingService = false;
        }
      }
    });
  }

  Future<void> stopForegroundLocationService() async {
    unawaited(RideGuardMonitor.instance.stop()); // 라이브오프 → 기록끊김 감시 종료
    await _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
    _lastStreamAltitude = null;
    // 🔋 GPS 절전 상태/핸들러 정리 — 큐에 남은 재구독 microtask가 스트림을 되살리지 못하게
    //    핸들러를 비운다(_startForegroundPositionStream가 즉시 no-op). 다음 라이브온서 재설정.
    _fgPositionHandler = null;
    _fgOnError = null;
    _fgUserId = null;
    _gpsProfile = 'active';
    _nonDescentSince = null;
    _lastIdleLogAt = null;
    _dlog('stopForegroundLocationService 완료');
  }

  Future<void> stopBackgroundLocationService() async {
    // 자동 라이브온(도착 푸시)은 네이티브 지오펜스(iOS CLLocationManager / Android
    // GeofencingClient)로 **bg_geo와 완전히 독립**으로 동작한다. bg_geo는 이제 '수동 라이딩
    // 추적' 전용이므로, 라이브오프 때는 **항상 bg_geo.stop()으로 완전히 끈다**.
    //   ⚠️ 과거: 자동 라이브온이 bg_geo 지오펜스를 공유하던 시절, 무장돼 있으면 stop()을
    //   생략하고 모드만 전환했다. 그 잔재가 남아 '도착 알림 ON'이면 라이브오프 때 stop을
    //   건너뛰어 bg_geo가 백그라운드에서 계속 돌고 → iOS 파란 화살표가 꺼지지 않았다.
    //   네이티브 지오펜스는 bg_geo.stop()과 무관하게 OS에 그대로 등록돼 있으므로 안전하다.
    try {
      if (Get.isRegistered<AutoLiveOnService>()) {
        // 라이브 종료 → 네이티브 지오펜스가 다시 도착 푸시를 주도록 라이브 플래그 내리고
        // (필요 시) 지오펜스 재등록까지 보장.
        await AutoLiveOnService.to.reArmGeofencesAfterLiveStop();
      }
    } catch (_) {}

    bg.BackgroundGeolocation.removeListeners(); // 라이딩 onLocation/onProviderChange 해제
    await bg.BackgroundGeolocation.stop();      // 수동 라이딩 추적 완전 종료(파란 화살표 OFF)

    // iOS: 라이브 추적 config의 showsBackgroundLocationIndicator=true가 bg_geo 싱글톤에
    //      잔존하지 않도록 표시 플래그를 꺼둔다(안전망).
    if (Platform.isIOS) {
      try {
        await bg.BackgroundGeolocation.setConfig(bg.Config(
          showsBackgroundLocationIndicator: false,
          geofenceModeHighAccuracy: false,
        ));
      } catch (_) {}
    }
    _dlog('stopBackgroundLocationService 완료');
  }

  bool _checkPositionWithinBoundary(lat, lon, lat_resort_info, lon_resort_info, radius) {
    // ① 경계 폴리곤이 있으면 point-in-polygon 우선(자동 라이브온 진입판정과 동일 기준).
    //    지오펜스 반경(작은 입구 원)과 무관하게, 스키장 전체 폴리곤을 벗어나야만 '밖'으로 본다.
    try {
      final b = _resort_info['boundary'];
      if (b is Map && b['coordinates'] is List && (b['coordinates'] as List).isNotEmpty) {
        final ringRaw = (b['coordinates'] as List)[0];
        if (ringRaw is List && ringRaw.length >= 3) {
          final ring = ringRaw
              .map<List<double>>((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
              .toList();
          final inside = pointInPolygonRing(
              (lat as num).toDouble(), (lon as num).toDouble(), ring);
          if (!inside) {
            _dlog('📍 [경계체크-폴리곤] 폴리곤 밖! count=$_outOfBoundaryCount');
          }
          return inside;
        }
      }
    } catch (e) {
      _dlog('⚠️ [경계체크-폴리곤] 판정 실패, 반경으로 폴백: $e');
    }

    // ② 폴리곤이 없으면 기존 리조트 반경(원)으로 판정(하위호환).
    if (lat_resort_info == null || lon_resort_info == null || radius == null) {
      _dlog('⚠️ [경계체크] 리조트 정보 누락! lat_resort=$lat_resort_info, lon_resort=$lon_resort_info, radius=$radius');
      return true; // 데이터 없으면 일단 경계 내부로 처리
    }

    double distanceInMeters = Geolocator.distanceBetween(lat, lon, lat_resort_info, lon_resort_info);
    bool isWithin = distanceInMeters <= radius;

    // 🔍 디버그: 경계 밖일 때만 로그 (경계 내부는 정상이므로 로그 안 찍음)
    if (!isWithin) {
      _dlog('📍 [경계체크] 경계 밖! distance=${distanceInMeters.toStringAsFixed(0)}m, radius=${radius}m, count=$_outOfBoundaryCount');
    }

    return isWithin;
  }

  /// 눈송이 수집 영역 스캔(레거시 체크포인트/리스폰/리셋 제거 후 눈송이 전용).
  /// 현재 위치가 활성 눈송이 반경에 드는 것만 반환한다. write_legacy와 무관.
  List<Map<String, dynamic>> _snowballAreas(Position position) {
    // 🔀 [HL-5 듀얼] 네이티브 단독기록 모드면 눈송이 수집도 네이티브가 한다 → Dart 스캔 중단
    //    (서버 쿨다운이 이중지급을 막지만, 소스단에서 끊어 불필요한 요청·혼선 방지).
    final bool _nativeSole = (_polygonRiding?.nativeRecorder ?? false) &&
        !(_polygonRiding?.dartParallel ?? false);
    if (_nativeSole) return const [];
    final List<Map<String, dynamic>> hits = [];
    for (var sb in _snowball_info) {
      final coords = sb['coordinates'];
      final radius = sb['radius'];
      if (coords == null || radius == null) continue;
      if (_isWithinRadius(position, coords, (radius as num).toDouble())) {
        hits.add({'type': 'snowball_info', 'id': sb['snowball_id'], 'set_num': sb['set_num']});
      }
    }
    return hits;
  }


  bool _isWithinRadius(Position position, String coordinatesStr, double radius) {
    // 좌표 문자열("...POINT (lng lat)")을 위경도로 변환. 서버가 빈/비정형 좌표를
    // 내려줘도 매 GPS틱마다 예외가 터지지 않도록 전부 안전 파싱(실패 시 false).
    try {
      final idx = coordinatesStr.indexOf('POINT (');
      if (idx < 0) return false;
      final inner = coordinatesStr.substring(idx + 7).replaceAll(')', '').trim();
      final parts = inner.split(RegExp(r'\s+'));
      if (parts.length < 2) return false;
      final double? longitude = double.tryParse(parts[0]);
      final double? latitude = double.tryParse(parts[1]);
      if (longitude == null || latitude == null) return false;

      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        latitude,
        longitude,
      );
      return distance <= radius;
    } catch (_) {
      return false;
    }
  }

  /// 영역 데이터가 비어있으면 재로드 (메모리 압박 대응)
  /// 반환값: true = 데이터 정상, false = 재로드 실패
  Future<bool> _reloadAreaDataIfNeeded(int userId, double lat, double lon) async {
    // 폴리곤 슬로프가 로드되어 있으면 바로 통과
    if ((_polygonRiding?.slopeCount ?? 0) > 0) return true;

    // 이미 재로드 중이면 스킵
    if (_isReloadingAreaData) {
      _dlog('⏳ [AreaData] 이미 재로드 중, 스킵');
      return false;
    }

    // 30초 내 재로드 시도한 적 있으면 스킵 (과도한 API 호출 방지)
    if (_lastAreaDataReload != null &&
        DateTime.now().difference(_lastAreaDataReload!).inSeconds < 30) {
      _dlog('⏳ [AreaData] 30초 내 재로드 시도함, 스킵');
      return false;
    }

    _dlog('⚠️ [AreaData] 영역 데이터 비어있음, 재로드 시도');
    _isReloadingAreaData = true;
    _lastAreaDataReload = DateTime.now();

    try {
      // check_wb API 호출하여 영역 데이터 재로드
      final response = await RankingAPI().check_wb({
        "user_id": userId,
        "coordinates": "POINT ($lon $lat)"
      }).timeout(_apiTimeout);

      if (response.success) {
        final rawSnowball = response.data['snowball_info'];
        _snowball_info.value = (rawSnowball is List)
            ? List<Map<String, dynamic>>.from(rawSnowball)
            : <Map<String, dynamic>>[];

        // 🟦 폴리곤 라이딩 재초기화 (영역 데이터 재로드 시)
        _configurePolygonRiding(userId, response.data);

        final slopeCount = _polygonRiding?.slopeCount ?? 0;
        _dlog('✅ [AreaData] 재로드 성공: slope=$slopeCount');
        _sendLiveLog(
          userId: userId,
          requestType: 'area_data_reloaded',
          lat: lat,
          lon: lon,
          error: 'slope: $slopeCount',
        );
        return true;
      } else {
        _dlog('❌ [AreaData] 재로드 실패: ${response.error}');
        _sendLiveLog(
          userId: userId,
          requestType: 'area_data_reload_failed',
          lat: lat,
          lon: lon,
          error: response.error.toString(),
        );
        return false;
      }
    } catch (e) {
      _dlog('❌ [AreaData] 재로드 오류: $e');
      _sendLiveLog(
        userId: userId,
        requestType: 'area_data_reload_error',
        lat: lat,
        lon: lon,
        error: e.toString(),
      );
      return false;
    } finally {
      _isReloadingAreaData = false;
    }
  }

  /// 🛡️ GPS 조작(Mock Location) 감지 시 처리 (로그 전송 + liveOff)
  Future<void> _handleMockLocationDetected(String requestType) async {
    if (_isMockDetectedLiveOffTriggered) {
      _dlog('⚠️ [Mock] 이미 처리 중, 중복 호출 무시');
      return;
    }
    _isMockDetectedLiveOffTriggered = true;

    final userId = _currentLiveUserId;
    if (userId == null) return;

    _dlog('🚨 [Mock] GPS 조작 감지! type=$requestType, userId=$userId');

    // 즉시 로그 전송 (버퍼 없이 직접 호출)
    try {
      await _rankingAPI.createErrorLog({
        'user_id': userId,
        'coordinates': 'POINT(${_longitude.value} ${_latitude.value})',
        'request_type': requestType,
        'error': 'Mock location detected - live off triggered',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      _dlog('❌ [Mock] 즉시 로그 전송 실패: $e');
    }

    // 버퍼 로그도 추가 + 플러시
    _sendLiveLog(
      userId: userId,
      requestType: requestType,
      lat: _latitude.value,
      lon: _longitude.value,
      error: 'Mock location detected - live off triggered',
    );
    _flushLogBuffer();

    // 사용자에게 왜 라이브가 꺼졌는지 안내(조용히 종료되지 않게).
    try {
      Get.snackbar(
        'GPS 조작 감지',
        '가상 위치(Mock)가 감지되어 라이브가 종료되었어요.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (_) {
      // 백그라운드 등 오버레이가 없을 때는 무시한다.
    }

    // liveOff 호출 (요약 다이얼로그 미표시)
    await liveOff({"user_id": userId}, userId, showSummary: false);
  }

  /// 🛡️ Android 개발자옵션 설정 화면 열기 (MethodChannel)
  Future<void> openDeveloperOptions() async {
    if (!Platform.isAndroid) return;
    try {
      const channel = MethodChannel('detect_battery_saver');
      await channel.invokeMethod('openDeveloperOptions');
    } catch (e) {
      _dlog('⚠️ [Mock] 개발자옵션 열기 오류: $e');
    }
  }

  /// GPS 튐 탐지 (스키/보드용)
  /// 반환값: true = 유효한 위치, false = 무시해야 할 위치
  bool _validatePosition(Position newPosition, int userId) {
    // 1️⃣ 정확도 필터링 (GPS 신호 약하면 무시)
    if (newPosition.accuracy > 50) {
      _dlog('⚠️ [GPS] 정확도 낮음 무시: ${newPosition.accuracy.toStringAsFixed(0)}m');
      _sendLiveLog(
        userId: userId,
        requestType: 'gps_low_accuracy_ignored',
        error: 'accuracy: ${newPosition.accuracy.toStringAsFixed(0)}m',
        lat: newPosition.latitude,
        lon: newPosition.longitude,
      );
      return false;
    }

    // 2️⃣ position.speed 필터링 (GPS가 보고한 순간 속도가 비현실적이면 무시)
    final reportedSpeedKmh = newPosition.speed * 3.6;
    if (newPosition.speed > 0 && reportedSpeedKmh > 120) {
      _dlog('🚨 [GPS] position.speed 비정상 무시: ${reportedSpeedKmh.toStringAsFixed(1)}km/h');
      _sendLiveLog(
        userId: userId,
        requestType: 'gps_reported_speed_ignored',
        error: 'position.speed: ${reportedSpeedKmh.toStringAsFixed(1)}km/h (${newPosition.speed.toStringAsFixed(1)}m/s)',
        lat: newPosition.latitude,
        lon: newPosition.longitude,
      );
      return false;
    }

    // 3️⃣ 거리/시간 기반 속도 필터링 (비현실적 이동 감지)
    if (_lastValidationPosition != null && _lastValidationTime != null) {
      final distance = Geolocator.distanceBetween(
        _lastValidationPosition!.latitude, _lastValidationPosition!.longitude,
        newPosition.latitude, newPosition.longitude,
      );
      final timeDiff = DateTime.now().difference(_lastValidationTime!).inMilliseconds / 1000.0;

      if (timeDiff > 0.5 && timeDiff < 30) { // 0.5초 이상일 때만 (너무 짧은 간격 제외)
        final speedMps = distance / timeDiff;
        final speedKmh = speedMps * 3.6;

        // 🚨 비현실적 속도: 120km/h 초과 시 무시 (스키 최고속도 ~120km/h)
        if (speedKmh > 120) {
          _dlog('🚨 [GPS] 비현실적 속도 무시: ${speedKmh.toStringAsFixed(1)}km/h, dist=${distance.toStringAsFixed(0)}m');
          _sendLiveLog(
            userId: userId,
            requestType: 'gps_high_speed_ignored',
            error: 'speed: ${speedKmh.toStringAsFixed(1)}km/h, dist: ${distance.toStringAsFixed(0)}m, time: ${timeDiff.toStringAsFixed(1)}s',
            lat: newPosition.latitude,
            lon: newPosition.longitude,
          );
          return false;
        }

        // 3️⃣ 가속도 필터링 (급격한 속도 변화 감지)
        if (_lastValidatedSpeed != null) {
          final currentSpeedKmh = newPosition.speed * 3.6;
          final lastSpeedKmh = _lastValidatedSpeed! * 3.6;
          final accelerationKmhPerSec = (currentSpeedKmh - lastSpeedKmh).abs() / timeDiff;

          // 🚨 비현실적 가속도: 20km/h/s 초과 시 속도를 0으로 (스키 최대 가속 ~15-18km/h/s)
          if (accelerationKmhPerSec > 20) {
            _dlog('🚨 [GPS] 비현실적 가속도 감지: ${accelerationKmhPerSec.toStringAsFixed(1)}km/h/s, speed=${currentSpeedKmh.toStringAsFixed(1)}km/h → 0');
            _sendLiveLog(
              userId: userId,
              requestType: 'gps_high_acceleration_reset',
              error: 'accel: ${accelerationKmhPerSec.toStringAsFixed(1)}km/h/s, speed: ${currentSpeedKmh.toStringAsFixed(1)}→0km/h, time: ${timeDiff.toStringAsFixed(1)}s',
              lat: newPosition.latitude,
              lon: newPosition.longitude,
            );
            _currentSpeed = 0.0; // 속도를 0으로 리셋
            _lastValidatedSpeed = 0.0; // 이전 속도도 리셋
            _lastValidationPosition = newPosition;
            _lastValidationTime = DateTime.now();
            return true; // 위치는 유효, 속도만 0으로
          }
        }
      }
    }

    _lastValidationPosition = newPosition;
    _lastValidationTime = DateTime.now();
    _lastValidatedSpeed = newPosition.speed >= 0 ? newPosition.speed : 0.0;
    return true;
  }

  /// 🟦 폴리곤 라이딩 컨트롤러 생성/초기화 (check-wb 응답의 slope_info_2627 + riding_config).
  /// write_polygon 플래그로 자기 게이팅. 실패해도 기존 로직 무영향(예외 삼킴).
  void _configurePolygonRiding(dynamic userId, Map<String, dynamic> data) {
    try {
      final uid = userId is int ? userId : int.tryParse('$userId');
      if (uid == null) return;
      _polygonRiding ??= PolygonRidingController(uid)
        // 세션판별 로그는 release 포함 '모든 빌드'에서 업로드 라이딩로그에 담기도록 무조건 print.
        // (print → main()의 Zone 후킹 → RideLogRecorder 기록. _dlog는 kDebugMode 전용이라
        //  실유저 로그에 세션시작/종료/커밋/게이트탈락/진입재앵커가 하나도 안 남던 문제를 해소.)
        ..onLog = ((m) {
          // ignore: avoid_print
          print('[POLY] $m');
        })
        // 폴리곤(신 방식) 에러 → 서버 에러로그 + 기기 로그 업로드(어드민 에러 리스트에 적재).
        ..onError = ((rt, msg) => _sendLiveLog(
              userId: uid,
              requestType: rt,
              error: msg,
              lat: _latitude.value,
              lon: _longitude.value,
            ))
        ..onCommitted = ((ev, resp) {
          // 폴리곤 커밋 결과를 세션(현재) 라이딩 횟수·라이브 액티비티에 반영.
          // (레거시 respawn 핸들러와 동일 계약: inserted_count / latest_slope_fullname)
          try {
            final inserted = int.tryParse('${resp?['inserted_count'] ?? 0}') ?? 0;
            if (inserted > 0) {
              _sessionRideCount += inserted;
              _lastRideAt = DateTime.now();
            }
            final name = resp?['latest_slope_fullname'] as String?;
            if (name != null && name.isNotEmpty) _lastSlopeName = name;
            _dlog('[POLY] 커밋 ${ev.name} → inserted=$inserted, session=$_sessionRideCount');
            // 서버가 세션을 올렸는데 하나도 저장 안 됐으면(=거부/중복/글리치) 사유를 로그에 명시.
            // (라이브 중 커밋거부가 기기 로그에 반드시 남도록 — 좌표 없이 사유만 기록)
            if (inserted == 0) {
              final reason = resp?['rejected_reason'] ?? resp?['message'] ?? '알수없음';
              _dlog('[POLY] ⚠️ 커밋됐으나 저장 0건(거부/중복/글리치) — 사유: $reason / resp=$resp');
            }
            // 🎯 커밋 응답의 today_ride_count(서버 확정값)를 즉시 LA에 반영(기록기 무관 단일 진실원).
            _applyServerTodayCount(resp);
            // 서버 dailyTotalCount 갱신 후 라이브 액티비티 반영(백그라운드 가드는 _updateLiveActivity 내부)
            fetchResortHome(uid).then((_) => _updateLiveActivity());
          } catch (e) {
            _dlog('[POLY] onCommitted 처리 실패: $e');
          }
        });
      _polygonRiding!.configureFromCheckWb(data);
    } catch (e) {
      _dlog('[POLY] configure 실패: $e');
      // 폴리곤 초기화 실패도 서버 로그 + 기기 로그 업로드로 남긴다(신 방식 디버깅).
      final uid = userId is int ? userId : int.tryParse('$userId');
      if (uid != null) {
        _sendLiveLog(
          userId: uid,
          requestType: 'poly_config_error',
          error: 'configureFromCheckWb exception: $e',
          lat: _latitude.value,
          lon: _longitude.value,
        );
      }
    }
  }

  Future<void> liveOff(Map<String, dynamic> body, user_id, {bool showSummary = true, bool manualByUser = false}) async {
    // 🔥 중복 실행 방지
    if (_isLiveOffInProgress) {
      _dlog('⚠️ liveOff 이미 진행 중, 중복 호출 무시');
      return;
    }
    _isLiveOffInProgress = true;
    ImageCacheTuner.exitRide(); // 🧠 라이딩 종료 → 이미지 캐시 상한 평소값(20MB)으로 복원

    // 🟣 사용자가 '직접' 라이브를 끈 경우: 자동 라이브온이 현재 스키장을 벗어났다
    //    재진입하기 전까지 자동 재점화되지 않도록 억제한다(경계 근처 GPS 깜빡임/재등록 ENTER 방어).
    //    경계 이탈 자동오프(manualByUser=false)에는 적용하지 않는다.
    if (manualByUser) {
      try {
        if (Get.isRegistered<AutoLiveOnService>()) {
          await AutoLiveOnService.to.suppressAfterManualOff();
        }
      } catch (_) {}
    }

    // 🟦 폴리곤 라이딩: 라이브오프 시 남은 세션 정산 → commit-ride 전송
    try {
      _polygonRiding?.flush();
      _polygonRiding?.stopImu();   // 🎿 자이로 턴 검출 종료(라이브오프)
    } catch (_) {}

    try {
      isLoading(true);

      // 🔥 API 호출 전에 위치 서비스 먼저 종료 (API 실패해도 위치 추적은 반드시 중단)
      await Future.wait([
        stopBackgroundLocationService(),
        stopForegroundLocationService(),
      ]);
      _dlog('🛑 위치 추적 서비스 종료 완료');

      // 🟣 기록 소유권 해제(핸드오프 상태머신). 위치 추적이 멈췄으므로 API 성공/실패와 무관하게 내려놓는다.
      await AutoRideOwnership.release();

      final ApiResponse response_off = await RankingAPI().liveOff(body);

      if (response_off.success) {
        // 🔥 로그 전송 (비동기, await 안함)
        _sendLiveLog(userId: user_id, requestType: 'liveOff_success', lat: _latitude.value, lon: _longitude.value);

        // ✅ 동기 작업들 (빠름)
        _stopHeartbeatTimer();
        _currentLiveUserId = null;
        _stopLogFlushTimer();
        _errorLogSubscription?.cancel();
        _errorLogSubscription = null;
        _isLoggingOn = false;
        _stopLiveFriendsWorker();

        // ✅ 세션 변수 초기화
        _sessionRideCount = 0;
        _serverTodayRideCount = null;        // 라이브오프 → 서버-진실 카운트/베이스라인 리셋
        _sessionBaselineTodayCount = null;
        _lastSlopeName = '';
        _lastRideAt = null;
        _snowballCooldownUntil.clear(); _snowballEarnedCount = 0; _goldSnowballEarnedCount = 0;
        _snowballSessionKey = null;
        _previousValidPosition = null;
        _outOfBoundaryCount = 0;
        _lastOutOfBoundaryTime = null;
        _isMockDetectedLiveOffTriggered = false; // 🛡️ GPS 조작 감지 플래그 초기화
        _isLiveOffInProgress = false; // 🛡️ liveOff 진행 플래그 초기화

        // ✅ 라이브 액티비티 알림 종료 (await 필수 - 알림이 사라진 후 다이얼로그 표시)
        await _endLiveActivity('liveOff()');

        // 🔥 여기서 로딩 다이얼로그 먼저 닫기 (빠른 응답)
        isLoading(false);
        _dlog('liveOff 완료');

        // 🔥 비필수 작업들은 백그라운드에서 처리 (다이얼로그와 병렬 실행)
        _performPostLiveOffTasks(user_id);

        // ✅ 라이브오프 요약 다이얼로그 표시 (showSummary가 true이고 라이딩 횟수가 1회 이상일 때만)
        if (showSummary) {
          try {
            final summary = LiveOffSummaryModel.fromJson(response_off.data);
            if (summary.totalSlopeCount > 0) {
              await showLiveOffSummaryDialog(summary);
            }
          } catch (e) {
            _dlog('❌ 라이브오프 요약 다이얼로그 오류: $e');
          }

          // ⭐ 인앱 평점/피드백(2단계) — 유저가 직접 라이브오프한 경우에만, 요약 닫은 뒤.
          // 띄울지 여부(가입14일↑·세션3회↑·쿨다운·중복)는 서버가 판정한다. 실패해도 조용히 무시.
          try {
            final int? uid = user_id is int ? user_id : int.tryParse('$user_id');
            if (uid != null) {
              final ver = await getCurrentAppVersion();
              await maybeShowReviewAfterSession(userId: uid, appVersion: ver);
            }
          } catch (e) {
            _dlog('리뷰 요청 처리 생략: $e');
          }
        }

        return;
      } else {
        // API 실패해도 정리 작업 수행
        _stopHeartbeatTimer();
        _currentLiveUserId = null;
        _stopLogFlushTimer();
        _stopLiveFriendsWorker();
        _isMockDetectedLiveOffTriggered = false; // 🛡️ GPS 조작 감지 플래그 초기화
        await _endLiveActivity('liveOff() - API failed');
        CustomFullScreenDialog.cancelDialog();
        _dlog('⚠️ liveOff API 실패, 위치 서비스는 종료됨');
        _dlog('⚠️ liveOff API 실패 상세: success=${response_off.success}, error=${response_off.error}, statusCode=${response_off.statusCode}, data=${response_off.data}');
      }
      isLoading(false);
    } finally {
      // 🔥 liveOff 완료 후 플래그 리셋 (성공/실패 모두)
      _isLiveOffInProgress = false;
      // 🔼 세션 종료 시 error_log 버퍼를 마지막으로 1회 flush.
      //    (세션 기록 자체는 commit-ride payload로 완전하지만, '커밋 유실 세션' 백필 안전망의
      //     마지막 최대 60초 raw 손실을 막아 안전망을 완결한다. 네트워크 실패해도 버퍼는 보존됨.)
      try { await _flushLogBuffer(); } catch (_) {}
      // [임시] 사용자 종료(showSummary=true)일 때만 로그 파일 마감 + 공유 안내.
      // 내부 재시작/백그라운드 자동종료(showSummary=false)는 세션 유지.
      if (showSummary) {
        await RideLogRecorder.instance.stop();
      }
    }
  }

  /// liveOff 후 백그라운드 정리 작업 (사용자 대기 불필요)
  Future<void> _performPostLiveOffTasks(int user_id) async {
    try {
      // 로그 버퍼 전송
      _flushLogBuffer();

      // 친구들에게서 라이브온 알림 제거
      _removeLiveOnNotification();

      // 데이터 갱신 (UI 업데이트용)
      final ApiResponse response_fetchResortHome = await ResortHomeAPI().fetchResortHomeData(user_id);
      if (response_fetchResortHome.success) {
        _resortHomeModel.value = ResortHomeModel.fromJson(response_fetchResortHome.data);
      }
      _userViewModel.updateUserModel_api(_userViewModel.user.user_id);
    } catch (e) {
      _dlog('⚠️ postLiveOffTasks 오류: $e');
    }
  }

  Future<ApiResponse> liveOn(Map<String, dynamic> body) async {
    try {
      isLoading(true);
      final ApiResponse response = await RankingAPI().check_wb(body);
      if (response.success) {
        // 🛡️ 서버는 경계(폴리곤/반경) 밖이면 success=true(HTTP200)라도 resort_info를
        //    비워서 내려준다. 과거엔 이걸 as-cast 하다 'Null is not a subtype of Map'
        //    예외가 터져 catch로 빠지고, 모든 걸 '불가 지역'으로 뭉뚱그렸다(진짜 파싱
        //    에러까지 함께 삼킴). 이제 명시적으로 '경계 밖'으로 깔끔히 반환한다.
        final rawResort = response.data['resort_info'];
        if (rawResort is! Map) {
          await stopForegroundLocationService();
          CustomFullScreenDialog.cancelDialog();
          _dlog('ℹ️ [liveOn] resort_info 없음 → 경계 밖(서비스 불가 지역)으로 처리');
          return ApiResponse.error('not_in_resort');
        }
        final resortInfo = Map<String, dynamic>.from(rawResort);
        _resort_info.value   = resortInfo;
        final rawSnowball = response.data['snowball_info'];
        _snowball_info.value = (rawSnowball is List)
            ? List<Map<String, dynamic>>.from(rawSnowball)
            : <Map<String, dynamic>>[];

        // 🟦 폴리곤 라이딩(신 방식) 초기화 — slope_info_2627 + riding_config 수신
        _configurePolygonRiding(body['user_id'], response.data);
        // 🔋 GPS 절전(비활강 다운시프트) 설정 반영 — 서버가 유저별 enabled bool로 내려줌(기본 off).
        _applyGpsDownshiftConfig(response.data);
        _polygonRiding?.startImu();   // 🎿 자이로 턴 검출 시작(라이브온)
        // 🧠 라이딩 중 이미지 캐시 상한 축소(8MB) — 백그라운드 jetsam 희생순위를 낮춘다.
        //    라이브오프 때 평소값(20MB)으로 복원. clearLiveImages()는 호출 안 함(iOS 보라색 글리치 회피).
        ImageCacheTuner.enterRide();

        // 🔍 디버그: resort_info 확인
        final resortFullname = resortInfo['fullname'] ?? '';
        _dlog('🔍 [liveOn] resort_info: $resortInfo');
        _dlog('🔍 [liveOn] resortFullname: $resortFullname');

        // ✅ 라이브 액티비티 시작 (iOS, Android 모두 지원)
        _liveOnStartedAt = DateTime.now();
        // 세션 변수 초기화
        _sessionRideCount = 0;
        _serverTodayRideCount = null;        // 새 세션 → 다음 서버 응답에서 베이스라인 재설정
        _sessionBaselineTodayCount = null;
        _lastSlopeName = '';
        _lastRideAt = null;
        _previousValidPosition = null; // GPS 보간용 이전 위치 초기화
        // 🟦 눈송이 세션키/쿨다운·카운트 초기화 — 세션 1회제 폐지, id별 쿨다운(하얀5분/황금당일).
        _snowballSessionKey = _liveOnStartedAt!.millisecondsSinceEpoch.toString();
        _snowballCooldownUntil.clear(); _snowballEarnedCount = 0; _goldSnowballEarnedCount = 0;
        // 🟦 백그라운드(자동 라이브온) 눈송이 수집 컨텍스트 미러링 — bg는 GetX/Firebase 접근불가.
        await AutoRideOwnership.mirrorSnowballContext(
            eventDate: _snowballShopViewModel.eventDate.value, deviceId: _deviceId);
        // 🟦 bg가 백그라운드에서 이미 모은 눈송이가 있으면(자동라이브온→앱 복귀 인계) 카운트 이어받기.
        try {
          final bgSb = await AutoRideOwnership.takeBgCollectedSnowballs();
          if (bgSb.$1.isNotEmpty) {
            _snowballEarnedCount += bgSb.$1.length;
            _goldSnowballEarnedCount += bgSb.$2.length;
            // 방금 bg가 먹은 id는 쿨다운 걸어 복귀 직후 중복 전송 방지(하얀5분/황금당일 근사).
            final DateTime _bgnow = DateTime.now();
            for (final id in bgSb.$1) {
              _snowballCooldownUntil[id] = _snowballCooldownEnd(_bgnow, bgSb.$2.contains(id));
            }
            _dlog('🟦 [liveOn] bg 수집 눈송이 인계: ${bgSb.$1.length}개(황금 ${bgSb.$2.length})');
          }
        } catch (_) {}

        // 🔥 플랫폼별 Live Activity 시작 처리
        // - Android: 지오펜스 이벤트에서 ForegroundService 시작 허용 → 항상 시도
        // - iOS: 백그라운드에서 Live Activity 시작 불가 → 포그라운드에서만 시작
        final bool shouldStartNow = Platform.isAndroid || _isAppInForeground;

        if (shouldStartNow) {
          _liveActivityId = await LiveActivityService.start(
            liveOnStartAt: _liveOnStartedAt!,
            todayRideCount: resortHomeModel?.dailyTotalCount ?? 0,
            sessionRideCount: _sessionRideCount,
            lastSlopeName: '—',
            resortName: resortFullname,
            liveFriendCount: _getLiveFriendCount(),
            snowballCount: _snowballCountForLA(),
            goldSnowballCount: _goldSnowballCountForLA(),
          );
          _pendingLiveActivityData = null;
          // 🟦 bg isolate(자동라이브온)가 iOS에서 이 LA를 갱신할 수 있게 id 공유.
          await AutoRideOwnership.setLiveActivityId(_liveActivityId);
          _dlog('📱 [liveOn] Live Activity 시작 시도 (${Platform.isAndroid ? "Android" : "iOS"})');
        } else {
          // iOS 백그라운드 상태: Live Activity 데이터 저장 (포그라운드 복귀 시 시작)
          _dlog('📱 [liveOn] iOS 백그라운드 상태 - Live Activity 시작 지연');
          _pendingLiveActivityData = {
            'liveOnStartAt': _liveOnStartedAt!,
            'todayRideCount': resortHomeModel?.dailyTotalCount ?? 0,
            'sessionRideCount': _sessionRideCount,
            'lastSlopeName': '—',
            'resortName': resortFullname,
            'liveFriendCount': _getLiveFriendCount(),
          };
        }

        // 친구 라이브 상태 변경 감지 워커 시작 (실시간 업데이트)
        _startLiveFriendsWorker();

        return response;
      } else {
        await stopForegroundLocationService();
        CustomFullScreenDialog.cancelDialog();
        return response;
      }
    } catch (e) {
      await stopForegroundLocationService();
      CustomFullScreenDialog.cancelDialog();
      _dlog('Error in liveOn: $e');
      return ApiResponse.error('An error occurred: $e');
    } finally {
      isLoading(false);
    }
  }

  /// 앱 재시작 시 liveOn 복구 (비정상 종료 후 재시작 대응)
  /// 이전 세션 정리(liveOff) 후 현재 위치에서 liveOn 재시도
  Future<void> restoreLiveOn(int userId) async {
    // 🛡️ 중복 복구 차단 — onInit·앱 복귀·지오펜스 등에서 복구 체크가 연달아 떠
    // restoreLiveOn이 겹쳐 돌면, 두 번째 liveOff가 첫 번째의 '성공한 liveOn'을 다시 꺼버리고
    // 두 번째 liveOn은 서버 순간오류(HTML 응답 등)로 실패해 결국 라이브오프로 끝난다.
    // 하나만 끝까지 돌도록 가드한다.
    if (_isRestoringLiveOn) {
      _dlog('⏭️ [restoreLiveOn] 이미 복구 진행 중 → 중복 호출 무시');
      return;
    }
    _isRestoringLiveOn = true;
    CustomFullScreenDialog.showDialog();
    try {
      _dlog('🔄 [restoreLiveOn] 복구 시작 - userId: $userId');

      // 0. 직전(크래시) 세션 로그 업로드 — 자동복구는 liveOff(showSummary:false)라
      //    recorder.stop()을 안 타서 크래시 직전 로그가 안 올라간다. 끊김 원인 진단용으로
      //    새 세션 시작 전에 남은 로그를 올린다(현재 세션 파일 제외, 성공 시 삭제).
      // ⚠️ 타임아웃 필수 — 이 업로드는 아래 25초 가드 '밖'이다. 죽은 세션의 큰 로그를 느린 망에
      //   올리다 멈추면 그 위의 전체화면 스피너(CustomFullScreenDialog)가 영영 안 닫혀 앱이
      //   스플래시처럼 멈춘다(라이브 중 강제종료→재실행 시 재현). 복구 자체는 로그 업로드와
      //   무관하므로 8초 안에 못 끝내면 포기하고 복구를 계속 진행한다.
      try {
        await RideLogRecorder.instance
            .uploadOrphanLogs('liveOn_restored', userId: userId)
            .timeout(const Duration(seconds: 8));
      } catch (_) {}

      // 1~3단계는 GPS 획득/서버 응답 지연으로 멈출 수 있다. 통째로 타임아웃을 걸어
      // 어떤 경우에도 finally(스피너 닫기)가 실행되게 한다. (복구 중 스피너 안 내려감 방지)
      await (() async {
        // 1. 이전 세션 정리 (liveOff): 서버 liveOff + 위치추적 정리 + 쿨다운 초기화
        _dlog('🔄 [restoreLiveOn] 이전 세션 정리 (liveOff)');
        await liveOff({"user_id": userId}, userId, showSummary: false);

        // 2. 현재 위치에서 liveOn 시도(GPS → check_wb 경계판정 → 스트림 시작/중단)
        _dlog('🔄 [restoreLiveOn] liveOn 시도');
        await startLiveLocationService(user_id: userId);

        // 3. UI 상태 업데이트 (버튼 색상 등)
        await _userViewModel.updateUserModel_api(userId);
      })().timeout(const Duration(seconds: 25));

      _sendLiveLog(userId: userId, requestType: 'liveOn_restored', lat: _latitude.value, lon: _longitude.value);
      _dlog('✅ [restoreLiveOn] 복구 완료');
    } catch (e) {
      _dlog('❌ [restoreLiveOn] 복구 중 오류: $e');
      _sendLiveLog(userId: userId, requestType: 'liveOn_restore_error', error: e.toString());
    } finally {
      _isRestoringLiveOn = false;
      CustomFullScreenDialog.cancelDialog();
    }
  }

  /// 배터리 절약 모드 확인 메서드
  Future<bool> isBatterySaverOn() async {
    if (Platform.isAndroid|| Platform.isIOS) {
      try {
        const channel = MethodChannel('detect_battery_saver');
        final result = await channel.invokeMethod('isBatterySaverOn');
        return result == true;
      } catch (e) {
        _dlog('배터리 절약 모드 확인 중 오류 발생: $e');
        return false; // 기본값은 꺼져 있다고 가정
      }
    }
    return false; // 지원하지 않는 플랫폼
  }

  Future<void> navigateToBatterySettings() async {
    if (Platform.isAndroid) {
      final intent = AndroidIntent(
        action: 'android.settings.BATTERY_SAVER_SETTINGS',
      );
      await intent.launch();
    } else if (Platform.isIOS) {
      const url = 'App-Prefs:root=BATTERY_USAGE';
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        openAppSettings();
      }
    }
  }

  /// 🔔 삼성(One UI) 백그라운드 kill 대응 — '제한없음' 설정 1회 안내.
  /// 삼성은 Doze 화이트리스트(배터리 최적화 제외)와 '별개'로, 앱 배터리 상태가
  /// '최적화됨'이면 라이브 중에도 FG 위치 서비스를 죽인다('제한없음'이라야 유지).
  /// 이 상태는 공개 API로 조회할 수 없어, 앱 배터리 설정 화면으로 '유도'만 가능하다.
  /// 기기당 최초 수동 라이브온 1회만 안내한다(스팸 방지).
  Future<void> _maybeGuideSamsungBackgroundLimit() async {
    if (!Platform.isAndroid) return;
    try {
      const channel = MethodChannel('detect_battery_saver');
      final manu = ((await channel.invokeMethod('getManufacturer') as String?) ?? '')
          .toLowerCase();
      if (!manu.contains('samsung')) return;

      final prefs = await SharedPreferences.getInstance();
      const key = 'samsung_bg_unrestricted_guided_v1';
      if (prefs.getBool(key) == true) return;
      await prefs.setBool(key, true); // 한 번 보여줬으면(결정 무관) 다시 띄우지 않음

      final go = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('백그라운드 라이브 유지 설정'),
          content: const Text(
            '삼성(갤럭시) 기기는 화면을 끄거나 앱을 내리면\n'
            '라이브가 자동으로 꺼질 수 있어요.\n\n'
            '설정 > 배터리에서 이 앱을 "제한 없음"으로\n'
            '바꿔주시면 백그라운드에서도 라이브가 유지됩니다.',
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('나중에'),
            ),
            TextButton(
              onPressed: () => Get.back(result: true),
              child: const Text('설정 열기'),
            ),
          ],
        ),
        barrierDismissible: true,
      );
      if (go == true) {
        try {
          await channel.invokeMethod('openAppDetailsSettings');
        } catch (_) {}
      }
    } catch (e) {
      _dlog('삼성 백그라운드 안내 오류: $e');
    }
  }

  /// 배터리 최적화 제외 상태 확인 (Android 전용)
  /// true: 제외됨 (백그라운드 실행 제한 없음), false: 제외 안됨
  Future<bool> isIgnoringBatteryOptimizations() async {
    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('detect_battery_saver');
        final result = await channel.invokeMethod('isIgnoringBatteryOptimizations');
        return result == true;
      } catch (e) {
        _dlog('배터리 최적화 상태 확인 오류: $e');
        return false;
      }
    }
    return true; // iOS는 해당 없음
  }

  /// '위치 권한 항목'으로 바로 이동한다(앱 설정 루트가 아니라).
  /// - Android 11+: locationAlways 요청 시 OS가 앱의 위치 권한 화면('항상 허용' 선택)으로 안내.
  /// - iOS: '항상 허용'으로 업그레이드하는 시스템 프롬프트. 둘 다 실패하면 앱 설정으로 폴백.
  Future<void> _openLocationAlwaysSettings() async {
    try {
      final st = await Permission.locationAlways.request();
      if (st.isGranted) return;
    } catch (_) {}
    try {
      await openAppSettings();
    } catch (_) {}
  }

  /// 자동 라이브온(지오펜스)을 '더보기>설정에서 직접 켤 때'의 전제조건 보장.
  /// '항상 위치 허용' + (iOS)정확한 위치 + (Android)배터리 최적화 제외.
  /// 수동 라이브온과 달리 이 경로는 기존에 가드가 없어 콜드-인에이블 시 조용히 실패하던
  /// 문제를 막는다. 반환 true=모두 충족(켜도 됨), false=미충족(안내 팝업 띄움, 켜지 말 것).
  Future<bool> ensureAutoLiveOnPrereqs() async {
    // 1) 위치 권한 '항상 허용'
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm != LocationPermission.always) {
      await showSettingsPopup(
        title: '위치 권한 설정 필요',
        message: '자동 라이브온을 사용하려면\n위치 권한을 "항상 허용"으로 설정해주세요.',
        // 앱 설정 루트가 아니라 '위치 권한 항목'으로 바로 유도한다.
        action: () { _openLocationAlwaysSettings(); },
      );
      return false;
    }
    // 2) iOS 정확한 위치
    if (Platform.isIOS) {
      final acc = await Geolocator.getLocationAccuracy();
      if (acc == LocationAccuracyStatus.reduced) {
        await showSettingsPopup(
          title: '정확한 위치 설정 필요',
          message: '자동 라이브온을 사용하려면\n"정확한 위치"를 켜주세요.',
          action: () => openAppSettings(),
        );
        return false;
      }
    }
    // 3) Android 배터리 최적화 제외
    if (Platform.isAndroid) {
      if (!await isIgnoringBatteryOptimizations()) {
        await requestIgnoreBatteryOptimizations(); // 시스템 다이얼로그
        if (!await isIgnoringBatteryOptimizations()) {
          await showSettingsPopup(
            title: '배터리 최적화 제외 필요',
            message: '앱을 꺼도 스키장 진입 시 자동으로 켜지려면\n배터리 최적화를 제외해주세요.',
            action: () => navigateToBatterySettings(),
          );
          return false;
        }
      }
    }
    return true;
  }

  /// 배터리 최적화 제외 요청 (시스템 다이얼로그 표시)
  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('detect_battery_saver');
        final result = await channel.invokeMethod('requestIgnoreBatteryOptimizations');
        return result == true;
      } catch (e) {
        _dlog('배터리 최적화 제외 요청 오류: $e');
        return false;
      }
    }
    return true;
  }

  /// 배터리 최적화 안내 다이얼로그 표시 후 시스템 설정 호출
  /// 반환값: true = 바로 라이브온 진행, false = 시스템 팝업 띄움 (resumed 후 자동 재시도)
  Future<bool> showBatteryOptimizationDialog({required int userId}) async {
    if (!Platform.isAndroid) return true;

    // 이미 제외되어 있으면 바로 진행
    final isIgnoring = await isIgnoringBatteryOptimizations();
    if (isIgnoring) return true;

    // 앱 내 안내 다이얼로그 표시
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('배터리 설정 안내'),
        content: const Text(
          '라이브 기능을 원활히 사용하기 위해 배터리 최적화를 무시하도록 설정해야 합니다.\n\n허용하시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('설정하기'),
          ),
        ],
      ),
      barrierDismissible: false,
    );

    if (result == true) {
      // pending 상태 저장 (앱이 resumed 되면 자동으로 라이브온 재시도)
      _pendingLiveOnUserId = userId;
      _isWaitingForBatteryOptimization = true;

      // 시스템 다이얼로그 호출 (앱이 백그라운드로 감)
      await requestIgnoreBatteryOptimizations();

      // false 반환하여 현재 흐름 중단 → resumed 후 자동 재시도
      return false;
    }

    // 사용자가 취소한 경우
    return false;
  }

  //TODO: 라이브온 관련 메소드****************************************************




  Future<void> fetchResortHome(int userId) async {
    isLoading(true);
    ApiResponse response = await ResortHomeAPI().fetchResortHomeData(userId);
    await fetchBestFriendList(user_id: _userViewModel.user.user_id);

    if(response.success) {
      _resortHomeModel.value = ResortHomeModel.fromJson(response.data);
    }
    _dlog('리조트홈 패치 완료');
    if(!response.success)
      Get.snackbar('Error', '데이터 로딩 실패');
    isLoading(false);
    // 자동 라이브온(지오펜스) 설정 동기화 — 로그인·홈 진입 후. 예외는 내부에서 삼킴.
    try {
      if (Get.isRegistered<AutoLiveOnService>()) {
        AutoLiveOnService.to.refreshFromServer();
      }
    } catch (_) {}
  }

  Future<void> fetchWeatherModel() async {
    isLoading_weather(true);
    try {
      _weatherInfo.value = await WeatherModel().parseWeatherData(
          _resortHomeModel.value.nx, _resortHomeModel.value.ny);
      _dlog('날씨정보 패치 완료');
      weatherColors = WeatherModel().getWeatherColor(_weatherInfo['pty'], _weatherInfo['sky']);
      weatherIcons = WeatherModel().getWeatherIcon(_weatherInfo['pty'], _weatherInfo['sky']);
      weatherTextColors = WeatherModel().getWeatherTextColor(_weatherInfo['pty'], _weatherInfo['sky']);
    }catch(e) {
      _dlog(e);
      isLoading_weather(false);
    }
    isLoading_weather(false);
  }

  Future<void> fetchBestFriendList({required int user_id}) async {
    isLoading_bestFriend(true);
    ApiResponse response = await FriendAPI().fetchFriendList(userId: user_id, bestFriend: false);

    if (response.success) {
      try {
        // JSON 데이터를 List<Map<String, dynamic>>로 변환
        List<dynamic> dataList = response.data as List<dynamic>;

        // List<Map<String, dynamic>>를 List<BestFriendListModel>로 변환
        List<FriendListModel> friendList = dataList
            .map((e) => FriendListModel.fromJson(e as Map<String, dynamic>))
            .toList();

        // _bestFriendList를 업데이트
        _bestFriendList.value = friendList;

        // ✅ within_boundary && reveal_wb 인 친구가 있는지 계산
        _hasFriendInBoundaryAndRevealWb.value = _bestFriendList.any(
              (f) => f.friendInfo.withinBoundary == true &&
              f.friendInfo.revealWb == true,
        );

        // 초기 높이 설정
        if (_bestFriendList.length < 5) {
          _initialHeightFriend.value = 0.38;
        } else {
          _initialHeightFriend.value = 0.525;
        }

      } catch (e) {
        _dlog('Error parsing friend list: $e');
      }
    }

    isLoading_bestFriend(false);
  }

  Future<void> onRefresh_resortHome() async {
    await fetchResortHome(_userViewModel.user.user_id);
    fetchWeatherModel();
  }

  Future<void> changeInstantResort(Map<String, dynamic> body, user_id) async {

    isLoading(true);
    isLoading_weather(true);
    ApiResponse response_updateUser = await UserAPI().updateUserInfo(body);
    if(response_updateUser.success) {
      ApiResponse response_fetchResortHome = await ResortHomeAPI().fetchResortHomeData(user_id);
      if (response_fetchResortHome.success)
        _resortHomeModel.value = ResortHomeModel.fromJson(response_fetchResortHome.data);
      await fetchWeatherModel();
    } else {
      Get.snackbar('Error', '데이터 로딩 실패');
      isLoading(false);
      isLoading_weather(false);
    }
  }

  void toggleExpandWeatherInfo() async {
    _isWeatherInfoExpanded.value = !_isWeatherInfoExpanded.value;
  }

  Future<void> getRankingGuideUrl() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('Ranking_guideUrl')
        .get();
    _rankingGuideUrl_aos.value = snapshot.docs[0]['url_android'];
    _rankingGuideUrl_ios.value = snapshot.docs[0]['url_iOS'];
    _rankingComingSoonUrl.value = snapshot.docs[0]['url_rankingComingSoon'];
    _rankingGuideUrl_main.value = snapshot.docs[0]['url_rankingGuide'];
    _dlog('랭킹 url 불러오기 완료');
  }

  Color? getWeatherColor(String pty, String sky) {
    String _timeString = DateFormat('HH').format(DateTime.now());
    int _timeInt = int.parse(_timeString);
    if (pty == '0' ) {
      if (_timeInt < 7 || _timeInt > 17) {
        return Color(0xFF32314D);
      }else {
        if( sky == '4' ){
          return Color(0xFF707C87);
        } else{
          return Color(0xFF3D83ED);
        }
      }
    } else if (pty == '1') {
      return Color(0xFF3F668A);
    } else if (pty == '2') {
      return Color(0xFF3F668A);
    } else if (pty == '3') {
      return Color(0xFF9BBFE1);
    } else if (pty == '5') {
      return Color(0xFF3F668A);
    } else if (pty == '6') {
      return Color(0xFF9BBFE1);
    } else if (pty == '7') {
      return Color(0xFF9BBFE1);
    }
  }

  Widget? getWeatherIcon(String pty, String sky) {
    String _timeString = DateFormat('HH').format(DateTime.now());
    int _timeInt = int.parse(_timeString);
    if (pty == '0'){
      if(_timeInt < 7 || _timeInt > 17){
        return Image.asset(
          'assets/imgs/weather/icon_weather.png',
          width: 40,
          height: 40,
        );
      }else{
        if(sky == '4' ){
          return Image.asset(
            'assets/imgs/weather/icon_weather_cloud.png',
            width: 40,
            height: 40,
          );
        } else{
          return Image.asset(
            'assets/imgs/weather/icon_weather_sun.png',
            width: 40,
            height: 40,
          );
        }

      }
    } else if(pty == '1'){
      return Image.asset(
        'assets/imgs/weather/icon_weather_rain.png',
        width: 40,
        height: 40,
      );
    } else if (pty == '2') {
      return Image.asset(
        'assets/imgs/weather/icon_weather_rain.png',
        width: 40,
        height: 40,
      );
    } else if (pty == '3') {
      return Image.asset(
        'assets/imgs/weather/icon_weather_snow.png',
        width: 40,
        height: 40,
      );
    } else if (pty == '5') {
      return Image.asset(
        'assets/imgs/weather/icon_weather_rain.png',
        width: 40,
        height: 40,
      );
    } else if (pty == '6') {
      return Image.asset(
        'assets/imgs/weather/icon_weather_rain.png',
        width: 40,
        height: 40,
      );
    } else if (pty == '7') {
      return Image.asset(
        'assets/imgs/weather/icon_weather_snow.png',
        width: 40,
        height: 40,
      );
    }
  }

  Future<void> checkForPopUp() async {
    try {
      final currentVersion = await getCurrentAppVersion();
      final bool needUpdate = await _needForceUpdate(currentVersion);

      if (needUpdate) {
        Get.dialog(
          WillPopScope(
            onWillPop: () async {
              return false;
            },
            child: AlertDialog(
              backgroundColor: SDSColor.snowliveWhite,
              contentPadding: EdgeInsets.only(bottom: 0, left: 28, right: 28, top: 30),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              buttonPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 0),
              content: Container(
                height: 300,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/imgs/imgs/img_app_update_new.png',
                      scale: 4,
                      width: 200,
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '새로운 버전이 업데이트 되었습니다',
                            textAlign: TextAlign.center,
                            style: SDSTextStyle.bold.copyWith(
                                color: SDSColor.gray900,
                                fontSize: 16
                            ),
                          ),
                          SizedBox(
                            height: 6,
                          ),
                          Text(
                            '최신 버전 앱으로 업데이트를 위해 스토어로 이동합니다.',
                            textAlign: TextAlign.center,
                            style: SDSTextStyle.regular.copyWith(
                              color: SDSColor.gray500,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                Container(
                  width: MediaQuery.of(Get.context!).size.width,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (Platform.isAndroid) {
                        final url =
                            'https://play.google.com/store/apps/details?id=com.snowlive';
                        await otherShare(contents: url);
                      } else if (Platform.isIOS) {
                        final url =
                            'https://apps.apple.com/us/app/apple-store/id6444235991';
                        await otherShare(contents: url);
                      }
                    },
                    child: Text(
                      '업데이트하기',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.snowliveWhite,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SDSColor.snowliveBlue,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          barrierDismissible: false,
        );
      }
      bottomPopUp();
      _dlog('바텀팝업');
    } catch (e) {
      _dlog('업데이트 확인 중 오류 발생: $e');
    }
  }

  Future<String> getCurrentAppVersion() async {
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      return packageInfo.version;
    } catch (e) {
      _dlog('앱 버전을 가져오는 동안 오류 발생: $e');
      return ''; // 오류 발생 시 기본값 또는 빈 문자열 반환
    }
  }

  /// 강제 업데이트 판정 (Firestore version/1).
  /// 스토어별(appleForce/playForce ∈ off|old|new)로 독립 제어:
  ///  - 'old' → 구버전(forceOldVersion) 미만 유저만 강제
  ///  - 'new' → 신버전(forceNewVersion) 미만 유저 전체 강제
  /// 신필드가 없는 구 문서는 (version/useUpdatePopup) 하위호환 로직으로 처리.
  Future<bool> _needForceUpdate(String currentVersion) async {
    try {
      final snap = await ref.collection('version').doc('1').get();
      final Map<String, dynamic> cfg = snap.data() ?? {};
      final bool hasNew =
          cfg.containsKey('appleForce') || cfg.containsKey('playForce');

      if (hasNew) {
        final String store = (Platform.isIOS
                ? (cfg['appleForce'] ?? 'off')
                : (cfg['playForce'] ?? 'off'))
            .toString();
        if (store != 'old' && store != 'new') {
          _dlog('강제업데이트: $store (해당 스토어 OFF) · 현재 $currentVersion');
          return false;
        }
        final String target = (store == 'new'
                ? (cfg['forceNewVersion'] ?? '')
                : (cfg['forceOldVersion'] ?? ''))
            .toString();
        if (target.trim().isEmpty) return false;
        final bool below = _cmpVersion(currentVersion, target) < 0;
        _dlog('강제업데이트: store=$store target=$target 현재=$currentVersion → $below');
        return below;
      }

      // 하위호환: 구 문서(단일 version + useUpdatePopup)
      final String latest = (cfg['version'] ?? '').toString();
      final bool use = cfg['useUpdatePopup'] == true;
      _dlog('강제업데이트(구): 현재=$currentVersion 서버=$latest use=$use');
      return use && latest.isNotEmpty && currentVersion != latest;
    } catch (e) {
      _dlog('강제업데이트 설정 조회 실패: $e');
      return false; // 설정을 못 읽으면 막지 않는다(안전측).
    }
  }

  /// 'X.Y.Z' 형태 버전 비교. a<b → -1, a==b → 0, a>b → 1. (자릿수 다르면 0으로 패딩)
  int _cmpVersion(String a, String b) {
    List<int> p(String s) => s
        .trim()
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final pa = p(a), pb = p(b);
    final n = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x < y ? -1 : 1;
    }
    return 0;
  }

  /// 🛡️ 메모리 누수 방지: StreamSubscription 패턴 사용
  Future<void> getBanner(String accountName) async {
    Stream<DocumentSnapshot<Map<String, dynamic>>> stream = FirebaseFirestore.instance
        .collection('banner')
        .doc(accountName)
        .snapshots();

    switch (accountName) {
      case 'home':
        _bannerSub_home?.cancel();
        _bannerSub_home = stream.listen((snapshot) {
          bannerData_home.value = snapshot.data();
        });
        break;
      case 'fleaMarket':
        _bannerSub_fleaMarket?.cancel();
        _bannerSub_fleaMarket = stream.listen((snapshot) {
          bannerData_fleaMarket.value = snapshot.data();
        });
        break;
      case 'moreTab':
        _bannerSub_moreTab?.cancel();
        _bannerSub_moreTab = stream.listen((snapshot) {
          bannerData_moreTab.value = snapshot.data();
        });
        break;
      case 'community':
        _bannerSub_community?.cancel();
        _bannerSub_community = stream.listen((snapshot) {
          bannerData_community.value = snapshot.data();
        });
        break;
      case 'community_detail':
        _bannerSub_community_detail?.cancel();
        _bannerSub_community_detail = stream.listen((snapshot) {
          bannerData_community_detail.value = snapshot.data();
        });
        break;
      case 'ranking':
        _bannerSub_ranking?.cancel();
        _bannerSub_ranking = stream.listen((snapshot) {
          bannerData_ranking.value = snapshot.data();
        });
        break;
      default:
        _dlog('알 수 없는 accountName: $accountName');
    }
  }

  // 라이딩 기록 카드 관련 변수
  Rxn<RidingRecordCard> ridingRecordCard = Rxn<RidingRecordCard>();
  RxBool isLoadingRidingRecordCard = false.obs;

  /// 라이딩 기록 카드 조회
  Future<void> fetchRidingRecordCard({required int userId}) async {
    try {
      isLoadingRidingRecordCard.value = true;
      final response = await RankingAPI().fetchRidingRecordCard({
        'user_id': userId,
      });

      if (response.success) {
        ridingRecordCard.value = RidingRecordCard.fromJson(response.data);
      } else {
        ridingRecordCard.value = null;
        _dlog('❌ 라이딩 기록 카드 조회 실패: ${response.error}');
      }
    } catch (e) {
      ridingRecordCard.value = null;
      _dlog('❌ 라이딩 기록 카드 조회 에러: $e');
    } finally {
      isLoadingRidingRecordCard.value = false;
    }
  }

  @override
  void onClose() {
    // WidgetsBindingObserver 해제
    WidgetsBinding.instance.removeObserver(this);

    // StreamSubscription 해제 (메모리 누수 방지)
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;

    // 라이브온 관련 리소스 정리
    _errorLogSubscription?.cancel();
    _errorLogSubscription = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _logFlushTimer?.cancel();
    _logFlushTimer = null;
    _liveFriendsWorker?.dispose();
    _liveFriendsWorker = null;

    // ScrollController dispose
    scrollController_resortHome_openchat.dispose();

    // 🛡️ 메모리 누수 방지: bannerStream 구독 취소
    _bannerSub_home?.cancel();
    _bannerSub_fleaMarket?.cancel();
    _bannerSub_moreTab?.cancel();
    _bannerSub_community?.cancel();
    _bannerSub_community_detail?.cancel();
    _bannerSub_ranking?.cancel();
    _bannerSub_home = null;
    _bannerSub_fleaMarket = null;
    _bannerSub_moreTab = null;
    _bannerSub_community = null;
    _bannerSub_community_detail = null;
    _bannerSub_ranking = null;

    super.onClose();
  }
}
