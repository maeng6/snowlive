import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:flutter/material.dart';

/// 데이터랩 통계 카드의 차트들.
///
/// 막대는 **하루가 한 칸**이다. 기간을 길게 잡으면 칸이 늘어 가로로 스크롤되고,
/// 왼쪽이 과거 · 오른쪽이 최신이라 들어오면 맨 오른쪽(최신)부터 보인다.
/// 잘리는 쪽 끝에는 페이드를 깔아 "그쪽에 더 있다"를 알린다.

/// 막대 굵기와 **윗** 모서리 라운드. 가로 막대(슬로프별 TOP5)도 같은 값을
/// 써야 한 화면 안에서 굵기가 어긋나 보이지 않는다 — 그래서 공개한다.
const double kDataLabBarW = 8;
const double kDataLabBarRadius = 2;

/// 막대 한 칸의 폭과 칸 사이 간격(목업은 폭 3 · 피치 7).
/// 다크 배경에서 3은 가늘어 보여 8로 올렸다 — 간격은 그대로라 피치는 12.
/// 요일별·시간대별 차트도 이 폭을 쓴다([_paintThinBars]).
const double _kBarW = kDataLabBarW;
const double _kBarGap = 4;
const double _kBarMaxH = 53;

/// 막대 **윗** 모서리 라운드. 폭의 절반(=알약)이면 끝이 동그래 보여
/// 막대 느낌이 흐려진다 — 살짝만 깎는다. 아랫모서리는 각지게 둔다.
const double _kBarRadius = kDataLabBarRadius;

/// 값이 0인 날은 막대 대신 바닥에 깔리는 점(막대와 같은 폭).
const double _kDotSize = _kBarW;

/// 잘리는 끝을 덮는 페이드 폭.
const double _kFadeW = 26;

/// 막대 바닥 ↔ 축 라벨(월~일 · 0/6/12/18/24) 사이 간격과 라벨 글줄 높이.
/// 둘을 합친 만큼을 차트 아래에서 떼어 둔다.
const double _kAxisLabelGap = 8;
const double _kAxisLabelH = 16;
const double _kAxisLabelFont = 12;
const double _kAxisLabelOpacity = 0.5;

/// 시간대 막대(0~23시) 바닥 라벨 — 24칸이라 [_kAxisLabelFont]보다 한 단계 작다.
const double _kHourLabelFont = 10;

/// 레이더 꼭짓점 ↔ 축 이름 사이 간격. 글자가 12로 커져 예전(5/7/3)으로는
/// 선에 붙어 보인다.
const double _kRadarLabelGapX = 9;
const double _kRadarLabelGapY = 11;
const double _kRadarLabelSideGap = 5;

/// 대시보드 그래프·숫자 공통 애니메이션 길이와 곡선.
const Duration kDataLabAnimDuration = Duration(milliseconds: 800);
const Curve kDataLabAnimCurve = Curves.easeOutCubic;

/// 숫자 목록을 **지금 보이는 값에서 새 값으로** 이어서 움직여 [builder]에 넘긴다.
///
/// - 처음 붙을 때는 0에서 시작한다(로딩 끝나고 값이 들어오면 0 → 값).
/// - 값이 바뀌면(필터 변경) 0으로 떨어지지 않고 현재 위치에서 이어 간다.
/// - 0부터 다시 차게 하려면(보기 전환) [key]를 바꿔 새로 붙인다.
///
/// 길이가 달라지면 없는 쪽은 0으로 본다.
class DataLabTween extends StatefulWidget {
  final List<double> values;
  final Widget Function(BuildContext context, List<double> values) builder;

  const DataLabTween({super.key, required this.values, required this.builder});

  @override
  State<DataLabTween> createState() => _DataLabTweenState();
}

