import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'slope_geometry.dart';

/// 커밋(라이딩 인정) 이벤트 — commit-ride API 입력을 모두 담는다.
class CommitEvent {
  final int slopeId;
  final String name;
  final double coverageM;
  final double distanceM;     // 실제 GPS 활강거리(m)
  final int points;           // 궤적 점 수
  final DateTime at;          // 세션 종료 시각
  final double entryProgress; // 탄 구간 시작 진행률 0~1
  final double exitProgress;  // 탄 구간 끝 진행률 0~1 (=max_progress)
  final DateTime startedAt;   // 세션 시작(소급) 시각
  final double avgSpeedKmh;   // 평균 속도(km/h)
  final double maxSpeedKmh;   // 최고 순간속도(km/h, 세그먼트 기반)
  final double coverageRatio; // 진행률(bin 비율) 0~1
  final List<GeoPt> track;    // 세션 궤적(유료 저장·서버 전송용)
  final Map<String, dynamic>? samples; // per-point 샘플 {t,lat,lng,alt,spd}
  CommitEvent(
    this.slopeId,
    this.name,
    this.coverageM,
    this.distanceM,
    this.points,
    this.at, {
    this.entryProgress = 0,
    this.exitProgress = 1,
    DateTime? startedAt,
    this.avgSpeedKmh = 0,
    this.maxSpeedKmh = 0,
    this.coverageRatio = 0,
    List<GeoPt>? track,
    this.samples,
  })  : startedAt = startedAt ?? at,
        track = track ?? const [];
}

class _Cand {
  final SlopePoly s;
  final double entryProgress;
  double maxProgress;
  final DateTime startedAt;
  DateTime lastInsideAt;
  DateTime? endedAt;
  GeoPt lastInsidePt;
  final List<GeoPt> track = [];
  final Set<int> bins = {};   // 실제로 지나간 축 구간(bin) 집합
  final int nbins;            // 축을 5m 단위로 나눈 총 구간 수
  String reason = '';
  int outside = 0;
  bool active = true;
  double lastPr;              // 직전 진행률 (연속 역행 판정용)
  double retreatM = 0;        // 연속 역행 누적(m) — 전진 시 0으로 리셋
  int maxProgIdx = 0;         // track 내 최고 진행률 점의 인덱스 — 밴드초과 종료 시 리프트 꼬리 절단용
  final List<DateTime> trackT = [];   // track[i] 시각 (per-point 샘플용)
  final List<double?> trackAlt = [];  // track[i] 고도(m, 없으면 null)

  _Cand(this.s, this.entryProgress, this.startedAt, this.lastInsideAt, this.lastInsidePt)
      : maxProgress = entryProgress,
        lastPr = entryProgress,
        nbins = math.max(1, (s.axisLen / 5).round()) {
    addBin(entryProgress);
  }

  void addBin(double pr) {
    int b = (pr * nbins).floor();
    if (b < 0) b = 0;
    if (b >= nbins) b = nbins - 1;
    bins.add(b);
  }

  /// 진행률(비율): 실제 지나간 bin 수 / 전체 bin 수 — 투영 스팬 착시 방지
  double get covRatio {
    final r = nbins == 0 ? 0.0 : bins.length / nbins;
    return r > 1 ? 1.0 : r;
  }

  double get coverageM => covRatio * s.axisLen;
}

/// 진입 확정 전 모아두는 점(세션 확정 시 소급 track 시드용 — 폴리곤 최상단 손실 방지).
class _EntryPt {
  final GeoPt pt;
  final DateTime t;
  final double? alt;
  final double pr;
  _EntryPt(this.pt, this.t, this.alt, this.pr);
}

