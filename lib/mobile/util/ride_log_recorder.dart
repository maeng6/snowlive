import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// 원격 라이딩 로그 수집(전 유저).
///
/// - **모든 유저**가 라이브온 시 로그를 기기 파일에 기록한다(대상 등록 개념 폐지).
/// - main()의 Zone print 후킹으로 모든 print/debugPrint/에러가 [log]로 전달된다 →
///   라이브 중 오류·커밋거부 등 앱 내부 로직이 전부 로그에 남는다.
/// - **라이브오프 때마다 자동으로 서버에 업로드**한다([stop]→[_autoUpload]).
///   추가로 GPS조작/에러 이벤트 발생 시 즉시 업로드([uploadOnEvent], 15초 스로틀).
/// - 길이 **상한 없음**(세션 전체 로그 그대로 전송 — 중요정보 유실 방지).
/// - **좌표는 로그에 남기지 않는다**([_redactCoords]) — 용량 절감 + 프라이버시.
///   (서버 GPS 에러 테이블 Error_log에는 좌표가 별도 보관되므로 궤적 분석엔 지장 없음)
/// - 서버는 7일 지난 로그를 자동 삭제한다.
class RideLogRecorder {
  RideLogRecorder._();
  static final RideLogRecorder instance = RideLogRecorder._();

  bool _enabled = false;
  IOSink? _sink;
  File? _file;
  File? _lastFile; // 라이브오프 후에도 업로드할 수 있게 유지
  DateTime? _sessionStart;
  int? _sessionUserId;
  Timer? _flushTimer;

  final List<String> _pending = <String>[];
  static const int _maxPending = 2000;
  // 한 줄 최대 길이. 거대한 문자열(스택트레이스·대형 배열 덤프 등)이 그대로 들어오면
  // 정규식 redaction·파일쓰기·메모리 버퍼를 비대하게 만든다. 넘치면 잘라 메모리/CPU를 bound.
  static const int _maxLineLen = 1000;

  bool get isActive => _enabled;

  /// 업로드할 로그가 있는지(현재/직전 세션 파일 존재).
  bool get hasLog => _lastFile != null;

  int? get sessionUserId => _sessionUserId;

  /// 라이브온 시 호출. **전원 상시 기록**(온디바이스 롤링, 캡 3일/20MB).
  /// 라이브오프 때마다 전원 자동 업로드([stop]→[_autoUpload]).
  Future<void> maybeStartForUser(dynamic userId) async {
    final uid = (userId is int) ? userId : int.tryParse('$userId');
    if (uid == null) return;
    _sessionUserId = uid;
    try {
      await start();
      log('[RideLog] 기록 시작 (user_id=$uid)');
      await _logLastExitReasons(); // 🪦 직전 프로세스가 OS에 왜 죽었는지 기록(백그라운드 kill 진단)
      await _logPermissionSnapshot('라이브온'); // 📍 시작 시점 위치권한 레벨 기록
    } catch (e) {
      debugPrint('[RideLog] start 실패: $e');
    }
  }

  /// 🪦 직전 프로세스 종료 사유(저메모리/시그널/OEM강제종료/ANR 등)를 로그에 남긴다.
  /// Android 11(API 30)+ `ActivityManager.getHistoricalProcessExitReasons`로 OS가 직접 제공.
  /// '죽을 당시 상태(importance)'가 FOREGROUND_SERVICE인데 죽었으면 OEM(삼성 등) 공격적 종료,
  /// LOW_MEMORY면 메모리 회수, OTHER면 OEM 백그라운드 관리일 확률이 높다.
  Future<void> _logLastExitReasons() async {
    // iOS: MetricKit이 수집한 직전 종료요약(백그라운드 메모리한도/메모리압박/워치독 등)을 읽는다.
    if (Platform.isIOS) {
      try {
        const ch = MethodChannel('ios_exit_reasons');
        final s = await ch.invokeMethod('getLastExitSummary');
        if (s is String && s.isNotEmpty) {
          log('🪦 [iOS종료] $s');
        }
      } catch (e) {
        debugPrint('[RideLog] iOS 종료사유 조회 실패: $e');
      }
      return;
    }
    if (!Platform.isAndroid) return;
    try {
      const ch = MethodChannel('detect_battery_saver');
      final res = await ch.invokeMethod('getExitReasons');
      if (res is! List || res.isEmpty) {
        log('🪦 [직전종료] 기록 없음(또는 API<30)');
        return;
      }
      // 가장 최근 3건까지(최근순). timestamp는 종료 시각(ms).
      for (final e in res.take(3)) {
        final m = Map<dynamic, dynamic>.from(e as Map);
        final reason = m['reasonText'] ?? m['reason'];
        final imp = m['importanceText'] ?? m['importance'];
        final desc = (m['description'] ?? '').toString();
        final pss = m['pssKb'];
        final ts = m['timestamp'];
        String when = '$ts';
        if (ts is int && ts > 0) {
          final d = DateTime.fromMillisecondsSinceEpoch(ts);
          when = '${_2(d.month)}/${_2(d.day)} ${_2(d.hour)}:${_2(d.minute)}:${_2(d.second)}';
        }
        final mem = (pss is int && pss > 0) ? ' pss=${(pss / 1024).toStringAsFixed(0)}MB' : '';
        log('🪦 [직전종료] 사유=$reason · 당시상태=$imp · 시각=$when$mem'
            '${desc.isNotEmpty ? " · desc=$desc" : ""}');
      }
    } catch (e) {
      debugPrint('[RideLog] 종료사유 조회 실패: $e');
    }
  }

