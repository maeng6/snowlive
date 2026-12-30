import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'slope_geometry.dart';
import 'polygon_session_machine.dart';
import 'package:com.snowlive/mobile/service/gyro_turn_detector.dart';
import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:com.snowlive/mobile/util/ride_log_recorder.dart';
import 'package:com.snowlive/mobile/service/ride_native_probe.dart';
import 'package:com.snowlive/mobile/service/ride_core_source.dart';

/// 폴리곤 라이딩 통합 컨트롤러 (Phase 3).
/// check-wb 응답으로 폴리곤/노브를 초기화하고, GPS 점을 세션머신에 흘려
/// 라이딩이 커밋되면 commit-ride로 서버 전송한다. vm_resortHome(poly=true) 및
/// 테스트 앱에서 공통으로 사용.
///
/// 연결 예)
///   final ctl = PolygonRidingController(userId);
///   ctl.onLog = (m) => debugPrint(m);
///   ctl.configureFromCheckWb(checkWbResponseData);   // 리조트 진입 시 1회
///   ...위치 스트림에서... ctl.onPosition(pos.latitude, pos.longitude);
///   ...라이브오프/리조트 이탈 시... ctl.flush();
class PolygonRidingController {
  final int userId;
  final RankingAPI _api = RankingAPI();

  PolygonSessionMachine? _machine;

  /// 병행전환 플래그 (check-wb의 riding_config에서 수신)
  bool writePolygon = true;
  bool writeLegacy = true;

  /// [HL-5 섀도우] 네이티브 기록기 게이트(서버 native_recorder_mode 해석값).
  ///   네이티브가 라이브오프 때 judge→commit을 '실제 발사'하는지.
  bool nativeRecorder = false;

  /// [HL-5 섀도우] Dart 병행 커밋 플래그(서버 dart_parallel_commit).
  ///   true  = 섀도우: Dart는 실데이터로 그대로 커밋(네이티브는 서버가 is_test 강제) → 둘 다 기록.
  ///   false = 컷오버: 네이티브가 유일 기록자 → Dart 커밋은 억제(유실 0, 네이티브가 올림).
  /// ⚠️ nativeRecorder=false면 이 값과 무관하게 Dart가 항상 기록(기본 라이브 = Dart).
  bool dartParallel = false;

  void Function(String message)? onLog;

  /// 서버 커밋 완료 콜백 (CommitEvent, commit-ride 응답 data 또는 null)
  void Function(CommitEvent ev, Map<String, dynamic>? resp)? onCommitted;

  /// 폴리곤 에러 보고 콜백 (requestType, message). 신 방식(폴리곤) 디버깅을 위해
  /// 커밋 실패/예외·세션머신 예외를 서버 에러로그·기기 로그 업로드로 연결한다.
  void Function(String requestType, String message)? onError;

  PolygonRidingController(this.userId);

  bool get ready => _machine != null;
  int get slopeCount => _machine?.slopes.length ?? 0;

  /// 🟦 폴리곤 핫스왑 — 라이브 세션 유지한 채 슬로프 지오메트리만 교체.
  /// 라이브 중 polygon_version 상승 감지 시 check-wb 재조회 data로 호출한다.
  /// (어드민 폴리곤 수정이 하루종일 라이브온인 기기에도 다음 활주부터 반영)
  void hotswapFromCheckWb(Map<String, dynamic> data) {
    if (_machine == null) return;
    final rawSlopes = (data['slope_info_2627'] as List?) ?? const [];
    final slopes = rawSlopes
        .map((j) => SlopePoly.fromJson(j as Map<String, dynamic>))
        .where((s) => s.hasPolygon)
        .toList();
    if (slopes.isEmpty) return;
    _machine!.swapGeometry(slopes);
    final pv = (data['polygon_version'] as num?)?.toInt();
    if (pv != null) polygonVersion = pv;
    // [HL-4c] 폴리곤 교체분을 네이티브 공유상태에도 반영.
    unawaited(RideNativeProbe.saveSharedState(userId: userId, data: data));
    onLog?.call('폴리곤 핫스왑: 슬로프 ${slopes.length}개 교체 (v=$polygonVersion)');
  }