/// 폴리곤 라이딩 판별 상태머신 (계획서 §3). 순수 로직 — GPS/서버 의존 없음.
/// dedup: 종료된 후보 그룹을 **최종 진행률(비율)** 로 비교해 가장 완주에 가까운
/// 슬로프만 남긴다(bounded hold). 절대 거리(m)가 아니라 비율이라 길이 편향이 없다.
class PolygonSessionMachine {
  final List<SlopePoly> slopes;
  final int entryConfirm;   // 진입 확정 연속 점수 (하강)
  final int exitConfirm;    // 이탈 확정 연속 점수 (밖)
  final double bandM;       // 연속 후퇴 밴드(m) → 초과 시 세션 분리(폴리곤 내부 리프트 왕복 대응)
  final double noiseFloorM; // 최소 커버리지 하한(m)
  final double minDescentM;     // 순 하강량 절대 하한(m)
  final double minDescentRatio; // 순 하강량 상대 하한(축길이 비율) — 리프트횡단/역행 배제
  final int reentryGraceMs;     // 짧은 이탈 후 재진입 시 같은 세션으로 이어붙이는 유예(ms)
  final double altRiseTolM;     // 진입 시 고도 상승 허용치(m) — 이보다 오르면 리프트로 보고 세션 시작 안 함
  final double minNetDescentM;  // 커밋 전 순 하강(고도) 하한(m) — 안 내려오면 리프트/평탄으로 드롭
  // 🎿 속도 우선: GPS 고도는 부정확(활강 중 100m+ 튐)해서 고도만으로 리프트를 판정하면
  // '빠른 실제 라이딩'을 오삭제한다. 평활 속도의 상위값(p80)이 이 스키속도(km/h) 이상이면
  // 고도가 어떻든 실제 하강(라이딩)으로 보고 고도 가드로 드롭하지 않는다(리프트는 3~6km/h).
  final double skiSpeedKmh;
  // 🆕 지터 오탐 방지: 곡률이 높아도(지그재그·정체) 고도가 이만큼 이상 떨어졌으면 '실주행'으로
  // 보고 지터(제자리 튐)로 드롭하지 않는다. 느린 초보가 꾸불꾸불/정체하며 긴 슬로프를 내려오면
  // 경로/직선비(곡률)가 2.5+로 튀지만, 고도가 수십 m 떨어지면 분명한 하강이다.
  final double jitterExemptDescentM;
  // 🆕 누적 진입게이트: 앵커(이번 체류 최저 진행률) 대비 '순 진행률 증가'가 이 비율 이상이면
  // 세션 확정. 연속 2점 하강(entryConfirm)이 성긴 GPS/중간진입/노이즈로 끊겨도 순 하강이
  // 쌓이면 시작 → 교차슬로프/희소GPS 미커밋 방지.
  final double entryGainRatio;
  // 앵커보다 이 비율 이상 '뒤로' 가면(리프트 상행·역행) 그 지점으로 재앵커 → 리프트 배제 유지.
  final double entryRetreatRatio;
  // 🧪 테스트 리조트 완화 — true면 커밋 게이트(순하강/고도하강/커버리지하한)를 면제한다.
  // 평탄한 QA 위치(예: 삼송)에서도 짧은 세션이 커밋되게. 서버가 check-wb riding_config의
  // relax_ride_gate(=Resort_info.is_test)로 내려준다. 실데이터는 서버에서 is_test 격리.
  final bool relaxGates;
  // [HL-5 스무딩 패리티] 입력 좌표 최소 간격(m). 라이브는 geolocator distanceFilter=2m 로 이미
  // 솎여 들어오므로 여기선 대개 무해(idempotent)하지만, ride_core.js(네이티브, 원시 fix 버퍼)와
  // '같은 전처리 1벌'을 공유해 섀도우 A/B가 정확히 일치하도록 동일 데시메이션을 머신에도 둔다.
  // 0이면 비활성. ride_core.js minFixSpacingM 기본값과 동일(2.0).
  final double minFixSpacingM;

  PolygonSessionMachine(this.slopes,
      {this.entryConfirm = 2, this.exitConfirm = 2, this.bandM = 25, this.noiseFloorM = 5,
      this.minDescentM = 15, this.minDescentRatio = 0.05, this.reentryGraceMs = 8000,
      this.altRiseTolM = 1.0, this.minNetDescentM = 3.0, this.skiSpeedKmh = 15.0,
      this.jitterExemptDescentM = 20.0,
      this.entryGainRatio = 0.05, this.entryRetreatRatio = 0.03, this.relaxGates = false,
      this.minFixSpacingM = 2.0});

  final Map<int, _Cand> _active = {};
  final Map<int, int> _entryStreak = {};
  final Map<int, double> _lastPr = {};
  // 진입 확정 전 연속-하강 점 버퍼(슬로프별) — 세션 확정 시 track 앞에 소급 포함.
  final Map<int, List<_EntryPt>> _entryBuf = {};
  double? _prevAlt; // 직전 점의 고도(기기 단일 스트림) — 진입 시 '고도 상승 여부' 판별용
  GeoPt? _lastAcceptedPt; // [HL-5] distanceFilter 패리티 — 직전 '채택' 좌표
  final List<_Cand> _cluster = []; // 시간상 겹치는 후보 그룹 (dedup용)

  final List<CommitEvent> commits = [];
  static const int _maxRetainedCommits = 1; // 직전 1개만 보관(소비는 onCommit 콜백, 리스트 재사용 안 함)
  void Function(String)? onLog;
  void Function(CommitEvent)? onCommit;

  // 디버그 스냅샷
  final Map<int, bool> inside = {};
  final Map<int, double> progress = {};
  String get activeSummary => _active.isEmpty
      ? 'IDLE'
      : _active.values
          .map((c) => '${c.s.name}(pr ${(c.maxProgress).toStringAsFixed(2)}, cov ${(c.covRatio * 100).toStringAsFixed(0)}%)')
          .join(' + ');