class _DataLabTweenState extends State<DataLabTween>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: kDataLabAnimDuration,
  );
  late List<double> _from;
  late List<double> _to;

  @override
  void initState() {
    super.initState();
    _to = List.of(widget.values);
    _from = List.filled(_to.length, 0);
    _c.forward();
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  List<double> _current() {
    final t = kDataLabAnimCurve.transform(_c.value);
    final n = math.max(_from.length, _to.length);
    return [
      for (var i = 0; i < n; i++)
        (i < _from.length ? _from[i] : 0.0) +
            ((i < _to.length ? _to[i] : 0.0) -
                    (i < _from.length ? _from[i] : 0.0)) *
                t,
    ];
  }

  @override
  void didUpdateWidget(covariant DataLabTween old) {
    super.didUpdateWidget(old);
    if (_same(widget.values, _to)) return;
    _from = _current();
    _to = List.of(widget.values);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    // 다 움직인 뒤에는 새 값 그대로 — 새 값이 더 짧을 때 남는 0 칸을 버린다.
    builder: (context, _) =>
        widget.builder(context, _c.isCompleted ? List.of(_to) : _current()),
  );
}

/// [values]를 최댓값 기준 비율(0~1)로 바꾼다 — 막대가 최댓값에 맞춰
/// 꽉 차 버리지 않고 비율 자체가 움직이게 하려고 쓴다.
List<double> dataLabRatios(List<double> values) {
  final m = values.fold<double>(0, (p, v) => v > p ? v : p);
  return [for (final v in values) m <= 0 ? 0.0 : v / m];
}

class DataLabBarChart extends StatefulWidget {
  /// 과거 → 최신 순서의 날짜별 값.
  final List<double> values;

  /// 막대 세로 그라데이션(위 → 아래).
  final List<Color> gradient;

  /// 범주형(요일·시간대 등) 차트 — 막대를 **전체 폭에 꽉 채워** 고르게 편다.
  /// 칸마다 같은 폭 슬롯을 주고 그 안에 두꺼운 막대를 가운데 둔다. 날짜축처럼
  /// 띄엄띄엄 얇은 막대가 아니라, 꽉 찬 막대 그래프로 보인다. 스크롤 없음.
  final bool fillWidth;

  /// fillWidth 범주형 차트에서 막대 밑에 x축 바닥선을 긋는다(시간대 막대와 톤 통일).
  final bool baseline;

  const DataLabBarChart({
    super.key,
    required this.values,
    required this.gradient,
    this.fillWidth = false,
    this.baseline = false,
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
    // 범주형(요일·시간대) — 전체 폭을 같은 폭 슬롯으로 나눠 두꺼운 막대를 꽉 채운다.
    if (widget.fillWidth) {
      return LayoutBuilder(
        builder: (context, c) {
          final n = widget.values.length;
          final slot = n > 0 ? c.maxWidth / n : c.maxWidth;
          // 슬롯이 넓으면 두껍게, 24칸처럼 좁으면 얇게 — 칸 사이가 붙지 않게 클램프.
          final bw = (slot * 0.5).clamp(3.0, 18.0);
          return SizedBox(
            height: _kBarMaxH,
            child: Container(
              // baseline이면 막대 밑에 x축 바닥선(시간대 막대 그래프와 톤 통일).
              decoration: widget.baseline
                  ? BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: DataLabStyle.chartLine,
                          width: 1,
                        ),
                      ),
                    )
                  : null,
              child: Row(
                children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      // 값이 0인 칸(그 요일·시간대에 안 탐)은 **아무것도 안 그린다** —
                      // 점을 찍으면 조금이라도 탄 것처럼 보인다.
                      child: widget.values[i] > 0
                          ? Align(
                              alignment: Alignment.bottomCenter,
                              child: _bar(widget.values[i], maxV, width: bw),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          );
        },
      );
    }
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
                // 넘치지 않으면(기간이 짧아 칸이 카드 안에 다 들어오면) **전체 폭에
                // 고르게 편다** — 그래야 첫 칸(가장 과거)이 왼쪽 날짜 라벨에, 마지막
                // 칸(최신)이 오른쪽 라벨에 맞는다. 예전엔 reverse로 오른쪽에 몰려
                // 왼쪽이 비어 "데이터가 없는 것처럼" 보였다.
                if (over <= 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < widget.values.length; i++)
                        _bar(widget.values[i], maxV),
                    ],
                  )
                else
                  // 넘칠 때(기간이 길 때)는 최신부터 보인 채로 왼쪽(과거)으로 밀어 본다.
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