  /// 📍 현재 위치 권한 레벨을 로그에 남긴다.
  /// 라이브 시작 시 'always'였다가 종료 시 'whileInUse'/'denied'면 그 세션에
  /// 권한 강등(삼성 절전·백그라운드 위치 리마인더 등)이 일어났다는 확정 증거.
  Future<void> _logPermissionSnapshot(String phase) async {
    try {
      final perm = await Geolocator.checkPermission();
      final svc = await Geolocator.isLocationServiceEnabled();
      final p = perm.toString().replaceFirst('LocationPermission.', '');
      log('📍 [위치권한@$phase] $p · 위치서비스=${svc ? "ON" : "OFF"}');
    } catch (e) {
      debugPrint('[RideLog] 권한 스냅샷 실패: $e');
    }
  }

  Future<void> start() async {
    if (_enabled) return; // 이미 기록 중이면 같은 세션 유지(재시작 대비)
    _enabled = true;
    _sessionStart = DateTime.now();
    try {
      final dir = await getApplicationDocumentsDirectory();
      await _pruneOldLogs(dir); // 온디바이스 롤링 캡(3일/20MB) 유지
      final t = _sessionStart!;
      final name =
          'ridelog_${t.year}${_2(t.month)}${_2(t.day)}_${_2(t.hour)}${_2(t.minute)}${_2(t.second)}.txt';
      _file = File('${dir.path}/$name');
      _lastFile = _file;
      _sink = _file!.openWrite(mode: FileMode.writeOnlyAppend);
      _sink!.writeln('==== RIDE LOG START ${t.toIso8601String()} (user_id=$_sessionUserId) ====');
      for (final l in _pending) {
        _sink!.writeln(l);
      }
      _pending.clear();
      _flushTimer = Timer.periodic(const Duration(seconds: 2), (_) => _flush());
    } catch (e) {
      debugPrint('[RideLog] start 실패: $e');
    }
  }

  /// Zone print 후킹에서 호출. 활성 상태일 때만 기록. 좌표는 제외(redact)한다.
  void log(String line) {
    if (!_enabled) return;
    // 너무 긴 줄은 redaction/파일쓰기 전에 먼저 잘라 CPU·메모리 부담을 bound한다.
    if (line.length > _maxLineLen) {
      line = '${line.substring(0, _maxLineLen)}…(+${line.length - _maxLineLen})';
    }
    final t = DateTime.now();
    final stamped =
        '[${_2(t.hour)}:${_2(t.minute)}:${_2(t.second)}.${_3(t.millisecond)}] ${_redactCoords(line)}';
    final sink = _sink;
    if (sink != null) {
      try {
        sink.writeln(stamped);
      } catch (_) {}
    } else if (_pending.length < _maxPending) {
      _pending.add(stamped);
    }
  }

  Future<void> _flush() async {
    try {
      await _sink?.flush();
    } catch (_) {}
  }

