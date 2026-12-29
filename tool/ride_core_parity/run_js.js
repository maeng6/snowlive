/* fixtures.json 을 ride_core.js(judge)로 돌려 out_js.json 생성 (전체 정밀도 + 트랙 지문). */
'use strict';
const fs = require('fs');
const path = require('path');
const RideCore = require('/Users/maeng_6/project/python/snowlive_api/snowlive/ranking_app/ride_core/ride_core.js');

const fixtures = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures.json'), 'utf8'));
const out = [];
for (const fx of fixtures) {
  const r = RideCore.judge({ slopes: fx.slopes, config: fx.config, points: fx.points });
  out.push({ name: fx.name, commits: r.commits.map(norm) });
}
function norm(c) {
  let latlng = 0; for (const p of c.track) { latlng += p[0] + p[1]; }
  let spdSum = 0, altN = 0, tSum = 0;
  for (let i = 0; i < c.samples.spd.length; i++) spdSum += c.samples.spd[i];
  for (let i = 0; i < c.samples.alt.length; i++) if (c.samples.alt[i] != null) altN++;
  for (let i = 0; i < c.samples.t.length; i++) tSum += c.samples.t[i];
  return {
    slope_id: c.slope_id,
    started_at: c.started_at,
    ended_at: c.ended_at,
    entry_progress: c.entry_progress,
    exit_progress: c.exit_progress,
    coverage: c.coverage,
    coverage_m: c.coverage_m,
    distance: c.distance,
    avg_speed: c.avg_speed,
    max_speed: c.max_speed,
    points: c.points,
    trkfp: Math.round(latlng * 1e6) / 1e6,     // 트랙 좌표합 지문
    spdfp: Math.round(spdSum * 1e3) / 1e3,       // 평활속도 합 지문
    tsum: tSum,                                   // 샘플 시간오프셋 합
    altN: altN                                    // non-null 고도 개수
  };
}
fs.writeFileSync(path.join(__dirname, 'out_js.json'), JSON.stringify(out));
let nc = 0; for (const o of out) nc += o.commits.length;
console.log('JS fixtures:', out.length, 'commits:', nc, '→ out_js.json');