  Widget _bar(double v, double maxV, {double width = _kBarW}) {
    if (v <= 0) {
      return Container(
        width: width,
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
      width: width,
      height: h,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: widget.gradient,
        ),
        // 얇은 막대가 둥글어 원처럼 보이지 않게 라운드를 줄인다.
        borderRadius: BorderRadius.circular(2),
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
      ..color = DataLabStyle.chartLine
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
          // 값이 0(해당 탭에서 안 쓰는 쪽)이면 -1 → 마커·말풍선 안 그린다.
          // (예: 평균 탭에서 myMax=0인데 0이 왼쪽 끝 칸으로 찍혀 '내 최고 속도'가
          //  엉뚱하게 뜨던 문제 방지.)
          final avgIdx = myAvg > 0 ? _indexOf(myAvg, n) : -1;
          final maxIdx = myMax > 0 ? _indexOf(myMax, n) : -1;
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
              // 값이 있는(>0) 쪽만 그린다.
              if (avgIdx >= 0)
                _pill(
                  '내 평균 속도',
                  avgIdx,
                  pitch,
                  _kMineAvg,
                  c.maxWidth,
                  barH(avgIdx),
                ),
              if (maxIdx >= 0)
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
    this.labelSize = 10,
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
    final x = c + cosA * (radius + _kRadarLabelGapX);
    final y = c + math.sin(a) * (radius + _kRadarLabelGapY);
    final toRight = cosA > 0.1;
    final toLeft = cosA < -0.1;
    final text = Text(
      labels[i],
      style: SDSTextStyle.regular.copyWith(
        fontSize: labelSize,
        height: 16 / labelSize,
        color: SDSColor.snowliveWhite.withOpacity(0.3),
      ),
    );
    if (toRight) {
      return Positioned(left: x + _kRadarLabelSideGap, top: y - 8, child: text);
    }
    if (toLeft) {
      return Positioned(
        right: size - x + _kRadarLabelSideGap,
        top: y - 8,
        child: text,
      );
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
          color: SDSColor.snowliveWhite.withOpacity(0.3),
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

    // 배경 격자 — 모양은 목업(197:59622 / Group 1096) 그대로, 색은 그래프
    // 공통 보조선이다.
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = DataLabStyle.chartLine;

    // 바깥 테두리 + **안쪽 링 하나**(목업은 바깥의 0.5 자리) + 중심에서
    // 각 축으로 뻗는 살.
    Path ringAt(double k) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = pt(i, k);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      return path..close();
    }

    // 육각형 안쪽 바탕 — 격자보다 먼저 깐다.
    canvas.drawPath(ringAt(1), Paint()..color = DataLabStyle.radarFill);
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, pt(i, 1), grid);
    }
    canvas.drawPath(ringAt(0.5), grid);
    canvas.drawPath(ringAt(1), grid);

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

    // 값 면 — 목업은 #3D83ED 50% 채움 + 같은 색 1px 테두리.
    canvas.drawPath(
      path,
      Paint()..color = SDSColor.snowliveBlue.withOpacity(0.5),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round
        ..color = SDSColor.snowliveBlue,
    );
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(
        pt(i, values[i]),
        2.5,
        Paint()..color = SDSColor.snowliveBlue,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.values != values || old.radius != radius;
}

/// 24시간 막대 분포 — 가로축이 0~24시, 각 시간대 막대 높이가 **그 시간대 라이딩
/// 시간**이다. "주로 몇 시에 타는지"를 가장 직관적으로 보여준다(시계형 대체).
/// 바닥에 0·6·12·18·24 시각 라벨을 달아 가로축을 읽게 한다. 디자인 톤 유지:
/// 카드 그라데이션(보라)으로 채우고, 축/라벨은 옅은 흰색.
class DataLabHourClock extends StatelessWidget {
  /// 00시~23시 24칸의 값(라이딩 시간 등). 길이 24 가정(부족하면 0 채움).
  final List<double> hours;

