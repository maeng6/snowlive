import 'dart:math' as math;

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/ride_tail_trim.dart';
import 'package:com.snowlive/core/widget/ride/ride_turns.dart';
import 'package:flutter/material.dart';

/// 재생(progress) 애니메이션 중 **매 프레임** 궤적 스무딩(Catmull-Rom 수천 점)을
/// 다시 계산하면 끊긴다 — 키(라이딩·맵스타일·캔버스크기)가 같으면 결과를 재사용한다.
/// 이러면 프레임마다 progress에 따른 '그리기'만 하므로 영상이 부드럽게 이어진다.
String? _twGeomKey;
List<Offset> _twRaw = const [];
List<Offset> _twPts = const [];
Set<int> _twRunStart = const {};

/// 슬로프 폴리곤 경계 + 궤적을 진행방향(위→아래)으로 그리는 페인터.
/// 서버 _render_track_svg_slope와 동일한 회전/스케일 기하를 Dart로 포팅.
/// [progress] 0..1 : 궤적을 그만큼만 그린다(재생 애니메이션). 1이면 전체(정지 이미지).
class RideTrackPainter extends CustomPainter {
  final RideDetail detail;
  final double progress;
  final bool showGpsPoints;
  final bool showMovingMarker;

  /// 재생/영상용: 궤적을 Catmull-Rom으로 5배 촘촘히 보간해 부드럽게 그린다.
  final bool smooth;

  /// 턴 점(정점·번호·자이로점) / 턴 반경(현·깊이수선·반경선+라벨) 오버레이 토글.
  /// 어드민 라이딩조회 분석 오버레이와 동일(ride_turns.dart).
  final bool showTurns;
  final bool showRadius;

  /// **맵 스타일과 동일한 궤적 로직**으로 그린다(데이터랩 2D 루트, 사용자 확정):
  /// ① 말미 트림은 역행 꼬리만(맵과 동일), ② 디노이즈 없이 Catmull-Rom 고정 12분할,
  /// ③ 어두운 케이싱 + 파란 본선(#2E90FA)으로 그린다. 시작=초록·종료=빨강 점.
  final bool mapStyle;

  RideTrackPainter({
    required this.detail,
    this.progress = 1.0,
    this.showGpsPoints = true,
    this.showMovingMarker = false,
    this.smooth = false,
    this.showTurns = false,
    this.showRadius = false,
    this.mapStyle = false,
  });

  static const Color _bg = Color(0xFF0B1220);
  static const Color _poly = Color(0xFF94A3B8);
  static const Color _axis = Color(0xFF334155);
  static const Color _line = Color(0xFF3D83ED);
  static const Color _start = Color(0xFF2E9E63); // 맵 스타일과 같은 초록(시작)
  static const Color _end = Color(0xFFE4564E); // 맵 스타일과 같은 빨강(종료)
  // 맵 스타일 궤적 색 — 케이싱(#0B1220)+본선(#2E90FA).
  static const Color _mapCasing = Color(0xFF0B1220);
  static const Color _mapLine = Color(0xFF2E90FA);

  // 궤적 렌더 규칙(어드민 riding_browser.html와 동일 유지).
  static const double _gapM = 70.0; // 점선 임계 직선거리(m)
  // 말미 트림은 '완전 정지(리프트대기·정차)'만 잘라낸다. 바닥까지 느리게 활강하는
  // 구간은 유지해 폴리곤 끝까지 궤적이 닿게 한다(8→2km/h 완화). 2.5D·3D·어드민 동일.
  static const double _tailKmh = 2.0; // 말미 트림: 정지 판정 속도(이 미만 꼬리만 절단)
  static const double _tailM = 2.0; // 말미 트림: t 없을 때 이동거리(m)

  /// 두 경위도점([lng,lat]) 사이 직선거리(m, haversine).
  static double _havM(List<double> a, List<double> b) {
    const r = math.pi / 180, radius = 6371000.0;
    final d1 = (b[1] - a[1]) * r, d2 = (b[0] - a[0]) * r;
    final x = math.sin(d1 / 2) * math.sin(d1 / 2) +
        math.cos(a[1] * r) * math.cos(b[1] * r) * math.sin(d2 / 2) * math.sin(d2 / 2);
    return 2 * radius * math.asin(math.min(1.0, math.sqrt(x)));
  }

