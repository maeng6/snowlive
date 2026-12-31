import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:com.snowlive/mobile/service/ride_core_source.dart';
import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';

/// [HL-4a 생존 프로토타입] 네이티브 단독 백그라운드 위치 기록기 '생존' 검증 Dart 트리거.
///
/// 네이티브(iOS Swift `RideNativeProbe`, 이후 Android FG서비스)가 연속 위치를 디스크에 쌓는다.
/// 이 Dart 클래스는 그걸 start/stop/read 하는 얇은 리모컨일 뿐 — 기록 로직은 전부 네이티브에 있다.
///
/// 검증 절차(실기기):
///  1) startProbe() 로 켜고 라이딩 시작
///  2) 화면 끄고/앱 백그라운드로/한참 타다가 (메모리압박 유도) 돌아와서
///  3) readProbe() 로그에 **백그라운드 구간에도 FIX[BG] 줄이 끊김 없이** 쌓였는지 확인
///  → 지금 Flutter 세션머신이 죽는 상황에서 이 로그가 살아 있으면 '네이티브 생존' 입증.
class RideNativeProbe {
  static const _ch = MethodChannel('snowlive/ride_native');

  // 아직 네이티브 채널이 없는 플랫폼(예: 안드로이드 프로브 미구현)에서 호출해도
  // MissingPluginException으로 크래시 나지 않게 전부 안전하게 감싼다.
  static Future<T?> _safe<T>(String m) async {
    try {
      return await _ch.invokeMethod<T>(m);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> start() async => (await _safe<bool>('startProbe')) ?? false;

  static Future<bool> stop() async => (await _safe<bool>('stopProbe')) ?? false;

  static Future<bool> running() async => (await _safe<bool>('probeRunning')) ?? false;

  /// [HL-6] 네이티브 '지금 라이브 상태' 질의 — 포어 복귀 시 Dart가 라이딩중 UI·오늘수를 즉시 동기화.
  ///   반환: {running, is_riding, slope_id, slope_name, today_ride_count(-1=미확정), session_ride_count}.
  ///   채널 미구현/오류면 null.
  static Future<Map<String, dynamic>?> liveState() async {
    try {
      final s = await _ch.invokeMethod<String>('nativeLiveState');
      if (s == null || s.isEmpty) return null;
      final m = jsonDecode(s);
      return m is Map ? Map<String, dynamic>.from(m) : null;
    } catch (_) {
      return null;
    }
  }

  /// 누적된 생존 로그 전체(텍스트). FIX[BG]/FIX[FG]/START/RESUME/STOP 줄이 시간순으로 쌓인다.
  static Future<String> read() async {
    final s = await _safe<String>('readProbe');
    return s ?? '(이 플랫폼엔 네이티브 프로브 미구현)';
  }

  static Future<bool> clear() async => (await _safe<bool>('clearProbe')) ?? false;

  /// [HL-4b] 판별 JS 코어가 네이티브(iOS JSCore / AOS QuickJS)에서 실제로 돌아가는지 기기 self-test.
  /// RideCoreSource로 코어 파일을 보장(다운로드/캐시/번들)한 뒤 그 경로를 네이티브에 넘겨 judge 1회.
  /// 성공 시 "selfTest ok ver=... commits=1" 류 문자열. (프로브처럼 기기에서만 확인 가능)
  static Future<String> rideCoreSelfTest(int userId) async {
    try {
      final r = await RideCoreSource.ensure(userId: userId, serverVersion: null);
      String? out;
      try {
        out = await _ch.invokeMethod<String>('rideCoreSelfTest', {'jsPath': r.jsPath});
      } catch (e) {
        // 삼키지 말 것 — 네이티브가 던진 실제 예외(MissingPlugin/PlatformException 등)를 노출해야
        // 원인(핸들러 미등록 vs QuickJS 로드실패 등)을 기기에서 바로 판별할 수 있다.
        out = 'invoke EXC: $e';
      }
      return 'source=${r.source} ver=${r.version}\n${out ?? "(네이티브 미응답/미구현 플랫폼)"}';
    } catch (e) {
      return 'rideCoreSelfTest Dart EXC: $e';
    }
  }

  /// [HL-4c] 공유상태 계약 — 네이티브가 Flutter 엔진 없이 judge+commit 할 수 있도록
  /// user/device/base_url/슬로프/노브 스냅샷을 네이티브 파일에 영속화한다.
  /// configureFromCheckWb 때마다 check-wb 응답(data) 그대로 넘겨 호출.
  ///   data: check-wb 응답(slope_info_2627, riding_config, polygon_version 포함)
  static Future<bool> saveSharedState({
    required int userId,
    required Map<String, dynamic> data,
  }) async {
    try {
      String? deviceId;
      try {
        deviceId = await getSecureStorage().read(key: 'device_id');
      } catch (_) {
        deviceId = null;
      }
      final cfg = (data['riding_config'] as Map?)?.cast<String, dynamic>() ?? const {};
      final state = <String, dynamic>{
        'user_id': userId,
        if (deviceId != null && deviceId.isNotEmpty) 'device_id': deviceId,
        'base_url': RankingAPI.baseUrl,
        'slopes': (data['slope_info_2627'] as List?) ?? const [],
        'config': cfg,
        'write_polygon': (cfg['write_polygon'] ?? true) == true,
        // [HL-4d] 네이티브가 라이브오프 때 judge→commit을 '실제 발사'할지 게이트.
        //   기본 false = Dart 라이브 세션머신이 여전히 유일 기록자(이중커밋 방지).
        //   서버 riding_config.native_recorder(테스터 채널)로 켠다 → 점진 롤아웃.
        'native_recorder': (cfg['native_recorder'] ?? false) == true,
        // [HL-5 섀도우] Dart 병행 커밋 여부(가시성용). 커밋 payload의 recorder=native +
        //   이 플래그로 서버가 is_test를 강제한다(네이티브는 별도 판단 불필요).
        'dart_parallel': (cfg['dart_parallel'] ?? false) == true,
        'polygon_version': (data['polygon_version'] as num?)?.toInt() ?? 0,
        // [HL-5 눈송이] 네이티브 단독기록 때 네이티브가 눈송이를 수집(반경판정+쿨다운+POST)하도록
        //   check-wb 의 눈송이 좌표셋을 그대로 실어준다. 수집 게이트/쿨다운은 네이티브가,
        //   이벤트 시간창·최종 지급판정은 서버가 통제(event_date 불필요). set_num>=91=황금.
        'snowball_enabled': ((data['resort_info'] as Map?)?['snowball'] ?? false) == true,
        'snowball_info': (data['snowball_info'] as List?) ?? const [],
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };
      final ok = await _ch.invokeMethod<bool>('saveRideState', {'json': jsonEncode(state)});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// [HL-5/HL-6] 현재 라이브액티비티 상태 스냅샷을 네이티브에 영속화한다.
  /// 네이티브 단독기록 때, 앱이 죽어 Dart가 못 돌아도 네이티브가 이 스냅샷의 라이딩/친구 수는
  /// 보존한 채 '눈송이 수'만 덮어써 LA를 갱신한다. (스냅샷/ activityId 없으면 네이티브는 갱신 스킵)
  static Future<void> saveLaSnapshot({
    required String activityId,
    required int todayRideCount,
    required int sessionRideCount,
    required String lastSlopeName,
    required int liveFriendCount,
    required int snowballCount,
    required int goldSnowballCount,
  }) async {
    try {
      final snap = <String, dynamic>{
        'activity_id': activityId,
        'today_ride_count': todayRideCount,
        'session_ride_count': sessionRideCount,
        'last_slope_name': lastSlopeName,
        'live_friend_count': liveFriendCount,
        'snowball_count': snowballCount,
        'gold_snowball_count': goldSnowballCount,
      };
      await _ch.invokeMethod('saveLaSnapshot', {'json': jsonEncode(snap)});
    } catch (_) {}
  }

  /// [HL-4c] 네이티브 오프라인 커밋 큐 재전송(네트워크). 결과 문자열(또는 null).
  static Future<String?> drainCommitQueue() => _safe<String>('drainCommitQueue');

  /// [HL-4c] 공유상태/큐 가시성 self-test(네트워크 없음) — '어드민 전송' 로그에 함께 실림.
  static Future<String?> commitStateSelfTest() => _safe<String>('rideCommitStateSelfTest');

  /// [HL-4c] 네이티브 큐에 남은 미전송 커밋 건수.
  static Future<int> commitQueueCount() async => (await _safe<int>('rideCommitQueueCount')) ?? 0;
}
