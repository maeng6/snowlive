import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// 검출된 턴 1개. 시각(t)·회전부호(side:+1 좌/-1 우)·누적방향각(integDeg)·
/// 최대 각속도(peakOmegaDps, deg/s)·반경(radiusM = v/ω, GPS속도 피드 시).
class TurnEvent {
  final DateTime t;          // 턴 중심(최대 각속도) 시각
  final int side;            // +1 좌(반시계) / -1 우(시계)
  final double integDeg;     // 이 턴의 누적 방향변화(deg)
  final double peakOmegaDps; // 최대 각속도(deg/s)
  final double? radiusM;     // 반경(m) = 속도/각속도 — GPS 속도 피드 있을 때만
  const TurnEvent(this.t, this.side, this.integDeg, this.peakOmegaDps, this.radiusM);
}

/// 자이로(+가속도) 기반 턴 검출기 (B안 코어 + 활강게이트/반경융합).
///
/// 원리: 폰 자세와 무관하게 '중력(수직)축 둘레 회전율' yawRate = dot(gyro, gravityUnit)
/// 을 50Hz로 읽어, 서버 _detect_turns와 동일한 edge-change(부호 유지 런 + 누적각 게이트)
/// 로직을 적용한다. GPS 1Hz가 못 보는 고속 숏턴이 50Hz에선 턴당 50~75샘플로 분해된다.
///
/// 융합(B-P2): GPS가 '활강 중'일 때만 턴을 집계하고(폴링/범프/리프트 배제), 턴별 반경은
/// v/ω(GPS속도 ÷ 자이로각속도)로 낸다. 원시 IMU는 저장·전송하지 않는다.
class GyroTurnDetector {
  // ── 검출 파라미터(서버 _detect_turns와 동일 철학, 50Hz용) ──
  static const double _deadDps = 8.0;     // 각속도 데드밴드(deg/s) — 미세 떨림/정지 무시
  static const double _sumDeg = 25.0;     // 한 턴 최소 누적 방향변화(deg) — 노이즈/드리프트 배제
  static const double _gravityLpAlpha = 0.1;  // 중력 추정 저역통과 계수
  static const double _yawLpAlpha = 0.3;      // yawRate 저역통과(채터 제거)
  // 자이로는 고속 숏턴 분해에 50Hz 필요. 가속도계는 중력벡터(저역통과) 추정용이라 느려도
  // 충분 → 10Hz로 낮춰 배터리 절감(콜백 1/5). 센서 구독 자체는 '활강 중에만' 연다.
  static const Duration _gyroPeriod = Duration(milliseconds: 20);  // 50Hz
  static const Duration _accPeriod = Duration(milliseconds: 100);  // 10Hz
  // 턴 반경 분류(서버 GPS 기준 동일): 숏<5, 미디엄 5~10, 롱≥10 (m)
  static const double _shortMaxM = 5.0;
  static const double _longMinM = 10.0;

  // ── 상태 ──
  StreamSubscription? _accSub;
  StreamSubscription? _gyroSub;
  bool _running = false;     // 라이브 세션 활성(라이브온~오프)
  bool _sensorsOn = false;   // 센서 스트림이 실제로 열려있는지(=활강 중일 때만)

  // 중력 단위벡터 추정(가속도 저역통과)
  double _gx = 0, _gy = 0, _gz = 9.8;
  bool _gravInit = false;

  double _yawF = 0;                 // 저역통과된 yawRate(deg/s)
  DateTime? _lastGyroAt;

  // 🎿 활강 게이트 — GPS가 '활강 중'이라고 알릴 때만 턴 집계. 현재 속도(m/s)는 반경용.
  bool _skiing = false;
  double _curSpeedMps = 0;

  // 현재 진행 중인 런(같은 부호 구간) 누적
  int _runSign = 0;
  double _runSumDeg = 0;            // ∫|yawRate|dt
  double _runPeakDps = 0;           // 이 런 최대 |yawRate|
  DateTime? _runPeakAt;
  double _runPeakSpeedMps = 0;      // 최대 각속도 시점의 속도(반경 v/ω용)

  final List<TurnEvent> _events = [];
  List<TurnEvent> get events => List.unmodifiable(_events);

  bool get isRunning => _running;

