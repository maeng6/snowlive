import 'package:flutter/services.dart';
import 'package:com.snowlive/mobile/service/ride_core_source.dart';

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
      } catch (_) {
        out = null;
      }
      return 'source=${r.source} ver=${r.version}\n${out ?? "(네이티브 미응답/미구현 플랫폼)"}';
    } catch (e) {
      return 'rideCoreSelfTest Dart EXC: $e';
    }
  }
}