  /// 진행 중인(=머신을 재생성하면 유실될) 상태가 하나라도 있는가.
  ///  · _active       : 하강 세션 진행 중
  ///  · _cluster      : 종료됐지만 finalize/커밋 대기 중(멀티세션 그룹)
  ///  · _entryBuf      : 진입 확정 전 '상단 씨앗점' 누적 중(폴리곤 이탈 시 자동 비움)
  /// 셋 다 비면 완전 idle → 이때만 config 노브 반영 위해 머신 재생성 허용.
  bool get busy =>
      _active.isNotEmpty ||
      _cluster.isNotEmpty ||
      _entryBuf.values.any((b) => b.isNotEmpty);

  void onPoint(GeoPt p, DateTime t, {double? alt}) {
    // [HL-5 스무딩 패리티] ride_core.js 와 동일: 직전 채택 좌표에서 minFixSpacingM 미만이면 drop.
    //   (정지 지터·거리뻥튀기 제거. 라이브는 이미 2m 필터돼 들어와 대개 무해 = idempotent.)
    if (minFixSpacingM > 0 && _lastAcceptedPt != null) {
      if (metersBetween(_lastAcceptedPt!, p) < minFixSpacingM) return;
    }
    _lastAcceptedPt = p;
    // [임시/디버그] 포인트별 상세 로그용 — 이 점에서 '폴리곤 안'에 든 슬로프 수집
    final List<String> insNames = [];
    for (final s in slopes) {
      if (!s.hasPolygon) continue;
      final ins = s.inBbox(p) && s.contains(p);
      final double pr = ins ? s.progress(p) : -1.0;
      inside[s.slopeId] = ins;
      progress[s.slopeId] = pr;
      if (kDebugMode && ins) insNames.add('${s.name}:${pr.toStringAsFixed(2)}');

      final c = _active[s.slopeId];
      if (c == null) {
        // 진입 판별: 폴리곤 안 + 하강(진행률 증가) + 고도 안 오름(리프트 배제)
        if (ins && pr >= 0) {
          final last = _lastPr[s.slopeId];
          // 진입 판별: 진행률 증가(하강) + 고도 안 오름(per-point 급상승이면 리프트로 보고 제외).
          // 실측상 리프트는 진행률이 '감소'하므로 "진행률 증가 필수" 조건만으로도 대부분 막힌다.
          // (전진투영으로 진행률 증가하는 리프트는 데이터상 없음 — 그런 궤적은 실제 라이딩이었음)
          final altRising = alt != null && _prevAlt != null && alt > _prevAlt! + altRiseTolM;
          final descending = last != null && pr > last + 1e-9 && !altRising;
          // 연속-하강 점을 버퍼에 모은다. 하강이 끊기면(또는 첫 점이면) 버퍼를 현재 점으로 리셋.
          // → 세션 확정 시 이 버퍼 전체를 track 앞에 소급 포함해 '폴리곤 최상단 손실'을 없앤다.
          // 진입 버퍼(누적 진입게이트):
          //  · 앵커(buf.first) = 이번 폴리곤 체류의 '최저 진행률' 진입점.
          //  · 앵커보다 entryRetreatRatio 이상 뒤로 가면(리프트 상행/역행) 그 지점으로 재앵커.
          //  · 그 외 점은 모두 버퍼에 쌓는다 — 한 번의 노이즈로 버퍼를 비우지 않아 성긴 GPS를 견딘다.
          final buf = _entryBuf.putIfAbsent(s.slopeId, () => <_EntryPt>[]);
          if (buf.isEmpty) {
            buf.add(_EntryPt(p, t, alt, pr));
          } else if (pr < buf.first.pr - entryRetreatRatio) {
            // 진입 앵커보다 뒤로 감(리프트 상행/역행) → 재앵커. 세션이 시작 안 되는 사유로 남긴다.
            // ⚠️ 단, 리프트가 폴리곤 안을 '연속 상행'하면 매 점 재앵커(1Hz 스팸)가 되므로,
            //    버퍼에 전진 시도가 2점 이상 쌓였다가 되돌아간 '의미있는 역행'일 때만 1줄 남긴다.
            if (buf.length >= 2) {
              _log('↩ 진입재앵커 ${s.name} (pr ${buf.first.pr.toStringAsFixed(2)}→${pr.toStringAsFixed(2)}, 역행=리프트/후진)');
            }
            buf
              ..clear()
              ..add(_EntryPt(p, t, alt, pr));
          } else {
            buf.add(_EntryPt(p, t, alt, pr));
          }
          _entryStreak[s.slopeId] = descending ? (_entryStreak[s.slopeId] ?? 0) + 1 : 0;
          _lastPr[s.slopeId] = pr;
          // 확정 조건(둘 중 하나 충족):
          //  (A) 기존: 연속 entryConfirm점 하강 — 조밀 GPS일 때 즉시 시작(회귀 없음).
          //  (B) 누적: 앵커 대비 순 진행률 증가 ≥ entryGainRatio — 성긴 GPS·중간진입·노이즈 견딤.
          //      순 진행률 증가 = 하강 방향(리프트는 진행률 감소 → 재앵커되어 못 넘음).
          final legacyOk = (_entryStreak[s.slopeId] ?? 0) >= entryConfirm - 1 && last != null;
          final cumOk = buf.length >= 2 && (pr - buf.first.pr) >= entryGainRatio;
          if (legacyOk || cumOk) {
            // 진입 run의 '첫 점'을 entry로, 버퍼 전체를 track에 소급 포함(기존엔 확정점부터만 담겨 상단 손실).
            final seed = buf.isNotEmpty
                ? List<_EntryPt>.from(buf)
                : <_EntryPt>[_EntryPt(p, t, alt, pr)];
            final cand = _Cand(s, seed.first.pr, seed.first.t, t, p);
            for (final e in seed) {
              cand.track.add(e.pt);
              cand.trackT.add(e.t);
              cand.trackAlt.add(e.alt);
              cand.addBin(e.pr);
              if (e.pr > cand.maxProgress) {
                cand.maxProgress = e.pr;
                cand.maxProgIdx = cand.track.length - 1;
              }
            }
            cand.lastPr = pr;
            cand.lastInsidePt = p;
            cand.lastInsideAt = t;
            _active[s.slopeId] = cand;
            _cluster.add(cand);
            _entryBuf.remove(s.slopeId);
            _log('▶ 세션시작 ${s.name} (진입 pr=${seed.first.pr.toStringAsFixed(2)}, 시드 ${seed.length}점)');
          }
        } else {
          // 폴리곤 밖이면 진입 기준선(_lastPr)을 리셋한다. 안 그러면 '직전 방문의 오래된
          // 진행률'이 남아, 바닥(여러 슬로프가 겹치는 구간)에 다시 들어올 때 pr 점프(예: 0.71→1.0)가
          // '진행률 증가'로 오인돼 유령 세션이 시작된다. 그 세션이 이어서 리프트 상승(진행률 감소)을
          // 기록한다 — 겹친 슬로프에 리프트가 세션으로 잡히던 근본 원인. 리셋하면 재진입 후
          // '새로 연속 하강'해야만 진입하므로, 진행률이 감소하는 리프트는 애초에 시작되지 않는다.
          _lastPr.remove(s.slopeId);
          _entryStreak[s.slopeId] = 0;
          _entryBuf.remove(s.slopeId);
        }
      } else {
        // 활성 세션
        if (ins && pr >= 0) {
          c.track.add(p);
          c.trackT.add(t);
          c.trackAlt.add(alt);
          c.lastInsideAt = t;
          c.lastInsidePt = p;
          c.outside = 0;
          c.addBin(pr);
          if (pr > c.maxProgress) {
            c.maxProgress = pr;
            c.maxProgIdx = c.track.length - 1;
          }
          // 연속 역행 = '세션 최고 진행률 대비' 되돌아간 거리(m). 폴리곤 내부에서 리프트로
          // 되올라가면 밴드(bandM=25m) 초과 후퇴로 세션이 분리돼 재하강이 새 커밋이 된다.
          // ⚠️ 과거: 증분 누적(뒤로 가면 += / 전진·정체면 0 리셋)이라, 느린 리프트가 폴리곤을
          //    통과할 때 GPS 노이즈의 미세 전진에 매번 0으로 리셋돼 25m를 못 채우고 세션이
          //    안 끊겼다(한 기록에 하강 2개+리프트가 통째로 뭉침, 예: 32887). → '피크 대비'로
          //    바꾼다. 최고점은 전진에만 갱신되므로 노이즈 전진이 후퇴 누적을 못 지운다.
          //    (S자 카빙의 순간 역행은 피크 근처라 25m 미만 → 안 끊김, 기존 의도 유지)
          c.lastPr = pr;
          c.retreatM = (c.maxProgress - pr) * s.axisLen;
          // 🆕 짧은 슬로프 카빙 과분할 방지: bandM(25m 절대값)은 긴 슬로프 기준이라, 144m 짧은
          //  축(예: 뉴오렌127)에선 17%밖에 안 돼 넓은 슬로프를 카빙으로 가로지르는 정상 주행이
          //  축투영상 26~33m 후퇴로 보여(측면이동) 세션이 5조각으로 끊겨 전건 드롭(풀미스)됐다.
          //  밴드를 축길이 0.3×에 비례시키되 [bandM, 60m]로 클램프 — 짧은 슬로프는 밴드를 키워
          //  카빙을 안 끊고, 긴 슬로프는 기존 25m 유지. 리프트 상행(수백 m 후퇴)은 어떤 경우든 걸린다.
          final effBand = math.min(60.0, math.max(bandM, 0.30 * s.axisLen));
          if (c.retreatM >= effBand) {
            _end(c, t, '연속후퇴');
          }
        } else {
          c.outside++;
          // 재진입 유예(reentry grace): 짧은 이탈(GPS 튐·경계 스침)로 세션이 끊겨
          // 한 번의 라이딩이 둘로 쪼개지는(=라이딩 횟수 중복) 걸 막는다.
          // 연속 exitConfirm점 밖 '그리고' 마지막 내부점으로부터 grace 이상 지나야 실제 종료.
          // (유예 안에 다시 들어오면 c.outside=0으로 리셋돼 같은 세션으로 이어진다.)
          final outMs = t.difference(c.lastInsideAt).inMilliseconds;
          if (c.outside >= exitConfirm && outMs >= reentryGraceMs) {
            // 종료 시각은 실제로 마지막으로 폴리곤 안에 있던 시점(이탈 공백 제외).
            _end(c, c.lastInsideAt, '폴리곤이탈');
          }
        }
      }
    }
    // 직전 고도 갱신(기기 단일 스트림) — 다음 점의 진입 고도판별용.
    if (alt != null) _prevAlt = alt;
    // [임시/디버그] 포인트별 상세 로그: 좌표 + 이 점에서 안에 든 슬로프(진행률) + 활성세션 상태.
    // 🔋 매 GPS fix(≈1Hz)마다 문자열 조합+print가 돌던 걸 디버그 빌드에서만 하도록 가둔다.
    if (kDebugMode) {
      _log('· (${p.lat.toStringAsFixed(6)},${p.lng.toStringAsFixed(6)}) '
          'in=[${insNames.join(', ')}] act=[$activeSummary]');
    }
    // 그룹이 모두 종료되면 확정 판정
    if (_active.isEmpty && _cluster.isNotEmpty && _cluster.every((c) => !c.active)) {
      _finalizeGroup();
    }
  }