  /// GPS 측에서 매 위치 업데이트마다 호출 — 활강 여부 + 현재 속도(km/h) 전달.
  /// 🔋 활강 중일 때만 센서 스트림을 연다(리프트·정지·대기 땐 accel·gyro 모두 off).
  /// 라이브 내내 50Hz×2를 돌리던 배터리 드레인을 '실제 활강 구간'으로 한정한다.
  void setRideState({required bool skiing, double speedKmh = 0}) {
    _skiing = skiing;
    _curSpeedMps = (speedKmh.isFinite && speedKmh > 0) ? speedKmh / 3.6 : 0;
    if (skiing) {
      _enableSensors();   // 활강 시작 → 센서 켬(이미 켜져 있으면 무시)
    } else {
      _flushRun();        // 활강 종료 시 진행 중 런 마감
      _disableSensors();  // 센서 끔 → 리프트/대기 동안 모션센서 완전 정지
    }
  }

  void start() {
    if (_running) return;
    _running = true;
    _resetRun();
    // 센서는 여기서 바로 열지 않는다 — 첫 활강(setRideState skiing=true) 때 _enableSensors.
  }

  Future<void> stop() async {
    _running = false;
    await _disableSensors();
    _flushRun();   // 진행 중이던 마지막 런 마무리
  }

  /// 센서 스트림 구독(활강 진입 시). 가속도계 10Hz·자이로 50Hz로 분리해 연다.
  void _enableSensors() {
    if (!_running || _sensorsOn) return;
    _sensorsOn = true;
    _gravInit = false;     // 재진입마다 중력벡터 재추정
    _lastGyroAt = null;
    _accSub = accelerometerEventStream(samplingPeriod: _accPeriod).listen(_onAcc);
    _gyroSub = gyroscopeEventStream(samplingPeriod: _gyroPeriod).listen(_onGyro);
  }

  /// 센서 스트림 해제(활강 종료/라이브오프 시).
  Future<void> _disableSensors() async {
    if (!_sensorsOn && _accSub == null && _gyroSub == null) return;
    _sensorsOn = false;
    await _accSub?.cancel();
    await _gyroSub?.cancel();
    _accSub = null;
    _gyroSub = null;
  }

  /// 세션/전체 이벤트 비우기(새 라이딩 시작 시).
  void reset() {
    _events.clear();
    _resetRun();
  }

  void _resetRun() {
    _runSign = 0;
    _runSumDeg = 0;
    _runPeakDps = 0;
    _runPeakAt = null;
    _runPeakSpeedMps = 0;
  }

  void _onAcc(AccelerometerEvent e) {
    // 중력 벡터 = 가속도 저역통과(선형가속 성분 제거). 자세 무관 수직축 추정용.
    if (!_gravInit) {
      _gx = e.x; _gy = e.y; _gz = e.z; _gravInit = true;
      return;
    }
    const a = _gravityLpAlpha;
    _gx = _gx * (1 - a) + e.x * a;
    _gy = _gy * (1 - a) + e.y * a;
    _gz = _gz * (1 - a) + e.z * a;
  }

  void _onGyro(GyroscopeEvent e) {
    if (!_gravInit) return;
    final now = DateTime.now();
    final gmag = math.sqrt(_gx * _gx + _gy * _gy + _gz * _gz);
    if (gmag < 1e-6) return;
    // 중력(수직)축 둘레 각속도(rad/s) = gyro·gravityUnit → deg/s
    final yawRad = (e.x * _gx + e.y * _gy + e.z * _gz) / gmag;
    final yawDps = yawRad * 180.0 / math.pi;
    // 저역통과(채터 제거)
    _yawF = _yawF * (1 - _yawLpAlpha) + yawDps * _yawLpAlpha;

    final dt = (_lastGyroAt == null)
        ? 0.0
        : now.difference(_lastGyroAt!).inMicroseconds / 1e6;
    _lastGyroAt = now;
    if (dt <= 0 || dt > 0.2) return; // 비정상 간격(백그라운드 복귀 등) 스킵
    if (!_skiing) { _flushRun(); return; } // 활강 중 아니면 집계 안 함

    final mag = _yawF.abs();
    if (mag < _deadDps) {
      // 데드밴드 아래 — 턴 사이 전환 구간. 지금까지의 런을 마감.
      _flushRun();
      return;
    }
    final sign = _yawF > 0 ? 1 : -1;
    if (_runSign == 0 || sign == _runSign) {
      _runSign = sign;
      _runSumDeg += mag * dt;             // ∫|yawRate|dt
      if (mag > _runPeakDps) {
        _runPeakDps = mag; _runPeakAt = now; _runPeakSpeedMps = _curSpeedMps;
      }
    } else {
      // 부호 반전 = 엣지 전환 → 직전 런을 턴으로 확정하고 새 런 시작
      _flushRun();
      _runSign = sign;
      _runSumDeg = mag * dt;
      _runPeakDps = mag;
      _runPeakAt = now;
      _runPeakSpeedMps = _curSpeedMps;
    }
  }