  /// check-wb 응답(data)으로 폴리곤 슬로프 + 세션노브 초기화.
  /// data['slope_info_2627'] (GeoJSON) + data['riding_config'] 사용.
  /// 현재 적용된 폴리곤 버전(서버 polygon_version). 0=미수신. 라이브 중 버전 상승 감지에 사용.
  int polygonVersion = 0;

  void configureFromCheckWb(Map<String, dynamic> data) {
    // [HL-4c] 네이티브 공유상태 계약 영속화 — 헤드리스 네이티브 커밋이 쓸 user/device/base/슬로프/노브
    // 스냅샷을 매 조회마다 갱신(fire-and-forget). 네이티브 전환(#459) 전에도 안전(발사는 아직 Dart).
    unawaited(RideNativeProbe.saveSharedState(userId: userId, data: data));
    final rawSlopes = (data['slope_info_2627'] as List?) ?? const [];
    final slopes = rawSlopes
        .map((j) => SlopePoly.fromJson(j as Map<String, dynamic>))
        .where((s) => s.hasPolygon)
        .toList();
    final pv = (data['polygon_version'] as num?)?.toInt();
    if (pv != null) polygonVersion = pv;

    final cfg = (data['riding_config'] as Map<String, dynamic>?) ?? const {};
    writePolygon = (cfg['write_polygon'] ?? true) == true;
    writeLegacy = (cfg['write_legacy'] ?? true) == true;
    // [HL-5 섀도우] 네이티브 기록기/병행 커밋 게이트 — _handleCommit 억제 판단에 사용.
    nativeRecorder = (cfg['native_recorder'] ?? false) == true;
    dartParallel = (cfg['dart_parallel'] ?? false) == true;
    // [HL-5 구멍수정] 네이티브 기록기가 켜지면, 네이티브 judge/commit 가 읽는 core.js 를 반드시
    //   디바이스에 materialize 한다(서버 ride_core_version 과 동기화). 과거엔 설정화면 자가진단
    //   버튼에서만 ensure 가 불려, 평상시 라이브온 땐 core.js 가 없어 "core load 실패"로 네이티브
    //   커밋이 0건이 되는 구멍이 있었다. 네이티브 OFF면 불필요하므로 호출 안 함.
    if (nativeRecorder) {
      unawaited(RideCoreSource.ensure(
        userId: userId,
        serverVersion: data['ride_core_version'] as String?,
      ));
    }
    final exitTol = (cfg['exit_tolerance'] as num?)?.toInt() ?? 3;
    final band = (cfg['band_meters'] as num?)?.toDouble() ?? 25.0;
    // 재진입 유예(초) — 짧은 이탈로 한 라이딩이 두 세션으로 쪼개지는 중복 방지.
    final reentryGraceSec = (cfg['reentry_grace'] as num?)?.toDouble() ?? 8.0;
    // 🧪 테스트 리조트(Resort_info.is_test)면 커밋 하강/고도/커버리지 게이트 완화 — 평탄 QA 위치 기록용.
    final relaxGate = (cfg['relax_ride_gate'] ?? false) == true;

    // 🛟 라이브 세션 보존 가드 — 이미 머신이 있고 '진행 중 상태(busy)'면 절대 새 머신을
    // 만들지 않는다. configureFromCheckWb가 라이브 도중(영역데이터 재로드 등) 재호출되면
    // 새 PolygonSessionMachine 생성이 진행 중 _active·_cluster(커밋대기)·_entryBuf(상단 씨앗점)를
    // 통째로 날려 → 하강 상단 유실·세션 중간 재시작(front-cut)·대기 커밋 유실이 났다(50386·
    // 50679·51808 근본). busy는 active뿐 아니라 '진입버퍼 누적 중'·'finalize 대기 중'까지 포함해
    // 단 한 점의 유실도 없게 한다. 폴리곤 핫스왑과 동일하게 지오메트리만 교체하고 세션은 유지.
    // (band/exit/grace 등 config 노브는 완전 idle 시 다음 재생성에서 반영 — 지극히 드묾)
    if (_machine != null && _machine!.busy) {
      if (slopes.isNotEmpty) _machine!.swapGeometry(slopes); // 빈 목록이면 지오메트리 보존
      if (pv != null) polygonVersion = pv;
      onLog?.call('라이브 중 재조회 → 세션 보존(지오메트리만 교체, ${slopes.length}개)');
      drainQueue();
      return;
    }

    final m = PolygonSessionMachine(slopes,
        exitConfirm: exitTol, bandM: band,
        reentryGraceMs: (reentryGraceSec * 1000).round(),
        relaxGates: relaxGate);
    m.onLog = (msg) {
      onLog?.call(msg);
    };
    m.onCommit = (ev) {
      _handleCommit(ev); // fire-and-forget (서버 전송)
    };
    _machine = m;
    onLog?.call('폴리곤 슬로프 ${slopes.length}개 로드 (exit=$exitTol, band=$band, grace=${reentryGraceSec}s)');
    // 리조트 재진입 = 네트워크가 돌아왔을 가능성 → 밀린 커밋을 먼저 비운다.
    drainQueue();
  }

