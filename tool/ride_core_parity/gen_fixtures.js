/* 결정론적 파리티 픽스처 생성기.
 * 같은 fixtures.json 을 Dart(PolygonSessionMachine)와 ride_core.js(judge)가 각각 소비 →
 * 출력이 완전동치여야 한다. 시드 고정이라 재현 가능. */
'use strict';
const fs = require('fs');
const path = require('path');

// seeded RNG (mulberry32)
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// 슬로프: 세로 축(위=topLat, 아래=botLat), 사각형 폭 halfLng. GeoJSON(lng,lat).
function makeSlope(id, name, cLng, topLat, botLat, halfLng) {
  return {
    slope_id: id, fullname: name, nickname: name,
    area: { coordinates: [[
      [cLng - halfLng, topLat], [cLng + halfLng, topLat],
      [cLng + halfLng, botLat], [cLng - halfLng, botLat],
      [cLng - halfLng, topLat]
    ]] },
    axis: { coordinates: [[cLng, topLat], [cLng, botLat]] }
  };
}

const SLOPE_A = makeSlope(101, '알파', 128.5000, 37.6050, 37.6000, 0.0010); // ~550m 세로
const SLOPE_B = makeSlope(102, '브라보', 128.5003, 37.6052, 37.6002, 0.0010); // A와 겹침

// progress p(0..1) → lat (top=0). lng 지터 옵션.
function ptOnA(slope, p, tMs, alt, jitLng) {
  const topLat = slope.axis.coordinates[0][1];
  const botLat = slope.axis.coordinates[1][1];
  const cLng = slope.axis.coordinates[0][0];
  return { lat: topLat + p * (botLat - topLat), lng: cLng + (jitLng || 0), t: tMs, alt: alt };
}

const fixtures = [];

