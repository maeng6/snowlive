import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show DartPluginRegistrant;

import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/core/api/api_snowball.dart';
import 'package:com.snowlive/mobile/native/live_activity_service.dart';
import 'package:com.snowlive/mobile/service/field_log.dart';
import 'package:com.snowlive/mobile/test_polygon/polygon_riding_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 자동 라이딩 기록 — **백그라운드(앱 완전종료 포함) 헤드리스 기록**.
///
/// 구동 방식(B안, Android 표준 백그라운드 실행 패턴):
/// - Android 네이티브 지오펜스 ENTER → `GeofenceForegroundService`(FG서비스)가
///   **별도 FlutterEngine**을 부트하고 이 파일의 [autoRideHeadlessMain] 엔트리포인트를
///   실행한다(workmanager/android_alarm_manager 등이 쓰는 그 방식).
/// - 이 isolate는 GetX/Firebase/vm_resortHome에 접근할 수 없다. 기록에 필요한 것만 자체 구성:
///   - 라이딩 기록 소스 = 폴리곤 commit-ride → 기존 [PolygonRidingController](순수 Dart) 재사용.
///   - check-wb를 직접 호출해 slope_info_2627 + riding_config + 경계 폴리곤을 받는다.
///   - geolocator 스트림을 돌려 매 좌표를 컨트롤러에 흘리고, 경계 폴리곤 이탈 시 flush + live-off.
/// - 네이티브↔Dart는 [_bgChannel]('snowlive/auto_ride_bg')로 통신:
///   - Dart→네이티브: `stopService`(기록 종료 시 FG서비스 내림), `updateNotification`(알림 갱신).
///
/// 포그라운드 서비스 + 상시 알림은 OS 필수 요건(연속 백그라운드 위치). 네이티브 FG서비스가 담당한다.
/// (앱이 살아있는 경우의 지오펜스는 메인 isolate에서 기존 라이브 플로우로 직접 처리 — 이 파일 불필요.)

// ── 공유 prefs 키(메인 isolate의 AutoLiveOnService / vm_resortHome 핸드오프와 공유) ──
const String kPrefUid = 'auto_liveon_uid';
const String kPrefRecordingOwner = 'auto_liveon_owner'; // 'bg' | 'ui' | ''
const String kPrefSessionStartMs = 'auto_liveon_session_ms';
const String kPrefBgStopRequested = 'auto_liveon_bg_stop'; // UI가 bg에게 정지 요청
// ── 눈송이(백그라운드 수집) 핸드오프 키 ──
const String kPrefSnowballEventDate = 'auto_liveon_sb_eventdate'; // 눈송이 이벤트일(기본 1)
const String kPrefDeviceId = 'auto_liveon_device_id';            // 교차기기 중복수집 방지
const String kPrefLiveActivityId = 'auto_liveon_la_id';          // iOS: 포그라운드가 켠 LA id
const String kPrefBgCollectedSnowballs = 'auto_liveon_sb_ids';   // bg 수집 전체 id(csv)
const String kPrefBgCollectedGold = 'auto_liveon_sb_gold';       // bg 수집 황금 id(csv)

/// 기록 소유권(bg↔ui) 핸드오프 상태머신 헬퍼.
///
/// 소유권(prefs [kPrefRecordingOwner])은 **메인 isolate와 bg isolate가 공유**하며,
/// 둘이 동시에 기록하지 않도록 하는 단일 조정 지점이다.
/// - UI(메인 isolate)가 라이브온(수동/자동 어느 경로든)에 성공하면 [claimForUi].
/// - UI가 라이브오프하면 [release].
/// - bg 기록기(autoRideHeadlessMain)는 시작 시 owner=='ui'면 즉시 포기(중복 금지),
///   아니면 owner='bg'로 잡고 기록한다. 매 좌표마다 owner!='bg' 또는 bgStop이면 인계로 보고 종료.
class AutoRideOwnership {
  /// UI가 소유권을 가져온다(+ bg가 돌고 있었다면 정지 요청).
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