  /// 위치 스트림에서 매 좌표 호출 (writePolygon일 때만 판별)
  /// alt: GPS 고도(m, 있으면 per-point 샘플에 저장)
  void onPosition(double lat, double lng, {DateTime? at, double? alt}) {
    if (!writePolygon) return;
    try {
      _machine?.onPoint(GeoPt(lat, lng), at ?? DateTime.now(), alt: alt);
    } catch (e) {
      onError?.call('poly_onpoint_error', 'onPoint exception: $e');
    }
  }

  /// 현재 라이딩 중인 슬로프 id (없으면 null) — live position is_riding/slope_id용
  int? get currentSlopeId {
    final ins = _machine?.inside;
    if (ins == null) return null;
    for (final e in ins.entries) {
      if (e.value == true) return e.key;
    }
    return null;
  }

  /// 현재 라이딩 중인 슬로프 이름 (없으면 null) — 실시간현황 사진 캡션용
  String? get currentSlopeName {
    final id = currentSlopeId;
    if (id == null) return null;
    final slopes = _machine?.slopes;
    if (slopes == null) return null;
    for (final s in slopes) {
      if (s.slopeId == id) return s.name;
    }
    return null;
  }

  /// 현재 좌표가 든 슬로프의 '닉네임'(없으면 null) — 실시간현황 캡션 표기용.
  String? get currentSlopeNickname {
    final id = currentSlopeId;
    if (id == null) return null;
    final slopes = _machine?.slopes;
    if (slopes == null) return null;
    for (final s in slopes) {
      if (s.slopeId == id) {
        return (s.nickname.isNotEmpty) ? s.nickname : s.name;
      }
    }
    return null;
  }

  bool get isRiding => (_machine?.activeSummary ?? 'IDLE') != 'IDLE';

  // 🎿 자이로 턴 검출기(B안) — 라이브 동안 50Hz로 수직축 yaw 턴을 집계, 커밋 시 세션창으로 귀속.
  final GyroTurnDetector imuTurns = GyroTurnDetector();
  /// 라이브온 시 호출 — 센서 구독 시작 + 누적 초기화.
  void startImu() { imuTurns.reset(); imuTurns.start(); }
  /// 라이브오프 시 호출 — 센서 구독 종료.
  Future<void> stopImu() => imuTurns.stop();
  /// 위치 업데이트마다 호출 — 활강 여부(세션 활성)+속도(km/h) 전달(활강 중만 집계, 반경 v/ω용).
  void feedImu(double speedKmh) => imuTurns.setRideState(skiing: isRiding, speedKmh: speedKmh);

  /// 세션 종료(라이브오프/리조트 이탈) 시 남은 활성 세션 정산 → 커밋 트리거
  void flush() {
    try {
      _machine?.flush(DateTime.now());
    } catch (e) {
      onError?.call('poly_flush_error', 'flush exception: $e');
    }
  }

