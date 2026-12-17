/// 데이터랩 경로 보기 토글(턴·반경·지표) 기억용 공용 저장소.
///
/// 라이딩 경로/여러 경로 화면에서 한 번 켜 둔 토글을 기기에 저장해, 다음에
/// 들어와도 그대로 유지한다(사용자 확정). shared_preferences 한 곳을 공유한다.
library;

import 'package:shared_preferences/shared_preferences.dart';

class DataLabTogglePrefs {
  static const String kTurns = 'dataLab_showTurns';
  static const String kRadius = 'dataLab_showRadius';
  static const String kMetrics = 'dataLab_metrics';

  /// 속도계 아래 시간 표시 모드 — false=소요시간, true=남은시간.
  static const String kTimeRemaining = 'dataLab_timeRemaining';

  static Future<bool> getBool(String key) async {
    try {
      return (await SharedPreferences.getInstance()).getBool(key) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBool(String key, bool v) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(key, v);
    } catch (_) {}
  }

  static Future<Set<String>> getMetrics() async {
    try {
      return ((await SharedPreferences.getInstance()).getStringList(kMetrics) ??
              const <String>[])
          .toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> setMetrics(Set<String> v) async {
    try {
      await (await SharedPreferences.getInstance())
          .setStringList(kMetrics, v.toList());
    } catch (_) {}
  }

  /// 임의 키의 문자열 목록 읽기/쓰기(그리드 숨김 필드 등에 공용).
  static Future<List<String>> getStringList(String key) async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(key) ??
          const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  static Future<void> setStringList(String key, List<String> v) async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(key, v);
    } catch (_) {}
  }
}
