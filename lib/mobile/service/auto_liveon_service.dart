import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/service/auto_ride_task.dart' show AutoRideOwnership;
import 'package:com.snowlive/mobile/service/field_log.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 점이 폴리곤(단일 ring, [lng,lat] 좌표 리스트) 내부인지 ray-casting으로 판정.
/// 경도/위도 평면 근사(스키장 규모에선 충분). ring은 닫힘/열림 모두 허용.
bool pointInPolygonRing(double lat, double lng, List<List<double>> ring) {
  if (ring.length < 3) return false;
  bool inside = false;
  int n = ring.length;
  for (int i = 0, j = n - 1; i < n; j = i++) {
    final xi = ring[i][0], yi = ring[i][1];
    final xj = ring[j][0], yj = ring[j][1];
    final intersect = ((yi > lat) != (yj > lat)) &&
        (lng < (xj - xi) * (lat - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
    if (intersect) inside = !inside;
  }
  return inside;
}

/// 자동 라이브온(지오펜스 진입 시 자동 라이브 시작) 서비스.
///
/// 설계 원칙(사용자와 합의):
/// - 노출 게이트는 서버가 유저별로 해석한 [available](/auto-liveon-config/의
///   auto_liveon_available)을 단일 소스로 삼는다. 어드민 '앱 설정'의
///   전체ON/테스터만ON/전체OFF가 그대로 반영된다.
/// - 실제 동작은 사용자가 더보기>설정에서 켠 [enabled](로컬 영속) + '항상 위치 허용'
///   권한이 모두 있어야 한다.
/// - 지오펜스 ENTER 시 **수동 라이브온 버튼과 동일한** [ResortHomeViewModel.
///   startLiveLocationService]를 호출한다(검증된 경로 재사용). 라이브 상태의
///   진실 소스는 기존대로 서버 within_boundary + vm_resortHome이며, 앱이 콜드스타트돼도
///   기존 비정상종료 복구 로직이 UI를 동기화한다.
///
/// 두 기능(독립 토글, 더보기>설정>라이브 알림):
/// - [enabled] 자동 라이브온(FG): 포그라운드 + 스키장 '경계 폴리곤' 안이면 바로 라이브온.
/// - [arrivalNotify] 도착 라이브 알림: 반경 지오펜스 ENTER(백그라운드/완전종료) → 로컬 알림.
///   사용자가 알림을 탭하면 앱이 포그라운드로 열리며 경계 폴리곤 기준 라이브온([onArrivalTapped]).
///
/// 플랫폼(도착 알림):
/// - iOS: flutter_background_geolocation 저전력 지오펜스(파란 화살표 없음). 완전종료는
///   main.dart 헤드리스가 알림을 띄운다.
/// - Android: 네이티브 GeofenceBroadcastReceiver가 ENTER 시 로컬 알림을 직접 띄운다
///   (FlutterEngine 부트/백그라운드 기록 없음).
class AutoLiveOnService extends GetxService with WidgetsBindingObserver {
  static AutoLiveOnService get to => Get.find<AutoLiveOnService>();

  // '스키장에서 앱 켜면 자동 라이브온'(포그라운드 경계 폴리곤 자동) 토글.
  static const String _prefEnabledKey = 'auto_liveon_enabled';
  // '스키장에 도착하면 라이브 알림 받기'(반경 지오펜스 → 로컬 알림) 토글.
  static const String _prefArrivalKey = 'auto_liveon_arrival_enabled';
  /// 수동 라이브온 성공 후 '자동 라이브온 켤까요?' 유도를 이미 띄웠는지(기기 단위, 1회만).
  static const String _prefPromptedKey = 'auto_liveon_prompt_asked';
  static const String _prefResortsKey = 'auto_liveon_resorts'; // 폴리곤 포함 로컬 영구 캐시
  /// 수동 라이브오프 억제 세트: 자동 라이브온을 사용자가 수동으로 끈 리조트 id들.
  /// 해당 리조트를 '진짜 벗어났다 재진입(지오펜스 EXIT→ENTER)'하기 전까지는 자동 재점화 금지.
  static const String _prefSuppressedKey = 'auto_liveon_suppressed';

  static const String _prefUidKey = 'auto_liveon_uid'; // 네이티브(Android)가 읽을 user_id
  static const MethodChannel _androidChannel = MethodChannel('snowlive/geofence');

  final RankingAPI _api = RankingAPI();

  /// 어드민이 이 유저에게 자동 라이브온을 열어줬는지(설정 토글 노출 여부).
  final RxBool available = false.obs;

  /// 테스터(테스트계정) 여부 — 자동 라이브온 노출모드(전체ON 포함)와 **무관**하게
  /// 서버 is_test_user로만 판정. 필드테스트 로그 버튼은 이 값으로만 게이트한다.
  final RxBool isTester = false.obs;

  /// '스키장에서 앱 켜면 자동 라이브온'(포그라운드 경계 폴리곤 자동) 로컬 토글.
  final RxBool enabled = false.obs;

  /// '스키장에 도착하면 라이브 알림 받기'(반경 지오펜스 → 로컬 알림) 로컬 토글.
  final RxBool arrivalNotify = false.obs;

  /// 도착 알림 탭 후 '5초만' 경계 진입을 지켜보는 임시 워치(자동라이브온 토글과 무관).
  StreamSubscription<Position>? _arrivalPosSub;
  Timer? _arrivalWatchTimer;

  /// 등록 대상 리조트 지오펜스 원 목록.
  final List<_ResortGeofence> _resorts = <_ResortGeofence>[];

  bool _geofencesRegistered = false;
  bool _listenerBound = false;

  /// 수동-오프 억제 중인 리조트 id 집합. **TTL 없음**(사용자 요구: 수동으로 껐으면 실제로
  /// 스키장을 나갔다 돌아오기 전엔 절대 자동 재점화 금지).
  /// 해제는 오직 — (a) **지오펜스 ENTER**(원 바깥→안 크로스 = 진짜 재진입의 안정적 신호),
  /// (b) 포어그라운드 폴리곤 워처가 '폴리곤+원 모두 밖' 감지(이탈), (c) 토글 OFF→ON.
  /// ⚠️ 과거엔 불안정한 '지오펜스 EXIT + TTL'에 의존해, 백그라운드에서 EXIT 유실 시 억제가
  ///    영구 잔류하거나 TTL로 안에서 멋대로 재점화되는 문제가 있었다. 둘 다 폐기.
  final Set<int> _suppressed = <int>{};

  /// 가장 최근 ENTER(또는 토글ON-즉시시작)로 확인된 리조트 id.
  /// 수동 라이브오프 때 위치를 못 받으면 '현재 들어와 있던 그 리조트'만 억제하는 폴백.
  int? _lastResortId;

  /// iOS 지오펜스 재등록(startGeofences) 시각. bg_geo는 재등록 시 '이미 원 안'이면 **가짜 ENTER**를
  /// 쏜다 → 이 직후(12초 이내)의 ENTER는 진짜 재진입이 아니므로 억제 해제 신호로 쓰지 않는다.
  /// (안드로이드는 setInitialTrigger(0)이라 가짜 ENTER가 없어 불필요.)
  DateTime? _lastGeofenceArmAt;

  Set<int> get _suppressedResortIds => _suppressed;

  /// 포어그라운드 중 라이브 상태 동기화 감시 타이머.
  /// 안드로이드는 네이티브 지오펜스가 **별도 bg isolate**(owner='bg')에서 자동 라이브온을
  /// 시작하므로, 앱이 계속 포어그라운드면 resume 이벤트가 없어 UI가 이를 모른다 →
  /// 주기적으로 owner=bg를 감지해 UI로 인계한다. iOS 등 공통으로, 위치 스트림은 라이브인데
  /// 로컬 within_boundary가 아직 false면 홈 UI만 서버 기준으로 맞춘다.
  Timer? _fgLiveWatch;
  bool _fgTickBusy = false;

  /// 포어그라운드 '폴리곤' 재진입 감시용 위치 스트림.
  /// ⚠️ 지오펜스 '원'은 라이브 OFF 경계(폴리곤)보다 크게(원⊃폴리곤) 그려져 있어, 입구 근처에서
  ///    폴리곤만 살짝 나갔다 들어오면 '원'을 안 벗어나므로 원 ENTER가 안 터진다("죽은 고리").
  ///    → 포어그라운드에선 원이 아니라 '폴리곤'을 직접 GPS로 감시해, 폴리곤 재진입 시 자동 라이브온.
  ///    (백그라운드/완전종료는 OS가 폴리곤을 못 봐 '원'으로 깨우는 구조라 이 감시는 포어그라운드 전용.)
  StreamSubscription<Position>? _fgPosSub;

  /// 포어그라운드 폴리곤 재점화의 플래핑(경계에서 on↔off 반복) 방지 쿨다운.
  DateTime? _lastAutoStartAt;
  static const int _fgReigniteCooldownMs = 60 * 1000;

  /// 포어그라운드에서 '폴리곤'을 직접 감시해 재진입 시 자동 라이브온(지오펜스 원 죽은고리 우회).
  void _startFgPolygonWatch() {
    if (_fgPosSub != null) return;
    // 어드민이 이 유저에게 열어주지 않았거나(available=false) 유저가 끈 상태면 감시 자체를 안 건다.
    if (!enabled.value || !available.value) return;
    try {
      _fgPosSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // 10m 이동마다(정지 시 업데이트 없음 → 배터리 보호)
        ),
      ).listen(_onFgPosition, onError: (_) {});
    } catch (_) {}
  }

  void _stopFgPolygonWatch() {
    _fgPosSub?.cancel();
    _fgPosSub = null;
  }

  /// 포어그라운드 위치 업데이트마다: 미라이브 + 억제 안 됨 + '폴리곤' 안이면 자동 라이브온.
  Future<void> _onFgPosition(Position pos) async {
    try {
      if (!enabled.value || !available.value) return;
      final uid = _myUserId;
      if (uid <= 0 || _resorts.isEmpty) return;
      if (!Get.isRegistered<ResortHomeViewModel>()) return;
      // 이미 라이브면 재시작 금지(라이브오프는 라이브 세션의 폴리곤/서버 판정이 담당).
      if (Get.find<UserViewModel>().user.within_boundary == true) return;
      final vm = Get.find<ResortHomeViewModel>();
      if (vm.isPositionStreamActive) return;
      // 🔓 수동오프 억제 해제(포어그라운드·신뢰성↑): 억제된 리조트에서 '완전히 벗어나면'
      //    (폴리곤+원 모두 밖) 억제를 푼다. 불안정한 지오펜스 EXIT에 의존하지 않고 실제 위치로
      //    확정 → 다시 들어오면 아래 inside 판정에서 바로 재점화된다(사용자: 나갔다 오면 켜져야 함).
      for (final r in _resorts) {
        if (!_suppressedResortIds.contains(r.resortId)) continue;
        final ring = r.boundary;
        final inPoly = ring != null &&
            ring.length >= 3 &&
            pointInPolygonRing(pos.latitude, pos.longitude, ring);
        final inCircle = r.circles.any((c) =>
            _haversineMeters(pos.latitude, pos.longitude, c.lat, c.lng) <= c.radius);
        if (!inPoly && !inCircle) {
          await _clearSuppressed(r.resortId, reason: '포어 폴리곤이탈');
        }
      }
      // 경계 플래핑 방지: 직전 자동시작 후 쿨다운 이내면 보류(서버가 '밖' 반려 시 즉시 재시도 금지).
      final now = DateTime.now();
      if (_lastAutoStartAt != null &&
          now.difference(_lastAutoStartAt!).inMilliseconds < _fgReigniteCooldownMs) {
        return;
      }
      for (final r in _resorts) {
        if (_suppressedResortIds.contains(r.resortId)) continue;
        final ring = r.boundary;
        // 포어그라운드 재점화 기준은 '폴리곤'(사용자 기대: 폴리곤 나갔다 들어오면 켜짐).
        // 폴리곤이 없는 리조트만 원(반경)으로 폴백.
        final bool inside = (ring != null && ring.length >= 3)
            ? pointInPolygonRing(pos.latitude, pos.longitude, ring)
            : r.circles.any((c) =>
                _haversineMeters(pos.latitude, pos.longitude, c.lat, c.lng) <=
                c.radius);
        if (!inside) continue;
        _lastResortId = r.resortId;
        _lastAutoStartAt = now;
        await FieldLog.w('ui', 'fg_reenter',
            '포어그라운드 폴리곤 재진입 → 자동 라이브온(resort=${r.resortId})');
        await vm.startLiveLocationService(user_id: uid);
        try {
          await Get.find<UserViewModel>().updateUserModel_api(uid);
        } catch (_) {}
        break;
      }
    } catch (_) {}
  }

  void _startFgLiveWatch() {
    _fgLiveWatch?.cancel();
    // 즉시 1회 실행(첫 동기화가 주기만큼 늦어지던 지연 제거) + 이후 1초 주기.
    // 안드로이드 네이티브 지오펜스가 bg isolate(owner='bg')에서 라이브를 시작하면, UI는 이 폴링으로
    // 인계받아 동기화된다. 주기를 3초→1초로 줄여 UI 반영 지연을 최소화(iOS는 메인 isolate라 즉시).
    // within_boundary가 true가 되면 틱 내부에서 API 호출 안 하므로 과도 호출도 없다.
    _foregroundLiveSyncTick();
    _fgLiveWatch = Timer.periodic(
        const Duration(seconds: 1), (_) => _foregroundLiveSyncTick());
  }

  void _stopFgLiveWatch() {
    _fgLiveWatch?.cancel();
    _fgLiveWatch = null;
  }

  Future<void> _foregroundLiveSyncTick() async {
    if (_fgTickBusy) return;
    // 미대상(available=false)이거나 두 토글 모두 꺼져 있으면 감시 불필요 — 일반유저는 로직 자체를 안 탄다.
    if (!available.value || (!enabled.value && !arrivalNotify.value)) return;
    // 앱이 살아있는 동안 '마지막 활동 시각' 갱신 — 지오펜스 합산 집합의 신선도 기준(폰 방전/완전종료
    // 뒤 재방문이면 2h 초과로 집합이 리셋돼 재진입이 '밖→안'으로 잡힘).
    GeofenceAggregator.markActive();
    _fgTickBusy = true;
    try {
      if (!Get.isRegistered<ResortHomeViewModel>()) return;
      final vm = Get.find<ResortHomeViewModel>();
      // ① 안드로이드: 포어그라운드 중 bg 기록기가 떴으면(owner='bg') UI로 인계(resume 불필요).
      //    _adoptBgSessionIfAny는 내부에서 Android && owner=='bg'일 때만 동작한다.
      if (!vm.isPositionStreamActive) {
        await _adoptBgSessionIfAny();
      }
      // ② 공통 안전망: 위치 스트림은 라이브(자동 라이브온)인데 로컬 within_boundary가
      //    아직 false면 홈 UI(Obx)만 서버 기준으로 동기화.
      final uvm = Get.find<UserViewModel>();
      final uid = _myUserId;
      if (uid > 0 &&
          vm.isPositionStreamActive &&
          uvm.user.within_boundary != true) {
        await uvm.updateUserModel_api(uid);
      }
    } catch (_) {
    } finally {
      _fgTickBusy = false;
    }
  }

  int get _myUserId {
    try {
      final v = Get.find<UserViewModel>().user.user_id;
      return v is int ? v : 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _loadLocal();
    // 콜드스타트가 bg 기록 중(앱 killed→네이티브 헤드리스 기록) 상태에서 열린 경우 인계.
    Future.delayed(const Duration(milliseconds: 1200), _adoptBgSessionIfAny);
    // 포어그라운드 유지 중에도 자동 라이브온(특히 안드로이드 네이티브 지오펜스) 동기화 감시.
    _startFgLiveWatch();
    // 포어그라운드 '폴리곤' 재진입 감시(지오펜스 원 죽은고리 우회) — enabled일 때만 실제 구독.
    _startFgPolygonWatch();
    // Android: 네이티브가 '도착 알림' 탭을 전달(arrivalTap) → 포그라운드 라이브온 시도.
    if (Platform.isAndroid) {
      try {
        _androidChannel.setMethodCallHandler((call) async {
          if (call.method == 'arrivalTap') {
            final a = call.arguments;
            final rid = (a is Map) ? (a['rid'] as num?)?.toInt() : null;
            if (rid != null) await onArrivalTapped(rid);
          }
          return null;
        });
        // 콜드스타트(알림 탭으로 앱이 켜진 경우): 네이티브가 보관한 rid를 당겨 처리.
        Future.delayed(const Duration(milliseconds: 1500), () async {
          try {
            final rid = await _androidChannel.invokeMethod<int>('consumePendingArrival');
            if (rid != null && rid > 0) await onArrivalTapped(rid);
          } catch (_) {}
        });
      } catch (_) {}
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopFgLiveWatch();
    _stopFgPolygonWatch();
    _arrivalPosSub?.cancel();
    _arrivalWatchTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _adoptBgSessionIfAny();
      _startFgLiveWatch(); // 포어그라운드 복귀 → 감시 재가동
      _startFgPolygonWatch(); // 포어그라운드 복귀 → 폴리곤 재진입 감시 재가동
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopFgLiveWatch(); // 백그라운드에선 감시 불필요(네이티브/bg가 담당)
      _stopFgPolygonWatch(); // 백그라운드 위치 스트림 중지(배터리) — bg/완전종료는 지오펜스가 담당
    }
  }

  /// Android: 백그라운드 헤드리스 기록기(owner='bg')가 돌고 있는데 사용자가 앱을 열면,
  /// UI가 소유권을 가져와(=bg 정지) 포그라운드 라이브 기록으로 **끊김 없이 인계**한다(시나리오 4).
  /// 서버는 이미 within_boundary=true(bg가 check-wb로 마킹)이므로 UI 라이브 루프만 이어주면 된다.
  Future<void> _adoptBgSessionIfAny() async {
    if (!Platform.isAndroid) return;
    try {
      if (await AutoRideOwnership.owner() != 'bg') return;
      final uid = _myUserId;
      if (uid <= 0) return;
      if (!Get.isRegistered<ResortHomeViewModel>()) return;
      await FieldLog.w('ui', 'adopt', '앱 복귀 시 owner=bg 감지 → UI로 인계 시작');
      // startLiveLocationService가 내부에서 claimForUi()로 소유권을 'ui'로 바꾸고
      // bgStop을 세워 bg 기록기를 정지시킨다(bg는 잔여 세션 flush 후 종료).
      await Get.find<ResortHomeViewModel>().startLiveLocationService(user_id: uid);
      // 🔄 로컬 within_boundary를 서버 기준으로 갱신해야 홈 UI가 "라이브 중"을 반영한다
      //    (bg는 check-wb로 서버 within_boundary=true를 이미 마킹한 상태).
      try {
        await Get.find<UserViewModel>().updateUserModel_api(uid);
      } catch (_) {}
      debugPrint('[AutoLiveOn] (Android) bg 기록 세션을 UI로 인계');
    } catch (e) {
      debugPrint('[AutoLiveOn] (Android) bg 세션 인계 실패: $e');
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefEnabledKey) ?? false;
      arrivalNotify.value = prefs.getBool(_prefArrivalKey) ?? false;
      // 지난 실행에서 저장한 리조트 폴리곤 캐시를 먼저 복원(서버 응답 전 판정 가능).
      final raw = prefs.getString(_prefResortsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (json.decode(raw) as List)
            .whereType<Map>()
            .map((m) => _ResortGeofence.fromJson(m))
            .where((g) => g != null)
            .cast<_ResortGeofence>();
        _resorts
          ..clear()
          ..addAll(list);
      }
      // 수동-오프 억제 복원. TTL 없음 → 저장된 rid를 그대로 복원(만료 무시).
      // 저장포맷: 신형=[rid,...], 구형={"rid":expiryMs}(값 무시) 둘 다 수용.
      final sup = prefs.getString(_prefSuppressedKey);
      if (sup != null && sup.isNotEmpty) {
        _suppressed.clear();
        try {
          final decoded = json.decode(sup);
          if (decoded is List) {
            for (final e in decoded.whereType<num>()) {
              _suppressed.add(e.toInt());
            }
          } else if (decoded is Map) {
            decoded.forEach((k, _) {
              final rid = int.tryParse(k.toString());
              if (rid != null) _suppressed.add(rid);
            });
          }
        } catch (_) {}
      }
    } catch (_) {
      enabled.value = false;
    }
  }

  Future<void> _persistSuppressed() async {
    final ids = _suppressed.toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSuppressedKey, json.encode(ids)); // [rid,...]
    } catch (_) {}
    // Android 네이티브(헤드리스 경로)에도 미러 — 앱이 죽어 있어도 억제가 반영되게.
    if (Platform.isAndroid) {
      try {
        await _androidChannel.invokeMethod('setSuppressed', {
          'resort_ids': ids,
        });
      } catch (_) {}
    }
  }

  /// 사용자가 라이브를 '수동으로' 끈 직후 호출. 현재 위치가 속한 리조트(폴리곤/반경)를
  /// 억제 세트에 넣어, 그 리조트를 실제로 벗어났다 재진입하기 전까지 자동 재점화를 막는다.
  /// 위치를 못 받으면 등록된 전 리조트를 보수적으로 억제(라이브 중이었으니 어딘가 안에 있었음).
  Future<void> suppressAfterManualOff() async {
    try {
      if (_resorts.isEmpty) return;
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 8),
        );
      } catch (_) {
        pos = null;
      }
      // 현재 '실제로 들어와 있는' 리조트만 억제한다.
      final matched = <int>{};
      if (pos != null) {
        for (final r in _resorts) {
          final ring = r.boundary;
          final ok = (ring != null && ring.length >= 3)
              ? pointInPolygonRing(pos.latitude, pos.longitude, ring)
              : r.circles.any((c) =>
                  _haversineMeters(pos!.latitude, pos.longitude, c.lat, c.lng) <=
                  c.radius);
          if (ok) matched.add(r.resortId);
        }
      }
      // 위치를 못 받거나 어느 폴리곤에도 안 들면 '가장 최근 들어왔던 그 리조트'만 폴백 억제.
      // ⚠️ 절대 전 리조트를 억제하지 않는다. (과거 전체억제는 EXIT 유실 시 가보지도 않은
      //    다른 스키장까지 영구 억제돼 다음날 자동 라이브온이 막히는 사고를 냈다.)
      if (matched.isEmpty && _lastResortId != null) {
        matched.add(_lastResortId!);
      }
      if (matched.isEmpty) {
        await FieldLog.w('ui', 'suppress',
            '수동 라이브오프 — 현재 리조트 판정 실패(위치없음/경계밖, 최근리조트 미상) → 억제 생략');
        return;
      }
      _suppressed.addAll(matched);
      await _persistSuppressed();
      await FieldLog.w('ui', 'suppress',
          '수동 라이브오프 → 자동 억제(해당 리조트만)=$matched (해제: 원 ENTER/폴리곤이탈/토글)');
    } catch (e) {
      debugPrint('[AutoLiveOn] suppressAfterManualOff 오류: $e');
    }
  }

  /// 리조트를 실제로 벗어났을 때(지오펜스 EXIT) 억제 해제.
  Future<void> _clearSuppressed(int resortId, {String reason = 'EXIT'}) async {
    if (_suppressed.remove(resortId)) {
      await _persistSuppressed();
      await FieldLog.w('ui', 'suppress', '$reason → 억제 해제 resort=$resortId');
    }
  }

  Future<void> _persistResorts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _prefResortsKey, json.encode(_resorts.map((r) => r.toJson()).toList()));
    } catch (_) {}
  }

  /// 로그인/스플래시 완료 후 1회 호출. 서버 설정을 받아 available/resorts를 채우고,
  /// 켜져 있고 사용 가능하면 지오펜스를 등록한다.
  Future<void> refreshFromServer() async {
    final uid = _myUserId;
    if (uid <= 0) {
      available.value = false;
      isTester.value = false;
      return;
    }
    try {
      final res = await _api.autoLiveonConfig(uid);
      if (!res.success || res.data is! Map) {
        available.value = false;
        isTester.value = false;
        return;
      }
      final data = res.data as Map<String, dynamic>;
      available.value = data['auto_liveon_available'] == true;
      // 테스터 여부는 노출모드(all/test/off)와 무관하게 서버 is_test_user로만 판정.
      isTester.value = data['is_tester'] == true;
      _resorts
        ..clear()
        ..addAll(((data['resorts'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => _ResortGeofence.fromJson(m))
            .where((g) => g != null)
            .cast<_ResortGeofence>());
      // 폴리곤 포함 전체 리조트 정보를 로컬 영구저장 — 지오펜스가 앱을 깨웠을 때
      // 네트워크 없이도 폴리곤으로 판정할 수 있게(사용자 요청 설계).
      await _persistResorts();
    } catch (e) {
      debugPrint('[AutoLiveOn] refreshFromServer 오류: $e');
      available.value = false;
      isTester.value = false;
      return;
    }
    await FieldLog.w('ui', 'config',
        'available=${available.value} fgAuto=${enabled.value} arrival=${arrivalNotify.value} resorts=${_resorts.length}');
    if (!available.value) {
      // 미대상 → 전부 정리(일반유저는 로직 자체를 안 돈다).
      await _removeGeofences();
      _stopFgPolygonWatch();
      return;
    }
    // 지오펜스(반경 도착 감지)는 '도착 라이브 알림'용. 포그라운드 폴리곤 워치는 '자동 라이브온'용.
    if (arrivalNotify.value) {
      await _registerGeofences();
    } else {
      await _removeGeofences();
    }
    if (enabled.value) {
      _startFgPolygonWatch();
    } else {
      _stopFgPolygonWatch();
    }
  }

  /// [토글1] '스키장에서 앱 켜면 자동 라이브온'(포그라운드 경계 폴리곤 자동).
  /// 지오펜스와 무관 — 포그라운드 폴리곤 워치만 켜고, 켜는 순간 이미 경계 안이면 1회 즉시 라이브온.
  Future<void> setFgAuto(bool on) async {
    enabled.value = on;
    await FieldLog.w('ui', 'toggle', '자동 라이브온(FG) ${on ? "ON" : "OFF"} (available=${available.value})');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefEnabledKey, on);
    } catch (_) {}
    if (_suppressed.isNotEmpty) {
      _suppressed.clear();
      await _persistSuppressed();
    }
    if (on && available.value) {
      _startFgPolygonWatch();
      await _maybeStartIfAlreadyInside();
    } else {
      _stopFgPolygonWatch();
    }
  }

  /// [토글2] '스키장에 도착하면 라이브 알림 받기'(반경 지오펜스 → 로컬 알림).
  /// 지오펜스를 등록/해제한다. 켜는 순간 이미 반경 안이면 바로 1회 알림.
  Future<void> setArrivalNotify(bool on) async {
    arrivalNotify.value = on;
    await FieldLog.w('ui', 'toggle', '도착 라이브 알림 ${on ? "ON" : "OFF"} (available=${available.value})');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefArrivalKey, on);
    } catch (_) {}
    if (_suppressed.isNotEmpty) {
      _suppressed.clear();
      await _persistSuppressed();
    }
    if (on && available.value) {
      await _registerGeofences();
    } else {
      await _removeGeofences();
    }
  }

  /// 수동 라이브온 '성공' 직후 1회 유도. 조건 모두 만족할 때만 다이얼로그를 띄운다:
  ///   - available(어드민이 이 유저에게 자동라이브온을 열어줌) == true
  ///   - enabled(이미 켜져 있지 않음) == false
  ///   - 이전에 물어본 적 없음(기기 단위 1회)
  /// 이 시점엔 수동 라이브온 가드를 통과해 '항상 허용 + 배터리 제외'가 이미 충족돼 있으므로
  /// 별도 권한 요청 없이 setEnabled(true)만 하면 지오펜스가 바로 등록된다.
  Future<void> promptEnableAfterManualLiveOn() async {
    try {
      if (!available.value) return;
      // 둘 다 이미 켜져 있으면 물어볼 것 없음.
      if (arrivalNotify.value && enabled.value) return;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefPromptedKey) == true) return; // 이미 물어봄 → 영구 안 띄움
      await prefs.setBool(_prefPromptedKey, true);
      if (Get.context == null) return; // 포그라운드 UI 없으면(헤드리스 등) 생략

      // ① 도착 라이브 알림
      if (!arrivalNotify.value) {
        final yes1 = await _confirmDialog(
          title: '라이브 알림을 받으시겠어요?',
          message: '앞으로 스키장에 도착하면\n라이브 알림을 보내드릴까요?',
          yesText: '네, 받을게요',
          noText: '아니오',
        );
        if (yes1 == true) await setArrivalNotify(true);
      }
      // ② 스키장에서 앱 켜면 자동 라이브온
      if (!enabled.value) {
        final yes2 = await _confirmDialog(
          title: '자동 라이브온을 켤까요?',
          message: '스키장에서 앱을 켜면\n라이브온을 자동으로 켜드릴까요?',
          yesText: '네, 켤게요',
          noText: '아니오',
        );
        if (yes2 == true) await setFgAuto(true);
      }
    } catch (e) {
      debugPrint('[AutoLiveOn] promptEnableAfterManualLiveOn 오류: $e');
    }
  }

  Future<bool?> _confirmDialog({
    required String title,
    required String message,
    required String yesText,
    required String noText,
  }) {
    return Get.dialog<bool>(
      AlertDialog(
        backgroundColor: SDSColor.snowliveWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.only(bottom: 20, left: 24, right: 24, top: 28),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style: SDSTextStyle.bold.copyWith(fontSize: 18, height: 1.4, color: SDSColor.gray900),
                textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(message,
                style: SDSTextStyle.regular.copyWith(fontSize: 14, height: 1.5, color: SDSColor.gray600),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Get.back(result: false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      backgroundColor: SDSColor.gray100,
                    ),
                    child: Text(noText,
                        style: SDSTextStyle.bold.copyWith(fontSize: 15, color: SDSColor.gray600)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Get.back(result: true),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      backgroundColor: SDSColor.snowliveBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(yesText,
                        style: SDSTextStyle.bold.copyWith(fontSize: 15, color: SDSColor.snowliveWhite)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      barrierDismissible: false,
    );
  }

  /// 토글 ON 시점에 현재 위치가 캐시된 리조트 경계(폴리곤 우선, 없으면 반경) 안이면
  /// 수동 버튼과 동일 경로로 1회 라이브온. 이미 라이브면 아무것도 안 함.
  Future<void> _maybeStartIfAlreadyInside() async {
    try {
      final uid = _myUserId;
      if (uid <= 0 || _resorts.isEmpty) return;
      if (!Get.isRegistered<ResortHomeViewModel>()) return;
      // 이미 라이브면(서버 within_boundary) 중복 시작 금지.
      if (Get.find<UserViewModel>().user.within_boundary == true) return;

      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 15),
        );
      } catch (_) {
        return; // 위치 못 받으면 조용히 포기(ENTER 경로가 나중에 커버)
      }

      bool inside = false;
      for (final r in _resorts) {
        // 수동-오프 억제 중인 리조트는 '이미 안' 즉시시작 대상에서 제외.
        if (_suppressedResortIds.contains(r.resortId)) continue;
        // 지오펜스 모델과 일관: '폴리곤 안' 또는 '지오펜스 원(입구/베이스) 안'이면 스키장에 있는 것으로 본다.
        // (폴리곤 엄격판정만 쓰면 입구/경계에서 GPS 오차로 '밖'이 떠서 토글 ON이 먹통 — 필드로그 확인.)
        final ring = r.boundary;
        final inPoly = ring != null &&
            ring.length >= 3 &&
            pointInPolygonRing(pos.latitude, pos.longitude, ring);
        final inCircle = r.circles.any((c) =>
            _haversineMeters(pos.latitude, pos.longitude, c.lat, c.lng) <= c.radius);
        if (inPoly || inCircle) {
          inside = true;
          _lastResortId = r.resortId; // 수동오프 폴백 억제용(현재 들어와 있는 리조트)
          break;
        }
      }
      await FieldLog.w('ui', 'enable_inside', '토글 ON 시점 폴리곤/반경 안=$inside');
      if (!inside) {
        // 반경 밖에서 켠 경우라도, 곧 스키장으로 이동할 수 있으니 포그라운드 폴리곤 워치는 가동.
        _startFgPolygonWatch();
        return;
      }

      await Get.find<ResortHomeViewModel>().startLiveLocationService(user_id: uid);
      try {
        await Get.find<UserViewModel>().updateUserModel_api(uid);
      } catch (_) {}
      // ✅ 실제 결과로 성공/반려 구분. 반려(반경 안이나 폴리곤 밖)면 폴리곤 워치로 슬로프 진입을 잡는다.
      final live = Get.find<UserViewModel>().user.within_boundary == true;
      if (live) {
        await FieldLog.w('ui', 'enable_inside', '이미 스키장 안 → 자동 라이브온 성공');
      } else {
        _startFgPolygonWatch();
        await FieldLog.w('ui', 'enable_inside',
            '반경 안이나 폴리곤 밖(서버 반려) → 라이브 보류 · 폴리곤워치 가동');
      }
      debugPrint('[AutoLiveOn] 토글 ON 즉시시작 결과 live=$live');
    } catch (e) {
      debugPrint('[AutoLiveOn] 켤 때 즉시 시작 판정 실패: $e');
    }
  }

  // ── 도착 알림(블루 애로우 없는 저전력 모델): 반경 ENTER(백그라운드/완전종료) 시 로컬 알림 →
  //    사용자가 탭하면 포그라운드로 열리며 '스키장 경계 폴리곤' 기준으로 즉시 라이브온을 시도한다.
  //    (라이브온 판정은 반드시 경계 폴리곤 r.boundary만 사용 — 슬로프 폴리곤은 쓰지 않는다.)
  static const int _arrivalNotiId = 90001;

  /// 어느 isolate에서도 동작하도록 플러그인을 즉석 초기화해 '도착 알림'을 띄운다.
  /// (iOS 헤드리스/백그라운드에서 호출). rid로 캐시에서 리조트명을 찾아 제목에 넣는다.
  static Future<void> showArrivalNotification(int rid, {String? resortName}) async {
    try {
      final name = (resortName != null && resortName.trim().isNotEmpty)
          ? resortName.trim()
          : (await _resortNameFromPrefs(rid) ?? '스키장');
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ));
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'auto_liveon_arrival', '자동 라이브온',
          channelDescription: '스키장 도착 시 라이브 시작 안내',
          importance: Importance.max, priority: Priority.high),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );
      await plugin.show(_arrivalNotiId, '$name에 도착했어요.', '탭해서 바로 라이브온 해보세요!',
          details, payload: '{"type":"auto_liveon_enter","rid":$rid}');
    } catch (_) {}
  }

  /// prefs에 캐시된 리조트 목록(JSON)에서 rid의 이름을 best-effort로 찾는다(헤드리스 호출용).
  static Future<String?> _resortNameFromPrefs(int rid) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefResortsKey);
      if (raw == null || raw.isEmpty) return null;
      for (final m in (json.decode(raw) as List).whereType<Map>()) {
        final id = (m['resortId'] ?? m['resort_id']) as num?;
        if (id != null && id.toInt() == rid) {
          final n = (m['name'] ?? m['fullname'])?.toString();
          if (n != null && n.trim().isNotEmpty) return n.trim();
        }
      }
    } catch (_) {}
    return null;
  }

  /// 도착 알림 탭 → 포그라운드로 열린 직후 호출. '스키장 경계 폴리곤' 안이면 바로 라이브온을
  /// 시도하고, 아직 경계 밖이면 **딱 5초만** 경계 진입을 지켜본다(그 안에 들어오면 켬).
  Future<void> onArrivalTapped(int rid) async {
    try {
      if (!available.value) return;
      final uid = _myUserId;
      if (uid <= 0 || !Get.isRegistered<ResortHomeViewModel>()) return;
      if (Get.find<UserViewModel>().user.within_boundary == true) return;
      await _clearSuppressed(rid, reason: '도착알림 탭(사용자 의사표시)');
      await FieldLog.w('ui', 'arrival_tap', '도착알림 탭(resort=$rid) → 라이브온 시도');
      await _armArrivalWatch(uid);
    } catch (e) {
      await FieldLog.w('ui', 'arrival_tap', '도착알림 탭 처리 예외: $e');
    }
  }

  /// 도착 알림 탭 전용: '경계 폴리곤' 안이면 라이브온. 첫 위치가 경계 밖이면 **5초만** 더 지켜본다.
  /// (자동 라이브온 FG 토글과 무관한 일회성 워치 — 5초 뒤 자동 종료.)
  Future<void> _armArrivalWatch(int uid) async {
    _arrivalPosSub?.cancel();
    _arrivalWatchTimer?.cancel();

    Future<bool> tryLiveOn(Position pos) async {
      for (final r in _resorts) {
        final ring = r.boundary; // ★ 스키장 경계 폴리곤만 사용(슬로프 폴리곤 아님)
        if (ring != null &&
            ring.length >= 3 &&
            pointInPolygonRing(pos.latitude, pos.longitude, ring)) {
          _lastResortId = r.resortId;
          if (Get.find<UserViewModel>().user.within_boundary == true) return true;
          await Get.find<ResortHomeViewModel>().startLiveLocationService(user_id: uid);
          try {
            await Get.find<UserViewModel>().updateUserModel_api(uid);
          } catch (_) {}
          await FieldLog.w('ui', 'arrival_tap', '경계 폴리곤 안 → 라이브온');
          return true;
        }
      }
      return false;
    }

    void stop() {
      _arrivalPosSub?.cancel();
      _arrivalPosSub = null;
      _arrivalWatchTimer?.cancel();
      _arrivalWatchTimer = null;
    }

    try {
      _arrivalPosSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: 0),
      ).listen((pos) async {
        if (await tryLiveOn(pos)) stop();
      }, onError: (_) {});
      // 딱 5초만 지켜보고 종료(그 안에 경계 못 들어오면 포기 — 사용자 요구).
      _arrivalWatchTimer = Timer(const Duration(seconds: 5), () async {
        if (_arrivalPosSub != null) {
          await FieldLog.w('ui', 'arrival_tap', '5초 내 경계 진입 없음 → 워치 종료');
        }
        stop();
      });
      // 🚀 즉시 선판정: 고정밀 스트림 첫 fix를 기다리면 집안/콜드 상태에서 5초 안에 못 받아
      //    '이미 경계 안'인데도 놓친다(필드 확인). last-known(즉시) → current(빠름) 순으로
      //    바로 폴리곤 판정해, 이미 안이면 스트림 tick 없이 즉시 라이브온한다.
      () async {
        try {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null && _arrivalPosSub != null && await tryLiveOn(last)) {
            stop();
            return;
          }
        } catch (_) {}
        try {
          final cur = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 5),
          );
          if (_arrivalPosSub != null && await tryLiveOn(cur)) stop();
        } catch (_) {}
      }();
    } catch (_) {
      stop();
    }
  }

  Future<void> _registerGeofences() async {
    if (_resorts.isEmpty) return;
    // 네이티브가 읽을 user_id를 영속화(Android 포그라운드서비스가 check-wb 호출 시 사용).
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefUidKey, _myUserId);
    } catch (_) {}
    if (Platform.isAndroid) {
      await _registerGeofencesAndroidNative();
      return;
    }
    await _registerGeofencesIOS();
  }

  /// Android: 네이티브 GeofencingClient에 원형 지오펜스 등록(앱 종료 상태 대응).
  /// 폴리곤·uid·check-wb URL을 함께 넘겨 네이티브가 독립적으로 판정·마킹한다
  /// (Flutter SharedPreferences 교차 읽기 회피).
  Future<void> _registerGeofencesAndroidNative() async {
    try {
      // 멀티 지오펜스: 리조트의 각 원마다 OS 지오펜스 1개(id=resort_<rid>_<i>).
      final payload = <Map<String, dynamic>>[];
      for (final r in _resorts) {
        for (int i = 0; i < r.circles.length; i++) {
          final c = r.circles[i];
          payload.add({
            'id': 'resort_${r.resortId}_$i',
            'resort_id': r.resortId,
            'name': r.name,
            'latitude': c.lat,
            'longitude': c.lng,
            'radius': c.radius < 150 ? 150.0 : c.radius,
            if (r.boundary != null) 'boundary': r.boundary, // [[lng,lat],...]
          });
        }
      }
      await _androidChannel.invokeMethod('register', {
        'geofences': payload,
        'user_id': _myUserId,
        'check_wb_url': '${RankingAPI.baseUrl}/check-wb/',
      });
      // 현재 억제 세트를 네이티브에 동기화(앱 재시작/재등록 시 drift 방지).
      try {
        await _androidChannel.invokeMethod('setSuppressed', {
          'resort_ids': _suppressedResortIds.toList(),
        });
      } catch (_) {}
      _geofencesRegistered = true;
      await FieldLog.w('ui', 'geofence', 'Android 네이티브 지오펜스 ${payload.length}개 등록');
      debugPrint('[AutoLiveOn] (Android) 네이티브 지오펜스 ${payload.length}개 등록');
    } catch (e) {
      await FieldLog.w('ui', 'geofence', 'Android 네이티브 지오펜스 등록 실패: $e');
      debugPrint('[AutoLiveOn] (Android) 네이티브 지오펜스 등록 실패: $e');
    }
  }

  Future<void> _registerGeofencesIOS() async {
    try {
      // bg_geo 준비(이미 ready면 현재 상태 반환 — 멱등). 지오펜스만 모니터링.
      await bg.BackgroundGeolocation.ready(bg.Config(
        desiredAccuracy: bg.Config.DESIRED_ACCURACY_HIGH,
        // 저전력 리전 모니터링으로 지오펜스 감시(고정밀=연속 위치라 iOS 백그라운드
        // 위치 표시(파란 화살표)가 상시 노출됨). 스키장 반경 단위 감지엔 저전력으로 충분.
        geofenceModeHighAccuracy: false,
        // 지오펜스 감시 중에는 백그라운드 위치 표시(파란 화살표)를 끈다. 라이브 추적용
        // startBackgroundLocationService가 true로 켜두면 bg_geo 싱글톤에 잔존하므로 명시 false.
        showsBackgroundLocationIndicator: false,
        startOnBoot: true,
        stopOnTerminate: false,
        enableHeadless: true,
        logLevel: bg.Config.LOG_LEVEL_ERROR,
        backgroundPermissionRationale: bg.PermissionRationale(
          title: '{applicationName}가 백그라운드에서 위치를 사용하도록 허용할까요?',
          message: '스키장에 도착하면 자동으로 라이브를 켜기 위해 항상 위치 접근이 필요합니다.',
          positiveAction: '{backgroundPermissionOptionLabel}',
          negativeAction: '취소',
        ),
      ));

      // ready()는 1회성(apply-once)이라 라이브 추적용 config가 먼저 적용됐으면
      // showsBackgroundLocationIndicator=true가 bg_geo에 잔존한다. setConfig로 강제 재적용해
      // 지오펜스 모드에선 파란 화살표/고정밀을 확실히 끈다.
      try {
        await bg.BackgroundGeolocation.setConfig(bg.Config(
          showsBackgroundLocationIndicator: false,
          geofenceModeHighAccuracy: false,
        ));
      } catch (_) {}

      _bindListener();

      // 기존 것 제거 후 재등록(설정 변경/리조트 목록 갱신 대응).
      await bg.BackgroundGeolocation.removeGeofences();
      // 멀티 지오펜스: 리조트의 각 원마다 CLCircularRegion 1개(id=resort_<rid>_<i>).
      final geofences = <bg.Geofence>[];
      for (final r in _resorts) {
        for (int i = 0; i < r.circles.length; i++) {
          final c = r.circles[i];
          geofences.add(bg.Geofence(
            identifier: 'resort_${r.resortId}_$i',
            radius: c.radius < 150 ? 150 : c.radius, // OS 최소 반경 보정
            latitude: c.lat,
            longitude: c.lng,
            notifyOnEntry: true,
            notifyOnExit: true, // EXIT로 '진짜 이탈' 감지 → 수동-오프 억제 해제
            notifyOnDwell: false,
          ));
        }
      }
      await bg.BackgroundGeolocation.addGeofences(geofences);
      // startGeofences는 '이미 원 안'이면 가짜 ENTER를 쏘므로, 직후 ENTER를 진짜 재진입과
      // 구분할 수 있게 재등록 시각 기록(_onGeofence ENTER에서 12초 이내면 가짜로 간주).
      _lastGeofenceArmAt = DateTime.now();
      await bg.BackgroundGeolocation.startGeofences();
      _geofencesRegistered = true;
      // iOS 지오펜스가 실제로 무장됐는지 필드로그로 확인(백그라운드/완전종료 진단용).
      await FieldLog.w('ui', 'geofence',
          'iOS bg_geo 지오펜스 ${geofences.length}개 등록(startGeofences)');
      debugPrint('[AutoLiveOn] 지오펜스 ${geofences.length}개 등록');
    } catch (e) {
      await FieldLog.w('ui', 'geofence', 'iOS 지오펜스 등록 실패: $e');
      debugPrint('[AutoLiveOn] 지오펜스 등록 실패: $e');
    }
  }

  Future<void> _removeGeofences() async {
    if (!_geofencesRegistered) return;
    try {
      if (Platform.isAndroid) {
        await _androidChannel.invokeMethod('remove');
      } else {
        await bg.BackgroundGeolocation.removeGeofences();
      }
      _geofencesRegistered = false;
      debugPrint('[AutoLiveOn] 지오펜스 해제');
    } catch (e) {
      debugPrint('[AutoLiveOn] 지오펜스 해제 실패: $e');
    }
  }

  void _bindListener() {
    if (_listenerBound) return;
    bg.BackgroundGeolocation.onGeofence(_onGeofence);
    _listenerBound = true;
  }

  /// 라이브 세션 종료 직후(iOS) 지오펜스 감시와 onGeofence 리스너를 '다시' 세운다.
  ///
  /// ⚠️ iOS 완전먹통의 핵심 원인: 라이브 추적과 자동 라이브온 지오펜스가 **같은 bg_geo
  ///    싱글톤**을 공유한다. 라이브오프 시 `vm_resortHome.stopBackgroundLocationService()`가
  ///    `BackgroundGeolocation.stop()`(→지오펜스 감시 중단) + `removeListeners()`(→onGeofence
  ///    콜백 제거)를 호출하므로, 한 번 라이브를 끄면 그 뒤로 지오펜스가 영영 안 뜬다.
  ///    그래서 라이브오프 직후 이 메서드로 재무장한다(enabled일 때만).
  /// Android는 네이티브 GeofencingClient(bg_geo 무관)라 영향 없음 → iOS 전용.
  Future<void> reArmGeofencesAfterLiveStop() async {
    if (!Platform.isIOS) return;
    // 지오펜스는 '도착 라이브 알림'용 → arrivalNotify 켜져 있을 때만 재무장.
    if (!arrivalNotify.value || !available.value || _resorts.isEmpty) return;
    // removeListeners()로 실제 onGeofence 콜백이 날아갔으니, 재바인딩되도록 플래그를 리셋.
    _listenerBound = false;
    try {
      await _registerGeofencesIOS(); // ready(멱등)+리스너 재바인딩+addGeofences+startGeofences
      await FieldLog.w('ui', 'geofence', '라이브 종료 후 지오펜스 재무장(iOS)');
    } catch (e) {
      await FieldLog.w('ui', 'geofence', '라이브 종료 후 지오펜스 재무장 실패: $e');
    }
  }

  Future<void> _onGeofence(bg.GeofenceEvent event) async {
    final rid = _resortIdFromGeofenceId(event.identifier);
    if (rid == null) return;
    final idx = GeofenceAggregator.idxOf(event.identifier);

    if (event.action == 'EXIT') {
      // 리조트 단위 합산: 이 원을 빠져나가 '리조트의 모든 원 밖(≥1→0)'이 되면 = 진짜 스키장 이탈
      // → 억제 해제. 아직 다른 원 안(갈래 이동)이면 아무것도 안 함.
      final resortExit = await GeofenceAggregator.onExit(rid, idx);
      if (resortExit) {
        await _clearSuppressed(rid, reason: '리조트 EXIT(모든 원 밖)');
      }
      return;
    }
    if (event.action != 'ENTER') return;

    // 🔎 진단: OS가 전달한 '모든' ENTER를 먼저 찍는다(백그라운드 전달 여부 자체를 확인하려고).
    final bool fgNow =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    await FieldLog.w('ui', 'geofence',
        'RAW ENTER 수신(resort=$rid, idx=$idx, fg=$fgNow, arrival=${arrivalNotify.value})');

    _lastResortId = rid; // 수동오프 폴백 억제용
    // 원 안 집계(onEnter 0→≥1)는 **억제 해제 보조로만** 쓴다(알림 발송과 분리).
    // ⚠️ 과거엔 알림 발송을 이 집계에 묶었는데, iOS는 저전력 리전 모니터링에서 EXIT가 유실돼
    //    집계가 '원 안'으로 영구 박제되면 진짜 ENTER도 '이미 안'으로 무시돼 알림이 영영 안 떴다
    //    (필드로그 확인). → 알림은 아래 독립 게이트(available·arrival·non-fg·non-live·디바운스)로만.
    final resortEnter = await GeofenceAggregator.onEnter(rid, idx);

    if (!available.value || !arrivalNotify.value) return;

    final now = DateTime.now();
    // bg_geo 재등록 직후의 '가짜 ENTER'(이미 원 안이라 OS가 쏘는 것)는 알림/억제해제 모두 스킵.
    final synthetic = _lastGeofenceArmAt != null &&
        now.difference(_lastGeofenceArmAt!).inSeconds < 12;
    if (synthetic) {
      await FieldLog.w('ui', 'geofence', 'ENTER(재등록 직후 가짜, resort=$rid) → 스킵');
      return;
    }

    // 수동-오프 억제 처리: 진짜 재진입(0→≥1 전이)이면 해제, 전이가 아니면(집계상 이미 안)
    // 아직 억제 유지 → 알림도 보류(사용자가 수동으로 껐고 실제 재진입 신호가 약함).
    if (_suppressedResortIds.contains(rid)) {
      if (resortEnter) {
        await _clearSuppressed(rid, reason: 'ENTER(진짜 재진입)');
      } else {
        await FieldLog.w('ui', 'geofence', 'ENTER(억제중·전이아님, resort=$rid) → 알림 보류');
        return;
      }
    }

    // 간단 모델: 지오펜스 진입 → '도착 라이브 알림'만 띄운다. 라이브온은 사용자가 알림을 탭하면
    // (onArrivalTapped) 포그라운드에서 경계 폴리곤 기준으로 시도된다. 앱이 이미 포그라운드면
    // 알림은 생략('자동 라이브온(FG)' 토글이 켜져 있으면 폴리곤 워치가 이미 처리).
    final fg = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (fg) {
      await FieldLog.w('ui', 'geofence', '포그라운드 ENTER(resort=$rid) → 알림 생략');
      return;
    }

    // 이미 라이브 중이면 알림 불필요.
    try {
      if (Get.find<UserViewModel>().user.within_boundary == true) return;
    } catch (_) {}

    // 디바운스(원 안 집계와 무관, prefs 공유) — rid별 3분. 집계가 박제돼도 알림은 산다.
    if (!await GeofenceAggregator.tryArrivalNotify(rid)) {
      await FieldLog.w('ui', 'geofence', 'ENTER 알림 디바운스 스킵(resort=$rid)');
      return;
    }
    await showArrivalNotification(rid);
    await FieldLog.w('ui', 'geofence',
        '백그라운드 ENTER → 도착 알림 발송(resort=$rid, enter=$resortEnter)');
  }

  /// 지오펜스 id('resort_<rid>' 또는 'resort_<rid>_<i>')에서 리조트 id 추출.
  int? _resortIdFromGeofenceId(String id) {
    final parts = id.split('_'); // ['resort','<rid>', ('<i>')]
    if (parts.length >= 2) return int.tryParse(parts[1]);
    return null;
  }

  double _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
    const earth = 6371000.0;
    double toRad(double d) => d * math.pi / 180.0;
    final dLat = toRad(lat2 - lat1);
    final dLng = toRad(lng2 - lng1);
    final a = (1 - math.cos(dLat)) / 2 +
        math.cos(toRad(lat1)) * math.cos(toRad(lat2)) * (1 - math.cos(dLng)) / 2;
    return 2 * earth * math.asin(math.min(1.0, math.sqrt(a)));
  }
}

