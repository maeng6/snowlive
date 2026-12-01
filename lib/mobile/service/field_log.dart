import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart'
    as bg;
import 'package:path_provider/path_provider.dart';

/// 자동 라이브온/백그라운드 기록 **필드테스트 전용** 영구 로그.
///
/// 왜 필요한가: bg 기록은 **별도 isolate(앱 완전종료 상태)** 에서 돌아 일반 print/logcat으로
/// 사후 분석이 불가능하다. 그래서 앱 종료·재부팅·isolate 분리에도 남는 **파일**에 이벤트를 적는다.
/// - UI isolate(AutoLiveOnService/vm_resortHome) → source 'ui'
/// - bg isolate(autoRideHeadlessMain) → source 'bg'
/// - 네이티브(Kotlin GeofenceForegroundService/Receiver) → source 'native' (field_native.log)
///
/// 저장 폴더는 getApplicationSupportDirectory() = Android filesDir(네이티브와 동일 경로)라
/// 세 출처가 한 폴더에 모인다. [buildCombined]로 시간순 병합 파일을 만들어 공유한다.
///
/// PROD 배포 전 [enabled]를 false로.
class FieldLog {
  static const bool enabled = true;

  static const String _fileName = 'field_test.log';       // Dart(ui+bg)
  static const String _nativeFileName = 'field_native.log'; // Kotlin
  static const String _combinedName = 'field_combined.log';

  static Future<Directory> _dir() => getApplicationSupportDirectory();

  /// 한 줄 기록: `ISO8601 [source][tag] msg`. 실패해도 조용히 무시(테스트 안정성).
  static Future<void> w(String source, String tag, String msg) async {
    if (!enabled) return;
    final line = '${DateTime.now().toIso8601String()} [$source][$tag] $msg';
    if (kDebugMode) debugPrint('[FIELD]$line');
    try {
      final d = await _dir();
      await File('${d.path}/$_fileName')
          .writeAsString('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  /// Dart+네이티브 로그를 시간순으로 병합한 단일 파일을 만들고 경로 반환(없으면 null).
  static Future<String?> buildCombined() async {
    try {
      final d = await _dir();
      final lines = <String>[];
      for (final name in [_fileName, _nativeFileName]) {
        final f = File('${d.path}/$name');
        if (await f.exists()) {
          lines.addAll((await f.readAsString())
              .split('\n')
              .where((l) => l.trim().isNotEmpty));
        }
      }
      lines.sort(); // ISO8601 접두사 → 사전순=시간순

      // bg_geo(네이티브 TSLocationManager) 자체 로그를 뒤에 붙인다.
      // 왜: iOS 지오펜스는 CLLocationManager 리전 모니터링으로 도는데, OS가
      // 실제로 ENTER/EXIT를 bg_geo로 올려주는지는 우리 [ui] 로그만으론 보이지 않는다.
      // 이 네이티브 로그에 OS 리전 이벤트가 있는지로 "OS→플러그인 경계" 자체를 판별한다.
      // (테스터 debug/VERBOSE 빌드에서만 의미 있는 양이 쌓인다.)
      String? bgNativeLog;
      try {
        bgNativeLog = await bg.Logger.getLog();
      } catch (_) {}

      if (lines.isEmpty && (bgNativeLog == null || bgNativeLog.trim().isEmpty)) {
        return null;
      }

      final buf = StringBuffer(lines.join('\n'));
      if (bgNativeLog != null && bgNativeLog.trim().isNotEmpty) {
        buf.writeln();
        buf.writeln();
        buf.writeln('==================== bg_geo 네이티브 로그(TSLocationManager) '
            '====================');
        buf.write(bgNativeLog.trim());
      }

      // 파일명에 기기 종류를 붙여, iOS/안드 로그가 같은 이름으로 덮어써지지 않게 한다.
      final plat = Platform.isIOS ? 'ios' : (Platform.isAndroid ? 'aos' : 'etc');
      final out = File('${d.path}/field_combined_$plat.log');
      await out.writeAsString(buf.toString());
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// 새 테스트 시작 전 로그 초기화.
  static Future<void> clear() async {
    try {
      final d = await _dir();
      for (final name in [
        _fileName,
        _nativeFileName,
        _combinedName, // 구버전 병합 파일명
        'field_combined_ios.log',
        'field_combined_aos.log',
        'field_combined_etc.log',
      ]) {
        final f = File('${d.path}/$name');
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
  }
}
