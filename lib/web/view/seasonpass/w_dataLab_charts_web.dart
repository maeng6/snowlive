import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 데이터랩 통계 카드의 차트들.
///
/// 막대는 **하루가 한 칸**이다. 기간을 길게 잡으면 칸이 늘어 가로로 스크롤되고,
/// 왼쪽이 과거 · 오른쪽이 최신이라 들어오면 맨 오른쪽(최신)부터 보인다.
/// 잘리는 쪽 끝에는 페이드를 깔아 "그쪽에 더 있다"를 알린다.

/// 막대 한 칸의 폭과 칸 사이 간격(목업은 폭 3 · 피치 7).
/// 다크 배경에서 3은 가늘어 보여 4로 올렸다 — 간격은 그대로라 피치는 8.
const double _kBarW = 4;
const double _kBarGap = 4;
const double _kBarMaxH = 53;

/// 값이 0인 날은 막대 대신 바닥에 깔리는 점(막대와 같은 폭).
const double _kDotSize = 4;

/// 잘리는 끝을 덮는 페이드 폭.
const double _kFadeW = 26;

class DataLabBarChart extends StatefulWidget {
  /// 과거 → 최신 순서의 날짜별 값.
  final List<double> values;

  /// 막대 세로 그라데이션(위 → 아래).
  final List<Color> gradient;

  const DataLabBarChart({
    super.key,
    required this.values,
    required this.gradient,
  });

  @override
  State<DataLabBarChart> createState() => _DataLabBarChartState();
}

class _DataLabBarChartState extends State<DataLabBarChart> {
  final ScrollController _ctrl = ScrollController();

  /// 양끝에 페이드를 깔지 — 스크롤이 가능한 쪽에만 보인다.
  bool _fadeLeft = false;
  bool _fadeRight = false;