// ── 명명 시나리오 ──────────────────────────────────────────────
// 1) 단순 하강: p 0.02→0.98, 고도 60m 하강, 1Hz 40점
(function () {
  const pts = []; let t = 1_700_000_000_000;
  for (let i = 0; i < 40; i++) {
    const p = 0.02 + (0.96 * i / 39);
    pts.push(ptOnA(SLOPE_A, p, t + i * 1000, 1200 - 60 * (i / 39), (i % 2 ? 1 : -1) * 0.00002));
  }
  fixtures.push({ name: 'simple_descent', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 2) 폴리곤내 리프트 재상승(연속후퇴 밴드컷): 하강 후 되올라감
(function () {
  const pts = []; let t = 1_700_000_100_000; let i = 0;
  for (; i < 25; i++) pts.push(ptOnA(SLOPE_A, 0.05 + 0.9 * i / 24, t + i * 1000, 1200 - 55 * i / 24, 0));
  // 되올라감(진행률 감소 = 후퇴) — 밴드(25m) 초과 유도
  for (let k = 0; k < 20; k++) pts.push(ptOnA(SLOPE_A, 0.95 - 0.9 * k / 19, t + (25 + k) * 1000, 1145 + 55 * k / 19, 0));
  fixtures.push({ name: 'lift_reascend_band', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 3) 두 런(이탈 후 재진입): 하강 → 폴리곤 밖 한참 → 재하강
(function () {
  const pts = []; let t = 1_700_000_200_000; let idx = 0;
  for (let i = 0; i < 30; i++) { pts.push(ptOnA(SLOPE_A, 0.03 + 0.94 * i / 29, t + idx * 1000, 1200 - 58 * i / 29, 0)); idx++; }
  // 폴리곤 밖(위도 더 아래로 벗어남) 15점, 15초↑ (grace 초과)
  for (let i = 0; i < 15; i++) { pts.push({ lat: 37.5990, lng: 128.5000, t: t + idx * 1000, alt: 1142 }); idx++; }
  for (let i = 0; i < 30; i++) { pts.push(ptOnA(SLOPE_A, 0.03 + 0.94 * i / 29, t + idx * 1000, 1200 - 58 * i / 29, 0)); idx++; }
  fixtures.push({ name: 'two_runs', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 4) 재진입 유예(한 세션 유지): 하강 중 짧은 이탈(<grace) 후 복귀
(function () {
  const pts = []; let t = 1_700_000_300_000; let idx = 0;
  for (let i = 0; i < 20; i++) { pts.push(ptOnA(SLOPE_A, 0.03 + 0.5 * i / 19, t + idx * 1000, 1200 - 30 * i / 19, 0)); idx++; }
  // 밖 2점(=exitConfirm), 그러나 grace(8s) 전에 복귀하도록 2초만
  pts.push({ lat: 37.5991, lng: 128.5000, t: t + idx * 1000, alt: 1170 }); idx++;
  pts.push({ lat: 37.5991, lng: 128.5000, t: t + idx * 1000, alt: 1170 }); idx++;
  for (let i = 0; i < 20; i++) { pts.push(ptOnA(SLOPE_A, 0.53 + 0.44 * i / 19, t + idx * 1000, 1170 - 28 * i / 19, 0)); idx++; }
  fixtures.push({ name: 'reentry_grace', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 5) 지터(좁은영역 고곡률, 고도 거의 무변) → 드롭 기대
(function () {
  const pts = []; let t = 1_700_000_400_000;
  const base = 0.5;
  for (let i = 0; i < 30; i++) {
    const wob = (i % 2 ? 1 : -1) * 0.00008;
    pts.push({ lat: 37.6025 + wob * 0.3, lng: 128.5000 + wob, t: t + i * 1000, alt: 1150 + (i % 3) * 0.2 });
  }
  fixtures.push({ name: 'jitter', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 6) 곤돌라(직선·정속 ~10km/h, 고도하강) → 드롭 기대
(function () {
  const pts = []; let t = 1_700_000_500_000;
  // 10km/h = 2.78m/s; 1Hz면 점당 2.78m. 위도 0.000025 ≈ 2.78m
  for (let i = 0; i < 25; i++) {
    pts.push({ lat: 37.6050 - i * 0.000025, lng: 128.5000, t: t + i * 1000, alt: 1200 - i * 2.0 });
  }
  fixtures.push({ name: 'gondola', slopes: [SLOPE_A], config: {}, points: pts });
})();

// 7) 겹침 2슬로프: A·B 둘 다 안에 드는 하강 → dedup(커버리지 높은 쪽만)
(function () {
  const pts = []; let t = 1_700_000_600_000;
  for (let i = 0; i < 40; i++) {
    const p = 0.02 + 0.96 * i / 39;
    // A 중앙선(128.5000) — B(128.5003)에도 폭 안에 듦
    pts.push({ lat: 37.6050 + p * (37.6000 - 37.6050), lng: 128.50015, t: t + i * 1000, alt: 1200 - 60 * p });
  }
  fixtures.push({ name: 'overlap_two', slopes: [SLOPE_A, SLOPE_B], config: {}, points: pts });
})();

// 8) 너무 짧음(거리<10m, 점<5) → 드롭
(function () {
  const pts = []; let t = 1_700_000_700_000;
  for (let i = 0; i < 4; i++) pts.push(ptOnA(SLOPE_A, 0.5 + 0.001 * i, t + i * 1000, 1150 - i * 0.1, 0));
  fixtures.push({ name: 'too_short', slopes: [SLOPE_A], config: {}, points: pts });
})();

// ── 퍼즈(랜덤) ──────────────────────────────────────────────────
// 다양한 랜덤워크 트랙 + 노브 섭동. Dart==JS 동치만 보면 됨(결과가 뭐든).
const rnd = mulberry32(20261228);
const FUZZ_N = 300;
for (let f = 0; f < FUZZ_N; f++) {
  const useTwo = rnd() < 0.35;
  const slopes = useTwo ? [SLOPE_A, SLOPE_B] : [SLOPE_A];
  const n = 8 + Math.floor(rnd() * 70);
  const pts = [];
  let t = 1_700_001_000_000 + f * 100000;
  let p = rnd();                 // 진행률 랜덤워크
  let alt = 1100 + rnd() * 150;
  let lat, lng;
  for (let i = 0; i < n; i++) {
    // 진행률 드리프트(주로 하강, 가끔 역행), 가끔 폴리곤 밖
    const step = (rnd() - 0.3) * 0.08;
    p += step;
    const outside = rnd() < 0.08;
    const baseLat = 37.6050 + (p) * (37.6000 - 37.6050);
    lat = outside ? 37.5985 - rnd() * 0.001 : baseLat + (rnd() - 0.5) * 0.00010;
    lng = 128.5000 + (rnd() - 0.5) * 0.00040;
    alt += (rnd() - 0.62) * 6;   // 주로 하강
    const dt = 1000 + Math.floor(rnd() * 12000); // 1~13s 간격(희소 GPS 포함)
    t += dt;
    pts.push({ lat: lat, lng: lng, t: t, alt: (rnd() < 0.1 ? null : Math.round(alt * 10) / 10) });
  }
  // 노브 섭동(일부만)
  const cfg = {};
  if (rnd() < 0.4) cfg.bandM = [15, 25, 35][Math.floor(rnd() * 3)];
  if (rnd() < 0.3) cfg.reentryGraceMs = [4000, 8000, 12000][Math.floor(rnd() * 3)];
  if (rnd() < 0.3) cfg.entryGainRatio = [0.03, 0.05, 0.08][Math.floor(rnd() * 3)];
  if (rnd() < 0.2) cfg.relaxGates = rnd() < 0.5;
  fixtures.push({ name: 'fuzz_' + f, slopes: slopes, config: cfg, points: pts });
}

const outPath = path.join(__dirname, 'fixtures.json');
fs.writeFileSync(outPath, JSON.stringify(fixtures));
console.log('fixtures:', fixtures.length, '→', outPath);
let totalPts = 0; for (const x of fixtures) totalPts += x.points.length;
console.log('total points:', totalPts);
