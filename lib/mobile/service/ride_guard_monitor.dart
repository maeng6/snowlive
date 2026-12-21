import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'package:com.snowlive/core/util/pushNoitification.dart';
import 'package:com.snowlive/mobile/util/ride_log_recorder.dart';

/// 라이브(라이딩 기록) 중, **기록을 끊어먹을 수 있는 기기 상태 변화**를 감지해
/// 로컬 푸시로 즉시 경고한다. 삼성 등 백그라운드 kill로 세션이 통째 유실되기 전에
/// 유저가 되돌릴 수 있게 하는 안전망.
///
/// 감지 대상(각 사유 **세션당 1회만** 알림 — 스팸 방지):
///  1) 위치 권한이 '항상 허용'에서 떨어짐(사용 중/거부) → 백그라운드 위치 끊김 = 기록 중단 위험
///  2) 배터리 절약(저전력) 모드가 **라이브 시작 후** 켜짐 → OEM이 앱을 강제 종료 → 기록 안 됨
///
/// 라이브온 시 [start], 라이브오프 시 [stop]. (vm_resortHome 포그라운드 위치 수명주기에 연결)
class RideGuardMonitor {
  RideGuardMonitor._();
  static final RideGuardMonitor instance = RideGuardMonitor._();

  static const MethodChannel _batteryCh = MethodChannel('detect_battery_saver');
  static const Duration _interval = Duration(seconds: 15);

  Timer? _timer;
  bool _running = false;
  bool _startedAlways = false; // 시작 시 위치권한이 '항상 허용'이었는지
  bool _startedSaverOn = false; // 시작 시 이미 절약모드였는지(그땐 알림 안 함)
  bool _notifiedPerm = false;
  bool _notifiedSaver = false;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _notifiedPerm = false;
    _notifiedSaver = false;
    try {
      final p = await Geolocator.checkPermission();
      _startedAlways = (p == LocationPermission.always);
    } catch (_) {
      _startedAlways = false;
    }
    try {
      _startedSaverOn = (await _batteryCh.invokeMethod('isBatterySaverOn')) == true;
    } catch (_) {
      _startedSaverOn = false;
    }
    _timer = Timer.periodic(_interval, (_) => _tick());
  }

  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick() async {
    if (!_running) return;

    // 1) 위치 권한 강등: 시작 땐 '항상'이었는데 지금은 아님.
    if (_startedAlways && !_notifiedPerm) {
      try {
        final p = await Geolocator.checkPermission();
        if (p != LocationPermission.always) {
          _notifiedPerm = true;
          RideLogRecorder.instance.log('📍 [경고] 라이브 중 위치권한 강등 감지: $p → 로컬푸시');
          await PushNotification.showSimpleNotification(
            title: '⚠️ 위치 권한이 꺼졌어요',
            body: '라이딩 기록이 중단될 수 있어요. 위치 권한을 "항상 허용"으로 바꿔주세요.',
            payload: 'ride_guard_perm',
          );
        }
      } catch (_) {}
    }

    // 2) 배터리 절약(저전력) 모드가 라이브 시작 후 켜짐.
    if (!_startedSaverOn && !_notifiedSaver) {
      try {
        final on = (await _batteryCh.invokeMethod('isBatterySaverOn')) == true;
        if (on) {
          _notifiedSaver = true;
          RideLogRecorder.instance.log('🔋 [경고] 라이브 중 배터리 절약모드 ON 감지 → 로컬푸시');
          await PushNotification.showSimpleNotification(
            title: '⚠️ 배터리 절약모드가 켜졌어요',
            body: '절약모드에선 앱이 강제 종료돼 라이딩이 기록되지 않을 수 있어요. 라이딩 중엔 꺼주세요.',
            payload: 'ride_guard_saver',
          );
        }
      } catch (_) {}
    }
  }
}
