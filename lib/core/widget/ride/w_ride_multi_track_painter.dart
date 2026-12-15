import 'dart:math' as math;

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/ride_tail_trim.dart';
import 'package:com.snowlive/core/widget/ride/ride_turns.dart';
import 'package:flutter/material.dart';

/// 누적 궤적 1건의 입력(백엔드 season/ride-tracks/ 응답 항목).
class RideTrackLine {
  final int ridingTrackId;
  final String? slope;
  final String? resortName;
  final List<List<double>> coords; // [[lng,lat], ...]
  final List<double> t; // per-point ms (없으면 빈 배열)
  final List<double> spd; // per-point km/h (없으면 빈 배열)
  final List<List<double>> area; // 슬로프 외곽 링 [[lng,lat], ...]
  final List<List<double>> axis; // 진행축
  final List<RideImuEvent> imuEvents; // 자이로 턴점
  // per-route 메트릭(멀티 메트릭 토글 표시용)
  final double? avgSpeed;
  final double? maxSpeed;
  final int? turnCount;
  final int? turnShort;
  final int? turnMedium;
  final int? turnLong;
  final double? turnRadiusAvg;
  final int? turnSymmetry;
  final String? turnSrc;
  final DateTime? rideTime; // 라이딩 시각(KST) — 이미지 저장 파일명용

  RideTrackLine({
    required this.ridingTrackId,
    this.slope,
    this.resortName,
    required this.coords,
    this.t = const [],
    this.spd = const [],
    this.area = const [],
    this.axis = const [],
    this.imuEvents = const [],
    this.avgSpeed,
    this.maxSpeed,
    this.turnCount,
    this.turnShort,
    this.turnMedium,
    this.turnLong,
    this.turnRadiusAvg,
    this.turnSymmetry,
    this.turnSrc,
    this.rideTime,
  });

  /// 여러 경로 보기용 가벼운 사본 — 지도엔 좌표만 쓰므로 시각·속도·자이로 턴 배열을 버리고,
  /// 좌표는 [minGapM]m보다 가까운 점을 건너뛴다(갭 판정이 깨지지 않게 큰 간격은 그대로 둔다).
  /// 하루 100개 넘게 고르면 원본을 그대로 들고 있다가 휴대폰에서 메모리 부족으로 튕겼다.
  RideTrackLine lite({double minGapM = 4}) {
    final out = <List<double>>[];
    for (var i = 0; i < coords.length; i++) {
      final p = coords[i];
      if (out.isEmpty || i == coords.length - 1) {
        out.add(p);
        continue;
      }
      final q = out.last;
      final dy = (p[1] - q[1]) * 111320.0;
      final dx = (p[0] - q[0]) * 111320.0 * math.cos(q[1] * math.pi / 180);
      if (dx * dx + dy * dy >= minGapM * minGapM) out.add(p);
    }
    return RideTrackLine(
      ridingTrackId: ridingTrackId,
      slope: slope,
      resortName: resortName,
      coords: out,
      area: area,
      axis: axis,
      avgSpeed: avgSpeed,
      maxSpeed: maxSpeed,
      turnCount: turnCount,
      turnShort: turnShort,
      turnMedium: turnMedium,
      turnLong: turnLong,
      turnRadiusAvg: turnRadiusAvg,
      turnSymmetry: turnSymmetry,
      turnSrc: turnSrc,
      rideTime: rideTime,
    );
  }