  /// 라이브오프 시 호출. 파일을 닫는다. 어드민 로그수집 **대상으로 등록된 유저면
  /// 세션 종료 시 자동으로 서버에 업로드**한다(유저가 "로그 전송"을 누르지 않아도 됨).
  Future<void> stop() async {
    if (!_enabled) return;
    await _logPermissionSnapshot('라이브오프'); // 📍 종료 시점 권한 레벨(강등 여부 판별)
    _enabled = false;
    _flushTimer?.cancel();
    _flushTimer = null;
    final sink = _sink;
    _sink = null;
    try {
      sink?.writeln('==== RIDE LOG END ${DateTime.now().toIso8601String()} ====');
      await sink?.flush();
      await sink?.close();
    } catch (_) {}
    // 전 유저 세션 종료 시 자동 업로드(네트워크 호출은 라이브오프를 막지 않게 백그라운드로).
    final uid = _sessionUserId;
    if (uid != null) unawaited(_autoUpload(uid));
  }

  /// 직전 세션 로그를 자동 업로드한다(전 유저, 대상 등록 개념 없음).
  /// 세션 종료 후 호출되므로(파일 닫힌 상태), **성공하면 기기에서 로그 파일을 지운다**
  /// — 휴대폰 용량 이슈 최소화. 실패하면 남겨두고(온디바이스 롤링 캡이 추후 정리).
  Future<void> _autoUpload(int uid) async {
    try {
      final ok = await uploadLatest(userId: uid);
      debugPrint('[RideLog] 자동 업로드 ${ok ? '성공' : '실패'} (user_id=$uid)');
      if (ok) await _deleteLastFile();
    } catch (e) {
      debugPrint('[RideLog] 자동 업로드 오류: $e');
    }
  }

  /// 업로드 성공 후 직전 세션 로그 파일을 기기에서 삭제. (세션 종료 후에만 호출)
  Future<void> _deleteLastFile() async {
    final f = _lastFile;
    _lastFile = null;
    _file = null;
    try {
      if (f != null && await f.exists()) {
        await f.delete();
        debugPrint('[RideLog] 업로드 완료 → 기기 로그 삭제: ${f.path}');
      }
    } catch (_) {}
  }

  DateTime? _lastEventUploadAt;

  /// GPS 조작/에러 등 **이상 상황**에서 현재(또는 직전) 세션 로그를 서버로 즉시
  /// 올린다 — **대상 등록 여부와 무관**. 같은 세션에서 에러가 연달아 나도 과도하게
  /// 전송하지 않도록 최소 15초 간격으로 스로틀한다.
  Future<void> uploadOnEvent(String reason) async {
    final uid = _sessionUserId;
    if (uid == null) return;
    final now = DateTime.now();
    if (_lastEventUploadAt != null &&
        now.difference(_lastEventUploadAt!) < const Duration(seconds: 15)) {
      return;
    }
    _lastEventUploadAt = now;
    try {
      final ok = await uploadLatest(userId: uid);
      debugPrint('[RideLog] 이벤트 업로드($reason) ${ok ? '성공' : '실패'} (user_id=$uid)');
    } catch (e) {
      debugPrint('[RideLog] 이벤트 업로드 오류: $e');
    }
  }