  /// 진행 중이던 런이 턴 문턱을 넘으면 TurnEvent로 확정. 반경 = v/ω(속도 있을 때).
  void _flushRun() {
    if (_runSign != 0 && _runSumDeg >= _sumDeg && _runPeakAt != null) {
      double? radius;
      if (_runPeakSpeedMps > 0 && _runPeakDps > 0) {
        final omegaRad = _runPeakDps * math.pi / 180.0; // rad/s
        radius = _runPeakSpeedMps / omegaRad;            // m = (m/s)/(rad/s)
      }
      _events.add(TurnEvent(_runPeakAt!, _runSign, _runSumDeg, _runPeakDps, radius));
      // 🧠 라이브온 1회가 하루종일 이어져도 무한정 자라지 않게 상한. 커밋은 활주 시간순으로
      //    진행되므로 가장 오래된(=이미 커밋 소비된) 이벤트부터 버린다. 3000개면 하루치 턴에 충분.
      const int maxEvents = 3000;
      if (_events.length > maxEvents) {
        _events.removeRange(0, _events.length - maxEvents);
      }
    }
    _resetRun();
  }

  /// 구간 [from,to]의 '턴 피크 이벤트' 리스트 — 서버가 판별/융합한다(앱은 보내기만).
  /// 각 원소: {t: 세션시작(from) 기준 상대 ms, radius: m|null, side: ±1}.
  /// ⚠️ t는 반드시 커밋 samples['t']와 같은 축(=started_at 기준 상대 ms)이어야 한다.
  /// 서버 블라인드 구간은 samples['t'] 간격으로 잡으므로, epoch ms로 보내면 축이 어긋나
  /// 모든 이벤트가 윈도우 밖으로 떨어져 융합이 통째로 누락된다(과거 버그). from이 없으면
  /// 비교 기준이 없어 융합 불가 → 그 경우에만 epoch 폴백(커밋 경로는 항상 from 전달).
  List<Map<String, dynamic>> eventsPayload({DateTime? from, DateTime? to}) {
    return _events
        .where((e) =>
            (from == null || !e.t.isBefore(from)) &&
            (to == null || !e.t.isAfter(to)))
        .map((e) => <String, dynamic>{
              't': from != null
                  ? e.t.difference(from).inMilliseconds
                  : e.t.millisecondsSinceEpoch,
              'radius': e.radiusM == null
                  ? null
                  : double.parse(e.radiusM!.toStringAsFixed(2)),
              'side': e.side,
            })
        .toList();
  }

  /// 구간 [from,to] (null=전체)의 턴 지표 집계 — 서버 저장 포맷과 동일 키.
  /// count/short/medium/long/radius_avg/symmetry(턴밸런스, 인접 좌우쌍 균형 0~100|null).
  Map<String, dynamic> aggregate({DateTime? from, DateTime? to}) {
    final ts = _events.where((e) =>
        (from == null || !e.t.isBefore(from)) &&
        (to == null || !e.t.isAfter(to))).toList();
    final zero = {
      'count': 0, 'short': 0, 'medium': 0, 'long': 0,
      'radius_avg': 0.0, 'symmetry': null,
    };
    if (ts.isEmpty) return zero;
    int s = 0, m = 0, l = 0;
    double rsum = 0; int rcnt = 0;
    for (final e in ts) {
      final r = e.radiusM;
      if (r == null) continue;
      if (r < _shortMaxM) {
        s++;
      } else if (r < _longMinM) {
        m++;
      } else {
        l++;
      }
      rsum += r; rcnt++;
    }
    // 턴밸런스: 인접한 반대방향(좌↔우) 턴쌍의 반경 균형 평균. 없으면 null(측정불가).
    final bals = <double>[];
    for (int i = 0; i < ts.length - 1; i++) {
      final a = ts[i], b = ts[i + 1];
      if (a.side * b.side >= 0) continue;        // 같은 방향 연속 — 쌍 아님
      final ra = a.radiusM, rb = b.radiusM;
      if (ra == null || rb == null) continue;
      final mx = math.max(ra, rb);
      if (mx > 0) bals.add(1.0 - (ra - rb).abs() / mx);
    }
    final symmetry = bals.isEmpty
        ? null
        : (100 * (bals.reduce((x, y) => x + y) / bals.length)).round().clamp(0, 100);
    return {
      'count': ts.length,
      'short': s, 'medium': m, 'long': l,
      'radius_avg': rcnt > 0 ? double.parse((rsum / rcnt).toStringAsFixed(2)) : 0.0,
      'symmetry': symmetry,
    };
  }
}