  factory RideTrackLine.fromJson(Map<String, dynamic> j) {
    List<List<double>> coordPairs(dynamic v) {
      if (v is! List) return const [];
      final out = <List<double>>[];
      for (final e in v) {
        if (e is List && e.length >= 2) {
          final a = (e[0] as num?)?.toDouble();
          final b = (e[1] as num?)?.toDouble();
          if (a != null && b != null) out.add([a, b]);
        }
      }
      return out;
    }

    // lat/lng 병렬 배열 → [[lng,lat], ...]
    final lat = (j['lat'] is List) ? (j['lat'] as List) : const [];
    final lng = (j['lng'] is List) ? (j['lng'] as List) : const [];
    final n = math.min(lat.length, lng.length);
    final coords = <List<double>>[];
    for (int i = 0; i < n; i++) {
      final la = (lat[i] as num?)?.toDouble();
      final ln = (lng[i] as num?)?.toDouble();
      if (la != null && ln != null) coords.add([ln, la]);
    }
    final tms = (j['t'] is List)
        ? (j['t'] as List).map((e) => (e is num) ? e.toDouble() : 0.0).toList()
        : <double>[];
    final spd = (j['spd'] is List)
        ? (j['spd'] as List).map((e) => (e is num) ? e.toDouble() : 0.0).toList()
        : <double>[];

    // area: Polygon.coords → [ [ [lng,lat], ... ] ] (링 리스트). 외곽 링만.
    List<List<double>> ring = const [];
    final a = j['area'];
    if (a is List && a.isNotEmpty) {
      if (a.first is List && (a.first as List).isNotEmpty && (a.first as List).first is List) {
        ring = coordPairs(a.first);
      } else {
        ring = coordPairs(a);
      }
    }
    double? d(dynamic v) => (v is num) ? v.toDouble() : null;
    int? ii(dynamic v) => (v is num) ? v.toInt() : null;
    return RideTrackLine(
      ridingTrackId: (j['riding_track_id'] as num?)?.toInt() ?? 0,
      slope: j['slope']?.toString(),
      resortName: j['resort_name']?.toString(),
      coords: coords,
      t: tms,
      spd: spd,
      area: ring,
      axis: coordPairs(j['axis']),
      imuEvents: RideImuEvent.listFrom(j['imu_events']),
      avgSpeed: d(j['avg_speed']),
      maxSpeed: d(j['max_speed']),
      turnCount: ii(j['turn_count']),
      turnShort: ii(j['turn_short']),
      turnMedium: ii(j['turn_medium']),
      turnLong: ii(j['turn_long']),
      turnRadiusAvg: d(j['turn_radius_avg']),
      turnSymmetry: ii(j['turn_symmetry']),
      turnSrc: j['turn_src']?.toString(),
      rideTime: rideDateTimeFromJson(j['pass_time']) ??
          rideDateTimeFromJson(j['started_at']),
    );
  }
}

/// 선택된 여러 궤적을 한 화면에 겹쳐 그린다(누적 궤적).
/// - 1건: 그 슬로프 축으로 회전 투영(상세 뷰와 동일한 모양).
/// - 여러 건: 북쪽 위 지리좌표 공통 투영으로 오버레이(서로 다른 슬로프도 한 프레임에).
/// gap(70m 점선)·말미 꼬리 트림 규칙은 단일 궤적 렌더러(RideTrackPainter)와 동일.
class RideMultiTrackPainter extends CustomPainter {
  final List<RideTrackLine> lines;
  final bool showGpsPoints;

  /// 캔버스 바탕. 데이터랩 팝업처럼 자기 배경색이 있는 화면에서 맞춰 넘긴다.
  final Color? background;

  /// 턴 점 / 턴 반경 오버레이 토글(어드민 동일, 선택된 모든 궤적에 적용).
  final bool showTurns;
  final bool showRadius;

  /// 0..1 : 각 궤적을 그만큼만 그린다(영상 저장용 점진 재생). 1이면 전체(정지).
  /// 투영·배치는 전체 궤적 기준이라 프레임이 흔들리지 않고 궤적만 자라난다.
  final double progress;

  RideMultiTrackPainter({
    required this.lines,
    this.showGpsPoints = false,
    this.background,
    this.showTurns = false,
    this.showRadius = false,
    this.progress = 1.0,
  });

  static const Color _bg = Color(0xFF0B1220);
  static const Color _poly = Color(0xFF94A3B8);
  static const Color _start = Color(0xFF22C55E);
  static const Color _end = Color(0xFFEF4444);
  // 누적 구분용 라인 색상 팔레트(가독성 있는 밝은 톤).
  static const List<Color> _palette = [
    Color(0xFF3D83ED), Color(0xFFF59E0B), Color(0xFF10B981), Color(0xFFEC4899),
    Color(0xFFA855F7), Color(0xFF14B8A6), Color(0xFFEF4444), Color(0xFF84CC16),
  ];