  /// 막대 세로 그라데이션(위 → 아래). 시간 카드 톤과 맞춘다.
  final List<Color> gradient;

  /// 막대 높이 기준값. 비워 두면 [hours]의 최댓값 — 애니메이션 중에는
  /// 비율(0~1)을 넘기고 1을 줘서 최댓값이 같이 움직이지 않게 한다.
  final double? max;

  const DataLabHourClock({
    super.key,
    required this.hours,
    this.gradient = const [Color(0xFF8B5CF6), Color(0xFF5736B7)],
    this.max,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _HourBarsPainter(hours: hours, gradient: gradient, max: max),
    );
  }
}

/// 목업(197:59509) 막대 스타일 — **얇은 알약 막대**, 축 바닥선 없음.
/// 요일별·시간대별이 같은 모양을 쓰도록 한곳에 모았다.
///
/// 칸 폭(slot)이 아무리 넓어도 막대는 굵어지지 않는다 — 목업이 절대 두께
/// ([_kBarW])로 잡혀 있고, 칸 수에 따라 굵기가 달라지면 두 카드가 서로
/// 달라 보인다.
void _paintThinBars(
  Canvas canvas, {
  required List<double> values,
  required double baseY,
  required double chartH,
  required double slot,
  required List<Color> gradient,
  double? max,
}) {
  final maxV = max ?? values.fold<double>(0, (p, v) => v > p ? v : p);
  // 막대 두께: 목업 절대값([_kBarW])을 상한으로 두되, 칸(slot)보다 두꺼우면
  // 서로 붙어버린다 → 칸 폭의 60%까지로 줄여 항상 사이 간격이 남게 한다.
  // 요일별(7칸)은 칸이 넓어 그대로 _kBarW, 시간대별(24칸)처럼 좁으면 얇아진다.
  final barW = math.min(_kBarW, slot * 0.6);
  for (var i = 0; i < values.length; i++) {
    final v = values[i];
    // 값이 0인 칸(그 요일·시간대에 안 탐)은 비워 둔다 —
    // 점을 찍으면 조금이라도 탄 것처럼 보인다.
    if (v <= 0 || maxV <= 0) continue;
    // ⚠️ clamp는 lowerLimit > upperLimit면 ArgumentError(lowerLimit)를 던진다.
    // 좁은 폭(≤385px)에서 카드 제목이 2줄로 줄바꿈되며 chartH가 _kDotSize(8)보다
    // 작아지면 clamp(8, <8)가 "Invalid argument: 8"로 터져 차트 paint가 실패하고
    // 그 여파로 대시보드 전체 레이아웃이 깨졌다 → 하한을 chartH로 눌러 역전 방지.
    final bh = (v / maxV * chartH)
        .clamp(math.min(_kDotSize, chartH), chartH)
        .toDouble();
    final cx = slot * i + slot / 2;
    final rect = Rect.fromLTWH(cx - barW / 2, baseY - bh, barW, bh);
    canvas.drawRRect(
      // 위만 둥글게 — 바닥은 축에 맞물려야 해서 각지게 둔다.
      RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(_kBarRadius),
        topRight: const Radius.circular(_kBarRadius),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradient,
        ).createShader(rect),
    );
  }
}

class _HourBarsPainter extends CustomPainter {
  final List<double> hours;
  final List<Color> gradient;
  final double? max;
  _HourBarsPainter({required this.hours, required this.gradient, this.max});