  /// 스트림 종료 시 남은 활성 세션을 정산(테스트/세션 종료용)
  void flush(DateTime t) {
    for (final c in List<_Cand>.from(_active.values)) {
      _end(c, t, '세션종료');
    }
    if (_cluster.isNotEmpty) _finalizeGroup();
  }

  /// 🟦 폴리곤 핫스왑 — 라이브 세션을 끊지 않고 슬로프 지오메트리만 교체한다.
  /// (어드민이 폴리곤 수정 → polygon_version 상승 시 호출) 새 진입 판정부터 새 폴리곤을
  /// 쓴다. 진행 중 active 세션은 자기 폴리곤(_Cand.s, final)으로 마무리 — 활주가 짧아
  /// 다음 세션부터 즉시 새 경계 반영. 리스트 참조는 유지하고 내용만 교체.
  void swapGeometry(List<SlopePoly> ns) {
    if (ns.isEmpty) return;
    slopes..clear()..addAll(ns);
  }

  void _end(_Cand c, DateTime t, String reason) {
    c.active = false;
    // 밴드초과(연속후퇴)로 끝나면 하강 뒤에 '리프트로 되올라간 꼬리'가 track에 붙어 있다.
    // 그 V자 꼬리 때문에 궤적이 구불(curvature↑)해져 finalize의 지터 필터에 하강 세션이
    // 통째로 폐기된다(= 같은 슬로프 재하강 랩이 2런→1런으로 누락). 최고 진행률 지점까지만
    // 남기고 꼬리를 잘라 순수 하강만 커밋한다. 종료시각도 그 지점으로.
    if (reason == '연속후퇴' && c.maxProgIdx >= 0 && c.maxProgIdx < c.track.length - 1) {
      final keep = c.maxProgIdx + 1;
      c.track.removeRange(keep, c.track.length);
      c.trackT.removeRange(keep, c.trackT.length);
      c.trackAlt.removeRange(keep, c.trackAlt.length);
      c.endedAt = c.trackT.isNotEmpty ? c.trackT.last : t;
    } else {
      c.endedAt = t;
    }
    c.reason = reason;
    _active.remove(c.s.slopeId);
    _entryStreak[c.s.slopeId] = 0;
    _entryBuf.remove(c.s.slopeId);
    // [임시/디버그] 세션 종료 시점·사유 로그(폴리곤이탈/연속후퇴/세션종료)
    _log('◂ 세션종료 ${c.s.name} ($reason) maxPr=${c.maxProgress.toStringAsFixed(2)} '
        'cov=${c.coverageM.toStringAsFixed(0)}m 점=${c.track.length}');
  }