  Future<void> _handleCommit(CommitEvent ev) async {
    if (!writePolygon) return;
    // [HL-5 컷오버] 네이티브가 유일 기록자인 상태(native_recorder ON + dart_parallel OFF)면
    //   Dart 커밋을 억제한다 — 네이티브가 라이브오프 때 같은 세션을 올리므로 이중기록 방지.
    //   (섀도우: dart_parallel ON → 아래로 진행해 Dart는 실데이터 그대로 커밋, 네이티브는 서버가 is_test 강제)
    if (nativeRecorder && !dartParallel) {
      try {
        RideLogRecorder.instance.log(
            '[Session] commit SUPPRESSED(네이티브 단독 기록) slope=${ev.slopeId} '
            'dist=${ev.distanceM.toStringAsFixed(0)}m');
      } catch (_) {}
      onLog?.call('commit 억제: 네이티브 기록기 단독(dart_parallel off)');
      onCommitted?.call(ev, null); // UI 흐름(세션 종료) 유지
      return;
    }
    // 🧾 세션 신원을 업로드 로그에 남긴다(중복/겹침 커밋 원인추적용). 세션당 1줄·배열덤프 없음.
    //   예) [Session] commit slope=48 dist=143m prog=0.793→0.995 at=14:32:17→14:58:33
    try {
      String _hms(DateTime t) {
        final l = t.toLocal();
        String two(int v) => v.toString().padLeft(2, '0');
        return '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
      }
      RideLogRecorder.instance.log(
          '[Session] commit slope=${ev.slopeId} dist=${ev.distanceM.toStringAsFixed(0)}m '
          'prog=${ev.entryProgress.toStringAsFixed(3)}→${ev.exitProgress.toStringAsFixed(3)} '
          'at=${_hms(ev.startedAt)}→${_hms(ev.at)}');
    } catch (_) {}
    final session = <String, dynamic>{
      'slope_id': ev.slopeId,
      'distance': ev.distanceM,
      'entry_progress': ev.entryProgress,
      'exit_progress': ev.exitProgress,
      'avg_speed': ev.avgSpeedKmh,
      'max_speed': ev.maxSpeedKmh,
      'coverage': ev.coverageRatio,
      'started_at': ev.startedAt.toUtc().toIso8601String(),
      'ended_at': ev.at.toUtc().toIso8601String(),
      'track': ev.track.map((p) => [p.lng, p.lat]).toList(),
      if (ev.samples != null) 'samples': ev.samples,
    };
    // 🎿 자이로 턴(B안) — 판별은 서버에서. 앱은 이 세션 시간창의 '턴 피크 이벤트'(ts/반경/부호)만
    // 보낸다. 서버는 GPS 기본검출에, GPS점 간격이 큰 '블라인드 구간'에만 이 이벤트를 융합한다.
    try {
      final turnEvents = imuTurns.eventsPayload(from: ev.startedAt, to: ev.at);
      if (turnEvents.isNotEmpty) {
        session['imu_turn_events'] = turnEvents;
      }
    } catch (_) {}
    // 이 계정에 로그인된 현재 기기 식별자. 서버는 이 값이 계정에 등록된
    // device_id와 다르면 커밋을 거부한다(한 계정 2기기 동시 라이딩 중복기록 방지).
    String? deviceId;
    try {
      deviceId = await getSecureStorage().read(key: 'device_id');
    } catch (_) {
      deviceId = null;
    }
    // 1) 즉시 전송 — 네트워크 일시장애(산 위 음영/와이파이 전환)엔 몇 번 백오프 재시도.
    final (outcome, sent) = await _sendSessions([session], deviceId, ev: ev);
    if (outcome == _CommitOutcome.ok && sent != null) {
      try {
        RideLogRecorder.instance.log(
            '[Session] commit OK slope=${ev.slopeId} inserted=${sent['inserted_count'] ?? 0}');
      } catch (_) {}
      onCommitted?.call(ev, sent);
      onLog?.call('☁ commit-ride ${ev.name} (${ev.distanceM.toStringAsFixed(0)}m) '
          '→ ${sent['inserted_count'] ?? 0}');
      // 이번에 성공 = 네트워크 살아있음 → 밀려있던 큐도 비운다.
      unawaited(drainQueue(deviceId: deviceId));
      return;
    }
    // 2-a) 서버가 '영구 거부'(4xx) = 재전송해도 결과 동일 → 큐에 넣지 않고 폐기한다.
    //       (잘못된 user 등 기록 불가 세션. 보관하면 매 커밋·라이브온마다 재전송돼 유령 노이즈)
    if (outcome == _CommitOutcome.rejected) {
      try {
        RideLogRecorder.instance.log(
            '[Session] commit REJECTED(영구거부·폐기) slope=${ev.slopeId} dist=${ev.distanceM.toStringAsFixed(0)}m');
      } catch (_) {}
      onLog?.call('commit-ride 서버 거부 → 폐기(재전송 안 함)');
      onCommitted?.call(ev, null); // UI 흐름 유지
      return;
    }
    // 2-b) 일시장애(네트워크 끊김/서버 5xx) → 영구 큐에 적재(앱 재시작·다음 라이딩/재진입 때 재전송).
    //       유실 방지. 서버 commit-ride에 재전송 중복가드가 있어 중복 적재돼도 안전하다.
    await _enqueue(session);
    try {
      RideLogRecorder.instance.log(
          '[Session] commit QUEUED(전송실패) slope=${ev.slopeId} dist=${ev.distanceM.toStringAsFixed(0)}m');
    } catch (_) {}
    onError?.call('poly_commit_error',
        'commit-ride 전송 실패 → 재시도 큐 적재 (slope=${ev.slopeId}, dist=${ev.distanceM.toStringAsFixed(0)}m)');
    onLog?.call('commit-ride 실패 → 큐에 저장(나중에 자동 재전송)');
    onCommitted?.call(ev, null); // UI 흐름 유지(집계는 다음 fetch에 반영)
  }