  @override
  void paint(Canvas canvas, Size size) {
    final vals = List<double>.generate(
      24,
      (i) => i < hours.length ? hours[i] : 0.0,
    );

    const labelH = _kAxisLabelGap + _kAxisLabelH; // 바닥 시각 라벨 영역.
    const topPad = 4.0;
    final baseY = size.height - labelH;
    final chartH = (baseY - topPad)
        .clamp(1.0, math.max(1.0, size.height))
        .toDouble();
    final slot = size.width / 24; // 한 시간 한 칸.

    _paintThinBars(
      canvas,
      values: vals,
      baseY: baseY,
      chartH: chartH,
      slot: slot,
      gradient: gradient,
      max: max,
    );

    // x축 바닥선 — 막대가 바닥에 걸리는 기준선을 가로로 긋는다.
    canvas.drawLine(
      Offset(0, baseY),
      Offset(size.width, baseY),
      Paint()
        ..color = DataLabStyle.chartLine
        ..strokeWidth = 1,
    );

    // 바닥 시각 라벨 — 0~23시를 각 칸 가운데에 찍는다. 24칸이라 축 라벨(12)
    // 보다 한 단계 작은 [_kHourLabelFont]를 쓰고, 칸이 두 자리 숫자보다 좁은
    // 폭(모바일 등)에서는 짝수 시만 찍어 글자가 겹치지 않게 한다. 양끝만 clamp.
    const labelFont = _kHourLabelFont;
    final widest = TextPainter(
      text: TextSpan(
        text: '23',
        style: SDSTextStyle.regular.copyWith(fontSize: labelFont),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final step = slot >= widest.width + 2 ? 1 : 2;
    for (var h = 0; h < 24; h += step) {
      final tp = TextPainter(
        text: TextSpan(
          text: '$h',
          style: SDSTextStyle.regular.copyWith(
            fontSize: labelFont,
            color: DataLabStyle.subTextColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // 막대는 칸 가운데에 선다 — 라벨도 칸 가운데에 맞춘다.
      var x = slot * h + slot / 2 - tp.width / 2;
      x = x.clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, baseY + _kAxisLabelGap));
    }
  }

  @override
  bool shouldRepaint(covariant _HourBarsPainter old) =>
      old.hours != hours || old.gradient != gradient || old.max != max;
}

/// 범주형(요일 등) 막대 분포 — 시간대 막대(DataLabHourClock)와 **같은 바닥 기준**
/// (라벨 영역 14px + x축 바닥선)으로 그려, 두 카드의 x축 위치가 정확히 맞는다.
/// 각 칸 가운데에 라벨(월~일)을 단다.
class DataLabCategoryBars extends StatelessWidget {
  final List<double> values;
  final List<String> labels; // 칸마다 하나(값 길이와 같다고 가정).
  final List<Color> gradient;

  const DataLabCategoryBars({
    super.key,
    required this.values,
    required this.labels,
    this.gradient = const [Color(0xFF3D83ED), Color(0xFF234B87)],
    this.max,
  });

  /// 막대 높이 기준값([DataLabHourClock.max]와 같은 쓰임).
  final double? max;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _CategoryBarsPainter(
        values: values,
        labels: labels,
        gradient: gradient,
        max: max,
      ),
    );
  }
}

class _CategoryBarsPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final List<Color> gradient;
  final double? max;
  _CategoryBarsPainter({
    required this.values,
    required this.labels,
    required this.gradient,
    this.max,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n == 0) return;

    const labelH = _kAxisLabelGap + _kAxisLabelH; // 시간대 막대와 동일.
    const topPad = 4.0;
    final baseY = size.height - labelH;
    final chartH = (baseY - topPad)
        .clamp(1.0, math.max(1.0, size.height))
        .toDouble();
    final slot = size.width / n;

    _paintThinBars(
      canvas,
      values: values,
      baseY: baseY,
      chartH: chartH,
      slot: slot,
      gradient: gradient,
      max: max,
    );

    // x축 바닥선 — 시간대 막대와 같은 선.
    canvas.drawLine(
      Offset(0, baseY),
      Offset(size.width, baseY),
      Paint()
        ..color = DataLabStyle.chartLine
        ..strokeWidth = 1,
    );

    for (var i = 0; i < n; i++) {
      final cx = slot * i + slot / 2;
      // 칸마다 라벨(가운데).
      if (i < labels.length) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: SDSTextStyle.regular.copyWith(
              fontSize: _kAxisLabelFont,
              color: SDSColor.snowliveWhite.withOpacity(_kAxisLabelOpacity),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, baseY + _kAxisLabelGap));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryBarsPainter old) =>
      old.values != values ||
      old.labels != labels ||
      old.gradient != gradient ||
      old.max != max;
}