  /// 범례(legend)가 라인 색을 맞출 수 있게 팔레트를 공개한다.
  static List<Color> get palette => _palette;

  static const double _gapM = 70.0;
  static const double _tailKmh = 2.0;
  static const double _tailM = 2.0;

  static double _havM(List<double> a, List<double> b) {
    const r = math.pi / 180, radius = 6371000.0;
    final d1 = (b[1] - a[1]) * r, d2 = (b[0] - a[0]) * r;
    final x = math.sin(d1 / 2) * math.sin(d1 / 2) +
        math.cos(a[1] * r) * math.cos(b[1] * r) * math.sin(d2 / 2) * math.sin(d2 / 2);
    return 2 * radius * math.asin(math.min(1.0, math.sqrt(x)));
  }

  static int _keepLen(List<List<double>> tr, List<double> tMs) {
    final n = tr.length;
    if (n < 6) return n;
    final hasT = tMs.length == n;
    int last = n - 1;
    while (last >= 1) {
      final d = _havM(tr[last - 1], tr[last]);
      bool riding;
      if (hasT) {
        final dts = (tMs[last] - tMs[last - 1]) / 1000.0;
        riding = dts > 0 ? (d / dts) * 3.6 >= _tailKmh : d >= _tailM;
      } else {
        riding = d >= _tailM;
      }
      if (riding) break;
      last--;
    }
    if (last < 4) return n;
    return last + 1;
  }