  /// 세션들을 commit-ride로 전송(백오프 재시도).
  /// 반환: (결과, 성공 시 응답 data). 결과는
  ///  · ok        : 200 성공(data 동봉)
  ///  · rejected  : 4xx 영구 거부(재전송·보관 무의미 → 호출측이 폐기)
  ///  · transient : 네트워크 끊김/서버 5xx(일시 오류 → 호출측이 큐 보존 후 재전송)
  Future<(_CommitOutcome, Map<String, dynamic>?)> _sendSessions(
      List<Map<String, dynamic>> sessions, String? deviceId,
      {CommitEvent? ev}) async {
    const delays = [Duration.zero, Duration(seconds: 2), Duration(seconds: 5)];
    for (var i = 0; i < delays.length; i++) {
      if (delays[i] > Duration.zero) await Future.delayed(delays[i]);
      try {
        final res = await _api.commitRide({
          'user_id': userId,
          if (deviceId != null && deviceId.isNotEmpty) 'device_id': deviceId,
          'sessions': sessions,
        });
        if (res.success) {
          return (_CommitOutcome.ok,
              (res.data as Map<String, dynamic>?) ?? const <String, dynamic>{});
        }
        final sc = res.statusCode ?? 0;
        if (sc >= 400 && sc < 500) {
          // 서버가 명시적으로 '기록 불가'라고 거부 = 재시도해도 동일 → 영구 거부.
          onError?.call('poly_commit_failed',
              'commit-ride rejected (permanent, status=$sc, try ${i + 1})');
          return (_CommitOutcome.rejected, null);
        }
        // 5xx(또는 상태불명) = 서버 일시 오류 → 남은 백오프로 더 재시도.
        onLog?.call('commit-ride 서버오류(status=$sc) 재시도 ${i + 1}/${delays.length}');
        continue;
      } catch (e) {
        // 네트워크 예외만 재시도(ClientException/SocketException: timeout·주소할당 실패 등).
        onLog?.call('commit-ride 재시도 ${i + 1}/${delays.length} 예외: $e');
      }
    }
    // 재시도 소진 = 아직 일시장애(네트워크/5xx) → 보존 대상.
    return (_CommitOutcome.transient, null);
  }

  static const String _qKeyPrefix = 'poly_commit_queue_';
  static const int _qMax = 50; // 과도 적재 방지
  // 🛡️ 유령 방지 안전상한 — 일시오류(5xx)가 '영구히' 반복되는 병적 세션도 결국 큐에서 비운다.
  //   네트워크/서버 복구 전에는 유실 없이 재전송하되, 아래 상한을 넘으면 폐기한다.
  static const int _qMaxAttempts = 240; // 재전송 240회 초과(라이브온·커밋마다 1회면 수십 일분)
  static const int _qMaxAgeMs = 14 * 24 * 60 * 60 * 1000; // 적재 후 14일 초과
  String get _qKey => '$_qKeyPrefix$userId';