/// 리조트 단위 지오펜스 ENTER/EXIT 합산(멀티 원 지원).
///
/// 리조트에 원이 여러 개면, 타는 중에 원↔원 경계를 넘을 때마다 per-circle ENTER/EXIT가 터져
/// 세션 중에 수동오프가 풀리거나 중복 기록이 날 수 있다. 이를 막기 위해 '이 리조트의 원들 중
/// 지금 몇 개 안에 있나'를 prefs에 저장하고, **리조트 레벨 전이**(밖→안 0→≥1, 안→밖 ≥1→0)만
/// 의미 있는 ENTER/EXIT로 취급한다. 원 1개 리조트는 자연히 N=1 특수 케이스가 된다.
///
/// 메인 isolate(`_onGeofence`)와 iOS 완전종료 헤드리스가 공유하므로 **반드시 prefs 기반**이다.
class GeofenceAggregator {
  static const String _prefInsideKey = 'auto_liveon_inside_circles'; // {"rid":[idx,...]}
  static const String _prefActiveKey = 'auto_liveon_last_active_ms';
  static const String _prefSuppressedKey = 'auto_liveon_suppressed'; // [rid,...] (구형 map 호환)
  static const String _prefArrivalNotiKey = 'auto_liveon_last_arrival_ms'; // {"rid":ms}