  /// 말미 저속 꼬리를 뺀 '남길 점 개수'. 마지막 점부터 거꾸로 비라이딩이면 버리고,
  /// 라이딩 점을 만나면 멈춘다. 남는 점<5면 트림 안 함.
  /// 라이딩 판정은 '앱 평활속도(spd)' 우선(≥8km/h). t기반 순간속도는 노이즈로 뻥튀기돼
  /// 느린 꼬리를 못 자르므로(예 5030) 폴백으로만. spd·t 모두 없으면 이동거리(≥6m).
  static int _keepLen(
      List<List<double>> tr, List<double>? tMs, List<double>? spd) {
    final n = tr.length;
    if (n < 6) return n;
    final hasSpd = spd != null && spd.length == n;
    final hasT = tMs != null && tMs.length == n;
    int last = n - 1;
    while (last >= 1) {
      bool riding;
      if (hasSpd) {
        riding = spd[last] >= _tailKmh;
      } else {
        final d = _havM(tr[last - 1], tr[last]);
        if (hasT) {
          final dts = (tMs[last] - tMs[last - 1]) / 1000.0;
          riding = dts > 0 ? (d / dts) * 3.6 >= _tailKmh : d >= _tailM;
        } else {
          riding = d >= _tailM;
        }
      }
      if (riding) break;
      last--;
    }
    if (last < 4) return n; // 전체가 느린 기록 → 트림 안 함
    return last + 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // 맵 스타일은 폴리곤 전체가 중앙에 **더 작고 안정적으로** 들어오도록 여백을
    // 넉넉히(≈15%) 준다(사용자 확정: 2D 루트 폴리곤 크기 축소).
    final pad =
        mapStyle ? (math.min(w, h) * 0.15).clamp(30.0, 120.0).toDouble() : 22.0;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _bg);

    final slope = detail.slope;
    final ring = slope?.area ?? const <List<double>>[];
    final axis = slope?.axis ?? const <List<double>>[];
    // 말미 꼬리 트림(렌더 전용, 어드민 riding_browser와 동일 규칙). 데이터·거리·점수 불변.
    // ① 역행 꼬리(바닥 드리프트·리프트접근=축 진행률 역행) 컷 → 바닥까지는 유지, 되돌아가는 건 컷.
    // ② 완전 정지(<2km/h) 꼬리 컷. 둘 중 더 짧게(min).
    final fullTrack = detail.track;
    final keepRetreat = rideTailKeepLenByRetreat(fullTrack, axis);
    // 맵 스타일은 역행 꼬리만 자른다(KakaoRideMapView와 동일). 아니면 정지 꼬리도 함께.
    final keep = mapStyle
        ? keepRetreat
        : math.min(
            _keepLen(fullTrack, detail.samples?.t, detail.samples?.spd),
            keepRetreat);
    final track =
        keep < fullTrack.length ? fullTrack.sublist(0, keep) : fullTrack;
    if (track.isEmpty && ring.isEmpty) return;

    final proj = RideProjection.build(ring: ring, axis: axis, track: track);
    final ringS = ring.map(proj.rot).toList();
    final trackS = track.map(proj.rot).toList();
    final axisS = axis.map(proj.rot).toList();

    final sc = _min((w - 2 * pad) / proj.spanx, (h - 2 * pad) / proj.spany);
    final offx = (w - proj.spanx * sc) / 2;
    final offy = (h - proj.spany * sc) / 2;
    Offset map(List<double> s) => Offset(
          offx + (s[0] - proj.minsx) * sc,
          offy + (s[1] - proj.minsy) * sc,
        );

