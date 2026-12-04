import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:com.snowlive/mobile/service/field_log.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_mainHome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// 자동 라이브온 — **단순화 재작성본**.
///
/// 기능은 딱 이것뿐이다(사용자 확정):
///   1. 스키장 반경(지오펜스)에 **진입**하면 푸시 알림.
///   2. **라이브 중이면** 알림을 주지 않는다.
///   3. 알림을 **탭하면** 앱이 열리고 라이브온 된다.
///
/// 구현: bg_geo를 전혀 쓰지 않는다. iOS/Android 모두 **OS 표준 네이티브 지오펜스**를
///   `MethodChannel('snowlive/geofence')`로 등록한다.
///   - iOS: CLLocationManager 리전 모니터링(AppDelegate). 진입 시 네이티브가 로컬 푸시.
///   - Android: GeofencingClient + BroadcastReceiver. 진입 시 네이티브가 로컬 푸시.
///   - '라이브 중'은 [setLive]로 네이티브에 저장 → 네이티브가 진입 알림을 억제.
///   - 탭 → 네이티브가 rid 저장 + (앱 떠 있으면) arrivalTap 전달 → [onArrivalTapped]로 라이브온.
///
/// 제거된 것: FG 폴리곤 자동 라이브온, 수동오프 억제(suppress), 지오펜스 원 합산(aggregator),
///   헤드리스 라이딩 자동기록, bg_geo. (라이딩 추적은 수동 라이브만 — vm_resortHome 소유.)
class AutoLiveOnService extends GetxService {
  static AutoLiveOnService get to => Get.find<AutoLiveOnService>();

  /// '스키장 도착 푸시 알림 받기' 토글(로컬 영속).
  static const String _prefArrivalKey = 'auto_liveon_arrival_enabled';
  /// 어드민 노출범위(available)의 마지막 성공값(오프라인/일시오류에도 최근값 유지용).
  static const String _prefAvailableKey = 'auto_liveon_available_cached';
  /// 수동 라이브온 성공 후 '알림 받을까요?' 유도를 이미 띄웠는지(기기 단위 1회).
  static const String _prefPromptedKey = 'auto_liveon_prompt_asked';
  static const String _prefResortsKey = 'auto_liveon_resorts'; // 폴리곤 포함 로컬 영구 캐시

  static const MethodChannel _channel = MethodChannel('snowlive/geofence');
  static const MethodChannel _batteryChannel = MethodChannel('detect_battery_saver');

  final RankingAPI _api = RankingAPI();

  /// 어드민이 이 유저에게 자동 라이브온을 열어줬는지(설정 토글 노출 여부).
  final RxBool available = false.obs;

  /// 테스터(테스트계정) 여부 — 노출모드와 무관, 서버 is_test_user로만 판정.
  /// 필드테스트 로그 버튼 게이트에만 쓴다.
  final RxBool isTester = false.obs;

  /// '스키장 도착 푸시 알림' 토글.
  final RxBool arrivalNotify = false.obs;

  final List<_ResortGeofence> _resorts = <_ResortGeofence>[];
  bool _handlerBound = false;

  // 콜드스타트 대응: 완전종료 상태에서 알림 탭으로 앱이 켜지면 네이티브가 rid를 보관하고
  // Dart가 소비한다. 그런데 그 순간엔 스플래시/로그인 중이라 홈(ResortHomeViewModel)이 아직
  // 없어 라이브온을 바로 못 건다. 그래서 rid를 여기 보관했다가 '앱 준비 완료'가 될 때까지
  // 기다렸다 라이브온한다(기다리지 않고 버리던 게 자동 라이브온 미작동의 원인).
  int _pendingArrivalRid = 0;
  bool _armingPending = false;