  /// 비활성 이 시간 초과면 집합 신선도 상실(폰 방전/완전종료 뒤 재방문) → 전부 비움.
  /// 그래야 재방문 ENTER가 '밖→안'으로 잡혀 억제 자동복구된다. 라이딩 중엔 markActive가 갱신.
  static const int _staleMs = 2 * 60 * 60 * 1000; // 2h

  static int? ridOf(String id) {
    final parts = id.split('_'); // resort_<rid>_<i>
    return parts.length >= 2 ? int.tryParse(parts[1]) : null;
  }

  static int idxOf(String id) {
    final parts = id.split('_');
    return parts.length >= 3 ? (int.tryParse(parts[2]) ?? 0) : 0;
  }

  static Map<int, Set<int>> _load(SharedPreferences p) {
    final out = <int, Set<int>>{};
    try {
      final raw = p.getString(_prefInsideKey);
      if (raw != null && raw.isNotEmpty) {
        (json.decode(raw) as Map).forEach((k, v) {
          final rid = int.tryParse(k.toString());
          if (rid != null && v is List) {
            out[rid] = v.whereType<num>().map((e) => e.toInt()).toSet();
          }
        });
      }
    } catch (_) {}
    return out;
  }

  static Future<void> _save(SharedPreferences p, Map<int, Set<int>> m) async {
    try {
      await p.setString(_prefInsideKey,
          json.encode(m.map((k, v) => MapEntry(k.toString(), v.toList()))));
    } catch (_) {}
  }

