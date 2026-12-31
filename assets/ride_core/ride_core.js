/* =============================================================================
 * ride_core.js — 스라 라이딩 '판별 코어' (클라+서버 공용 단일 소스)
 * -----------------------------------------------------------------------------
 * HL-4b. 지금까지 Dart(polygon_session_machine.dart + slope_geometry.dart)와
 * 서버 commit-ride 게이트에 **중복**으로 있던 판별 로직을 이 파일 1벌로 통합한다.
 *   · iOS 네이티브: JavaScriptCore 로 이 파일을 실행
 *   · Android 네이티브: QuickJS 로 실행
 *   · 서버(Python): QuickJS(py_mini_racer 등)로 실행 — 폴리곤 재드로잉 재판정 파리티
 * 라이브온 때 check-wb 가 이 파일(+version)을 내려주고, 받기 실패하면 last-good 캐시로
 * 진행한다(세션 보류 금지 — 폴리곤 규칙과 동일). 순수 로직: 플랫폼/네트워크 의존 0.
 *
 * ⚠️ 이 파일이 판별의 '단일 진실'이다. 게이트를 바꾸려면 여기만 고친다(Dart/서버 중복 금지).
 * 포팅 원본: lib/mobile/test_polygon/{polygon_session_machine.dart, slope_geometry.dart}
 *           (2026-12-28 기준) — 동작 1:1. 변경 시 골든 벡터로 동치 재검증.
 *
 * 입력 계약:
 *   slopes: check-wb slope_info_2627 원형 배열
 *           [{slope_id, fullname, nickname, area:{coordinates:[[[lng,lat],...]]},
 *             axis:{coordinates:[[lng,lat],...]}}]
 *   config: riding_config 노브 (아래 DEFAULT_CONFIG 키) — check-wb 가 내려줌
 *   points: [{lat, lng, t, alt}]  (t = epoch ms, alt = m|null)  시간 오름차순
 *
 * 출력(커밋 이벤트) — commit-ride sessions[] 한 건과 1:1:
 *   {slope_id, name, started_at(UTC iso), ended_at(UTC iso),
 *    entry_progress, exit_progress, coverage(ratio 0~1), coverage_m,
 *    distance, avg_speed, max_speed, points,
 *    track:[[lng,lat],...], samples:{t,lat,lng,alt,spd}, reason}
 * ========================================================================== */