  /// 꼬리 트림(정지 + 역행) 적용한 궤적.
  static List<List<double>> _trim(RideTrackLine ln) {
    final full = ln.coords;
    if (full.length < 6) return full;
    final keepStop = _keepLen(full, ln.t);
    final keepRetreat = rideTailKeepLenByRetreat(full, ln.axis);
    final keep = math.min(keepStop, keepRetreat);
    return keep < full.length ? full.sublist(0, keep) : full;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const pad = 22.0;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h), Paint()..color = background ?? _bg);
    if (lines.isEmpty) {
      _text(canvas, '기록을 선택하면 궤적이 표시됩니다', Offset(w / 2, h / 2),
          const Color(0xFF64748B), 13);
      return;
    }

    final single = lines.length == 1;
    final trimmed = lines.map(_trim).toList();

    // 공통 투영 구성: 단일이면 그 슬로프 축, 다중이면 북쪽 위(axis 비움).
    final allRing = <List<double>>[];
    final allTrack = <List<double>>[];
    for (int i = 0; i < lines.length; i++) {
      allRing.addAll(lines[i].area);
      allTrack.addAll(trimmed[i]);
    }
    final proj = RideProjection.build(
      ring: allRing,
      axis: single ? lines.first.axis : const [],
      track: allTrack,
    );

    final bb = <List<double>>[...allRing.map(proj.rot), ...allTrack.map(proj.rot)];
    if (bb.isEmpty) return;
    double minsx = bb.first[0], maxsx = bb.first[0];
    double minsy = bb.first[1], maxsy = bb.first[1];
    for (final s in bb) {
      if (s[0] < minsx) minsx = s[0];
      if (s[0] > maxsx) maxsx = s[0];
      if (s[1] < minsy) minsy = s[1];
      if (s[1] > maxsy) maxsy = s[1];
    }
    final spanx = (maxsx - minsx) == 0 ? 1e-9 : (maxsx - minsx);
    final spany = (maxsy - minsy) == 0 ? 1e-9 : (maxsy - minsy);
    final sc = math.min((w - 2 * pad) / spanx, (h - 2 * pad) / spany);
    final offx = (w - spanx * sc) / 2;
    final offy = (h - spany * sc) / 2;
    // 단일(축 회전): 진행축이 아래로(+y) → s[1] 클수록 화면 아래.
    // 다중(북쪽 위): 위도가 클수록 북쪽 → 화면 위로 가도록 y를 뒤집는다.
    Offset map(List<double> ll) {
      final s = proj.rot(ll);
      final sy = single ? (s[1] - minsy) : (maxsy - s[1]);
      return Offset(offx + (s[0] - minsx) * sc, offy + sy * sc);
    }

    // 슬로프 폴리곤(중복 제거 후 옅게)
    final drawnRing = <String>{};
    for (final ln in lines) {
      if (ln.area.length < 3) continue;
      final key = '${ln.area.length}:${ln.area.first[0].toStringAsFixed(4)}';
      if (!drawnRing.add(key)) continue;
      final path = Path()..moveTo(map(ln.area.first).dx, map(ln.area.first).dy);
      for (final p in ln.area.skip(1)) {
        final o = map(p);
        path.lineTo(o.dx, o.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = _poly.withValues(alpha: 0.08));
      canvas.drawPath(
          path,
          Paint()
            ..color = _poly.withValues(alpha: 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeJoin = StrokeJoin.round);
    }

    // 각 궤적
    for (int idx = 0; idx < trimmed.length; idx++) {
      var tr = trimmed[idx];
      if (tr.length < 2) continue;
      // 영상 저장(progress<1): 전체 투영은 두고 그릴 점만 앞에서부터 자른다.
      if (progress < 1.0 && tr.length > 2) {
        final keep = (tr.length * progress).round().clamp(2, tr.length);
        tr = tr.sublist(0, keep);
      }
      final color = _palette[idx % _palette.length];
      final raw = tr.map(map).toList();

      // 빈 구간(70m 초과) 기준으로 끊어 실선/점선 구분.
      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = single ? 3 : 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final gapPaint = Paint()
        ..color = color.withValues(alpha: 0.35)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;

      Path? run;
      for (int k = 0; k < raw.length; k++) {
        if (k == 0) {
          run = Path()..moveTo(raw[0].dx, raw[0].dy);
          continue;
        }
        if (_havM(tr[k - 1], tr[k]) > _gapM) {
          if (run != null) canvas.drawPath(run, linePaint);
          _dashedLine(canvas, raw[k - 1], raw[k], gapPaint);
          run = Path()..moveTo(raw[k].dx, raw[k].dy);
        } else {
          run!.lineTo(raw[k].dx, raw[k].dy);
        }
      }
      if (run != null) canvas.drawPath(run, linePaint);

      if (showGpsPoints) {
        final dot = Paint()..color = Colors.white.withValues(alpha: 0.28);
        for (final o in raw) {
          canvas.drawCircle(o, 1.8, dot);
        }
      }
      canvas.drawCircle(raw.first, single ? 6 : 4.5, Paint()..color = _start);
      canvas.drawCircle(raw.last, single ? 6 : 4.5, Paint()..color = _end);

      // 턴 점/턴 반경 오버레이(선택한 각 궤적마다, 어드민 동일).
      if (showTurns || showRadius) {
        final ln = lines[idx];
        final tlat = tr.map((p) => p[1]).toList();
        final tlng = tr.map((p) => p[0]).toList();
        final tt = ln.t.length >= tr.length ? ln.t.sublist(0, tr.length) : ln.t;
        RideTurnsOverlay.paint(
          canvas,
          lat: tlat,
          lng: tlng,
          t: tt,
          imu: ln.imuEvents,
          toPx: (lng, lat) => map([lng, lat]),
          showTurns: showTurns,
          showRadius: showRadius,
        );
      }
    }

    if (single) {
      _text(canvas, '↓ 진행방향', Offset(w / 2, 14), const Color(0xFF64748B), 12);
    } else {
      _text(canvas, '↑ 북', Offset(w / 2, 14), const Color(0xFF64748B), 12);
    }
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

  @override
  bool shouldRepaint(covariant RideMultiTrackPainter old) =>
      old.lines != lines ||
      old.showGpsPoints != showGpsPoints ||
      old.background != background ||
      old.showTurns != showTurns ||
      old.showRadius != showRadius ||
      old.progress != progress;
}
