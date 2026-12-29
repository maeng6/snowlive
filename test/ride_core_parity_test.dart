// ride_core.js ↔ Dart PolygonSessionMachine 골든 파리티.
// 같은 fixtures.json 을 실제 Dart 세션머신에 먹여 out_dart.json 을 쓴다.
// compare.js 가 out_js.json 과 대조해 완전동치를 검증한다.
//   flutter test test/ride_core_parity_test.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:com.snowlive/mobile/test_polygon/slope_geometry.dart';
import 'package:com.snowlive/mobile/test_polygon/polygon_session_machine.dart';

double r6(double x) => (x * 1e6).roundToDouble() / 1e6;
double r3(double x) => (x * 1e3).roundToDouble() / 1e3;

void main() {
  test('ride_core parity → out_dart.json', () {
    const dir = '/Users/maeng_6/project/snowlive/tool/ride_core_parity';
    final fixtures = jsonDecode(File('$dir/fixtures.json').readAsStringSync()) as List;
    final out = [];

    for (final fx in fixtures) {
      final slopes = (fx['slopes'] as List)
          .map((j) => SlopePoly.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList();
      final cfg = Map<String, dynamic>.from((fx['config'] ?? {}) as Map);
      double d(String k, double def) => (cfg[k] as num?)?.toDouble() ?? def;
      int ii(String k, int def) => (cfg[k] as num?)?.toInt() ?? def;

      final m = PolygonSessionMachine(
        slopes,
        entryConfirm: ii('entryConfirm', 2),
        exitConfirm: ii('exitConfirm', 2),
        bandM: d('bandM', 25),
        noiseFloorM: d('noiseFloorM', 5),
        minDescentM: d('minDescentM', 15),
        minDescentRatio: d('minDescentRatio', 0.05),
        reentryGraceMs: ii('reentryGraceMs', 8000),
        altRiseTolM: d('altRiseTolM', 1.0),
        minNetDescentM: d('minNetDescentM', 3.0),
        skiSpeedKmh: d('skiSpeedKmh', 15.0),
        jitterExemptDescentM: d('jitterExemptDescentM', 20.0),
        entryGainRatio: d('entryGainRatio', 0.05),
        entryRetreatRatio: d('entryRetreatRatio', 0.03),
        relaxGates: (cfg['relaxGates'] as bool?) ?? false,
      );

      final commits = <Map<String, dynamic>>[];
      m.onCommit = (ev) {
        double trk = 0;
        for (final p in ev.track) trk += r6(p.lat) + r6(p.lng);
        final sp = (ev.samples?['spd'] as List?) ?? const [];
        final al = (ev.samples?['alt'] as List?) ?? const [];
        final tt = (ev.samples?['t'] as List?) ?? const [];
        double spdSum = 0; for (final v in sp) spdSum += (v as num).toDouble();
        int altN = 0; for (final v in al) if (v != null) altN++;
        int tSum = 0; for (final v in tt) tSum += (v as num).toInt();
        commits.add({
          'slope_id': ev.slopeId,
          'started_at': ev.startedAt.toUtc().toIso8601String(),
          'ended_at': ev.at.toUtc().toIso8601String(),
          'entry_progress': ev.entryProgress,
          'exit_progress': ev.exitProgress,
          'coverage': ev.coverageRatio,
          'coverage_m': ev.coverageM,
          'distance': ev.distanceM,
          'avg_speed': ev.avgSpeedKmh,
          'max_speed': ev.maxSpeedKmh,
          'points': ev.points,
          'trkfp': r6(trk),
          'spdfp': r3(spdSum),
          'tsum': tSum,
          'altN': altN,
        });
      };

      int lastT = 0;
      for (final p in (fx['points'] as List)) {
        final lat = (p['lat'] as num).toDouble();
        final lng = (p['lng'] as num).toDouble();
        final t = (p['t'] as num).toInt();
        final alt = p['alt'] == null ? null : (p['alt'] as num).toDouble();
        lastT = t;
        m.onPoint(GeoPt(lat, lng), DateTime.fromMillisecondsSinceEpoch(t, isUtc: true), alt: alt);
      }
      m.flush(DateTime.fromMillisecondsSinceEpoch(lastT, isUtc: true));

      out.add({'name': fx['name'], 'commits': commits});
    }

    File('$dir/out_dart.json').writeAsStringSync(jsonEncode(out));
    // ignore: avoid_print
    print('DART fixtures: ${out.length} → out_dart.json');
    expect(out.length, fixtures.length);
  });
}