(function (root) {
  'use strict';

  var VERSION = '0.0.3'; // 세션판별 코어. 변경 시 0.0.1→0.0.2…로 올림(서버에서 수정·배포).
  var EARTH_R = 6371000.0;
  var DEG = Math.PI / 180;

  // ── riding_config 기본 노브 (Dart PolygonSessionMachine 기본값과 동일) ──────
  var DEFAULT_CONFIG = {
    entryConfirm: 2,          // 진입 확정 연속 하강 점수
    exitConfirm: 2,           // 이탈 확정 연속 밖 점수
    bandM: 25,                // 연속후퇴 밴드(m) → 초과 시 세션 분리(폴리곤내 리프트)
    noiseFloorM: 5,           // 최소 커버리지 하한(m)
    minDescentM: 15,          // 순 하강량 절대 하한(m)
    minDescentRatio: 0.05,    // 순 하강량 상대 하한(축길이 비율)
    reentryGraceMs: 8000,     // 짧은 이탈 후 재진입 유예(ms)
    altRiseTolM: 1.0,         // 진입 시 고도 상승 허용치(m)
    minNetDescentM: 3.0,      // 커밋 전 순 하강(고도) 하한(m)
    skiSpeedKmh: 15.0,        // 이 p80 속도 이상이면 고도 무관 라이딩 인정
    jitterExemptDescentM: 20.0, // 고도 이만큼 떨어지면 곡률 높아도 지터 아님
    entryGainRatio: 0.05,     // 누적 진입게이트: 앵커 대비 순 진행률 증가 하한
    entryRetreatRatio: 0.03,  // 앵커보다 이 비율 뒤로가면 재앵커(리프트 상행 배제)
    // [HL-5 스무딩 패리티] 입력 좌표 최소 간격(m). Dart 라이브 위치스트림의 distanceFilter=2m 과
    //   동일하게, 직전 '채택' 좌표에서 이 거리 미만이면 그 fix 를 버린다(정지 지터·거리뻥튀기 제거).
    //   네이티브 프로브는 distanceFilterNone(모든 fix) 로 버퍼하므로 여기서 Dart 와 같은 밀도로 솎아
    //   커밋 트랙/거리/속도가 Dart 와 수렴한다. 0 이면 비활성(모든 fix 사용).
    minFixSpacingM: 2.0,
    relaxGates: false         // 테스트 리조트: 순하강/고도/커버리지 게이트 면제(지터·곤돌라만)
  };

  // ── 순수 기하 ───────────────────────────────────────────────────────────
  function metersBetween(aLat, aLng, bLat, bLng) {
    var la = (aLat + bLat) / 2 * DEG;
    var x = (bLng - aLng) * DEG * Math.cos(la);
    var y = (bLat - aLat) * DEG;
    return Math.sqrt(x * x + y * y) * EARTH_R;
  }

  // 점 p 에서 선분 a-b 까지: {t(0~1 투영), d(거리 m)}
  function nearestOnSeg(pLat, pLng, aLat, aLng, bLat, bLng) {
    var kx = Math.cos(pLat * DEG);
    var ax = aLng * kx, ay = aLat, bx = bLng * kx, by = bLat, px = pLng * kx, py = pLat;
    var dx = bx - ax, dy = by - ay;
    var len2 = dx * dx + dy * dy;
    var t = len2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / len2 : 0;
    if (t < 0) t = 0; else if (t > 1) t = 1;
    var cLat = ay + t * dy;
    var cLng = (ax + t * dx) / kx;
    return { t: t, d: metersBetween(pLat, pLng, cLat, cLng) };
  }

  // ── SlopePoly ──────────────────────────────────────────────────────────
  function SlopePoly(j) {
    this.slopeId = j.slope_id;
    this.name = j.fullname || '';
    this.nickname = j.nickname || j.fullname || '';
    this.ring = [];     // [{lat,lng}] 닫힘점 제거
    this.axis = [];     // [{lat,lng}] 첫=상단, 끝=하단
    this.cum = [0];
    this.axisLen = 0;
    this.minLat = 90; this.maxLat = -90; this.minLng = 180; this.maxLng = -180;

    var i, c;
    if (j.area && j.area.coordinates && j.area.coordinates[0]) {
      var coords = j.area.coordinates[0];
      for (i = 0; i < coords.length; i++) {
        c = coords[i];
        this.ring.push({ lat: +c[1], lng: +c[0] });
      }
      var r = this.ring;
      if (r.length > 1 && r[0].lat === r[r.length - 1].lat && r[0].lng === r[r.length - 1].lng) {
        r.pop();
      }
    }
    if (j.axis && j.axis.coordinates) {
      var ac = j.axis.coordinates;
      for (i = 0; i < ac.length; i++) {
        c = ac[i];
        this.axis.push({ lat: +c[1], lng: +c[0] });
      }
    }
    var total = 0;
    for (i = 1; i < this.axis.length; i++) {
      total += metersBetween(this.axis[i - 1].lat, this.axis[i - 1].lng, this.axis[i].lat, this.axis[i].lng);
      this.cum.push(total);
    }
    this.axisLen = total;
    for (i = 0; i < this.ring.length; i++) {
      var p = this.ring[i];
      if (p.lat < this.minLat) this.minLat = p.lat;
      if (p.lat > this.maxLat) this.maxLat = p.lat;
      if (p.lng < this.minLng) this.minLng = p.lng;
      if (p.lng > this.maxLng) this.maxLng = p.lng;
    }
  }
  SlopePoly.prototype.hasPolygon = function () {
    return this.ring.length >= 3 && this.axis.length >= 2;
  };
  SlopePoly.prototype.inBbox = function (lat, lng) {
    return lat >= this.minLat - 0.0005 && lat <= this.maxLat + 0.0005 &&
           lng >= this.minLng - 0.0005 && lng <= this.maxLng + 0.0005;
  };
  SlopePoly.prototype.contains = function (lat, lng) {
    var ring = this.ring;
    if (ring.length < 3) return false;
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      var yi = ring[i].lat, xi = ring[i].lng, yj = ring[j].lat, xj = ring[j].lng;
      if (((yi > lat) !== (yj > lat)) &&
          (lng < (xj - xi) * (lat - yi) / (yj - yi) + xi)) {
        inside = !inside;
      }
    }
    return inside;
  };
  // 축 진행률 0(상단)~1(하단). 축 없으면 -1.
  SlopePoly.prototype.progress = function (lat, lng) {
    if (this.axis.length < 2 || this.axisLen <= 0) return -1;
    var best = Infinity, bestAlong = 0;
    for (var i = 0; i < this.axis.length - 1; i++) {
      var a = this.axis[i], b = this.axis[i + 1];
      var r = nearestOnSeg(lat, lng, a.lat, a.lng, b.lat, b.lng);
      var along = this.cum[i] + r.t * (this.cum[i + 1] - this.cum[i]);
      if (r.d < best) { best = r.d; bestAlong = along; }
    }
    return bestAlong / this.axisLen;
  };

  // ── _Cand (진행 중 후보 세션) ─────────────────────────────────────────────
  function Cand(s, entryProgress, startedAt, lastInsideAt, lastInsidePt) {
    this.s = s;
    this.entryProgress = entryProgress;
    this.maxProgress = entryProgress;
    this.startedAt = startedAt;        // epoch ms
    this.lastInsideAt = lastInsideAt;
    this.endedAt = null;
    this.lastInsidePt = lastInsidePt;  // {lat,lng}
    this.track = [];                   // [{lat,lng}]
    this.trackT = [];                  // [ms]
    this.trackAlt = [];                // [m|null]
    this.bins = {};                    // set: bin index -> true
    this.binCount = 0;
    this.nbins = Math.max(1, Math.round(s.axisLen / 5));
    this.reason = '';
    this.outside = 0;
    this.active = true;
    this.lastPr = entryProgress;
    this.retreatM = 0;
    this.maxProgIdx = 0;
    this.addBin(entryProgress);
  }
  Cand.prototype.addBin = function (pr) {
    var b = Math.floor(pr * this.nbins);
    if (b < 0) b = 0;
    if (b >= this.nbins) b = this.nbins - 1;
    if (!this.bins[b]) { this.bins[b] = true; this.binCount++; }
  };
  Cand.prototype.covRatio = function () {
    var r = this.nbins === 0 ? 0 : this.binCount / this.nbins;
    return r > 1 ? 1 : r;
  };
  Cand.prototype.coverageM = function () { return this.covRatio() * this.s.axisLen; };

  // ── PolygonSessionMachine ────────────────────────────────────────────────
  function Machine(slopesJson, config) {
    var cfg = {};
    for (var k in DEFAULT_CONFIG) if (DEFAULT_CONFIG.hasOwnProperty(k)) cfg[k] = DEFAULT_CONFIG[k];
    if (config) for (var k2 in config) if (config.hasOwnProperty(k2) && config[k2] != null) cfg[k2] = config[k2];
    this.cfg = cfg;
    this.slopes = [];
    for (var i = 0; i < slopesJson.length; i++) this.slopes.push(new SlopePoly(slopesJson[i]));

    this._active = {};      // slopeId -> Cand
    this._entryStreak = {}; // slopeId -> int
    this._lastPr = {};      // slopeId -> double
    this._entryBuf = {};    // slopeId -> [{pt,t,alt,pr}]
    this._prevAlt = null;
    this._lastAcceptedPt = null; // [HL-5] distanceFilter 패리티 — 직전 채택 좌표 {lat,lng}
    this._liveInsideId = null;   // [HL-5 라이브위치] 최근 점이 든 슬로프 id(is_riding/slope_id 산출용)
    this._cluster = [];     // [Cand]
    this.commits = [];      // [커밋 이벤트 object]
    this.logs = [];
    this.debug = false;     // kDebugMode 상당 — 포인트별 상세 로그
  }

  Machine.prototype._log = function (m) { this.logs.push(m); };

  Machine.prototype.swapGeometry = function (slopesJson) {
    if (!slopesJson || !slopesJson.length) return;
    var ns = [];
    for (var i = 0; i < slopesJson.length; i++) ns.push(new SlopePoly(slopesJson[i]));
    this.slopes = ns;
  };

  Machine.prototype.onPoint = function (lat, lng, t, alt) {
    if (alt === undefined) alt = null;
    var cfg = this.cfg;
    // [HL-5 스무딩 패리티] Dart distanceFilter=2m 와 동일하게 직전 채택 좌표에서 너무 가까운
    //   fix 는 버린다(정지 지터·거리뻥튀기 제거). 모든 slope 판별 전에 한 번만 적용 → 트랙 밀도가
    //   Dart 라이브와 수렴. minFixSpacingM<=0 이면 비활성.
    var minSp = cfg.minFixSpacingM;
    if (minSp && minSp > 0 && this._lastAcceptedPt != null) {
      if (metersBetween(this._lastAcceptedPt.lat, this._lastAcceptedPt.lng, lat, lng) < minSp) {
        return; // 너무 가까움 → drop (last-good 유지)
      }
    }
    this._lastAcceptedPt = { lat: lat, lng: lng };
    var _insideId = null; // [HL-5 라이브위치] 이번 점이 든 슬로프(여럿이면 마지막)
    for (var si = 0; si < this.slopes.length; si++) {
      var s = this.slopes[si];
      if (!s.hasPolygon()) continue;
      var ins = s.inBbox(lat, lng) && s.contains(lat, lng);
      var pr = ins ? s.progress(lat, lng) : -1.0;
      if (ins && pr >= 0) _insideId = s.slopeId;

      var c = this._active[s.slopeId];
      if (c == null) {
        // ── 진입 판별 ──
        if (ins && pr >= 0) {
          var last = this._lastPr.hasOwnProperty(s.slopeId) ? this._lastPr[s.slopeId] : null;
          var altRising = alt != null && this._prevAlt != null && alt > this._prevAlt + cfg.altRiseTolM;
          var descending = last != null && pr > last + 1e-9 && !altRising;

          var buf = this._entryBuf[s.slopeId];
          if (!buf) { buf = []; this._entryBuf[s.slopeId] = buf; }
          if (buf.length === 0) {
            buf.push({ pt: { lat: lat, lng: lng }, t: t, alt: alt, pr: pr });
          } else if (pr < buf[0].pr - cfg.entryRetreatRatio) {
            if (buf.length >= 2) {
              this._log('↩ 진입재앵커 ' + s.name + ' (pr ' + buf[0].pr.toFixed(2) + '→' + pr.toFixed(2) + ', 역행=리프트/후진)');
            }
            buf.length = 0;
            buf.push({ pt: { lat: lat, lng: lng }, t: t, alt: alt, pr: pr });
          } else {
            buf.push({ pt: { lat: lat, lng: lng }, t: t, alt: alt, pr: pr });
          }
          this._entryStreak[s.slopeId] = descending ? ((this._entryStreak[s.slopeId] || 0) + 1) : 0;
          this._lastPr[s.slopeId] = pr;

          var legacyOk = (this._entryStreak[s.slopeId] || 0) >= cfg.entryConfirm - 1 && last != null;
          var cumOk = buf.length >= 2 && (pr - buf[0].pr) >= cfg.entryGainRatio;
          if (legacyOk || cumOk) {
            var seed = buf.length ? buf.slice() : [{ pt: { lat: lat, lng: lng }, t: t, alt: alt, pr: pr }];
            var cand = new Cand(s, seed[0].pr, seed[0].t, t, { lat: lat, lng: lng });
            for (var e = 0; e < seed.length; e++) {
              var ep = seed[e];
              cand.track.push(ep.pt);
              cand.trackT.push(ep.t);
              cand.trackAlt.push(ep.alt);
              cand.addBin(ep.pr);
              if (ep.pr > cand.maxProgress) { cand.maxProgress = ep.pr; cand.maxProgIdx = cand.track.length - 1; }
            }
            cand.lastPr = pr;
            cand.lastInsidePt = { lat: lat, lng: lng };
            cand.lastInsideAt = t;
            this._active[s.slopeId] = cand;
            this._cluster.push(cand);
            delete this._entryBuf[s.slopeId];
            this._log('▶ 세션시작 ' + s.name + ' (진입 pr=' + seed[0].pr.toFixed(2) + ', 시드 ' + seed.length + '점)');
          }
        } else {
          delete this._lastPr[s.slopeId];
          this._entryStreak[s.slopeId] = 0;
          delete this._entryBuf[s.slopeId];
        }
      } else {
        // ── 활성 세션 ──
        if (ins && pr >= 0) {
          c.track.push({ lat: lat, lng: lng });
          c.trackT.push(t);
          c.trackAlt.push(alt);
          c.lastInsideAt = t;
          c.lastInsidePt = { lat: lat, lng: lng };
          c.outside = 0;
          c.addBin(pr);
          if (pr > c.maxProgress) { c.maxProgress = pr; c.maxProgIdx = c.track.length - 1; }
          c.lastPr = pr;
          c.retreatM = (c.maxProgress - pr) * s.axisLen;
          // 🆕 (Dart PolygonSessionMachine와 동일) 짧은 슬로프 카빙 과분할 방지: bandM(25m 절대값)은
          //  긴 슬로프 기준이라 144m 짧은 축(뉴오렌127)에선 카빙 측면이동(26~33m 후퇴)이 세션을
          //  5조각으로 끊어 전건 드롭됐다. 밴드를 축길이 0.3×에 비례시키되 [bandM,60m]로 클램프 —
          //  짧은 슬로프는 밴드↑로 카빙 안 끊고, 긴 슬로프는 25m 유지. 리프트 상행은 항상 걸림.
          var effBand = Math.min(60, Math.max(cfg.bandM, 0.30 * s.axisLen));
          if (c.retreatM >= effBand) {
            this._end(c, t, '연속후퇴');
          }
        } else {
          c.outside++;
          var outMs = t - c.lastInsideAt;
          if (c.outside >= cfg.exitConfirm && outMs >= cfg.reentryGraceMs) {
            this._end(c, c.lastInsideAt, '폴리곤이탈');
          }
        }
      }
    }
    this._liveInsideId = _insideId;
    if (alt != null) this._prevAlt = alt;

    // 그룹이 모두 종료되면 확정
    if (isEmpty(this._active) && this._cluster.length && allInactive(this._cluster)) {
      this._finalizeGroup();
    }
  };

  Machine.prototype.flush = function (t) {
    var ids = keys(this._active);
    for (var i = 0; i < ids.length; i++) {
      var c = this._active[ids[i]];
      if (c) this._end(c, t, '세션종료');
    }
    if (this._cluster.length) this._finalizeGroup();
  };

  // [HL-5 라이브위치] flush 전(= '지금 이 순간')의 라이딩 상태를 돌려준다.
  //   is_riding = 활성(진행 중) 하강세션 존재(= Dart activeSummary != 'IDLE'),
  //   slope_id  = 활성 슬로프(여럿이면 첫 활성), 없으면 현재 점이 든 슬로프(_liveInsideId).
  //   어드민 라이브유저/친구 파란불/User_live_position upsert용. 판정(commits)과 무관한 부가 출력.
  Machine.prototype.liveState = function () {
    var ids = keys(this._active);
    var riding = ids.length > 0;
    var sid = null;
    if (riding) {
      var c = this._active[ids[0]];
      sid = c ? c.s.slopeId : null;
    } else if (this._liveInsideId != null) {
      sid = this._liveInsideId;
    }
    return { is_riding: riding, slope_id: sid };
  };

  Machine.prototype._end = function (c, t, reason) {
    c.active = false;
    if (reason === '연속후퇴' && c.maxProgIdx >= 0 && c.maxProgIdx < c.track.length - 1) {
      var keep = c.maxProgIdx + 1;
      c.track.length = keep;
      c.trackT.length = keep;
      c.trackAlt.length = keep;
      c.endedAt = c.trackT.length ? c.trackT[c.trackT.length - 1] : t;
    } else {
      c.endedAt = t;
    }
    c.reason = reason;
    delete this._active[c.s.slopeId];
    this._entryStreak[c.s.slopeId] = 0;
    delete this._entryBuf[c.s.slopeId];
    this._log('◂ 세션종료 ' + c.s.name + ' (' + reason + ') maxPr=' + c.maxProgress.toFixed(2) +
      ' cov=' + c.coverageM().toFixed(0) + 'm 점=' + c.track.length);
  };

  // o 가 c 를 시간상 완전히 감쌈
  function _contains(o, c) {
    return o.startedAt <= c.startedAt && o.endedAt >= c.endedAt &&
      !(o.startedAt === c.startedAt && o.endedAt === c.endedAt);
  }
  // 겹침이 짧은 쪽의 50% 이상
  function _substantial(o, c) {
    var ovStart = o.startedAt > c.startedAt ? o.startedAt : c.startedAt;
    var ovEnd = o.endedAt < c.endedAt ? o.endedAt : c.endedAt;
    var ov = ovEnd - ovStart;
    var durO = o.endedAt - o.startedAt;
    var durC = c.endedAt - c.startedAt;
    var shortD = Math.max(1, Math.min(durO, durC));
    return ov >= 0.5 * shortD;
  }

  Machine.prototype._netDescent = function (c) {
    return (c.maxProgress - c.entryProgress) * c.s.axisLen;
  };

  Machine.prototype._rideSpeedP80 = function (c) {
    var n = c.track.length;
    if (n < 5 || c.trackT.length !== n) return 0;
    var sp = [];
    for (var i = 1; i < n; i++) {
      var dt = (c.trackT[i] - c.trackT[i - 1]) / 1000.0;
      if (dt > 0) sp.push(metersBetween(c.track[i - 1].lat, c.track[i - 1].lng, c.track[i].lat, c.track[i].lng) / dt * 3.6);
    }
    if (!sp.length) return 0;
    sp.sort(function (a, b) { return a - b; });
    var idx = Math.min(sp.length - 1, Math.floor((sp.length - 1) * 8 / 10));
    return sp[idx];
  };

  Machine.prototype._curvature = function (c) {
    var n = c.track.length;
    if (n < 3) return 1.0;
    var path = 0;
    for (var i = 1; i < n; i++) {
      path += metersBetween(c.track[i - 1].lat, c.track[i - 1].lng, c.track[i].lat, c.track[i].lng);
    }
    var straight = metersBetween(c.track[0].lat, c.track[0].lng, c.track[n - 1].lat, c.track[n - 1].lng);
    return straight > 1.0 ? path / straight : 99.0;
  };

  Machine.prototype._altDescends = function (c) {
    if (this._rideSpeedP80(c) >= this.cfg.skiSpeedKmh && this._curvature(c) <= 1.8) return true;
    var a = [];
    for (var i = 0; i < c.trackAlt.length; i++) if (c.trackAlt[i] != null) a.push(c.trackAlt[i]);
    if (a.length < 6) return true;
    var head = (a[0] + a[1] + a[2]) / 3.0;
    var tail = (a[a.length - 1] + a[a.length - 2] + a[a.length - 3]) / 3.0;
    return (head - tail) >= this.cfg.minNetDescentM;
  };

  Machine.prototype._isJitter = function (c) {
    if (c.track.length < 8 || this._curvature(c) < 2.5) return false;
    var a = [];
    for (var i = 0; i < c.trackAlt.length; i++) if (c.trackAlt[i] != null) a.push(c.trackAlt[i]);
    if (a.length >= 6) {
      var head = (a[0] + a[1] + a[2]) / 3.0;
      var tail = (a[a.length - 1] + a[a.length - 2] + a[a.length - 3]) / 3.0;
      if (head - tail >= this.cfg.jitterExemptDescentM) return false;
    }
    return true;
  };

  // 곤돌라 판정은 '곤돌라 폴리곤' 없이 모양(곡률·속도)만으로 하면 곧은 정설사면 실주행을
  // 곤돌라로 오탐해 라이브 기록을 통째 드롭한다(곤지암 익시오·비발디 발라드 등 실제 유실 다발).
  // 클라/코어는 곤돌라 폴리곤을 모르므로 여기선 절대 곤돌라로 판정하지 않는다(항상 false).
  // 진짜 곤돌라는 서버 커밋경로 _is_gondola_descent(실제 곤돌라 폴리곤 경로 기반)가 잡아 드롭한다.
  Machine.prototype._isGondola = function (c) { return false; };

  Machine.prototype._finalizeGroup = function () {
    var cfg = this.cfg;
    var cands = [];
    var i, c;
    for (i = 0; i < this._cluster.length; i++) {
      c = this._cluster[i];
      var covOk = c.coverageM() >= cfg.noiseFloorM;
      var jit = this._isJitter(c);
      var needDesc = Math.max(cfg.minDescentM, cfg.minDescentRatio * c.s.axisLen);
      var net = this._netDescent(c);
      var netOk = net >= needDesc;
      var altOk = this._altDescends(c);
      var gon = this._isGondola(c);
      var pass = !gon && (cfg.relaxGates || (covOk && !jit && netOk && altOk));
      if (pass) {
        cands.push(c);
        this._log('◻ 게이트통과 ' + c.s.name + ' (' + c.reason + ') cov=' + c.coverageM().toFixed(0) + 'm/' +
          cfg.noiseFloorM.toFixed(0) + ' 순하강=' + net.toFixed(0) + 'm/' + needDesc.toFixed(0) +
          ' 고도하강=' + altOk + ' 지터=' + jit + ' p80속도=' + this._rideSpeedP80(c).toFixed(0) +
          'km/h 곡률=' + this._curvature(c).toFixed(2) + (cfg.relaxGates ? ' [relax]' : ''));
      } else {
        var why = [];
        if (gon) why.push('곤돌라(곡률=' + this._curvature(c).toFixed(2) + '≈직선·정속저속)');
        if (!covOk) why.push('커버리지<하한(' + c.coverageM().toFixed(0) + '<' + cfg.noiseFloorM.toFixed(0) + 'm)');
        if (jit) why.push('지터(곡률=' + this._curvature(c).toFixed(2) + '≥2.5·고도하강<' + cfg.jitterExemptDescentM.toFixed(0) + 'm)');
        if (!netOk) why.push('순하강부족(' + net.toFixed(0) + '<' + needDesc.toFixed(0) + 'm)');
        if (!altOk) why.push('고도미하강(p80속도=' + this._rideSpeedP80(c).toFixed(0) + 'km/h<' + cfg.skiSpeedKmh.toFixed(0) + '·곡률=' + this._curvature(c).toFixed(2) + ')');
        this._log('✕ 게이트탈락 ' + c.s.name + ' (' + c.reason + ') maxPr=' + c.maxProgress.toFixed(2) +
          ' 점=' + c.track.length + ' → ' + why.join(', '));
      }
    }

    var best = {};
    for (i = 0; i < cands.length; i++) {
      c = cands[i];
      var covr = c.covRatio();
      var dominated = false;
      for (var o2 = 0; o2 < cands.length; o2++) {
        var o = cands[o2];
        if (o === c) continue;
        if (o.coverageM() >= cfg.noiseFloorM &&
            (_contains(o, c) || (_substantial(o, c) && o.covRatio() > covr + 1e-6 && !_contains(c, o)))) {
          dominated = true; break;
        }
      }
      if (dominated) {
        this._log('✕ 폐기 ' + c.s.name + ' (' + c.reason + ', 진행률 ' + (covr * 100).toFixed(0) + '% 지배당함)');
        continue;
      }
      var prev = best[c.s.slopeId];
      if (prev == null || covr > prev.covRatio()) best[c.s.slopeId] = c;
    }

    var bids = keys(best);
    for (var bi = 0; bi < bids.length; bi++) {
      c = best[bids[bi]];
      var n = c.track.length;
      var cum = new Array(n); cum[0] = 0;
      for (i = 1; i < n; i++) cum[i] = cum[i - 1] + metersBetween(c.track[i - 1].lat, c.track[i - 1].lng, c.track[i].lat, c.track[i].lng);
      var dist = n > 0 ? cum[n - 1] : 0.0;
      var secs = (c.endedAt - c.startedAt) / 1000.0;
      var avgSpeed = secs > 0 ? (dist / secs) * 3.6 : 0.0;

      // ±3s 창 평활 속도 (상한 120km/h)
      var winMs = 3000;
      var spd = new Array(n);
      for (i = 0; i < n; i++) {
        var j = i, k = i;
        while (j > 0 && (c.trackT[i] - c.trackT[j]) < winMs) j--;
        while (k < n - 1 && (c.trackT[k] - c.trackT[i]) < winMs) k++;
        var dt = (c.trackT[k] - c.trackT[j]) / 1000.0;
        var vv = dt > 0 ? (cum[k] - cum[j]) / dt * 3.6 : 0.0;
        if (vv < 0) vv = 0.0; if (vv > 120) vv = 120.0;
        spd[i] = vv;
      }
      var maxSpeed = 0; for (i = 0; i < n; i++) if (spd[i] > maxSpeed) maxSpeed = spd[i];

      var t0 = c.startedAt;
      var sT = [], sLat = [], sLng = [], sSpd = [], sAlt = [], trackLngLat = [];
      for (i = 0; i < n; i++) {
        sT.push(c.trackT[i] - t0);
        sLat.push(round6(c.track[i].lat));
        sLng.push(round6(c.track[i].lng));
        sAlt.push(c.trackAlt[i] == null ? null : round1(c.trackAlt[i]));
        sSpd.push(round1(spd[i]));
        trackLngLat.push([round6(c.track[i].lng), round6(c.track[i].lat)]);
      }

      var ev = {
        slope_id: c.s.slopeId,
        name: c.s.name,
        started_at: isoUtc(c.startedAt),
        ended_at: isoUtc(c.endedAt),
        entry_progress: c.entryProgress,
        exit_progress: c.maxProgress,
        coverage: c.covRatio(),
        coverage_m: c.coverageM(),
        distance: dist,
        avg_speed: avgSpeed,
        max_speed: maxSpeed,
        points: n,
        track: trackLngLat,
        samples: { t: sT, lat: sLat, lng: sLng, alt: sAlt, spd: sSpd },
        reason: c.reason
      };
      this.commits.push(ev);
      this._log('✅ 커밋 ' + c.s.name + ' (' + c.reason + ') 진행률 ' + (c.covRatio() * 100).toFixed(0) +
        '% cov ' + c.coverageM().toFixed(0) + 'm 거리 ' + dist.toFixed(0) + 'm');
    }
    this._cluster = [];
  };

  // ── 편의 함수 ─────────────────────────────────────────────────────────────
  // judge: 전체 트랙을 한 번에 판별(서버 배치/리플레이/골든벡터용).
  function judge(input) {
    var m = new Machine(input.slopes || [], input.config || {});
    var pts = input.points || [];
    for (var i = 0; i < pts.length; i++) {
      var p = pts[i];
      m.onPoint(p.lat, p.lng, p.t, p.alt == null ? null : p.alt);
    }
    var lastT = pts.length ? pts[pts.length - 1].t : 0;
    var live = m.liveState();   // flush 전 '지금' 상태(라이브위치용) — commits 판정엔 영향 없음
    // [HL-5] input.live=true(라이브 중 반복 judge)면 flush(진행 중 활주 강제종료)를 하지 않는다.
    //   → commits[]엔 '자연 종료된(슬로프 이탈) 활주'만 담겨, 진행 중 run이 부분조각으로
    //     커밋되는 사고를 막는다. 라이브오프(세션종료)에서만 live 없이 호출해 마지막 run을 닫는다.
    if (!input.live) m.flush(lastT);
    return { version: VERSION, commits: m.commits, logs: m.logs, live: live };
  }

  // ── 헬퍼 ─────────────────────────────────────────────────────────────────
  function isEmpty(o) { for (var k in o) if (o.hasOwnProperty(k)) return false; return true; }
  function allInactive(arr) { for (var i = 0; i < arr.length; i++) if (arr[i].active) return false; return true; }
  function keys(o) { var r = []; for (var k in o) if (o.hasOwnProperty(k)) r.push(k); return r; }
  function round6(x) { return Math.round(x * 1e6) / 1e6; }
  function round1(x) { return Math.round(x * 10) / 10; }
  // Dart DateTime.toUtc().toIso8601String() 와 바이트 일치(밀리초 .mmm 유지).
  function isoUtc(ms) { return new Date(ms).toISOString(); }

  // ── [HL-5] 라이브 상태형 API (Dart와 '동일 메커니즘') ───────────────────────
  // Dart(polygon_session_machine.dart)처럼 **영속 Machine 1개**에 점을 하나씩 onPoint 하고,
  // run이 자연 종료(슬로프 이탈)될 때 commits[]에 쌓인 '새로 끝난 활주'만 드레인해 돌려준다.
  // 네이티브(QuickJS/JSCore)가 매 fix마다 liveStep을 호출 → 전체버퍼 재judge·강제flush 없이
  // Dart와 똑같이 per-run 커밋. liveEnd(라이브오프)에서만 flush로 마지막 run을 닫는다.
  var _live = null;      // { m: Machine, drained: int }
  function liveReset(input) {
    _live = { m: new Machine(input.slopes || [], input.config || {}), drained: 0 };
    return { version: VERSION, ok: true };
  }
  function _liveDrain() {
    var m = _live.m;
    var fresh = m.commits.slice(_live.drained);
    _live.drained = m.commits.length;
    return { version: VERSION, commits: fresh, live: m.liveState() };
  }
  function liveStep(p) {
    if (!_live) return { version: VERSION, commits: [], live: null };
    _live.m.onPoint(p.lat, p.lng, p.t, (p.alt == null ? null : p.alt));
    return _liveDrain();   // 이번 점으로 '자연 종료'된 활주만(없으면 빈 배열)
  }
  function liveEnd(t) {
    if (!_live) return { version: VERSION, commits: [], live: null };
    _live.m.flush(t);
    var out = _liveDrain();
    _live = null;
    return out;
  }

  var api = {
    VERSION: VERSION,
    DEFAULT_CONFIG: DEFAULT_CONFIG,
    Machine: Machine,
    SlopePoly: SlopePoly,
    judge: judge,
    liveReset: liveReset,
    liveStep: liveStep,
    liveEnd: liveEnd,
    metersBetween: metersBetween
  };

  // CommonJS(서버 node 검증) + 전역(JSCore/QuickJS) 둘 다 노출
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.RideCore = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
