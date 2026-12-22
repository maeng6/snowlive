import 'dart:math' as math;

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:flutter/material.dart';

/// 어드민 라이딩조회(riding_browser.html)의 턴 분석 오버레이를 Dart로 1:1 포팅.
/// - GPS 턴: computeTurns + turnChordGeo (빨간 정점·번호 / 파란 현·빨간 깊이 수선)
/// - 자이로(IMU) 턴: imuEventGeom + _mToLatLng (파란 점 / 파란 반경선)
/// 좌표는 전부 경위도(lat/lng)에서 계산한 뒤, 호출자가 넘긴 [toPx](경위도→캔버스 Offset)
/// 로 투영해 그린다. 투영이 회전+균일스케일(아핀)이면 각도/상대길이가 보존돼 어드민과 동일.
///
/// [showTurns]=턴 점(정점·번호·파란점) 토글, [showRadius]=턴 반경(현·깊이·반경선+라벨) 토글.
class RideTurnsOverlay {
  static const _TURN_DEAD = 3.0,
      _TURN_MINDEPTH = 1.5,
      _TURN_DEDUP = 0.3,
      _TURN_MINDEPTH_SOFT = 1.0,
      _TURN_SUM_STRONG = 38.0,
      _TURN_SUM_MED = 24.0,
      _TURN_CHORD_MIN = 7.0,
      _TURN_BELLY_EPS = 0.5; // belly 퇴화 시 '최대 꺾임각' 정점 폴백(TO-BE)

  static void paint(
    Canvas canvas, {
    required List<double> lat,
    required List<double> lng,
    required List<double> t,
    required List<RideImuEvent> imu,
    required Offset Function(double lng, double lat) toPx,
    bool showTurns = true,
    bool showRadius = true,
  }) {
    if (!showTurns && !showRadius) return;
    final turns = _computeTurns(lat, lng);

    // ── GPS 턴 반경(현·깊이 수선·깊이 라벨) ──
    if (showRadius) {
      for (int i = 0; i < turns.length; i++) {
        final g = _turnChordGeo(lat, lng, turns, i);
        if (g == null) continue;
        final a = toPx(lng[g.a], lat[g.a]);
        final c = toPx(lng[g.c], lat[g.c]);
        final b = toPx(lng[g.apex], lat[g.apex]);
        final f = toPx(g.footLng, g.footLat);
        // 앞/뒤 정점 현(파란 점선)
        _dashed(canvas, a, c,
            Paint()
              ..color = const Color(0xFF3D83ED).withValues(alpha: 0.8)
              ..strokeWidth = 1,
            3, 2);
        // 정점→현 수선(빨강, 깊이=반경)
        canvas.drawLine(b, f,
            Paint()
              ..color = const Color(0xFFFF2D2D).withValues(alpha: 0.95)
              ..strokeWidth = 1.3);
        // 깊이(m) 라벨 — 수선에 수직으로 10px 밀기
        final dx = f.dx - b.dx, dy = f.dy - b.dy;
        final dl = math.sqrt(dx * dx + dy * dy);
        final ox = dl == 0 ? 0.0 : -dy / dl, oy = dl == 0 ? 0.0 : dx / dl;
        final mid = Offset((b.dx + f.dx) / 2 + ox * 10, (b.dy + f.dy) / 2 + oy * 10);
        _label(canvas, '${g.depth.toStringAsFixed(1)}m', mid, const Color(0xFFC0392B));
      }
    }

    // ── GPS 턴 정점(빨간 점 + 번호) ──
    if (showTurns) {
      for (int i = 0; i < turns.length; i++) {
        final p = toPx(lng[turns[i].apex], lat[turns[i].apex]);
        canvas.drawCircle(p, 3, Paint()..color = const Color(0xFFFF2D2D));
        _label(canvas, '${i + 1}', Offset(p.dx, p.dy - 8), const Color(0xFFB00000));
      }
    }

    // ── 자이로(IMU) 턴 ──
    for (final e in imu) {
      final g = _imuEventGeom(lat, lng, t, e.t);
      if (g == null) continue;
      final p = toPx(g.lng, g.lat);
      final r = e.radius;
      if (showRadius && r != null && g.hx != null) {
        final s = e.side > 0 ? 1 : -1;
        final d = _mToLatLng(lat.isNotEmpty ? lat[0] : 0,
            (-g.hy! * s) * r, (g.hx! * s) * r);
        final end = toPx(g.lng + d[0], g.lat + d[1]);
        canvas.drawLine(p, end,
            Paint()
              ..color = const Color(0xFF1E6BFF).withValues(alpha: 0.95)
              ..strokeWidth = 1.3);
        final dx = end.dx - p.dx, dy = end.dy - p.dy;
        final dl = math.sqrt(dx * dx + dy * dy);
        final ox = dl == 0 ? 0.0 : -dy / dl, oy = dl == 0 ? 0.0 : dx / dl;
        final mid = Offset((p.dx + end.dx) / 2 + ox * 9, (p.dy + end.dy) / 2 + oy * 9);
        _label(canvas, '${r.toStringAsFixed(1)}m', mid, const Color(0xFF1E6BFF));
      }
      if (showTurns) {
        canvas.drawCircle(p, 2.6, Paint()..color = const Color(0xFF1E6BFF));
        canvas.drawCircle(
            p,
            2.6,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1);
      }
    }
  }

