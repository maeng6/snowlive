import 'package:com.snowlive/mobile/service/field_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 라이브 세션 소유권(ui) + 라이브액티비티/눈송이 핸드오프 공유 헬퍼.
///
/// (과거엔 Android 네이티브 지오펜스가 별도 FlutterEngine을 부트해 `autoRideHeadlessMain`에서
///  백그라운드로 직접 기록하던 'bg 기록기'가 있었으나, 자동 라이브온이 "도착 알림→탭→포그라운드
///  라이브온" 모델로 바뀌며 전부 제거됐다. 소유권/핸드오프 헬퍼만 라이브 세션·Live Activity·
///  눈송이 집계에서 계속 쓰이므로 남긴다.)

// ── 공유 prefs 키(메인 isolate의 AutoLiveOnService / vm_resortHome 핸드오프와 공유) ──
const String kPrefUid = 'auto_liveon_uid';
const String kPrefRecordingOwner = 'auto_liveon_owner'; // 'ui' | ''
const String kPrefSessionStartMs = 'auto_liveon_session_ms';
const String kPrefBgStopRequested = 'auto_liveon_bg_stop';
// ── 눈송이(핸드오프) 키 ──
const String kPrefSnowballEventDate = 'auto_liveon_sb_eventdate';
const String kPrefDeviceId = 'auto_liveon_device_id';
const String kPrefLiveActivityId = 'auto_liveon_la_id';
const String kPrefBgCollectedSnowballs = 'auto_liveon_sb_ids';
const String kPrefBgCollectedGold = 'auto_liveon_sb_gold';

/// 라이브 세션 소유권/핸드오프 헬퍼(prefs 공유). Live Activity id·눈송이 컨텍스트를 전달한다.
class AutoRideOwnership {
  /// UI가 소유권을 가져온다.
  static Future<void> claimForUi() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(kPrefRecordingOwner, 'ui');
      await p.setBool(kPrefBgStopRequested, true);
      await FieldLog.w('own', 'claim', 'owner→ui, bgStop=true');
    } catch (_) {}
  }

  /// UI가 소유권을 내려놓는다(라이브오프 시).
  static Future<void> release() async {
    try {
      final p = await SharedPreferences.getInstance();
      final was = p.getString(kPrefRecordingOwner) ?? '';
      if (was == 'ui') {
        await p.setString(kPrefRecordingOwner, '');
      }
      await p.setBool(kPrefBgStopRequested, false);
      await FieldLog.w('own', 'release', 'was=$was → ${was == 'ui' ? '비움' : '유지'}, bgStop=false');
    } catch (_) {}
  }

  /// 현재 소유자('ui' | '').
  static Future<String> owner() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(kPrefRecordingOwner) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// UI가 아는 눈송이 수집 컨텍스트(이벤트일·기기id)를 prefs로 미러링한다.
  static Future<void> mirrorSnowballContext(
      {required int eventDate, String? deviceId}) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(kPrefSnowballEventDate, eventDate);
      if (deviceId != null && deviceId.isNotEmpty) {
        await p.setString(kPrefDeviceId, deviceId);
      }
    } catch (_) {}
  }

  /// 포그라운드가 켠 Live Activity id를 공유(iOS).
  static Future<void> setLiveActivityId(String? id) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(kPrefLiveActivityId, id ?? '');
    } catch (_) {}
  }

  /// 과거 bg가 수집했던 눈송이 id를 가져오고 비운다(1회 소비). 현재는 bg 수집 경로가 없어
  /// 보통 비어 있지만, 과거 잔여값 호환을 위해 유지한다. 반환: (전체 id, 황금 id).
  static Future<(Set<int>, Set<int>)> takeBgCollectedSnowballs() async {
    final all = <int>{};
    final gold = <int>{};
    try {
      final p = await SharedPreferences.getInstance();
      Set<int> parse(String? raw) {
        if (raw == null || raw.isEmpty) return {};
        final body = raw.contains('|') ? raw.split('|').last : raw;
        return body
            .split(',')
            .map((s) => int.tryParse(s.trim()))
            .whereType<int>()
            .toSet();
      }
      all.addAll(parse(p.getString(kPrefBgCollectedSnowballs)));
      gold.addAll(parse(p.getString(kPrefBgCollectedGold)));
      await p.remove(kPrefBgCollectedSnowballs);
      await p.remove(kPrefBgCollectedGold);
    } catch (_) {}
    return (all, gold);
  }
}