  // o 세션이 c를 시간상 완전히 감쌈(먼저 시작·늦게 끝남, 동일구간 제외)
  bool _contains(_Cand o, _Cand c) =>
      !o.startedAt.isAfter(c.startedAt) &&
      !o.endedAt!.isBefore(c.endedAt!) &&
      !(o.startedAt.isAtSameMomentAs(c.startedAt) && o.endedAt!.isAtSameMomentAs(c.endedAt!));

  // 두 세션 겹침이 짧은 쪽 길이의 50% 이상(경계 스침 제외)
  bool _substantial(_Cand o, _Cand c) {
    final ovStart = o.startedAt.isAfter(c.startedAt) ? o.startedAt : c.startedAt;
    final ovEnd = o.endedAt!.isBefore(c.endedAt!) ? o.endedAt! : c.endedAt!;
    final ov = ovEnd.difference(ovStart).inMilliseconds;
    final durO = o.endedAt!.difference(o.startedAt).inMilliseconds;
    final durC = c.endedAt!.difference(c.startedAt).inMilliseconds;
    final short = math.max(1, math.min(durO, durC));
    return ov >= 0.5 * short;
  }

  // 세션의 순 하강량(m) = (최고 진행률 − 진입 진행률) × 축길이
  double _netDescent(_Cand c) => (c.maxProgress - c.entryProgress) * c.s.axisLen;