  /// 자동 라이브온을 걸 수 있는 준비 상태(로그인 + 홈 뷰모델 등록).
  bool get _appReadyForLiveOn =>
      _myUserId > 0 && Get.isRegistered<ResortHomeViewModel>();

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
    _loadLocal();
    _bindArrivalTapHandler();
    // 콜드스타트(알림 탭으로 앱이 켜진 경우): 네이티브가 보관한 rid를 당겨 처리.
    Future.delayed(const Duration(milliseconds: 1500), _consumePendingArrival);
  }

  @override
  void onClose() {
    super.onClose();
  }

  void _bindArrivalTapHandler() {
    if (_handlerBound) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'arrivalTap') {
        final a = call.arguments;
        final rid = (a is Map) ? (a['rid'] as num?)?.toInt() : null;
        if (rid != null) _queueArrival(rid);
      }
      return null;
    });
  }

  Future<void> _consumePendingArrival() async {
    try {
      final rid = await _channel.invokeMethod<int>('consumePendingArrival');
      if (rid != null && rid > 0) _queueArrival(rid);
    } catch (_) {}
  }

  /// 도착 rid를 접수해 '앱 준비 완료'까지 기다렸다 라이브온한다.
  /// 완전종료→알림 탭 콜드스타트에선 접수 시점에 홈/로그인이 아직 없으므로 즉시 실행하면
  /// 유실된다 → 보관 후 준비될 때까지 폴링.
  void _queueArrival(int rid) {
    if (rid <= 0) return;
    _pendingArrivalRid = rid;
    _tryFlushPendingArrival();
  }

  Future<void> _tryFlushPendingArrival() async {
    if (_armingPending) return;
    if (_pendingArrivalRid <= 0) return;
    _armingPending = true;
    try {
      // 콜드스타트: 스플래시→로그인→홈 빌드가 끝날 때까지 최대 ~90초 대기.
      const maxTries = 90;
      for (int i = 0; i < maxTries; i++) {
        if (_appReadyForLiveOn) break;
        await Future.delayed(const Duration(seconds: 1));
      }
      if (_appReadyForLiveOn && _pendingArrivalRid > 0) {
        final rid = _pendingArrivalRid;
        _pendingArrivalRid = 0;
        await onArrivalTapped(rid);
      } else {
        await FieldLog.w('ui', 'arrival_tap',
            '콜드스타트 준비 대기 타임아웃(rid=$_pendingArrivalRid) → 다음 resume에서 재시도');
      }
      // 준비 안 돼 타임아웃이면 _pendingArrivalRid를 유지 → logArmedStateOnResume에서 재시도.
    } finally {
      _armingPending = false;
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      arrivalNotify.value = prefs.getBool(_prefArrivalKey) ?? false;
      // 어드민 노출범위 마지막값(오프라인 콜드스타트에도 최근 상태 유지).
      available.value = prefs.getBool(_prefAvailableKey) ?? false;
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
    } catch (_) {
      arrivalNotify.value = false;
    }
  }

  Future<void> _persistResorts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _prefResortsKey, json.encode(_resorts.map((r) => r.toJson()).toList()));
    } catch (_) {}
  }

  /// 로그인/스플래시 완료 + **앱 포그라운드 복귀마다** 호출. 서버에서 available(어드민 노출범위)
  /// 과 resorts를 받아 갱신하고, 무장 상태를 네이티브/OS에 반영한다.
  ///
  /// ⚠️ 어드민 킬스위치의 핵심: 서버가 available=false(전체OFF거나 비테스터인데 테스터만ON)면
  /// 지오펜스를 해제하고 네이티브 '작동허용' 플래그를 내린다 → 스토어 배포본도 어드민에서 즉시
  /// 끌 수 있다. 단, **네트워크 실패 시엔 상태를 바꾸지 않는다**(오프라인이 기능을 임의로 끄면
  /// 안 되므로 마지막 성공값 유지).
  Future<void> refreshFromServer() async {
    final uid = _myUserId;
    if (uid <= 0) {
      // 아직 로그인 전 — 상태를 임의로 끄지 않고 마지막값 유지. 네이티브 플래그만 현상태로 반영.
      await _applyArmState();
      return;
    }
    try {
      final res = await _api.autoLiveonConfig(uid);
      if (!res.success || res.data is! Map) {
        await FieldLog.w('ui', 'config', 'refresh 실패(응답불량) → 상태 유지');
        await _applyArmState();
        return;
      }
      final data = res.data as Map<String, dynamic>;
      available.value = data['auto_liveon_available'] == true;
      isTester.value = data['is_tester'] == true;
      _resorts
        ..clear()
        ..addAll(((data['resorts'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => _ResortGeofence.fromJson(m))
            .where((g) => g != null)
            .cast<_ResortGeofence>());
      await _persistResorts();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefAvailableKey, available.value);
      } catch (_) {}
    } catch (e) {
      debugPrint('[AutoLiveOn] refreshFromServer 오류: $e');
      await FieldLog.w('ui', 'config', 'refresh 예외 → 상태 유지: $e');
      await _applyArmState(); // 네트워크 실패 — 마지막값 그대로 반영(끄지 않음)
      return;
    }
    await _applyArmState();
  }

  /// 현재 available·arrivalNotify를 바탕으로 **네이티브 작동허용 플래그 + 지오펜스 등록/해제**를
  /// 일괄 적용한다. effective = 어드민 노출(available) && 유저 토글(arrivalNotify).
  Future<void> _applyArmState() async {
    final effective = available.value && arrivalNotify.value;
    // 네이티브 킬스위치: 진입 핸들러가 이 플래그가 꺼져 있으면 푸시를 억제한다(OS에 지오펜스가
    // 남아 있어도 안 쏨). 어드민 OFF → 다음 refresh 때 false로 내려가 즉시 무력화.
    try {
      await _channel.invokeMethod('setArrivalEnabled', {'enabled': effective});
    } catch (_) {}
    await FieldLog.w('ui', 'config',
        'available=${available.value} arrival=${arrivalNotify.value} effective=$effective resorts=${_resorts.length}');
    if (effective && _resorts.isNotEmpty) {
      await _registerGeofences();
    } else {
      await _removeGeofences();
    }
  }

  /// [토글] '스키장 도착 푸시 알림'. 켜면 지오펜스 등록, 끄면 해제.
  Future<void> setArrivalNotify(bool on) async {
    arrivalNotify.value = on;
    await FieldLog.w('ui', 'toggle', '도착 푸시 알림 ${on ? "ON" : "OFF"} (available=${available.value})');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefArrivalKey, on);
    } catch (_) {}
    await _applyArmState();
  }

  /// 권한 선확보: '항상 위치 허용' + (Android) 배터리 최적화 예외.
  /// 배터리 최적화가 걸려 있으면 안드로이드가 백그라운드 지오펜스 전달을 무기한 미뤄
  /// 알림이 안 온다 → 토글 켤 때 반드시 예외를 요청한다.
  Future<void> ensureAutoLiveOnPrereqs() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      // '항상 허용'까지 올리려 한 번 더 요청(iOS/AOS 모두 백그라운드 지오펜스 필수).
      if (perm == LocationPermission.whileInUse) {
        perm = await Geolocator.requestPermission();
      }
    } catch (_) {}
    if (Platform.isAndroid) {
      try {
        final ignoring = await _batteryChannel
                .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
            false;
        if (!ignoring) {
          await _batteryChannel.invokeMethod('requestIgnoreBatteryOptimizations');
        }
      } catch (_) {}
    }
  }

  /// 앱 포그라운드 복귀(resume)마다 '무장 상태'를 **무조건 1줄** 기록하고, 켜져 있으면 재등록.
  ///
  /// 왜: 기존엔 콜드런치/홈패치/토글/실제 ENTER 때만 로그가 찍혀, '토글 켠 채 백그라운드로
  /// 내리고 밖에 나갔다 오는' 테스트에선 로그가 한 줄도 안 남아 원인 진단이 불가능했다.
  /// resume마다 available/arrival/권한/리조트수를 남기고, 무장 상태면 네이티브 재등록을
  /// 호출한다(iOS는 monitored 개수+권한, Android는 등록 성공/실패를 네이티브 로그에 남김).
  Future<void> logArmedStateOnResume() async {
    try {
      String perm = 'unknown';
      try {
        perm = (await Geolocator.checkPermission()).toString();
      } catch (_) {}
      // 서버에서 available(어드민 노출범위)을 재확인 → 어드민이 끄면 다음 포그라운드 때 즉시 해제.
      // (refreshFromServer가 _applyArmState로 네이티브 플래그 + 등록/해제까지 처리)
      await refreshFromServer();
      await FieldLog.w(
          'ui',
          'armed',
          'available=${available.value} arrival=${arrivalNotify.value} '
              'perm=$perm resorts=${_resorts.length} tester=${isTester.value}');
      if (available.value && arrivalNotify.value && _resorts.isNotEmpty) {
        await _logPositionVsGeofences();
      }
      // 백업: 도착알림 탭이 arrivalTap 채널로 즉시 전달되지 못한 경우를 대비해, 포그라운드 복귀마다
      // 네이티브가 보관한 pendingRid를 당겨 처리한다(있으면 onArrivalTapped로 라이브온 시도).
      await _consumePendingArrival();
      // 콜드스타트에서 준비 전 접수돼 아직 못 건 rid가 남아 있으면 지금(홈 준비 후) 재시도.
      await _tryFlushPendingArrival();
    } catch (_) {}
  }

  /// 진단: 등록 시점의 디바이스 위치 vs 지오펜스. iOS/Android 모두 '밖→안' 전이에만 ENTER를
  /// 주므로, 등록 순간 이미 '안'이면 ENTER가 영영 안 온다. 좌표가 실제 리조트와 어긋났는지도
  /// 이 한 줄로 드러난다(inside / 가장 가까운 경계까지 거리·반경).
  Future<void> _logPositionVsGeofences() async {
    try {
      Position? pos = await Geolocator.getLastKnownPosition();
      pos ??= await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.medium)
          .timeout(const Duration(seconds: 6));
      double bestEdge = double.infinity;
      String bestId = '-';
      double bestDist = 0, bestR = 0;
      bool anyInside = false;
      for (final r in _resorts) {
        for (int i = 0; i < r.circles.length; i++) {
          final c = r.circles[i];
          final d = _haversineMeters(pos.latitude, pos.longitude, c.lat, c.lng);
          if (d <= c.radius) anyInside = true;
          final edge = d - c.radius; // 음수면 안쪽
          if (edge < bestEdge) {
            bestEdge = edge;
            bestId = 'resort_${r.resortId}_$i';
            bestDist = d;
            bestR = c.radius;
          }
        }
      }
      await FieldLog.w(
          'ui',
          'geo_pos',
          'pos=(${pos.latitude.toStringAsFixed(5)},${pos.longitude.toStringAsFixed(5)}) '
              'inside=$anyInside nearest=$bestId dist=${bestDist.toStringAsFixed(0)}m '
              'radius=${bestR.toStringAsFixed(0)}m edge=${bestEdge.toStringAsFixed(0)}m');
    } catch (e) {
      await FieldLog.w('ui', 'geo_pos', '위치 조회 실패: $e');
    }
  }

  /// 라이브 상태를 네이티브에 전달 → 라이브 중이면 네이티브가 진입 푸시를 억제한다.
  /// vm_resortHome 라이브온/오프 시 호출.
  Future<void> setLive(bool live) async {
    try {
      await _channel.invokeMethod('setLive', {'live': live});
    } catch (_) {}
  }

  /// 라이브 세션 종료(수동/경계이탈) 직후 호출(vm_resortHome). **라이브 플래그만 내린다.**
  /// → 네이티브가 다음 '밖→안' 진입에 다시 도착 푸시를 준다(= 재무장).
  ///
  /// ⚠️ 여기서 지오펜스를 **재등록하지 않는다**: 네이티브 지오펜스는 OS에 그대로 등록돼 있고,
  /// 재등록하면 (Android INITIAL_TRIGGER_ENTER / iOS requestState) '아직 스키장 안'인 상태에서
  /// ENTER가 즉시 또 떠 **라이브오프 직후 도착 푸시가 바로 뜨는** 부작용이 난다. setLive(false)만으로
  /// 충분하다(등록은 토글 ON·resume·앱시작 때 이미 보장됨).
  Future<void> reArmGeofencesAfterLiveStop() async {
    await setLive(false);
  }

  /// (구) 수동오프 억제 — 억제 로직은 제거됐다. 라이브 플래그만 내린다.
  Future<void> suppressAfterManualOff() async {
    await setLive(false);
  }

  Future<void> _registerGeofences() async {
    if (_resorts.isEmpty) return;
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
        });
      }
    }
    try {
      await _channel.invokeMethod('register', {'geofences': payload});
      await FieldLog.w('ui', 'geofence', '네이티브 지오펜스 ${payload.length}개 등록 요청');
    } catch (e) {
      await FieldLog.w('ui', 'geofence', '지오펜스 등록 실패: $e');
    }
  }

  Future<void> _removeGeofences() async {
    try {
      await _channel.invokeMethod('remove');
    } catch (_) {}
  }

  /// 수동 라이브온 '성공' 직후 1회: 도착 알림을 **기본 ON으로 켠다(묻지 않음)**.
  /// 유저가 원치 않으면 더보기-설정-알림에서 직접 끄면 된다.
  /// 조건: available && 알림 꺼짐 && 미처리(설치 후 최초 1회).
  /// (다이얼로그를 띄우지 않으므로 중첩 다이얼로그로 로딩 스피너가 안 닫히던 문제도 사라진다.)
  Future<void> promptEnableAfterManualLiveOn() async {
    try {
      if (!available.value || arrivalNotify.value) return;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefPromptedKey) == true) return;
      await prefs.setBool(_prefPromptedKey, true);
      // 묻지 않고 기본 ON. 권한/배터리 선확보 후 지오펜스 등록.
      await ensureAutoLiveOnPrereqs();
      await setArrivalNotify(true);
    } catch (e) {
      debugPrint('[AutoLiveOn] promptEnableAfterManualLiveOn 오류: $e');
    }
  }

  /// 도착 알림 탭 → 포그라운드로 열린 직후 호출. **탭 = 도착 확정**이므로 재게이트 없이 바로 라이브온.
  /// (과거엔 '경계 폴리곤/원 안인지' 5초 재검사했는데, 지오펜스 원이 작고(예: 50m) GPS가 몇 m 밖으로
  ///  튀면 라이브온이 안 켜졌다. 서버 check-wb가 실제 위치를 검증하므로 여기선 바로 시작한다.)
  Future<void> onArrivalTapped(int rid) async {
    // 가드보다 먼저 남겨서 '탭이 Dart까지 왔는지'를 항상 확인한다(진단).
    await FieldLog.w('ui', 'arrival_tap', '도착알림 탭 수신(resort=$rid)');
    try {
      final uid = _myUserId;
      if (uid <= 0 || !Get.isRegistered<ResortHomeViewModel>()) {
        await FieldLog.w('ui', 'arrival_tap',
            '스킵: uid=$uid vmRegistered=${Get.isRegistered<ResortHomeViewModel>()}');
        return;
      }
      // 1) 메인홈으로. 설정 등 위에 쌓인 화면을 전부 닫고(first route=메인홈까지 pop) 홈 탭(0)으로.
      try {
        final nav = Get.key.currentState;
        if (nav != null && nav.canPop()) {
          Get.until((route) => route.isFirst); // 설정·알림 등 푸시된 화면 모두 닫기
        }
      } catch (_) {}
      try {
        if (Get.isRegistered<MainHomeViewModel>()) {
          Get.find<MainHomeViewModel>().onItemTapped(0); // 하단 홈 탭 선택
        }
      } catch (_) {}

      final vm = Get.find<ResortHomeViewModel>();
      // 이미 라이브 추적 중이면 중복 시작만 방지(진짜 세션 기준 — within_boundary 플래그만으로 막지 않는다).
      if (vm.isPositionStreamActive) {
        await FieldLog.w('ui', 'arrival_tap', '이미 라이브 추적 중 → 홈탭 이동만');
        return;
      }
      // 2) 라이브온. 수동 라이브온과 동일하게 로딩 스피너를 띄운다. 서버 check-wb가 위치 검증.
      CustomFullScreenDialog.showDialog();
      try {
        await vm.startLiveLocationService(user_id: uid);
        try {
          await Get.find<UserViewModel>().updateUserModel_api(uid);
        } catch (_) {}
      } finally {
        CustomFullScreenDialog.cancelDialog();
      }
      await FieldLog.w('ui', 'arrival_tap',
          '홈탭 이동 + 라이브온 시도 완료(within_boundary=${Get.find<UserViewModel>().user.within_boundary})');
    } catch (e) {
      await FieldLog.w('ui', 'arrival_tap', '처리 예외: $e');
    }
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
  final double latitude;
  final double longitude;
  final double radius;
  final List<_GeoCircle> circles;
  final List<List<double>>? boundary; // ring [lng,lat]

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
        if (rad <= 0) return null;
        circles.add(_GeoCircle(lat, lng, rad));
      } else {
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
