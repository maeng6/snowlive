/// 데이터랩 대시보드 — 분포(히스토그램)·레이더(6각) 공용 위젯 + 통계 모델.
///
/// 백엔드 season/ride-stats/ 응답을 파싱해, 각 지표의 전체유저 분포 위에
/// 내 구간을 표시하고 상위%를 보여준다. 합산점수는 6각 레이더로.
library;

import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 분포 한 구간.
class DistBin {
  final double x0;
  final double x1;
  final int count;
  DistBin(this.x0, this.x1, this.count);
}

/// 한 지표의 분포 + 내 위치 + 상위%.
class RideDist {
  final List<DistBin> bins;
  final double myValue;
  final int myBin; // -1이면 분포 밖/없음
  final double? topPct;
  final int n; // 모집단 수
  final double min;
  final double max;

  RideDist({
    required this.bins,
    required this.myValue,
    required this.myBin,
    required this.topPct,
    required this.n,
    required this.min,
    required this.max,
  });

  factory RideDist.fromJson(Map<String, dynamic> j) {
    final bins = <DistBin>[];
    for (final b in (j['bins'] as List? ?? const [])) {
      if (b is Map) {
        bins.add(DistBin(
          (b['x0'] as num?)?.toDouble() ?? 0,
          (b['x1'] as num?)?.toDouble() ?? 0,
          (b['count'] as num?)?.toInt() ?? 0,
        ));
      }
    }
    return RideDist(
      bins: bins,
      myValue: (j['my_value'] as num?)?.toDouble() ?? 0,
      myBin: (j['my_bin'] as num?)?.toInt() ?? -1,
      topPct: (j['top_pct'] as num?)?.toDouble(),
      n: (j['n'] as num?)?.toInt() ?? 0,
      min: (j['min'] as num?)?.toDouble() ?? 0,
      max: (j['max'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// 레이더 한 축.
class RadarAxis {
  final String label;
  final double value; // 0..1 (전체 유저 중 내 백분위; 1등이면 1.0)
  final double raw;
  final double? topPct; // 이 축의 상위 %
  RadarAxis(this.label, this.value, this.raw, this.topPct);
}

/// 턴 평균반경 비교(분포 아님) — 내 평균 vs 전체 유저 평균.
class TurnRadiusCmp {
  final double my;
  final double avg;
  final double? ratio; // my/avg
  final int n;
  TurnRadiusCmp(this.my, this.avg, this.ratio, this.n);

  factory TurnRadiusCmp.fromJson(Map<String, dynamic> j) => TurnRadiusCmp(
        (j['my'] as num?)?.toDouble() ?? 0,
        (j['avg'] as num?)?.toDouble() ?? 0,
        (j['ratio'] as num?)?.toDouble(),
        (j['n'] as num?)?.toInt() ?? 0,
      );
}

/// ride-stats 전체 응답.
class RideStats {
  final int? resortId;
  final RideDist slopeCount;
  final RideDist rideTime;
  final RideDist rideDistance;
  final RideDist avgSpeed;
  final RideDist maxSpeed;
  final RideDist score;
  final RideDist turnBalance;
  final TurnRadiusCmp turnRadius;
  // 턴 밸런스 좌/우 평균 반경(내 값) — S자 두 호 크기·방향용.
  final double? turnBalLeft;
  final double? turnBalRight;
  // 종목(스키/보드) 또래 평균.
  final String peerLabel; // '스키어' / '보더' / '전체'
  final double? turnRadiusPeer; // m
  final double? turnBalancePeer; // 대칭도 %
  final List<RadarAxis> radar;
  final double? radarTopPct;

  RideStats({
    required this.resortId,
    required this.slopeCount,
    required this.rideTime,
    required this.rideDistance,
    required this.avgSpeed,
    required this.maxSpeed,
    required this.score,
    required this.turnBalance,
    required this.turnRadius,
    required this.turnBalLeft,
    required this.turnBalRight,
    required this.peerLabel,
    required this.turnRadiusPeer,
    required this.turnBalancePeer,
    required this.radar,
    required this.radarTopPct,
  });

  factory RideStats.fromJson(Map<String, dynamic> j) {
    RideDist d(String k) =>
        RideDist.fromJson(Map<String, dynamic>.from(j[k] ?? const {}));
    final radar = <RadarAxis>[];
    for (final a in (j['radar'] as List? ?? const [])) {
      if (a is Map) {
        radar.add(RadarAxis(
          '${a['label'] ?? ''}',
          (a['value'] as num?)?.toDouble() ?? 0,
          (a['raw'] as num?)?.toDouble() ?? 0,
          (a['top_pct'] as num?)?.toDouble(),
        ));
      }
    }
    return RideStats(
      resortId: (j['resort_id'] as num?)?.toInt(),
      slopeCount: d('slope_count'),
      rideTime: d('ride_time'),
      rideDistance: d('ride_distance'),
      avgSpeed: d('avg_speed'),
      maxSpeed: d('max_speed'),
      score: d('score'),
      turnBalance: d('turn_balance'),
      turnRadius: TurnRadiusCmp.fromJson(
          Map<String, dynamic>.from(j['turn_radius'] ?? const {})),
      turnBalLeft: ((j['turn_balance_lr'] as Map?)?['left'] as num?)?.toDouble(),
      turnBalRight:
          ((j['turn_balance_lr'] as Map?)?['right'] as num?)?.toDouble(),
      peerLabel: '${j['peer_label'] ?? '전체'}',
      turnRadiusPeer: (j['turn_radius_peer'] as num?)?.toDouble(),
      turnBalancePeer: (j['turn_balance_peer'] as num?)?.toDouble(),
      radar: radar,
      radarTopPct: (j['radar_top_pct'] as num?)?.toDouble(),
    );
  }
}

/// 상위% 텍스트("상위 12.3%"). topPct 없으면 '-'.
String topPctLabel(double? pct) =>
    pct == null ? '비교 데이터 없음' : '상위 ${pct.toStringAsFixed(1)}%';

/// 분포 히스토그램 — 전체유저 막대 + 내 구간 강조 + 내 위치 삼각 마커.
class DataLabDistChart extends StatelessWidget {
  final RideDist dist;
  final Color barColor;

  /// x축 값(min·max) 포맷터 — 지표별 단위를 붙인다(초→시간, m→km, km/h, 회 등).
  /// 없으면 숫자+천단위 콤마. 단위 없는 생숫자라 "14950"이 시간으로 오해되던 문제 방지.
  final String Function(double)? axisFmt;

  const DataLabDistChart({
    super.key,
    required this.dist,
    this.barColor = const Color(0xFF3D83ED),
    this.axisFmt,
  });

  @override
  Widget build(BuildContext context) {
    if (dist.bins.isEmpty) {
      return Center(
        child: Text('비교 데이터가 아직 없어요.',
            style: SDSTextStyle.regular.copyWith(
                fontSize: 12,
                color: SDSColor.snowliveWhite.withOpacity(0.4))),
      );
    }
    return CustomPaint(
      painter: _DistPainter(dist, barColor, axisFmt),
      size: Size.infinite,
    );
  }
}

class _DistPainter extends CustomPainter {
  final RideDist dist;
  final Color barColor;
  final String Function(double)? axisFmt;
  _DistPainter(this.dist, this.barColor, [this.axisFmt]);

  @override
  void paint(Canvas canvas, Size size) {
    final bins = dist.bins;
    if (bins.isEmpty) return;
    // ── 실제 분포(히스토그램) ──
    // 백엔드가 준 전체유저 per-user 집계값의 **실제 막대 높이(count)**를 그대로
    // 그린다(정규분포로 꾸미지 않는다). 내 구간만 진하게 칠하고 삼각 마커를 둔다.
    final n = bins.length;
    const topPad = 12.0; // 삼각 마커 자리
    const botPad = 13.0; // x축 라벨 자리
    final chartH = (size.height - topPad - botPad).clamp(8.0, size.height);
    const gap = 2.0;
    final barW = (size.width - gap * (n - 1)) / n;

    final maxCount = bins.fold<int>(0, (m, b) => b.count > m ? b.count : m);
    final darker = Color.lerp(barColor, const Color(0xFF0B1220), 0.45)!;
    const minH = 2.0; // 0이 아닌 구간이 최소한 보이게.

    for (var i = 0; i < n; i++) {
      if (bins[i].count <= 0) continue; // 아무도 없는 구간은 안 그린다.
      final isMine = i == dist.myBin;
      final frac = maxCount <= 0 ? 0.0 : bins[i].count / maxCount;
      final h = (chartH * frac).clamp(minH, chartH);
      final x = i * (barW + gap);
      final top = topPad + (chartH - h);
      final rect = Rect.fromLTWH(x, top, barW, h);
      final rr = RRect.fromRectAndCorners(rect,
          topLeft: const Radius.circular(2), topRight: const Radius.circular(2));
      final op = isMine ? 1.0 : 0.3;
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [barColor.withOpacity(op), darker.withOpacity(op)],
        ).createShader(rect);
      canvas.drawRRect(rr, paint);
    }

    // 내 위치 삼각 마커 — 내 구간 막대 바로 위.
    if (dist.myBin >= 0 && dist.myBin < n) {
      final i = dist.myBin;
      final frac = maxCount <= 0 ? 0.0 : bins[i].count / maxCount;
      final myH = (chartH * frac).clamp(minH, chartH);
      final cx = i * (barW + gap) + barW / 2;
      final barTop = topPad + (chartH - myH);
      final apexY = (barTop - 2).clamp(1.0, size.height);
      final tri = Path()
        ..moveTo(cx, apexY)
        ..lineTo(cx - 5, apexY - 8)
        ..lineTo(cx + 5, apexY - 8)
        ..close();
      canvas.drawPath(tri, Paint()..color = const Color(0xFFFACC15));
    }

    // x축 라벨 — 실제 값 범위(왼쪽=최소, 오른쪽=최대).
    final axisStyle = SDSTextStyle.regular
        .copyWith(fontSize: 9, color: SDSColor.snowliveWhite.withOpacity(0.5));
    TextPainter tp0(String s) => TextPainter(
          text: TextSpan(text: s, style: axisStyle),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width);
    final fmt = axisFmt ?? _fmtAxis;
    final lo = tp0(fmt(dist.min));
    final hi = tp0(fmt(dist.max));
    lo.paint(canvas, Offset(0, size.height - lo.height));
    hi.paint(canvas, Offset(size.width - hi.width, size.height - hi.height));
  }

  /// 축 값 포맷 — 정수면 정수, 아니면 소수 1자리. 큰 값은 천단위 콤마.
  String _fmtAxis(double v) {
    final s = (v == v.roundToDouble())
        ? v.round().toString()
        : v.toStringAsFixed(1);
    // 천단위 콤마.
    final parts = s.split('.');
    final intPart = parts[0].replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  }

  @override
  bool shouldRepaint(covariant _DistPainter old) =>
      old.dist != dist || old.barColor != barColor;
}

/// 6각(또는 N각) 레이더 — 밝은 선·채움. 박스 정가운데에 둔다.
/// (charts 파일의 DataLabRadarChart와 이름 충돌을 피해 Score 접두.)
class DataLabScoreRadar extends StatelessWidget {
  final List<RadarAxis> axes;
  final double size;

  const DataLabScoreRadar({super.key, required this.axes, this.size = 180});

  @override
  Widget build(BuildContext context) {
    if (axes.length < 3) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _RadarPainter(axes)),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<RadarAxis> axes;
  _RadarPainter(this.axes);

  // 라이트 배경 계열(파란 값 폴리곤 + 옅은 회색 그물·진한 라벨).
  static const Color _line = Color(0xFF3D83ED);
  static const Color _fill = Color(0x263D83ED);
  static const Color _grid = Color(0x1F000000);
  static const Color _label = Color(0xCC111111);

  @override
  void paint(Canvas canvas, Size size) {
    final n = axes.length;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(cx, cy) - 26; // 라벨 여백
    final center = Offset(cx, cy);

    Offset pt(int i, double r) {
      final ang = -math.pi / 2 + 2 * math.pi * i / n;
      return Offset(cx + r * math.cos(ang), cy + r * math.sin(ang));
    }

    // 그물(3단) + 스포크.
    final gridP = Paint()
      ..color = _grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final frac in [0.33, 0.66, 1.0]) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = pt(i, radius * frac);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridP);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, pt(i, radius), gridP);
    }

    // 값 폴리곤.
    final valPath = Path();
    for (var i = 0; i < n; i++) {
      final v = axes[i].value.clamp(0.0, 1.0);
      final p = pt(i, radius * v);
      if (i == 0) {
        valPath.moveTo(p.dx, p.dy);
      } else {
        valPath.lineTo(p.dx, p.dy);
      }
    }
    valPath.close();
    canvas.drawPath(valPath, Paint()..color = _fill);
    canvas.drawPath(
        valPath,
        Paint()
          ..color = _line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    // 꼭짓점 점.
    for (var i = 0; i < n; i++) {
      final v = axes[i].value.clamp(0.0, 1.0);
      canvas.drawCircle(pt(i, radius * v), 2.6, Paint()..color = _line);
    }

    // 라벨.
    for (var i = 0; i < n; i++) {
      final p = pt(i, radius + 14);
      final tp = TextPainter(
        text: TextSpan(
          text: axes[i].label,
          style: SDSTextStyle.regular.copyWith(fontSize: 11, color: _label),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.axes != axes;
}