  static void _dropIfStale(SharedPreferences p, Map<int, Set<int>> m) {
    final last = p.getInt(_prefActiveKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (last > 0 && now - last > _staleMs) m.clear();
  }

  /// 앱이 살아있는 동안 주기적으로 호출 — 비활성 시간 측정 기준점.
  static Future<void> markActive() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_prefActiveKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  static Future<void> _touch(SharedPreferences p) async {
    try {
      await p.setInt(_prefActiveKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// ENTER 처리. **리조트 레벨 '밖→안(0→≥1)' 전이면 true**(= 진짜 도착). 원↔원 이동이면 false.
  static Future<bool> onEnter(int rid, int idx) async {
    final p = await SharedPreferences.getInstance();
    final m = _load(p);
    _dropIfStale(p, m); // 직전 활동 이후 2h+ 공백이면 신선도 상실 → 밖으로 간주(리셋)
    final set = m.putIfAbsent(rid, () => <int>{});
    final wasEmpty = set.isEmpty;
    set.add(idx);
    await _save(p, m);
    await _touch(p);
    return wasEmpty;
  }

  /// EXIT 처리. **리조트 레벨 '안→밖(≥1→0)' 전이면 true**(= 진짜 이탈). 아직 다른 원 안이면 false.
  static Future<bool> onExit(int rid, int idx) async {
    final p = await SharedPreferences.getInstance();
    final m = _load(p);
    await _touch(p);
    final set = m[rid];
    if (set == null || set.isEmpty) return false;
    set.remove(idx);
    final nowEmpty = set.isEmpty;
    if (nowEmpty) m.remove(rid);
    await _save(p, m);
    return nowEmpty;
  }

  /// 도착 알림 디바운스(**원 안 집계와 완전 분리**, prefs 기반이라 모든 isolate 공유).
  /// iOS는 저전력 리전 모니터링에서 EXIT가 유실돼 '원 안 집계'가 영구 박제될 수 있다. 과거엔
  /// 알림 발송을 그 집계(0→≥1 전이)에 묶어서, 집계가 박제되면 진짜 ENTER도 '이미 안'으로
  /// 무시돼 알림이 영영 안 떴다(필드 확인). → 알림은 이 rid별 디바운스만으로 판단한다.
  /// windowMs 이내 재알림이면 false(스킵). 허용되면 now로 기록하고 true. 재무장 직후의
  /// 가짜 ENTER/경계 깜빡임 중복도 이 창으로 흡수된다.
  static Future<bool> tryArrivalNotify(int rid,
      {int windowMs = 3 * 60 * 1000}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final map = <String, int>{};
      final raw = p.getString(_prefArrivalNotiKey);
      if (raw != null && raw.isNotEmpty) {
        (json.decode(raw) as Map).forEach((k, v) {
          if (v is num) map[k.toString()] = v.toInt();
        });
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = map['$rid'] ?? 0;
      if (last > 0 && now - last < windowMs) return false;
      map['$rid'] = now;
      await p.setString(_prefArrivalNotiKey, json.encode(map));
      return true;
    } catch (_) {
      return true; // prefs 실패 시엔 알림을 보내는 쪽(놓치는 것보다 낫다).
    }
  }

  /// 콜드부팅/토글 등에서 전체 리셋(밖으로 간주).
  static Future<void> clearAll() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_prefInsideKey);
    } catch (_) {}
  }

  /// 반경 원엔 들어왔지만 서버가 '폴리곤 밖'이라 라이브를 반려했을 때 호출.
  /// 이 리조트의 '원 안' 박제를 풀어, 다음 ENTER(앱 재시작 시 OS가 쏘는 재진입 포함)가
  /// 다시 '밖→안(0→≥1)'으로 잡혀 라이브온을 재시도하게 한다(iOS 원-ENTER 死고리 우회).
  static Future<void> markOutside(int rid) async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = _load(p);
      if (m.remove(rid) != null) {
        await _save(p, m);
      }
    } catch (_) {}
  }

  // ── 억제 세트(완전종료 헤드리스에서 prefs 직접 접근용) ──
  static Set<int> _loadSuppressed(SharedPreferences p) {
    final out = <int>{};
    try {
      final raw = p.getString(_prefSuppressedKey);
      if (raw != null && raw.isNotEmpty) {
        final d = json.decode(raw);
        if (d is List) {
          for (final e in d.whereType<num>()) out.add(e.toInt());
        } else if (d is Map) {
          d.forEach((k, _) {
            final rid = int.tryParse(k.toString());
            if (rid != null) out.add(rid);
          });
        }
      }
    } catch (_) {}
    return out;
  }

  static Future<bool> isSuppressed(int rid) async {
    final p = await SharedPreferences.getInstance();
    return _loadSuppressed(p).contains(rid);
  }

  static Future<void> clearSuppressed(int rid) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = _loadSuppressed(p);
      if (s.remove(rid)) {
        await p.setString(_prefSuppressedKey, json.encode(s.toList()));
      }
    } catch (_) {}
  }
}