  // 큐 항목은 {'s': 세션, 'a': 재시도횟수, 'ts': 최초적재 epoch ms}로 저장한다.
  // (구버전은 세션 Map 자체를 저장 — drainQueue가 레거시도 함께 수용)
  Future<void> _enqueue(Map<String, dynamic> session) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final list = sp.getStringList(_qKey) ?? <String>[];
      list.add(jsonEncode({
        's': session,
        'a': 0,
        'ts': DateTime.now().millisecondsSinceEpoch,
      }));
      // 상한 초과 시 오래된 것부터 버린다(가장 최근 세션 우선 보존).
      while (list.length > _qMax) {
        list.removeAt(0);
      }
      await sp.setStringList(_qKey, list);
    } catch (e) {
      onLog?.call('commit 큐 저장 실패: $e');
    }
  }

  /// 영구 큐에 쌓인 실패 세션을 재전송한다.
  ///  · 200 성공            → 큐에서 제거
  ///  · 4xx 영구 거부       → 폐기(무한 재전송·유령 방지)
  ///  · 일시오류(네트워크/5xx) → 재시도횟수 올려 보존(유실 방지)
  ///  · 안전상한(횟수/나이) 초과 → 폐기
  Future<void> drainQueue({String? deviceId}) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final list = sp.getStringList(_qKey) ?? <String>[];
      if (list.isEmpty) return;
      String? dev = deviceId;
      if (dev == null) {
        try {
          dev = await getSecureStorage().read(key: 'device_id');
        } catch (_) {
          dev = null;
        }
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final remaining = <String>[];
      int okCount = 0, dropCount = 0;
      for (final raw in list) {
        Map<String, dynamic> entry;
        try {
          entry = jsonDecode(raw) as Map<String, dynamic>;
        } catch (_) {
          continue; // 깨진 항목은 버림
        }
        // 신규 래퍼{s,a,ts} / 레거시 bare 세션 모두 수용.
        Map<String, dynamic> session;
        int attempts;
        int ts;
        if (entry['s'] is Map) {
          session = (entry['s'] as Map).cast<String, dynamic>();
          attempts = (entry['a'] is int) ? entry['a'] as int : 0;
          ts = (entry['ts'] is int) ? entry['ts'] as int : nowMs;
        } else {
          session = entry; // 레거시(세션 Map 자체)
          attempts = 0;
          ts = nowMs;
        }
        // 안전상한: 너무 많이 시도했거나 너무 오래된 항목은 폐기(유령 방지).
        if (attempts >= _qMaxAttempts || (nowMs - ts) >= _qMaxAgeMs) {
          dropCount++;
          onError?.call('poly_commit_failed',
              'commit 큐 항목 폐기(상한초과 attempts=$attempts '
              'age=${((nowMs - ts) / 86400000).toStringAsFixed(1)}d)');
          continue;
        }
        final (outcome, _) = await _sendSessions([session], dev);
        if (outcome == _CommitOutcome.ok) {
          okCount++;
          continue; // 성공 → 큐에서 제거
        }
        if (outcome == _CommitOutcome.rejected) {
          dropCount++; // 4xx 영구 거부 → 폐기
          continue;
        }
        // transient → 재시도횟수 +1 하여 보존(유실 방지).
        remaining.add(jsonEncode({'s': session, 'a': attempts + 1, 'ts': ts}));
      }
      await sp.setStringList(_qKey, remaining);
      if (okCount > 0 || dropCount > 0) {
        onLog?.call('commit 큐 재전송: $okCount건 성공, $dropCount건 폐기, '
            '${remaining.length}건 대기');
      }
    } catch (e) {
      onLog?.call('commit 큐 비우기 실패: $e');
    }
  }
}

/// commit-ride 전송 결과 — 큐가 유실(일시오류 폐기)·유령(영구거부 보관)을 만들지 않도록 구분.
enum _CommitOutcome { ok, rejected, transient }