  // 고도상 실제로 내려왔는가 — 리프트가 폴리곤 가장자리/축밖을 지나 진행률만 증가하는
  // 케이스를 고도(수직 진실)로 막는다. 고도 데이터가 없으면(판정불가) true(기존 필터에 위임).
  bool _altDescends(_Cand c) {
    // 🎿 속도 우선(지터 아닐 때만): 지속 스키속도(p80)가 나오고 궤적이 지터가 아니면
    // — GPS 고도가 어떻든 — 실제 라이딩이다. 리프트는 느려서 못 미치고, 지터는 가짜 속도를
    // 만들 수 있어 곡률로 걸러낸다. (빠른 실제 라이딩 오삭제 방지)
    if (_rideSpeedP80(c) >= skiSpeedKmh && _curvature(c) <= 1.8) return true;
    final a = <double>[];
    for (final v in c.trackAlt) {
      if (v != null) a.add(v);
    }
    if (a.length < 6) return true;
    final head = (a[0] + a[1] + a[2]) / 3.0;
    final tail = (a[a.length - 1] + a[a.length - 2] + a[a.length - 3]) / 3.0;
    return (head - tail) >= minNetDescentM;
  }

  /// 점간 속도(km/h)의 80퍼센타일 — 단일 GPS 튐에 강건. 리프트/라이딩 판별용.
  double _rideSpeedP80(_Cand c) {
    final n = c.track.length;
    if (n < 5 || c.trackT.length != n) return 0;
    final sp = <double>[];
    for (int i = 1; i < n; i++) {
      final dt = c.trackT[i].difference(c.trackT[i - 1]).inMilliseconds / 1000.0;
      if (dt > 0) sp.add(metersBetween(c.track[i - 1], c.track[i]) / dt * 3.6);
    }
    if (sp.isEmpty) return 0;
    sp.sort();
    return sp[math.min(sp.length - 1, (sp.length - 1) * 8 ~/ 10)];
  }

  /// 궤적 경로길이/직선변위 비율. 1=직선, 클수록 구불. 실제 라이딩~1~1.8, 리프트~1.0,
  /// GPS 지터(제자리 튐)는 2.5+ (경로만 길고 실제론 안 움직임).
  double _curvature(_Cand c) {
    final n = c.track.length;
    if (n < 3) return 1.0;
    double path = 0;
    for (int i = 1; i < n; i++) {
      path += metersBetween(c.track[i - 1], c.track[i]);
    }
    final straight = metersBetween(c.track[0], c.track[n - 1]);
    return straight > 1.0 ? path / straight : 99.0;
  }

  /// GPS 지터(바닥 승차장/정지 중 좌표가 좁은 영역서 튐)로 생긴 가짜 세션.
  /// ⚠️ 단, 고도가 충분히 떨어진 '실제 하강'은 곡률이 높아도 지터가 아니다 — 느린 초보가
  /// 지그재그·정체하며 긴 슬로프를 내려오면 경로/직선비가 2.5+로 튀지만 수십 m 하강한 실주행.
  /// (제자리 GPS 튐은 고도가 거의 안 변한다.) 이 예외가 없으면 겹침폴리곤에서 느린 실주행이
  /// 지터로 걸러져, 커버리지 큰 '진짜 슬로프'가 버려지고 겹친 짧은 슬로프로 오귀속된다.
  bool _isJitter(_Cand c) {
    if (c.track.length < 8 || _curvature(c) < 2.5) return false;
    final a = <double>[];
    for (final v in c.trackAlt) {
      if (v != null) a.add(v);
    }
    if (a.length >= 6) {
      final head = (a[0] + a[1] + a[2]) / 3.0;
      final tail = (a[a.length - 1] + a[a.length - 2] + a[a.length - 3]) / 3.0;
      if (head - tail >= jitterExemptDescentM) return false; // 실제 하강 → 지터 아님
    }
    return true;
  }