  /// 지금까지 밀어낸 거리. reverse라 0이 **오른쪽 끝(최신)** 이다.
  double _offset = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxV = widget.values.isEmpty
        ? 0.0
        : widget.values.reduce((a, b) => a > b ? a : b);
    // 칸 수로 넘침을 직접 계산한다 — 스크롤 컨트롤러는 첫 프레임에 아직
    // 붙기 전이라 그때 읽으면 페이드가 한 박자 늦게 뜬다.
    final contentW = widget.values.length * (_kBarW + _kBarGap) - _kBarGap;
    return LayoutBuilder(
      builder: (context, c) {
        final over = (contentW - c.maxWidth).clamp(0.0, double.infinity);
        _fadeLeft = over > 1 && _offset < over - 1;
        _fadeRight = over > 1 && _offset > 1;
        // 끝을 덮는 오버레이 대신 **마스크로 깎아낸다** — 카드와 같은 색을
        // 덮는 방식은 배경이 같아 눈에 띄지 않았다.
        final f = (_kFadeW / c.maxWidth).clamp(0.0, 0.4);
        final left = _fadeLeft ? f : 0.0;
        final right = _fadeRight ? 1 - f : 1.0;
        return SizedBox(
          height: _kBarMaxH,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: const [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0, left, right, 1],
            ).createShader(rect),
            // expand가 없으면 스크롤뷰가 막대 폭만큼만 줄어 Stack 왼쪽에 붙는다
            // → reverse(오른쪽 정렬)가 먹지 않는다.
            child: Stack(
              fit: StackFit.expand,
              children: [
                // reverse로 두면 칸이 적을 때도 **오른쪽(최신)에 붙고**, 기간이
                // 길어 넘칠 때는 최신부터 보인 채로 왼쪽(과거)으로 밀어 본다.
                NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.axis == Axis.horizontal &&
                        (n.metrics.pixels - _offset).abs() > 1) {
                      setState(() => _offset = n.metrics.pixels);
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: _ctrl,
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    physics: const ClampingScrollPhysics(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < widget.values.length; i++) ...[
                          if (i > 0) const SizedBox(width: _kBarGap),
                          _bar(widget.values[i], maxV),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bar(double v, double maxV) {
    if (v <= 0) {
      return Container(
        width: _kBarW,
        height: _kDotSize,
        decoration: BoxDecoration(
          color: widget.gradient.last,
          borderRadius: BorderRadius.circular(10),
        ),
      );
    }
    // 가장 큰 값이 최대 높이를 차지하고, 아주 작은 값도 점보다는 크게 보이게 한다.
    final h = maxV <= 0
        ? _kDotSize
        : (v / maxV * _kBarMaxH).clamp(_kDotSize + 1, _kBarMaxH);
    return Container(
      width: _kBarW,
      height: h,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: widget.gradient,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

/// 라이딩 거리 라인 차트 — 가로 그리드 4줄 + 누적 라인.
/// y축 눈금은 값에 맞춰 자동으로 잡는다(목업의 0/25/50/75 고정이 아님).
/// 라인 차트 영역 높이(목업 그리드 267~342는 75)와 눈금 글줄 높이.
/// 눈금을 12로 키운 만큼 영역도 조금 키워 선 사이가 답답하지 않게 한다.
const double _kLineH = 84;
const double _kTickH = 16;

class DataLabLineChart extends StatelessWidget {
  /// 과거 → 최신 순서의 **누적** 값.
  final List<double> values;

  const DataLabLineChart({super.key, required this.values});

  /// 최댓값보다 크면서 눈금이 떨어지는 값(1·2·5 배수)으로 올림한다.
  static double niceMax(double v) {
    if (v <= 0) return 3;
    final p = int.parse(v.abs().toStringAsExponential().split('e')[1]);
    final unit = _pow10(p);
    // 3등분했을 때 눈금이 깔끔하게 떨어지는 후보들.
    const base = <double>[1, 1.5, 2, 3, 4, 5, 6, 7.5, 9, 10];
    for (final b in base) {
      if (v <= b * unit) return b * unit;
    }
    return 10 * unit;
  }

  static double _pow10(int p) {
    var r = 1.0;
    for (var i = 0; i < p.abs(); i++) {
      r *= 10;
    }
    return p >= 0 ? r : 1 / r;
  }

  @override
  Widget build(BuildContext context) {
    final maxV = values.isEmpty ? 0.0 : values.reduce((a, b) => a > b ? a : b);
    final top = niceMax(maxV);
    final labelStyle = SDSTextStyle.regular.copyWith(
      fontSize: 12,
      height: _kTickH / 12,
      color: SDSColor.snowliveWhite.withOpacity(0.2),
    );
    // 목업과 같은 4줄(0 · 1/3 · 2/3 · 최대).
    final ticks = [top, top * 2 / 3, top / 3, 0.0];
    return SizedBox(
      height: _kLineH,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // y축 눈금 — 각 그리드 선 **중앙**에 붙인다. 균등 분배로 두면
          // 아래로 갈수록 선과 어긋난다(글자 높이만큼 밀림).
          SizedBox(
            width: 26,
            // 첫·마지막 눈금은 영역 밖으로 반 글자씩 걸치므로 자르지 않는다.
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < ticks.length; i++)
                  Positioned(
                    left: 0,
                    top: _kLineH * i / (ticks.length - 1) - _kTickH / 2,
                    child: Text(_tick(ticks[i]), style: labelStyle),
                  ),
              ],
            ),
          ),
          Expanded(
            child: CustomPaint(
              painter: _LinePainter(values: values, top: top),
            ),
          ),
        ],
      ),
    );
  }

  String _tick(double v) {
    if (v >= 100) return v.round().toString();
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final double top;

  _LinePainter({required this.values, required this.top});

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = SDSColor.gray900.withOpacity(0.4)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (values.length < 2 || top <= 0) return;

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height * (1 - (values[i] / top).clamp(0, 1));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      // 목업은 2지만 다크 배경에선 가늘어 보여 올린다.
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [Color(0xFF46A2B9), Color(0xFF3B7AD2)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.values != values || old.top != top;
}

/// 속도 분포 차트 — 전체 라이더의 속도 분포(막대) 위에 내 평균·최고를 찍는다.
///
/// 분포 데이터는 아직 서버에 없어서 지금은 **더미**를 받는다. 나중에 집계 API가
/// 생기면 [buckets]에 실제 분포만 꽂으면 된다(그릴 때 쓰는 건 버킷 높이뿐).
class DataLabDistributionChart extends StatelessWidget {
  /// 왼쪽(느림) → 오른쪽(빠름) 순서의 분포 높이. 값의 절대 크기는 상관없다.
  final List<double> buckets;

  /// 분포가 덮는 속도 범위(km/h).
  final double minSpeed;
  final double maxSpeed;

  /// 내 평균·최고 속도(km/h). 범위를 벗어나면 양끝에 붙는다.
  final double myAvg;
  final double myMax;

  const DataLabDistributionChart({
    super.key,
    required this.buckets,
    required this.minSpeed,
    required this.maxSpeed,
    required this.myAvg,
    required this.myMax,
  });

  /// 막대 폭·피치·최대 높이(목업: 4 / 8 / 74).
  static const double _barW = 4;
  static const double _barGap = 4;
  static const double _maxH = 74;

  /// 말풍선 높이와 막대와의 간격.
  static const double _pillH = 20;
  static const double _pillGap = 6;

  /// 분포를 0~1 위치에서 선형 보간해 읽는다 — 칸 수를 폭에 맞춰 다시 뽑기 위함.
  double _sampleAt(double t) {
    if (buckets.length == 1) return buckets.first;
    final x = (t.clamp(0.0, 1.0)) * (buckets.length - 1);
    final i = x.floor().clamp(0, buckets.length - 2);
    final f = x - i;
    return buckets[i] * (1 - f) + buckets[i + 1] * f;
  }

  /// 속도를 칸 인덱스로.
  int _indexOf(double speed, int n) {
    final t = ((speed - minSpeed) / (maxSpeed - minSpeed)).clamp(0.0, 1.0);
    return (t * (n - 1)).round();
  }

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) return const SizedBox(height: _maxH);

    return SizedBox(
      height: _maxH + _pillH + _pillGap,
      child: LayoutBuilder(
        builder: (context, c) {
          // 피치는 목업대로 8로 **고정**하고, 칸 수를 폭에 맞춰 다시 뽑는다.
          // 폭이 넓어졌다고 간격을 벌리면 분포가 성겨 보인다.
          const pitch = _barW + _barGap;
          final n = (c.maxWidth / pitch).floor().clamp(2, 400);
          final vals = [for (var j = 0; j < n; j++) _sampleAt(j / (n - 1))];
          final maxV = vals.reduce((a, b) => a > b ? a : b);
          final avgIdx = _indexOf(myAvg, n);
          final maxIdx = _indexOf(myMax, n);
          double barH(int i) => (vals[i] / maxV * _maxH).clamp(2.0, _maxH);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 분포 막대
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < n; i++)
                      SizedBox(
                        width: pitch,
                        child: Center(
                          child: Container(
                            width: _barW,
                            height: barH(i),
                            decoration: BoxDecoration(
                              color: i == avgIdx
                                  ? _kMineAvg
                                  : (i == maxIdx ? _kMineMax : _kBarBg),
                              // 바닥은 축에 붙으므로 위쪽만 둥글린다.
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // 내 평균 / 내 최고 말풍선 — 해당 막대 **바로 위**에 붙는다.
              _pill(
                '내 평균 속도',
                avgIdx,
                pitch,
                _kMineAvg,
                c.maxWidth,
                barH(avgIdx),
              ),
              _pill(
                '내 최고 속도',
                maxIdx,
                pitch,
                _kMineMax,
                c.maxWidth,
                barH(maxIdx),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pill(
    String label,
    int idx,
    double pitch,
    Color color,
    double w,
    double barHeight,
  ) {
    const pillW = 76.0;
    // 말풍선이 카드 밖으로 나가지 않게 양끝에서 잡아준다.
    final center = pitch * idx + pitch / 2;
    final left = (center - pillW / 2).clamp(0.0, w - pillW);
    return Positioned(
      left: left,
      bottom: barHeight + _pillGap,
      child: Container(
        width: pillW,
        height: _pillH,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 11,
            height: 14 / 11,
            color: SDSColor.snowliveWhite,
          ),
        ),
      ),
    );
  }
}

/// 분포 막대 바탕(목업 #2A2A2A)과 내 위치 색.
const Color _kBarBg = Color(0xFF2A2A2A);
const Color _kMineAvg = Color(0xFF693DED);
const Color _kMineMax = Color(0xFF3D83ED);

/// 합산 점수 레이더 — 5축(횟수·시간·거리·평균속도·최고속도)을 오각형으로.
///
/// 각 축의 100% 기준값은 전체 라이더 통계가 있어야 정해진다. 지금은 호출부에서
/// **더미 기준**으로 0~1을 만들어 넘긴다.
class DataLabRadarChart extends StatelessWidget {
  /// 12시부터 시계방향 5개 축의 0~1 값.
  final List<double> values;

  /// 축 이름(값과 같은 순서).
  final List<String> labels;

  /// 오각형 반지름 / 라벨 여백 / 라벨 글자. 좁은 카드(타블렛)에서는 줄여 쓴다.
  final double radius;
  final double labelPad;
  final double labelSize;

  const DataLabRadarChart({
    super.key,
    required this.values,
    required this.labels,
    this.radius = _radius,
    this.labelPad = _labelPad,
    this.labelSize = 12,
  });

  /// 기본값(PC) — 목업은 46이지만 카드가 넓어져 여백이 남아 조금 키웠다.
  static const double _radius = 56;
  static const double _labelPad = 42;

  @override
  Widget build(BuildContext context) {
    final size = (radius + labelPad) * 2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RadarPainter(values: values, radius: radius),
            ),
          ),
          for (var i = 0; i < labels.length; i++) _axisLabel(i, size),
        ],
      ),
    );
  }

  Widget _axisLabel(int i, double size) {
    final a = -math.pi / 2 + i * 2 * math.pi / labels.length;
    final c = size / 2;
    final cosA = math.cos(a);
    // 라벨은 격자선 바깥에 둔다. 좌·우 축은 각각 바깥쪽으로 붙여야
    // 긴 이름(평균속도·최고속도)이 선을 타고 들어오지 않는다.
    final x = c + cosA * (radius + 10);
    final y = c + math.sin(a) * (radius + 14);
    final toRight = cosA > 0.1;
    final toLeft = cosA < -0.1;
    final text = Text(
      labels[i],
      style: SDSTextStyle.regular.copyWith(
        fontSize: labelSize,
        height: 16 / labelSize,
        color: SDSColor.snowliveWhite.withOpacity(0.4),
      ),
    );
    if (toRight) {
      return Positioned(left: x + 6, top: y - 8, child: text);
    }
    if (toLeft) {
      return Positioned(right: size - x + 6, top: y - 8, child: text);
    }
    return Positioned(
      left: x - 40,
      top: y - 8,
      width: 80,
      child: Text(
        labels[i],
        textAlign: TextAlign.center,
        style: SDSTextStyle.regular.copyWith(
          fontSize: labelSize,
          height: 16 / labelSize,
          color: SDSColor.snowliveWhite.withOpacity(0.4),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<double> values;
  final double radius;

  _RadarPainter({required this.values, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = radius;
    final n = values.length;

    Offset pt(int i, double v) {
      final a = -math.pi / 2 + i * 2 * math.pi / n;
      return c + Offset(math.cos(a), math.sin(a)) * (r * v.clamp(0.06, 1.0));
    }

    // 배경 격자 — 바깥 오각형 + 중심에서 각 축으로 뻗는 선.
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      // 목업은 검정에 투명도를 준다(표 헤더와 같은 방식). 흰색으로 흐리면
      // 카드보다 밝아져서 선이 떠 보인다.
      ..color = SDSColor.snowliveBlack.withOpacity(0.2);
    final outer = Path();
    for (var i = 0; i < n; i++) {
      final p = pt(i, 1);
      if (i == 0) {
        outer.moveTo(p.dx, p.dy);
      } else {
        outer.lineTo(p.dx, p.dy);
      }
      canvas.drawLine(c, p, grid);
    }
    outer.close();
    canvas.drawPath(outer, grid);

    final path = Path();
    for (var i = 0; i < n; i++) {
      final p = pt(i, values[i]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    canvas.drawPath(path, Paint()..color = const Color(0xFF2F5387));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = SDSColor.snowliveBlue,
    );
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(
        pt(i, values[i]),
        1.5,
        Paint()..color = SDSColor.snowliveBlue,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.values != values || old.radius != radius;
}