  static void _dashed(Canvas c, Offset a, Offset b, Paint p, double dash, double gap) {
    final total = (b - a).distance;
    if (total == 0) return;
    final dir = (b - a) / total;
    double d = 0;
    while (d < total) {
      final s = a + dir * d;
      final e = a + dir * math.min(d + dash, total);
      c.drawLine(s, e, p);
      d += dash + gap;
    }
  }

  /// 흰 외곽선 + 색 채움 7px 라벨(어드민 strokeText+fillText 동일).
  static void _label(Canvas canvas, String text, Offset center, Color color) {
    for (final stroke in [true, false]) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 8,
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            foreground: stroke
                ? (Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2.5
                  ..color = Colors.white.withValues(alpha: 0.95))
                : (Paint()..color = color),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
    }
  }

  // ───────────────────────── 어드민 JS 포팅 ─────────────────────────

  static List<_Turn> _computeTurns(List<double> lat, List<double> lng) {
    final n0 = math.min(lat.length, lng.length);
    if (n0 < 6) return const [];
    const R = 6371000.0;
    final lat0 = lat[0] * math.pi / 180, cos0 = math.cos(lat0);
    final P = <List<double>>[], orig = <int>[];
    for (int i = 0; i < n0; i++) {
      final p = [
        (lng[i] - lng[0]) * math.pi / 180 * cos0 * R,
        (lat[i] - lat[0]) * math.pi / 180 * R
      ];
      if (P.isEmpty ||
          _hyp(p[0] - P.last[0], p[1] - P.last[1]) >= _TURN_DEDUP) {
        P.add(p);
        orig.add(i);
      }
    }
    final n = P.length;
    if (n < 6) return const [];

    List<double> angSign(int i) {
      if (i <= 0 || i >= n - 1) return [0, 0];
      final ax = P[i][0] - P[i - 1][0], ay = P[i][1] - P[i - 1][1];
      final bx = P[i + 1][0] - P[i][0], by = P[i + 1][1] - P[i][1];
      final la = _hyp(ax, ay), lb = _hyp(bx, by);
      if (la < 1e-9 || lb < 1e-9) return [0, 0];
      final cross = ax * by - ay * bx;
      final cc = math.max(-1.0, math.min(1.0, (ax * bx + ay * by) / (la * lb)));
      return [math.acos(cc) * 180 / math.pi, cross > 0 ? 1 : -1];
    }

    double depth(int s, int e) {
      s = math.max(0, s - 1);
      e = math.min(n - 1, e + 1);
      final ax = P[s][0], ay = P[s][1], dx = P[e][0] - ax, dy = P[e][1] - ay;
      final L = _hyp(dx, dy) == 0 ? 1e-9 : _hyp(dx, dy);
      double m = 0;
      for (int k = s; k <= e; k++) {
        final d = ((P[k][0] - ax) * dy - (P[k][1] - ay) * dx).abs() / L;
        if (d > m) m = d;
      }
      return m;
    }

    double span(int s, int e) {
      s = math.max(0, s - 1);
      e = math.min(n - 1, e + 1);
      return _hyp(P[e][0] - P[s][0], P[e][1] - P[s][1]);
    }

    bool isTurn(int st, int la, double su) {
      final d = depth(st, la);
      if (d >= _TURN_MINDEPTH) return true;
      if (d >= _TURN_MINDEPTH_SOFT && su >= _TURN_SUM_STRONG) return true;
      if (d >= _TURN_MINDEPTH_SOFT && su >= _TURN_SUM_MED && span(st, la) >= _TURN_CHORD_MIN) {
        return true;
      }
      return false;
    }

    // 정점 선정(TO-BE): 기본 belly(호 배). run 2점 이하이거나 belly 이탈<EPS면
    // 퇴화 → run 내 '최대 꺾임각' 샘플(코너)로 폴백. 서버 _detect_turns와 동일.
    int belly(int st, int la) {
      final ax = P[st][0], ay = P[st][1], dx = P[la][0] - ax, dy = P[la][1] - ay;
      final L = _hyp(dx, dy) == 0 ? 1e-9 : _hyp(dx, dy);
      int bk = st;
      double bd = -1;
      for (int k = st; k <= la; k++) {
        final dd = ((P[k][0] - ax) * dy - (P[k][1] - ay) * dx).abs() / L;
        if (dd > bd) {
          bd = dd;
          bk = k;
        }
      }
      if ((la - st) <= 1 || bd < _TURN_BELLY_EPS) {
        int mk = st;
        double ma = -1;
        for (int k = st; k <= la; k++) {
          final aa = angSign(k)[0];
          if (aa > ma) {
            ma = aa;
            mk = k;
          }
        }
        return mk;
      }
      return bk;
    }

    final runs = <List<num>>[];
    int cs = 0;
    double su = 0;
    int? st;
    int? last;
    for (int i = 1; i < n - 1; i++) {
      final as_ = angSign(i);
      final a = as_[0];
      final s = as_[1].toInt();
      if (s == 0 || a < _TURN_DEAD) continue;
      if (cs == 0 || s == cs) {
        cs = s;
        su += a;
        st ??= i;
        last = i;
      } else {
        if (st != null && last != null && isTurn(st, last, su)) {
          runs.add([st, last, cs, su]);
        }
        cs = s;
        su = a;
        st = i;
        last = i;
      }
    }
    if (st != null && last != null && isTurn(st, last, su)) {
      runs.add([st, last, cs, su]);
    }
    // 과검출 병합(서버 _detect_turns와 동일): 카빙 중간 비자격 반대방향 흔들림으로 같은방향
    // 두 조각으로 쪼개진 유령턴을 하나로 합친다(인접 같은 side 런 → start 유지·last 확장).
    final merged = <List<num>>[];
    for (final r in runs) {
      if (merged.isNotEmpty && merged.last[2] == r[2]) {
        merged.last[1] = r[1];
        merged.last[3] = merged.last[3] + r[3];
      } else {
        merged.add([r[0], r[1], r[2], r[3]]);
      }
    }
    final turns = <_Turn>[];
    for (final r in merged) {
      final apex = belly(r[0].toInt(), r[1].toInt());
      turns.add(_Turn(orig[r[0].toInt()], orig[r[1].toInt()], orig[apex], r[2].toInt()));
    }
    return turns;
  }

  static _ChordGeo? _turnChordGeo(List<double> lat, List<double> lng, List<_Turn> turns, int i) {
    final n = math.min(lat.length, lng.length);
    const R = 6371000.0;
    final cos0 = math.cos(lat[0] * math.pi / 180);
    List<double> px(int k) => [
          (lng[k] - lng[0]) * math.pi / 180 * cos0 * R,
          (lat[k] - lat[0]) * math.pi / 180 * R
        ];
    final apex = turns[i].apex;
    int refIdx(int idx, int dir) {
      double acc = 0;
      int j = idx;
      while (j > 0 && j < n - 1) {
        final nj = j + dir;
        if (nj < 0 || nj > n - 1) break;
        final A = px(j), B = px(nj);
        acc += _hyp(B[0] - A[0], B[1] - A[1]);
        j = nj;
        if (acc >= 6.0) break;
      }
      return j;
    }

    final a = i > 0 ? turns[i - 1].apex : refIdx(apex, -1);
    final c = i < turns.length - 1 ? turns[i + 1].apex : refIdx(apex, 1);
    if (a == apex || c == apex) return null;
    final A = px(a), B = px(apex), C = px(c);
    final dx = C[0] - A[0], dy = C[1] - A[1];
    final L2 = (dx * dx + dy * dy) == 0 ? 1e-9 : (dx * dx + dy * dy);
    final L = math.sqrt(L2);
    final depth = ((B[0] - A[0]) * dy - (B[1] - A[1]) * dx).abs() / L;
    final tproj = ((B[0] - A[0]) * dx + (B[1] - A[1]) * dy) / L2;
    return _ChordGeo(
      a, c, apex, depth,
      lat[a] + tproj * (lat[c] - lat[a]),
      lng[a] + tproj * (lng[c] - lng[a]),
    );
  }

  static _ImuGeo? _imuEventGeom(List<double> lat, List<double> lng, List<double> t, double ms) {
    final n = math.min(lat.length, lng.length);
    if (t.length < 2 || n < 2) return null;
    const R = 6371000.0;
    final cos0 = math.cos(lat[0] * math.pi / 180);
    double mx(int k) => (lng[k] - lng[0]) * math.pi / 180 * cos0 * R;
    double my(int k) => (lat[k] - lat[0]) * math.pi / 180 * R;
    int i = 1;
    for (; i < n; i++) {
      if (i >= t.length) break;
      if (ms <= t[i]) break;
    }
    if (i >= n) i = n - 1;
    final a = math.max(0, i - 1), b = math.min(n - 1, i);
    double f = 0;
    if (b < t.length && a < t.length && t[b] > t[a]) f = (ms - t[a]) / (t[b] - t[a]);
    f = math.max(0.0, math.min(1.0, f));
    final la = lat[a] + f * (lat[b] - lat[a]);
    final ln = lng[a] + f * (lng[b] - lng[a]);
    int aa = a, bb = b;
    double ux = mx(bb) - mx(aa), uy = my(bb) - my(aa), L = _hyp(ux, uy);
    int guard = 0;
    while (L < 2 && guard < 10) {
      if (aa > 0) {
        aa--;
      } else if (bb < n - 1) {
        bb++;
      } else {
        break;
      }
      ux = mx(bb) - mx(aa);
      uy = my(bb) - my(aa);
      L = _hyp(ux, uy);
      guard++;
    }
    if (L < 1e-6) return _ImuGeo(la, ln, null, null);
    return _ImuGeo(la, ln, ux / L, uy / L);
  }

  /// 미터공간 오프셋(동 ex, 북 ey) → [dLng, dLat].
  static List<double> _mToLatLng(double lat0, double ex, double ey) {
    const R = 6371000.0;
    final cos0 = math.cos(lat0 * math.pi / 180);
    return [ex / (R * cos0) * 180 / math.pi, ey / R * 180 / math.pi];
  }

  static double _hyp(double a, double b) => math.sqrt(a * a + b * b);
}

class _Turn {
  final int start, end, apex, side;
  _Turn(this.start, this.end, this.apex, this.side);
}

class _ChordGeo {
  final int a, c, apex;
  final double depth, footLat, footLng;
  _ChordGeo(this.a, this.c, this.apex, this.depth, this.footLat, this.footLng);
}

class _ImuGeo {
  final double lat, lng;
  final double? hx, hy;
  _ImuGeo(this.lat, this.lng, this.hx, this.hy);
}