  /// 곤돌라(하행)로 생긴 가짜 세션. 곤돌라는 케이블에 매달려 '완전 직선(곡률≈1.0)'으로
  /// '거의 일정한 느린 속도(~10km/h)'로 내려온다. 슬로프 폴리곤이 곤돌라 라인과 겹치면
  /// 고도↓+진행률↑이라 하강으로 오인 커밋됨(예: 델타2 33186/33189). 실제 스키는 턴 때문에
  /// 곡률>1.1이고 속도 변동이 크다 → (완전직선 + 저속 + 속도 거의 무변동)이면 곤돌라로 드롭.
  // 곤돌라 판정은 '곤돌라 폴리곤' 없이 모양(곡률·속도)만으로 하면 곧은 정설사면 실주행을
  // 곤돌라로 오탐해 라이브 기록을 통째 드롭한다(곤지암 익시오·비발디 발라드 등 실제 유실 다발).
  // 클라는 곤돌라 폴리곤을 모르므로 여기선 절대 곤돌라로 판정하지 않는다(항상 false).
  // 진짜 곤돌라는 서버 커밋경로 _is_gondola_descent(실제 곤돌라 폴리곤 경로 기반)가 잡아 드롭한다.
  bool _isGondola(_Cand c) => false;

  /// 종료된 후보 그룹을 시간포함(nesting) 기반으로 dedup → 커밋
  void _finalizeGroup() {
    // 커버리지 하한 + 순 하강량 하한(리프트/역행/횡단처럼 하강 없는 세션 배제).
    // 상대(축길이×비율)와 절대 중 큰 값 — 긴 슬로프에선 축곡률로 횡단이 수십m 진행률을 만들어서.
    // 🧪 테스트 리조트(relaxGates)는 순하강/고도하강/커버리지하한 게이트를 면제 —
    // 평탄한 QA 위치에서도 짧은 세션이 커밋되게 한다(지터 가드만 유지).
    // 🔎 세션판별 로그: 종료된 각 후보가 커밋 게이트를 '왜' 통과/탈락했는지 값과 함께 남긴다.
    //    (release 포함 업로드 로그에서 미커밋 원인 추적용 — 어느 게이트에서 떨어졌는지 전부 보인다.)
    final cands = <_Cand>[];
    for (final c in _cluster) {
      final covOk = c.coverageM >= noiseFloorM;
      final jit = _isJitter(c);
      final needDesc = math.max(minDescentM, minDescentRatio * c.s.axisLen);
      final net = _netDescent(c);
      final netOk = net >= needDesc;
      final altOk = _altDescends(c);
      final gon = _isGondola(c);   // 곤돌라(직선·정속 하행)는 테스트리조트에서도 항상 드롭
      final pass = !gon && (relaxGates || (covOk && !jit && netOk && altOk));
      if (pass) {
        cands.add(c);
        _log('◻ 게이트통과 ${c.s.name} (${c.reason}) '
            'cov=${c.coverageM.toStringAsFixed(0)}m/${noiseFloorM.toStringAsFixed(0)} '
            '순하강=${net.toStringAsFixed(0)}m/${needDesc.toStringAsFixed(0)} '
            '고도하강=$altOk 지터=$jit p80속도=${_rideSpeedP80(c).toStringAsFixed(0)}km/h '
            '곡률=${_curvature(c).toStringAsFixed(2)}${relaxGates ? " [relax]" : ""}');
      } else {
        final why = <String>[];
        if (gon) why.add('곤돌라(곡률=${_curvature(c).toStringAsFixed(2)}≈직선·정속저속)');
        if (!covOk) why.add('커버리지<하한(${c.coverageM.toStringAsFixed(0)}<${noiseFloorM.toStringAsFixed(0)}m)');
        if (jit) why.add('지터(곡률=${_curvature(c).toStringAsFixed(2)}≥2.5·고도하강<${jitterExemptDescentM.toStringAsFixed(0)}m)');
        if (!netOk) why.add('순하강부족(${net.toStringAsFixed(0)}<${needDesc.toStringAsFixed(0)}m)');
        if (!altOk) why.add('고도미하강(p80속도=${_rideSpeedP80(c).toStringAsFixed(0)}km/h<${skiSpeedKmh.toStringAsFixed(0)}·곡률=${_curvature(c).toStringAsFixed(2)})');
        _log('✕ 게이트탈락 ${c.s.name} (${c.reason}) maxPr=${c.maxProgress.toStringAsFixed(2)} '
            '점=${c.track.length} → ${why.join(', ')}');
      }
    }
    final Map<int, _Cand> best = {};
    for (final c in cands) {
      final covr = c.covRatio;
      // 폐기: (1) 다른 후보 o가 c를 시간상 감쌈(nesting) → c는 승객
      //       (2) o와 실질적으로 겹치고 o 진행률이 더 큼 — 단 c가 o를 감싸면 예외
      final dominated = cands.any((o) =>
          !identical(o, c) &&
          o.coverageM >= noiseFloorM &&
          (_contains(o, c) ||
              (_substantial(o, c) && o.covRatio > covr + 1e-6 && !_contains(c, o))));
      if (dominated) {
        _log('✕ 폐기 ${c.s.name} (${c.reason}, 진행률 ${(covr * 100).toStringAsFixed(0)}% 지배당함)');
        continue;
      }
      final prev = best[c.s.slopeId];
      if (prev == null || covr > prev.covRatio) best[c.s.slopeId] = c;
    }
    for (final c in best.values) {
      final n = c.track.length;
      // 누적 경로거리(m)
      final cum = List<double>.filled(n, 0.0);
      for (int i = 1; i < n; i++) {
        cum[i] = cum[i - 1] + metersBetween(c.track[i - 1], c.track[i]);
      }
      final dist = n > 0 ? cum[n - 1] : 0.0;
      final secs = c.endedAt!.difference(c.startedAt).inMilliseconds / 1000.0;
      final avgSpeed = secs > 0 ? (dist / secs) * 3.6 : 0.0; // m/s→km/h

      // 노이즈 없는 속도: 각 점을 중심으로 ±3초 창의 (경로거리/시간)으로 평활화.
      // 단일 GPS 튐이 섞여도 창 평균이라 스파이크가 사라진다. 상한 120km/h.
      const winMs = 3000;
      final spd = List<double>.filled(n, 0.0);
      for (int i = 0; i < n; i++) {
        int j = i, k = i;
        while (j > 0 && c.trackT[i].difference(c.trackT[j]).inMilliseconds < winMs) j--;
        while (k < n - 1 && c.trackT[k].difference(c.trackT[i]).inMilliseconds < winMs) k++;
        final dt = c.trackT[k].difference(c.trackT[j]).inMilliseconds / 1000.0;
        double v = dt > 0 ? (cum[k] - cum[j]) / dt * 3.6 : 0.0;
        if (v < 0) v = 0.0;
        if (v > 120) v = 120.0;
        spd[i] = v;
      }
      final maxSpeed = spd.isEmpty ? 0.0 : spd.reduce(math.max);

      // per-point 샘플(JSON) — 시간오프셋(ms)·좌표·고도·평활속도(km/h)
      final t0 = c.startedAt;
      final sT = <int>[];
      final sLat = <double>[], sLng = <double>[], sSpd = <double>[];
      final sAlt = <double?>[];
      for (int i = 0; i < n; i++) {
        sT.add(c.trackT[i].difference(t0).inMilliseconds);
        sLat.add(double.parse(c.track[i].lat.toStringAsFixed(6)));
        sLng.add(double.parse(c.track[i].lng.toStringAsFixed(6)));
        sAlt.add(c.trackAlt[i] == null ? null : double.parse(c.trackAlt[i]!.toStringAsFixed(1)));
        sSpd.add(double.parse(spd[i].toStringAsFixed(1)));
      }
      final samples = {'t': sT, 'lat': sLat, 'lng': sLng, 'alt': sAlt, 'spd': sSpd};

      final ev = CommitEvent(
        c.s.slopeId, c.s.name, c.coverageM, dist, c.track.length, c.endedAt!,
        entryProgress: c.entryProgress,
        exitProgress: c.maxProgress,
        startedAt: c.startedAt,
        avgSpeedKmh: avgSpeed,
        maxSpeedKmh: maxSpeed,
        coverageRatio: c.covRatio,
        track: List<GeoPt>.from(c.track),
        samples: samples,
      );
      commits.add(ev);
      // 🧹 메모리 가드: commits는 디버그 뷰 참조용일 뿐 생산 소비는 onCommit 콜백이 한다.
      //    각 CommitEvent가 track+samples를 통째 보관하므로, 하루 수십~수백 런이 쌓이면
      //    iOS 백그라운드 메모리 압박(jetsam)의 먹잇감이 된다. 최근 것만 남기고 앞을 버린다.
      while (commits.length > _maxRetainedCommits) {
        commits.removeAt(0);
      }
      onCommit?.call(ev);
      _log('✅ 커밋 ${c.s.name} (${c.reason}) 진행률 ${(c.covRatio * 100).toStringAsFixed(0)}% cov ${c.coverageM.toStringAsFixed(0)}m 거리 ${dist.toStringAsFixed(0)}m');
    }
    _cluster.clear();
  }

  void _log(String m) => onLog?.call(m);
}