/// 지오펜스 원 하나(중심+반경).
class _GeoCircle {
  final double lat, lng, radius;
  const _GeoCircle(this.lat, this.lng, this.radius);
  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'radius': radius};
  static _GeoCircle? fromJson(Map m) {
    final lat = (m['lat'] as num?)?.toDouble();
    final lng = (m['lng'] as num?)?.toDouble();
    final r = (m['radius'] as num?)?.toDouble();
    if (lat == null || lng == null || r == null || r <= 0) return null;
    return _GeoCircle(lat, lng, r);
  }
}

class _ResortGeofence {
  final int resortId;
  final String name;

  /// 대표 원(첫 원) — 하위호환/표시용.
  final double latitude;
  final double longitude;
  final double radius;

  /// 멀티 지오펜스 원 목록(최소 1개). 리조트의 여러 입구/베이스를 각각 깨운다.
  final List<_GeoCircle> circles;

  /// 경계 폴리곤 ring([lng,lat] 좌표 리스트). 없으면 null → 원(반경)으로 판정.
  final List<List<double>>? boundary;

  _ResortGeofence({
    required this.resortId,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radius,
    required this.circles,
    this.boundary,
  });

  Map<String, dynamic> toJson() => {
        'resort_id': resortId,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'radius': radius,
        'geofences': circles.map((c) => c.toJson()).toList(),
        if (boundary != null)
          'boundary': {
            'type': 'Polygon',
            'coordinates': [boundary]
          },
      };