  /// 현재 소유자('bg' | 'ui' | '').
  static Future<String> owner() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(kPrefRecordingOwner) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// UI가 bg isolate에 넘겨줄 눈송이 수집 컨텍스트(이벤트일·기기id)를 미러링한다.
  /// bg는 GetX/Firebase 접근 불가라, 포그라운드가 아는 값을 prefs로 전달한다.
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

  /// 포그라운드가 켠 Live Activity id를 bg가 갱신할 수 있게 공유(iOS).
  static Future<void> setLiveActivityId(String? id) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(kPrefLiveActivityId, id ?? '');
    } catch (_) {}
  }

  /// bg가 백그라운드에서 수집한 눈송이 id 집합을 가져오고 비운다(1회 소비).
  /// UI가 라이브를 이어받을 때 이 값을 자기 집합에 합쳐 카운트를 연속으로 유지한다.
  /// 반환: (전체 id, 황금 id).
  static Future<(Set<int>, Set<int>)> takeBgCollectedSnowballs() async {
    final all = <int>{};
    final gold = <int>{};
    try {
      final p = await SharedPreferences.getInstance();
      Set<int> parse(String? raw) {
        if (raw == null || raw.isEmpty) return {};
        // 형식: "<sessionKey>|id,id,id"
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

/// 네이티브 GeofenceForegroundService가 부트한 엔진에서 실행되는 엔트리포인트.
/// (vm:entry-point — 트리쉐이킹 방지. 네이티브가 이름 "autoRideHeadlessMain"으로 호출.)
@pragma('vm:entry-point')
void autoRideHeadlessMain() {
  // ⚠️ 이 엔트리포인트 본문이 '실행되는지'를 네이티브 로그로 단계별 확정한다
  //    (필드로그상 지금껏 [bg] Dart 로그가 0개 = 본문이 안 돌았거나 첫 줄 전에 죽음).
  //    path_provider(FieldLog) 없이도 보이도록 네이티브 채널로만 찍는다.
  const bg = MethodChannel('snowlive/auto_ride_bg');
  void nlog(String m) {
    try {
      bg.invokeMethod('nativeLog', {'tag': 'boot', 'msg': m});
    } catch (_) {}
  }
  try {
    WidgetsFlutterBinding.ensureInitialized();
    nlog('① 바인딩 초기화 OK');
  } catch (e) {
    nlog('① 바인딩 초기화 예외: $e');
    return;
  }
  try {
    DartPluginRegistrant.ensureInitialized();
    nlog('② DartPluginRegistrant OK');
  } catch (e) {
    nlog('② DartPluginRegistrant 예외(무시): $e');
  }
  try {
    final rec = AutoRideRecorder();
    nlog('③ AutoRideRecorder 생성 OK → start');
    rec.start();
  } catch (e) {
    nlog('③ AutoRideRecorder 생성/start 예외: $e');
  }
}

/// 백그라운드 라이딩 기록 코어. [autoRideHeadlessMain]에서 1회 생성/구동된다.
class AutoRideRecorder {
  static const MethodChannel _bgChannel = MethodChannel('snowlive/auto_ride_bg');

  final RankingAPI _api = RankingAPI();
  final SnowballAPI _sbApi = SnowballAPI();
  PolygonRidingController? _ctl;
  StreamSubscription<Position>? _posSub;

  // 완전종료(헤드리스) 상태에서도 '걸은 좌표'를 서버 Error_log로 보내기 위한 버퍼/타이머.
  // (UI isolate의 _logBuffer와 동일 역할 — 헤드리스엔 그 경로가 없어 자체 구현.)
  final List<Map<String, dynamic>> _elogBuf = [];
  Timer? _elogTimer;
  List<List<double>>? _boundaryRing; // [lng,lat] 경계 폴리곤(있으면 이탈 판정)
  double _resortLat = 0, _resortLng = 0, _resortRadius = 0; // 폴백 원
  int _uid = 0;
  int _outside = 0;
  int _rideCount = 0;
  bool _ending = false;
  bool _stopped = false;

  // ── 눈송이(백그라운드 수집) ──
  bool _isSnowballResort = false;
  List<Map<String, dynamic>> _snowballInfo = const [];
  final Set<int> _collectedSnowballIds = {};
  final Set<int> _collectedGoldSnowballIds = {};
  int _eventDate = 1;
  String? _deviceId;
  String? _sessionKey; // = 세션 시작시각 ms(서버 dedup 키)
  String? _liveActivityId; // iOS: 포그라운드가 켜둔 LA(있으면 갱신)
  String _resortName = '';
  int _sessionStartMs = 0;
  bool _laPushStarted = false; // iOS: 완전종료 자동라이브온에서 백엔드 push-to-start로 LA 띄움

  static const int _exitConfirm = 3; // 경계 밖 연속 N회 → 라이브오프

  Timer? _maxSessionTimer;
  bool _tickBusy = false; // _onPosition 재진입 직렬화(async 핸들러 인터리브 방지)
  /// 안전망: 경계정보 누락/스트림 고착 등 스스로 못 끝내는 세션을 강제 종료(배터리·유령 라이브 방지).
  static const Duration _maxSession = Duration(hours: 8);

  Future<void> start() async {
    // 네이티브가 보내는 신호(예: OS가 서비스 종료 직전 'stop') 수신.
    _bgChannel.setMethodCallHandler((call) async {
      // OS/네이티브가 서비스 종료 직전 'stop'을 보내면, 진행중 런을 commit(보존)하고 정리한다.
      if (call.method == 'stop') {
        await _stop(commit: true);
      }
      return null;
    });

    // 네이티브 채널로 먼저 남긴다 — path_provider(FieldLog)가 이 isolate에서 실패해도
    // "Dart가 실제로 돌았는지"를 field_native.log로 확정할 수 있게(침묵 원인 진단).
    await _nativeLog('enter', 'autoRideHeadlessMain 진입(Dart 실행 확인)');
    await FieldLog.w('bg', 'enter', 'autoRideHeadlessMain 진입(네이티브 엔진 부트 성공)');
    try {
      final prefs = await SharedPreferences.getInstance();
      _uid = prefs.getInt(kPrefUid) ?? 0;
      await prefs.setBool(kPrefBgStopRequested, false);
      final owner0 = prefs.getString(kPrefRecordingOwner) ?? '';
      await FieldLog.w('bg', 'start', 'uid=$_uid owner=$owner0');
      if (_uid <= 0) {
        await _nativeLog('abort', 'uid<=0 → 종료');
        await FieldLog.w('bg', 'abort', 'uid<=0 → 종료');
        await _stop();
        return;
      }

      // UI가 이미 라이브를 소유 중이면(앱 살아있고 수동/자동 라이브온 상태) bg는 기록하지 않는다.
      if (owner0 == 'ui') {
        await _nativeLog('abort', 'owner=ui → bg 기록 안 함');
        await FieldLog.w('bg', 'abort', 'owner=ui(UI가 이미 라이브) → bg 기록 안 함');
        await _stop();
        return;
      }

      // 1) 현재 위치 1회 확보 → check-wb 호출
      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 20),
        );
      } catch (_) {
        await _nativeLog('abort', '현재 위치 획득 실패 → 종료');
        await FieldLog.w('bg', 'abort', '현재 위치 획득 실패 → 종료');
        await _stop(); // 위치 못 받으면 조용히 종료(오작동 방지)
        return;
      }
      await FieldLog.w('bg', 'pos',
          'getCurrentPosition lat=${pos.latitude.toStringAsFixed(5)} lng=${pos.longitude.toStringAsFixed(5)}');

      // check-wb 짧은 재시도(일시적 네트워크/지연으로 ENTER가 통째로 버려지는 것 방지).
      Map<String, dynamic>? data;
      dynamic resortId;
      for (int attempt = 0; attempt < 3; attempt++) {
        final res = await _api.check_wb({
          'user_id': _uid,
          'coordinates': 'POINT (${pos.longitude} ${pos.latitude})',
        });
        data = res.success ? (res.data as Map<String, dynamic>?) : null;
        resortId = data?['resort_id'] ?? data?['resort_info']?['resort_id'];
        if (data != null && resortId != null) break;
        if (attempt < 2) await Future.delayed(const Duration(seconds: 2));
      }
      if (data == null || resortId == null) {
        // 리조트 밖(원엔 들어왔지만 폴리곤/반경 밖) 또는 3회 재시도 실패 → 기록 시작 안 함
        await _nativeLog('abort', 'check-wb resort 없음(3회 재시도 후)');
        await FieldLog.w('bg', 'abort',
            'check-wb resort 없음(3회 재시도 후) → 기록 시작 안 함');
        await _stop();
        return;
      }
      await FieldLog.w('bg', 'checkwb', 'resortId=$resortId');

      // 2) 경계 폴리곤/반경 추출(이탈 판정용)
      _extractBoundary(data['resort_info']);
      await FieldLog.w('bg', 'boundary',
          'polygon=${_boundaryRing?.length ?? 0}pts radius=${_resortRadius.toStringAsFixed(0)}m');

      // 2.5) 눈송이 수집 준비(check-wb 응답 재사용 + 포그라운드 미러값)
      final ri = data['resort_info'];
      _isSnowballResort = (ri is Map && ri['snowball'] == true);
      _resortName = (ri is Map ? (ri['fullname'] ?? ri['resort_name'] ?? '') : '').toString();
      final rawSb = data['snowball_info'];
      _snowballInfo = (rawSb is List)
          ? List<Map<String, dynamic>>.from(rawSb)
          : const <Map<String, dynamic>>[];
      _eventDate = prefs.getInt(kPrefSnowballEventDate) ?? 1;
      _deviceId = prefs.getString(kPrefDeviceId);
      final laId = prefs.getString(kPrefLiveActivityId);
      _liveActivityId = (laId != null && laId.isNotEmpty) ? laId : null;
      if (_isSnowballResort) {
        await FieldLog.w('bg', 'snowball',
            '눈송이 리조트 — 좌표 ${_snowballInfo.length}개, eventDate=$_eventDate, device=${_deviceId != null}');
      }

      // 3) 폴리곤 컨트롤러 구성(기존 로직 재사용)
      final ctl = PolygonRidingController(_uid);
      ctl.onCommitted = (ev, resp) {
        final inserted = (resp?['inserted_count'] as num?)?.toInt() ?? 0;
        FieldLog.w('bg', 'commit',
            'slope=${ev.slopeId} ${ev.distanceM.toStringAsFixed(0)}m inserted=$inserted (서버 병합이면 0) total=$_rideCount');
        if (inserted > 0) {
          _rideCount += inserted;
          _updateNotification();
        }
      };
      ctl.onError = (type, msg) => FieldLog.w('bg', 'poly_err', '$type: $msg');
      ctl.configureFromCheckWb(data);
      _ctl = ctl;

      // 4) 기록 소유권 표기(핸드오프용) + 세션 시작시각
      await prefs.setString(kPrefRecordingOwner, 'bg');
      final sessionMs = DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt(kPrefSessionStartMs, sessionMs);
      _sessionKey = sessionMs.toString();
      _sessionStartMs = sessionMs;
      // 새 bg 세션 시작 → 지난 bg 수집기록 비움(핸드오프 잔재 제거)
      await prefs.remove(kPrefBgCollectedSnowballs);
      await prefs.remove(kPrefBgCollectedGold);

      // 5) 위치 스트림 시작
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(_onPosition, onError: (_) {});

      // 네이티브 워치독에 '기록 시작' 보고 → FG서비스를 정상 세션 동안 유지(강제종료 취소).
      await _confirmRecording();
      await _nativeLog('recording', '위치 스트림 시작 — 기록 중(owner=bg)');
      await FieldLog.w('bg', 'recording', '위치 스트림 시작 — 기록 중(owner=bg)');
      _updateNotification();
      // 완전종료 상태에서도 걸은 좌표를 서버 Error_log로 주기 전송(5초마다).
      _elogTimer =
          Timer.periodic(const Duration(seconds: 5), (_) => _flushElog());
      // 안전망: 경계정보 누락/스트림 고착 등으로 스스로 못 끝내는 세션을 강제 종료.
      _maxSessionTimer = Timer(_maxSession, () {
        FieldLog.w('bg', 'maxsession', '최대 세션시간(8h) 초과 → 강제 종료');
        _liveOffAndStop();
      });

      // iOS: 완전종료 자동라이브온은 로컬로 LA를 못 띄움 → 백엔드 push-to-start로 띄운다.
      //      (포그라운드가 이미 켠 LA가 있으면 _liveActivityId가 있으니 push-to-start 생략.)
      if (Platform.isIOS && _liveActivityId == null) {
        await _laPushStart();
      }
    } catch (e) {
      await _nativeLog('abort', 'start 예외: $e');
      await FieldLog.w('bg', 'abort', 'start 예외: $e');
      await _stop();
    }
  }

  Future<void> _onPosition(Position pos) async {
    // async 핸들러 인터리브 방지(prefs await 사이 두 틱이 겹쳐 좌표 순서/카운트가 꼬이는 것 방지).
    if (_ending || _stopped || _tickBusy) return;
    _tickBusy = true;
    try {
      // UI가 소유권을 가져갔으면(앱 열려 라이브 인계) bg는 즉시 정지(이중기록 방지).
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool(kPrefBgStopRequested) == true ||
            prefs.getString(kPrefRecordingOwner) != 'bg') {
          await FieldLog.w('bg', 'handoff',
              'UI가 소유권 가져감(bgStop=${prefs.getBool(kPrefBgStopRequested)}, owner=${prefs.getString(kPrefRecordingOwner)}) → bg 종료');
          await _handoffStop(); // live는 UI가 이어받음 → 서버 off 안 함
          return;
        }
      } catch (_) {}

      _ctl?.onPosition(pos.latitude, pos.longitude,
          at: pos.timestamp, alt: pos.altitude);

      // 눈송이 수집(포그라운드와 동일 규칙: 반경 내 + 세션당 좌표 1회)
      if (_isSnowballResort && _snowballInfo.isNotEmpty) {
        await _scanSnowballs(pos);
      }

      // 경계 이탈 판정(폴리곤 우선, 없으면 반경)
      final inside = _insideBoundary(pos.latitude, pos.longitude);

      // 완전종료(헤드리스)에서도 걸은 좌표를 Error_log로 전송(경로 시간순 분석용).
      _elogBuf.add({
        'user_id': _uid,
        'coordinates': 'POINT(${pos.longitude} ${pos.latitude})',
        'request_type': 'bg_position_stream',
        'created_at': (pos.timestamp).toUtc().toIso8601String(),
        'speed': pos.speed, // m/s (서버가 ×3.6으로 km/h 변환)
        'altitude': pos.altitude,
        'location_type': inside ? 'slope' : 'unknown',
      });
      if (_elogBuf.length >= 20) await _flushElog();

      if (inside) {
        _outside = 0;
      } else {
        _outside++;
        await FieldLog.w('bg', 'exit', '경계 밖 $_outside/$_exitConfirm점');
        if (_outside >= _exitConfirm) {
          await _liveOffAndStop();
        }
      }
    } finally {
      _tickBusy = false;
    }
  }

  Future<void> _liveOffAndStop() async {
    if (_ending) return;
    _ending = true;
    await FieldLog.w('bg', 'liveoff', '경계 이탈 확정 → flush + 서버 live-off + 서비스 종료');
    // ⚠️ liveOff를 flush/laPushEnd 예외에 묻지 않도록 분리(유령 라이브온 방지).
    try {
      await _laPushEnd(); // iOS push-to-start LA 종료
    } catch (_) {}
    try {
      await _api.liveOff({'user_id': _uid});
    } catch (e) {
      await FieldLog.w('bg', 'liveoff_err', 'liveOff 예외: $e');
    }
    await _stop(commit: true); // _stop이 _ctl.flush()로 잔여(이탈로 끝난) 런 commit
  }

  /// UI로 인계되는 경우(앱이 열려 UI가 소유권을 가져감): 서버 live-off는 **하지 않고**(UI가
  /// 라이브를 이어받음), bg의 '진행중 런'은 **commit하지 않고 버린다**. commit하면 같은 물리적
  /// 런이 bg 기록 + UI 기록으로 쪼개져 라이딩 횟수가 이중 집계되기 때문(UI가 그 런을 재기록함).
  Future<void> _handoffStop() async {
    if (_ending) return;
    _ending = true;
    await _stop(commit: false);
  }

  /// 모든 종료 경로의 단일 정리 지점. [commit]=true면 진행중 세션을 flush(commit-ride)해 보존하고,
  /// false(핸드오프)면 버린다. markOff(서버 live-off)는 호출부(_liveOffAndStop)에서 명시 처리.
  Future<void> _stop({bool commit = true}) async {
    if (_stopped) return;
    _stopped = true;
    try {
      _maxSessionTimer?.cancel();
      _maxSessionTimer = null;
    } catch (_) {}
    // 진행중 세션 commit(정상종료·OS종료 등 모든 종료에서 기록 보존). 핸드오프만 commit=false로 버림.
    if (commit) {
      try {
        _ctl?.flush();
      } catch (_) {}
    }
    try {
      _elogTimer?.cancel();
      _elogTimer = null;
    } catch (_) {}
    await _flushElog(); // 남은 좌표 마지막 전송
    try {
      await _posSub?.cancel();
      _posSub = null;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      // bg가 소유자였던 경우에만 소유권 해제(UI가 가져간 경우 건드리지 않음).
      if (prefs.getString(kPrefRecordingOwner) == 'bg') {
        await prefs.setString(kPrefRecordingOwner, '');
      }
    } catch (_) {}
    // 네이티브 FG서비스 종료 요청(상시 알림 내림 + 엔진 파기).
    try {
      await _bgChannel.invokeMethod('stopService');
    } catch (_) {}
  }

  /// 버퍼에 쌓인 좌표를 Error_log(error-log-bulk)로 일괄 전송. 실패 시 재적재.
  Future<void> _flushElog() async {
    if (_elogBuf.isEmpty || _uid <= 0) return;
    final batch = List<Map<String, dynamic>>.from(_elogBuf);
    _elogBuf.clear();
    try {
      final r = await _api.createErrorLogBulk(batch);
      if (!r.success) _elogBuf.insertAll(0, batch);
    } catch (_) {
      _elogBuf.insertAll(0, batch);
    }
  }

  /// 네이티브 FG서비스에 로그 위임(Android). path_provider 불능이어도 field_native.log에 남는다.
  Future<void> _nativeLog(String tag, String msg) async {
    if (!Platform.isAndroid) return;
    try {
      await _bgChannel.invokeMethod('nativeLog', {'tag': tag, 'msg': msg});
    } catch (_) {}
  }

  /// 네이티브 워치독에 '기록 시작' 보고(Android) → FG서비스 강제종료 취소.
  Future<void> _confirmRecording() async {
    if (!Platform.isAndroid) return;
    try {
      await _bgChannel.invokeMethod('confirmRecording');
    } catch (_) {}
  }

  void _extractBoundary(dynamic resortInfo) {
    _boundaryRing = null;
    _resortLat = 0;
    _resortLng = 0;
    _resortRadius = 0;
    if (resortInfo is! Map) return;
    try {
      final c = resortInfo['coordinates'];
      if (c is Map) {
        _resortLat = (c['latitude'] as num?)?.toDouble() ?? 0;
        _resortLng = (c['longitude'] as num?)?.toDouble() ?? 0;
      }
      _resortRadius = (resortInfo['radius'] as num?)?.toDouble() ?? 0;
      final b = resortInfo['boundary'];
      if (b is Map &&
          b['coordinates'] is List &&
          (b['coordinates'] as List).isNotEmpty) {
        final ring = (b['coordinates'] as List)[0];
        if (ring is List && ring.length >= 3) {
          _boundaryRing = ring
              .map<List<double>>(
                  (p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
              .toList();
        }
      }
    } catch (_) {}
  }

  bool _insideBoundary(double lat, double lng) {
    final ring = _boundaryRing;
    if (ring != null && ring.length >= 3) {
      return _pointInPolygon(lat, lng, ring);
    }
    if (_resortRadius > 0) {
      return _haversine(lat, lng, _resortLat, _resortLng) <= _resortRadius;
    }
    return true; // 경계 정보 없으면 보수적으로 내부 취급(서버가 commit 때 재판정)
  }

  void _updateNotification() {
    String text;
    if (_isSnowballResort && _collectedSnowballIds.isNotEmpty) {
      final int total = _collectedSnowballIds.length;
      final int gold = _collectedGoldSnowballIds.length;
      final int white = total - gold;
      final String sb = gold > 0 ? '❄️$white 🏅$gold' : '❄️$white';
      text = _rideCount > 0 ? '오늘 $_rideCount회 · 눈송이 $sb' : '눈송이 $sb 수집';
    } else {
      text = _rideCount > 0 ? '오늘 $_rideCount회 기록' : '슬로프를 타면 자동으로 기록돼요';
    }
    try {
      _bgChannel.invokeMethod('updateNotification', {
        'title': '라이딩 자동 기록 중',
        'text': text,
      });
    } catch (_) {}
  }

  /// 눈송이 반경 스캔 → 신규 좌표면 서버 기록 + 즉시 UI 반영.
  /// 포그라운드(vm_resortHome)와 동일 규칙: 반경 내 진입 + 세션당 좌표 1회.
  Future<void> _scanSnowballs(Position pos) async {
    for (final sb in _snowballInfo) {
      final coords = sb['coordinates'];
      final radius = sb['radius'];
      if (coords == null || radius == null) continue;
      if (!_withinRadius(pos, coords.toString(), (radius as num).toDouble())) {
        continue;
      }
      final int? id = sb['snowball_id'] is int
          ? sb['snowball_id'] as int
          : int.tryParse('${sb['snowball_id']}');
      if (id == null || _collectedSnowballIds.contains(id)) continue;
      final int setNum = (sb['set_num'] as num?)?.toInt() ?? 0;
      final bool gold = setNum >= 91;
      // 중복 호출 방지(먼저 선점). 실패 시 아래에서 되돌린다.
      _collectedSnowballIds.add(id);
      if (gold) _collectedGoldSnowballIds.add(id);
      try {
        final r = await _sbApi.createSnowballRecord({
          'user_id': _uid,
          'snowball_id': id,
          'coordinates': 'POINT (${pos.longitude} ${pos.latitude})',
          'event_date': _eventDate,
          'session_key': _sessionKey,
          if (_deviceId != null && _deviceId!.isNotEmpty) 'device_id': _deviceId,
        }).timeout(const Duration(seconds: 8)); // 네트워크 지연이 위치 스트림을 막지 않게
        if (r.success) {
          await FieldLog.w('bg', 'snowball',
              '${gold ? "황금" : "하얀"}눈송이 수집(set $setNum) id=$id 누적=${_collectedSnowballIds.length}');
          await _persistCollected();
          _updateNotification();
          _updateLiveActivityBg();
        } else {
          _collectedSnowballIds.remove(id);
          _collectedGoldSnowballIds.remove(id);
        }
      } catch (_) {
        _collectedSnowballIds.remove(id);
        _collectedGoldSnowballIds.remove(id);
      }
    }
  }

  /// 좌표문자열("SRID=4326;POINT (lng lat)" 또는 "POINT (lng lat)") 반경 판정.
  bool _withinRadius(Position pos, String coordinatesStr, double radius) {
    try {
      String body;
      if (coordinatesStr.contains(';POINT (')) {
        body = coordinatesStr.split(';POINT (')[1];
      } else if (coordinatesStr.contains('POINT (')) {
        body = coordinatesStr.split('POINT (')[1];
      } else {
        return false;
      }
      final parts =
          body.replaceAll(')', '').trim().split(RegExp(r'\s+'));
      final lng = double.parse(parts[0]);
      final lat = double.parse(parts[1]);
      return Geolocator.distanceBetween(
              pos.latitude, pos.longitude, lat, lng) <=
          radius;
    } catch (_) {
      return false;
    }
  }

  /// bg 수집 id를 prefs에 영속(UI가 라이브를 이어받을 때 카운트 연속용).
  Future<void> _persistCollected() async {
    try {
      final p = await SharedPreferences.getInstance();
      final sk = _sessionKey ?? '';
      await p.setString(kPrefBgCollectedSnowballs,
          '$sk|${_collectedSnowballIds.join(',')}');
      await p.setString(kPrefBgCollectedGold,
          '$sk|${_collectedGoldSnowballIds.join(',')}');
    } catch (_) {}
  }

  /// Live Activity 눈송이 수 즉시 갱신.
  /// - Android: 백그라운드 표시는 네이티브 FG서비스 알림(_updateNotification)이 담당 → 여기선 no-op.
  /// - iOS: 포그라운드에서 켜둔 LA가 살아있을 때만 갱신. 완전종료 자동라이브온은
  ///        LA 자체가 없음(= push-to-start=B 영역) → no-op.
  void _updateLiveActivityBg() {
    if (Platform.isAndroid) return;
    // iOS-A) 포그라운드가 켠 LA가 살아있으면 로컬 갱신.
    final id = _liveActivityId;
    if (id != null && id.isNotEmpty) {
      try {
        LiveActivityService.update(
          activityId: id,
          todayRideCount: _rideCount,
          sessionRideCount: _rideCount,
          lastSlopeName: '—',
          snowballCount: _collectedSnowballIds.length,
          goldSnowballCount: _collectedGoldSnowballIds.length,
        );
      } catch (_) {}
      return;
    }
    // iOS-B) 완전종료 자동라이브온(로컬 LA 없음) → 백엔드 push로 콘텐츠 갱신.
    if (_laPushStarted) {
      _api.laUpdate({
        'user_id': _uid,
        'today_ride_count': _rideCount,
        'session_ride_count': _rideCount,
        'last_slope_name': '—',
        if (_isSnowballResort) 'snowball_count': _collectedSnowballIds.length,
        if (_isSnowballResort) 'gold_snowball_count': _collectedGoldSnowballIds.length,
      });
    }
  }

  /// iOS 완전종료 자동라이브온: 백엔드 push-to-start로 LA를 띄운다.
  Future<void> _laPushStart() async {
    try {
      final res = await _api.laStart({
        'user_id': _uid,
        'resort_name': _resortName,
        'live_on_start_unix': (_sessionStartMs ~/ 1000),
        'today_ride_count': _rideCount,
        'session_ride_count': _rideCount,
        'last_slope_name': '—',
        'live_friend_count': 0,
        'snowball_count': _isSnowballResort ? _collectedSnowballIds.length : -1,
        'gold_snowball_count': _isSnowballResort ? _collectedGoldSnowballIds.length : -1,
      });
      final ok = res.success && (res.data is Map) && (res.data['ok'] == true);
      _laPushStarted = ok;
      await FieldLog.w('bg', 'la_pushstart',
          'push-to-start ok=$ok reason=${(res.data is Map) ? res.data['reason'] ?? res.data['apns_status'] : res.error}');
    } catch (e) {
      await FieldLog.w('bg', 'la_pushstart', '예외: $e');
    }
  }

  /// iOS push-to-start로 띄운 LA 종료(라이브오프 시).
  Future<void> _laPushEnd() async {
    if (!_laPushStarted) return;
    try {
      await _api.laEnd({'user_id': _uid});
    } catch (_) {}
    _laPushStarted = false;
  }

  // ── 순수 기하(이탈 판정용). auto_liveon_service는 bg_geo 의존이라 import 불가 → 자체 구현. ──
  bool _pointInPolygon(double lat, double lng, List<List<double>> ring) {
    bool inside = false;
    final n = ring.length;
    for (int i = 0, j = n - 1; i < n; j = i++) {
      final xi = ring[i][0], yi = ring[i][1];
      final xj = ring[j][0], yj = ring[j][1];
      final denom = (yj - yi) == 0 ? 1e-12 : (yj - yi);
      final intersect = ((yi > lat) != (yj > lat)) &&
          (lng < (xj - xi) * (lat - yi) / denom + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  double _haversine(double lat1, double lng1, double lat2, double lng2) {
    const earth = 6371000.0;
    double toRad(double d) => d * math.pi / 180.0;
    final dLat = toRad(lat2 - lat1);
    final dLng = toRad(lng2 - lng1);
    final a = (1 - math.cos(dLat)) / 2 +
        math.cos(toRad(lat1)) * math.cos(toRad(lat2)) * (1 - math.cos(dLng)) / 2;
    return 2 * earth * math.asin(math.min(1.0, math.sqrt(a)));
  }
}