  /// 직전(또는 현재) 세션 로그를 서버로 업로드. 성공 시 true.
  Future<bool> uploadLatest({required int userId, String displayName = ''}) async {
    await _flush();
    final file = _lastFile;
    if (file == null || !await file.exists()) return false;
    try {
      final text = await file.readAsString();
      final resp = await http
          .post(
            Uri.parse('${RankingAPI.baseUrl}/debug/ride-log/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'user_id': userId,
              'display_name': displayName,
              'started_at': _sessionStart?.toIso8601String(),
              'app_info': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
              'log': text,
            }),
          )
          .timeout(const Duration(seconds: 60));
      return resp.statusCode == 200 || resp.statusCode == 201;
    } catch (e) {
      debugPrint('[RideLog] 업로드 실패: $e');
      return false;
    }
  }

  /// 라이브 자동복구(앱 비정상 종료 후 재시작) 시, 직전(크래시) 세션에서 남은
  /// 로그 파일을 서버로 업로드한다. 현재 세션 파일(_file)은 제외하고 최신 몇 개만.
  /// 성공 시 해당 파일 삭제. liveOff(showSummary:false) 경로는 stop()을 안 타서
  /// 그냥 두면 크래시 직전 로그가 영영 안 올라가므로(3일 뒤 prune), restore 시 이걸 호출.
  Future<void> uploadOrphanLogs(String reason, {int? userId}) async {
    final uid = userId ?? _sessionUserId;
    if (uid == null) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final cur = _file?.path;
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) =>
              f.path.contains('ridelog_') &&
              f.path.endsWith('.txt') &&
              f.path != cur)
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path)); // 파일명 타임스탬프 → 최신 먼저
      int done = 0;
      for (final f in files.take(3)) {
        try {
          if (!await f.exists()) continue;
          final text = await f.readAsString();
          if (text.trim().isEmpty) {
            await f.delete();
            continue;
          }
          final resp = await http
              .post(
                Uri.parse('${RankingAPI.baseUrl}/debug/ride-log/'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'user_id': uid,
                  'display_name': '',
                  'started_at': null,
                  'app_info':
                      '${Platform.operatingSystem} ${Platform.operatingSystemVersion} [$reason]',
                  'log': text,
                }),
              )
              .timeout(const Duration(seconds: 60));
          if (resp.statusCode == 200 || resp.statusCode == 201) {
            await f.delete();
            done++;
          }
        } catch (_) {}
      }
      debugPrint('[RideLog] 고아로그 업로드($reason) $done건 (user_id=$uid)');
    } catch (e) {
      debugPrint('[RideLog] 고아로그 업로드 오류: $e');
    }
  }

  /// 온디바이스 롤링 캡: 3일 지난 로그 삭제 + 총합 20MB 초과 시 오래된 것부터 삭제.
  Future<void> _pruneOldLogs(Directory dir) async {
    try {
      const maxAge = Duration(days: 3);
      const maxBytes = 20 * 1024 * 1024;
      final now = DateTime.now();
      var files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('ridelog_') && f.path.endsWith('.txt'))
          .toList();
      // 1) 오래된 것(3일 초과) 삭제
      for (final f in files.toList()) {
        try {
          if (now.difference(f.statSync().modified) > maxAge) {
            f.deleteSync();
            files.remove(f);
          }
        } catch (_) {}
      }
      // 2) 총 용량 20MB 초과 시 오래된 것부터 삭제
      files.sort((a, b) =>
          a.statSync().modified.compareTo(b.statSync().modified));
      int total = 0;
      for (final f in files) {
        try {
          total += f.lengthSync();
        } catch (_) {}
      }
      int i = 0;
      while (total > maxBytes && i < files.length) {
        try {
          final len = files[i].lengthSync();
          files[i].deleteSync();
          total -= len;
        } catch (_) {}
        i++;
      }
    } catch (_) {}
  }

  // ── 좌표 redaction ──────────────────────────────────────────────
  // 로그에서 위·경도 좌표를 지운다(용량 절감 + 프라이버시). 다음을 치환:
  //  ① lat/lon/lng/latitude/longitude [:=] 숫자  → 'lat=·'
  //  ② POINT(lng lat) / (lat, lng) 형태의 좌표쌍
  //  ③ 한국 좌표 범위 소수(위도 33~39.xxxx, 경도 124~132.xxxx, 소수 4자리+) → '·'
  // 거리·속도·고도·점수·에러메시지 등 좌표가 아닌 숫자는 보존한다.
  static final RegExp _reKV = RegExp(
      r'(lat|lon|lng|latitude|longitude)\s*[:=]\s*-?\d{1,3}\.\d+',
      caseSensitive: false);
  static final RegExp _rePoint = RegExp(
      r'POINT\s*\(\s*-?\d{1,3}\.\d+\s+-?\d{1,3}\.\d+\s*\)',
      caseSensitive: false);
  static final RegExp _rePair = RegExp(
      r'\(\s*3[3-9]\.\d{4,}\s*,\s*1(?:2[4-9]|3[0-2])\.\d{4,}\s*\)');
  static final RegExp _reKorLat = RegExp(r'\b3[3-9]\.\d{4,}\b');
  static final RegExp _reKorLng = RegExp(r'\b1(?:2[4-9]|3[0-2])\.\d{4,}\b');

  static String _redactCoords(String s) {
    try {
      return s
          .replaceAll(_rePoint, 'POINT(·)')
          .replaceAllMapped(_reKV, (m) => '${m.group(1)}=·')
          .replaceAll(_rePair, '(·)')
          .replaceAll(_reKorLat, '·')
          .replaceAll(_reKorLng, '·');
    } catch (_) {
      return s;
    }
  }

  static String _2(int n) => n.toString().padLeft(2, '0');
  static String _3(int n) => n.toString().padLeft(3, '0');
}