  static List<List<double>>? _parseRing(dynamic boundaryJson) {
    try {
      if (boundaryJson is! Map) return null;
      final coords = boundaryJson['coordinates'];
      if (coords is! List || coords.isEmpty) return null;
      final ring = coords[0];
      if (ring is! List || ring.length < 3) return null;
      return ring
          .map<List<double>>((p) =>
              [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
          .toList();
    } catch (_) {
      return null;
    }
  }

  static _ResortGeofence? fromJson(Map m) {
    try {
      final rid = (m['resort_id'] as num?)?.toInt();
      if (rid == null) return null;
      // 멀티 지오펜스 원 목록.
      final circles = <_GeoCircle>[];
      final gfs = m['geofences'];
      if (gfs is List) {
        for (final g in gfs) {
          if (g is Map) {
            final c = _GeoCircle.fromJson(g);
            if (c != null) circles.add(c);
          }
        }
      }
      double lat = (m['latitude'] as num?)?.toDouble() ?? 0;
      double lng = (m['longitude'] as num?)?.toDouble() ?? 0;
      double rad = (m['radius'] as num?)?.toDouble() ?? 0;
      if (circles.isEmpty) {
        // 구버전/단일 필드 폴백.
        if (rad <= 0) return null;
        circles.add(_GeoCircle(lat, lng, rad));
      } else {
        // 대표값은 첫 원.
        lat = circles.first.lat;
        lng = circles.first.lng;
        rad = circles.first.radius;
      }
      return _ResortGeofence(
        resortId: rid,
        name: (m['name'] as String?) ?? '',
        latitude: lat,
        longitude: lng,
        radius: rad,
        circles: circles,
        boundary: _parseRing(m['boundary']),
      );
    } catch (_) {
      return null;
    }
  }
}
