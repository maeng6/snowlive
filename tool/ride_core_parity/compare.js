/* out_js.json vs out_dart.json 완전동치 검증. 구조(커밋수/슬로프/시각)는 정확히,
 * 부동소수 필드는 epsilon 허용. 불일치는 전부 출력하고 non-zero exit. */
'use strict';
const fs = require('fs');
const path = require('path');
const js = JSON.parse(fs.readFileSync(path.join(__dirname, 'out_js.json'), 'utf8'));
const dart = JSON.parse(fs.readFileSync(path.join(__dirname, 'out_dart.json'), 'utf8'));

const EPS = { entry_progress: 1e-6, exit_progress: 1e-6, coverage: 1e-6, coverage_m: 1e-3,
  distance: 1e-3, avg_speed: 1e-3, max_speed: 1e-3, trkfp: 1e-4, spdfp: 1e-2 };
const EXACT = ['slope_id', 'started_at', 'ended_at', 'points', 'tsum', 'altN'];

let diffs = 0, checked = 0;
function fail(name, i, msg) { diffs++; if (diffs <= 60) console.log(`✗ [${name}#${i}] ${msg}`); }

if (js.length !== dart.length) { console.log('길이 불일치', js.length, dart.length); process.exit(1); }
const byNameD = {}; for (const d of dart) byNameD[d.name] = d;

for (const j of js) {
  const d = byNameD[j.name];
  if (!d) { fail(j.name, 0, 'dart에 없음'); continue; }
  if (j.commits.length !== d.commits.length) {
    fail(j.name, 0, `커밋수 ${j.commits.length} vs dart ${d.commits.length}`);
    continue;
  }
  for (let i = 0; i < j.commits.length; i++) {
    const a = j.commits[i], b = d.commits[i];
    checked++;
    for (const k of EXACT) {
      if (a[k] !== b[k]) fail(j.name, i, `${k}: js=${a[k]} dart=${b[k]}`);
    }
    for (const k in EPS) {
      const da = a[k] == null ? 0 : a[k], db = b[k] == null ? 0 : b[k];
      if (Math.abs(da - db) > EPS[k]) fail(j.name, i, `${k}: js=${da} dart=${db} Δ=${(da - db).toExponential(2)}`);
    }
  }
}
console.log(`\n대조 커밋 ${checked}건, 불일치 ${diffs}건`);
if (diffs === 0) console.log('✅ 완전동치 — Dart == ride_core.js');
process.exit(diffs === 0 ? 0 : 1);
