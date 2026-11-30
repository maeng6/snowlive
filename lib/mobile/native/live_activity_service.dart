import 'dart:io';
import 'package:flutter/services.dart';

class LiveActivityService {
  static const MethodChannel _channel = MethodChannel('live_activity');

  /// 라이브 액티비티 활성화 여부 (배포 시 true로 변경)
  static const bool isEnabled = true;

  // ── iOS Live Activity push 토큰(네이티브 → Dart) ──
  /// push-to-start 토큰(앱 설치당 1개). 받으면 백엔드에 등록해야 완전종료 LA 시작 가능.
  static void Function(String ptsToken)? onPushToStartToken;
  /// 활성 LA의 업데이트 토큰(푸시 콘텐츠 갱신용).
  static void Function(String activityId, String token)? onUpdateToken;
  static bool _tokenListenerSet = false;

  /// 네이티브가 보내는 토큰 콜백 수신 시작(앱 시작 시 1회 호출).
  static void ensureTokenListener() {
    if (_tokenListenerSet) return;
    _tokenListenerSet = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onPushToStartToken':
          final t = call.arguments as String?;
          if (t != null && t.isNotEmpty) onPushToStartToken?.call(t);
          break;
        case 'onUpdateToken':
          final m = (call.arguments as Map?)?.cast<String, dynamic>();
          final id = m?['activityId'] as String?;
          final t = m?['token'] as String?;
          if (id != null && id.isNotEmpty && t != null && t.isNotEmpty) {
            onUpdateToken?.call(id, t);
          }
          break;
      }
      return null;
    });
    // 핸들러 등록 전에 네이티브가 이미 받아둔 토큰이 있으면 재전송받는다(유실 방지).
    try {
      _channel.invokeMethod('flushPendingTokens');
    } catch (_) {}
  }

  /// iOS와 Android 모두 지원
  /// iOS: Dynamic Island / Lock Screen Live Activity
  /// Android: Foreground Notification
  static Future<String?> start({
    required DateTime liveOnStartAt,
    required int todayRideCount,
    required int sessionRideCount,
    required String lastSlopeName,
    required String resortName,
    DateTime? lastRideAt,
    int liveFriendCount = 0,
    int snowballCount = -1,   // -1 = 눈송이 리조트 아님(표시 안함) / 전체 눈송이 수
    int goldSnowballCount = -1, // -1 = 눈송이 리조트 아님 / 황금 눈송이 수(하얀=전체-황금)
  }) async {
    // 라이브 액티비티 비활성화 시 바로 리턴
    if (!isEnabled) return null;
    // iOS와 Android 모두 지원
    if (!Platform.isIOS && !Platform.isAndroid) return null;

    final payload = {
      'liveOnStartAtMs': liveOnStartAt.toUtc().millisecondsSinceEpoch,
      'todayRideCount': todayRideCount,
      'sessionRideCount': sessionRideCount,
      'lastSlopeName': lastSlopeName,
      'resortName': resortName,
      'liveFriendCount': liveFriendCount,
      'snowballCount': snowballCount,
      'goldSnowballCount': goldSnowballCount,
      if (lastRideAt != null) 'lastRideAtMs': lastRideAt.toUtc().millisecondsSinceEpoch,
    };
    print('[LiveActivityService.start] platform: ${Platform.operatingSystem}, payload: $payload');

    try {
      final id = await _channel.invokeMethod<String>('start', payload);
      print('[LA] start() returned id = $id');
      return id;
    } on PlatformException catch (e) {
      print('[LA] start error: $e');
      return null;
    }
  }


  static Future<void> update({
    required String activityId,
    required int todayRideCount,
    required int sessionRideCount,
    required String lastSlopeName,
    DateTime? lastRideAt,
    int liveFriendCount = 0,
    int snowballCount = -1,
    int goldSnowballCount = -1,
  }) async {
    // 라이브 액티비티 비활성화 시 바로 리턴
    if (!isEnabled) return;
    // iOS와 Android 모두 지원
    if (!Platform.isIOS && !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('update', {
        'activityId': activityId,
        'todayRideCount': todayRideCount,
        'sessionRideCount': sessionRideCount,
        'lastSlopeName': lastSlopeName,
        'liveFriendCount': liveFriendCount,
        'snowballCount': snowballCount,
        'goldSnowballCount': goldSnowballCount,
        if (lastRideAt != null) 'lastRideAtMs': lastRideAt.toUtc().millisecondsSinceEpoch,
      });
    } on PlatformException catch (e) {
      print('LiveActivity update error: $e');
    }
  }

  static Future<void> end({required String activityId}) async {
    // 라이브 액티비티 비활성화 시 바로 리턴
    if (!isEnabled) return;
    // iOS와 Android 모두 지원
    if (!Platform.isIOS && !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('end', {'activityId': activityId});
    } on PlatformException catch (e) {
      print('LiveActivity end error: $e');
    }
  }

  /// 모든 라이브 액티비티 종료 (앱 강제 종료 후 재시작 시 정리용)
  /// iOS에서만 동작 (Android는 앱 종료 시 Foreground Notification 자동 해제)
  static Future<void> endAll() async {
    if (!isEnabled) return;
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod('endAll');
      print('[LiveActivityService] endAll completed');
    } on PlatformException catch (e) {
      print('LiveActivity endAll error: $e');
    }
  }
}