    // 슬로프 폴리곤
    if (ringS.length >= 3) {
      final path = Path()..moveTo(map(ringS.first).dx, map(ringS.first).dy);
      for (final s in ringS.skip(1)) {
        final o = map(s);
        path.lineTo(o.dx, o.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = _poly.withValues(alpha: 0.12));
      canvas.drawPath(
          path,
          Paint()
            ..color = _poly
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round);
    }

    // 진행축(점선)
    if (axisS.length >= 2) {
      _dashedLine(canvas, map(axisS.first), map(axisS.last),
          Paint()..color = _axis..strokeWidth = 1.5);
    }

    // "↓ 진행방향" 라벨
    _text(canvas, '↓ 진행방향', Offset(w / 2, 14), const Color(0xFF64748B), 12);

    // 궤적(progress까지). 마커를 샘플 사이에서 선형보간해 끊김 없이 이동시킨다.
    if (trackS.length >= 2) {
      // 스무딩 결과를 캐시 — progress만 바뀌는 재생 중엔 재계산 없이 재사용(부드러운 재생).
      final geomKey =
          '${identityHashCode(detail)}|$mapStyle|${w.round()}x${h.round()}|$keep';
      if (_twGeomKey != geomKey) {
        final raw0 = trackS.map(map).toList();
        final rawN = raw0.length;
        // 궤적 '빈 구간' 판정 = '거리 기준'(어드민 riding_browser와 동일 규칙).
        // 멈춤(근거리 연속점)은 실선, 실제좌표 직선거리 70m 초과(GPS 유실·세션 병합 점프)만 점선.
        bool isGapAt(int k) => _havM(track[k - 1], track[k]) > _gapM;
        // 연속 구간들로 분리(공백 세그먼트에서 끊음).
        final runs = <List<Offset>>[];
        var cur = <Offset>[raw0.first];
        for (int k = 1; k < rawN; k++) {
          if (isGapAt(k)) {
            runs.add(cur);
            cur = <Offset>[raw0[k]];
          } else {
            cur.add(raw0[k]);
          }
        }
        runs.add(cur);
        // 렌더용 점열: run마다 ①이동평균으로 GPS 노이즈를 누르고 ②Catmull-Rom 곡선 보간.
        final pts0 = <Offset>[];
        final runStart0 = <int>{};
        for (final run in runs) {
          runStart0.add(pts0.length);
          if (mapStyle) {
            pts0.addAll(_crFixed(run, 12));
          } else {
            pts0.addAll(_smoothRun(_denoise(run, 2)));
          }
        }
        _twRaw = raw0;
        _twPts = pts0;
        _twRunStart = runStart0;
        _twGeomKey = geomKey;
      }
      final raw = _twRaw;
      final pts = _twPts;
      final runStart = _twRunStart;
      final n = pts.length;
      bool isRunStart(int k) => runStart.contains(k);

      final p = progress.clamp(0.0, 1.0);
      final fpos = p * (n - 1);
      final i = fpos.floor().clamp(0, n - 1);
      final frac = (fpos - i).clamp(0.0, 1.0);
      // 현재 위치: 다음 점이 새 run의 시작(=리프트 공백)이면 직선비행 대신 현재 점에 머무른다.
      final Offset head = (i >= n - 1)
          ? pts[n - 1]
          : (isRunStart(i + 1) ? pts[i] : Offset.lerp(pts[i], pts[i + 1], frac)!);

      // 지나온 경로: run 경계(=빈 구간)에서는 실선을 끊고, 그 공백은 연한 점선으로 이어준다.
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      final gapSegs = <List<Offset>>[]; // 공백 구간 [이전 run 끝, 다음 run 시작]
      for (int k = 1; k <= i; k++) {
        if (isRunStart(k)) {
          gapSegs.add([pts[k - 1], pts[k]]);
          path.moveTo(pts[k].dx, pts[k].dy);
        } else {
          path.lineTo(pts[k].dx, pts[k].dy);
        }
      }
      if (i < n - 1 && !isRunStart(i + 1)) path.lineTo(head.dx, head.dy);
      // 맵 스타일: 어두운 케이싱(core+3) 먼저 → 파란 본선(core). 아니면 파란 선 한 겹.
      final lineColor = mapStyle ? _mapLine : _line;
      const core = 3.0;
      if (mapStyle) {
        canvas.drawPath(
            path,
            Paint()
              ..color = _mapCasing.withValues(alpha: 0.9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = core + 3
              ..strokeJoin = StrokeJoin.round
              ..strokeCap = StrokeCap.round);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = core
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
      // 빈 구간: 연한 점선으로 연결(GPS 유실·세션 병합 조인)
      final gapPaint = Paint()
        ..color = lineColor.withValues(alpha: 0.35)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      for (final seg in gapSegs) {
        _dashedLine(canvas, seg[0], seg[1], gapPaint);
      }

      if (showGpsPoints) {
        final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.32);
        final rawN = raw.length;
        final rawCount = (rawN * p).clamp(0, rawN).toInt();
        for (int k = 0; k < rawCount; k++) {
          canvas.drawCircle(raw[k], 2.2, dotPaint);
        }
      }

      canvas.drawCircle(raw.first, 6, Paint()..color = _start);
      if (progress >= 1.0) {
        canvas.drawCircle(raw.last, 6, Paint()..color = _end);
      } else if (showMovingMarker) {
        canvas.drawCircle(head, 5.5, Paint()..color = Colors.white);
        canvas.drawCircle(head, 3.5, Paint()..color = _line);
      }

      // 턴 점/턴 반경 오버레이(어드민 동일). 정적 표시(progress 무관).
      if (showTurns || showRadius) {
        final tlat = track.map((p) => p[1]).toList();
        final tlng = track.map((p) => p[0]).toList();
        final st = detail.samples?.t ?? const <double>[];
        final tt = st.length >= track.length ? st.sublist(0, track.length) : st;
        RideTurnsOverlay.paint(
          canvas,
          lat: tlat,
          lng: tlng,
          t: tt,
          imu: detail.imuEvents,
          toPx: (lng, lat) => map(proj.rot([lng, lat])),
          showTurns: showTurns,
          showRadius: showRadius,
        );
      }
    }
  }

  /// 이동평균으로 GPS 노이즈(뾰족뾰족한 지그재그)를 눌러 라인을 매끈하게 만든다.
  /// 각 점을 ±[w] 이웃의 평균으로 대체한다. 시작/끝 점은 고정(마커·시작/끝 원과
  /// 어긋나지 않게). Catmull-Rom 보간은 점을 '통과'하기만 하므로, 그 전에 점 자체를
  /// 눌러줘야 곡선이 뾰족하지 않다.
  static List<Offset> _denoise(List<Offset> run, int w) {
    final n = run.length;
    if (n <= 2 || w < 1) return run;
    final out = List<Offset>.filled(n, Offset.zero);
    for (int i = 0; i < n; i++) {
      double sx = 0, sy = 0;
      int c = 0;
      for (int k = -w; k <= w; k++) {
        final j = i + k;
        if (j >= 0 && j < n) {
          sx += run[j].dx;
          sy += run[j].dy;
          c++;
        }
      }
      out[i] = Offset(sx / c, sy / c);
    }
    out[0] = run[0];
    out[n - 1] = run[n - 1];
    return out;
  }

  /// 세그먼트 길이(px)에 비례해 분할 수를 정한다 — GPS가 성겨 점 간격이 멀어도
  /// 픽셀상 균일(≈3px)하게 쪼개져 재생이 '점으로 뚝뚝' 끊기지 않고 선형으로 흐른다.
  static int _stepsFor(double distPx) => (distPx / 3).ceil().clamp(2, 160);

  /// 한 연속 구간을 Catmull-Rom 스플라인으로 **길이에 비례해** 촘촘히 보간한다.
  /// 2점짜리(아주 성긴) 구간도 직선으로 촘촘히 나눠 끊김을 없앤다.
  List<Offset> _smoothRun(List<Offset> pRun) {
    if (pRun.length < 2) return pRun;
    final out = <Offset>[];
    if (pRun.length == 2) {
      final steps = _stepsFor((pRun[1] - pRun[0]).distance);
      for (int s = 0; s < steps; s++) {
        out.add(Offset.lerp(pRun[0], pRun[1], s / steps)!);
      }
      out.add(pRun[1]);
      return out;
    }
    for (int j = 0; j < pRun.length - 1; j++) {
      final p0 = pRun[j == 0 ? 0 : j - 1];
      final p1 = pRun[j];
      final p2 = pRun[j + 1];
      final p3 = pRun[j + 2 >= pRun.length ? pRun.length - 1 : j + 2];
      final steps = _stepsFor((p2 - p1).distance);
      for (int s = 0; s < steps; s++) {
        out.add(_catmullRom(p0, p1, p2, p3, s / steps));
      }
    }
    out.add(pRun.last);
    return out;
  }

  /// 맵 스타일(_snCrSmooth)과 동일: 각 세그먼트를 Catmull-Rom으로 **고정 [sub]분할**
  /// 한다(디노이즈 없음). 양 끝 제어점은 clamp.
  List<Offset> _crFixed(List<Offset> run, int sub) {
    if (run.length < 2) return run;
    final out = <Offset>[];
    for (int j = 0; j < run.length - 1; j++) {
      final p0 = run[j == 0 ? 0 : j - 1];
      final p1 = run[j];
      final p2 = run[j + 1];
      final p3 = run[j + 2 >= run.length ? run.length - 1 : j + 2];
      for (int s = 0; s < sub; s++) {
        out.add(_catmullRom(p0, p1, p2, p3, s / sub));
      }
    }
    out.add(run.last);
    return out;
  }

  Offset _catmullRom(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final t2 = t * t, t3 = t2 * t;
    double c(double a, double b, double cc, double d) =>
        0.5 *
        ((2 * b) +
            (-a + cc) * t +
            (2 * a - 5 * b + 4 * cc - d) * t2 +
            (-a + 3 * b - 3 * cc + d) * t3);
    return Offset(
        c(p0.dx, p1.dx, p2.dx, p3.dx), c(p0.dy, p1.dy, p2.dy, p3.dy));
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 6.0, gap = 6.0;
    final total = (b - a).distance;
    if (total == 0) return;
    final dir = (b - a) / total;
    double d = 0;
    while (d < total) {
      final s = a + dir * d;
      final e = a + dir * (d + dash).clamp(0, total).toDouble();
      canvas.drawLine(s, e, paint);
      d += dash + gap;
    }
  }

  void _text(Canvas canvas, String s, Offset center, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(color: color, fontSize: size, fontFamily: 'Pretendard')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  double _min(double a, double b) => a < b ? a : b;

  @override
  bool shouldRepaint(covariant RideTrackPainter old) =>
      old.progress != progress ||
      old.detail != detail ||
      old.showGpsPoints != showGpsPoints ||
      old.showMovingMarker != showMovingMarker ||
      old.smooth != smooth ||
      old.showTurns != showTurns ||
      old.showRadius != showRadius ||
      old.mapStyle != mapStyle;
}
