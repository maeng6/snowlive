import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:flutter/material.dart';

/// 시즌 어워즈 공용 토큰·위젯.
///
/// 목업(claude.ai 시즌 어워즈 목업)의 색을 웹 디자인 토큰에 맞춰 옮겼다 — 파랑은
/// 브랜드색([SDSColor.snowliveBlue]), 글자·선은 gray 스케일. 네이비·골드·초록은
/// 이 화면에만 있는 색이라 여기 상수로 둔다.
const Color kAwardsNavy = Color(0xFF0A1A3A);
const Color kAwardsNavy2 = Color(0xFF13285A);
const Color kAwardsNavy3 = Color(0xFF2A4C9A);
const Color kAwardsGold = Color(0xFFF2C14E);
const Color kAwardsGreen = Color(0xFF17A672);
const Color kAwardsGreenSoft = Color(0xFFE3F6EE);
const Color kAwardsGreenInk = Color(0xFF0B6B47);
const Color kAwardsOrange = Color(0xFFFF6B2C);
const Color kAwardsNoticeBg = Color(0xFFFFF8E6);
const Color kAwardsCellBg = Color(0xFFF3F5F9);
const Color kAwardsBlue = SDSColor.snowliveBlue;

const double kAwardsRadius = 18;

/// 세로(폰) 흐름의 화면이라 PC에서도 가운데 한 줄로 띄운다. 폰 400보다 넉넉하게 —
/// 슬로프 카드의 눈송이 5칸이 너무 커지지 않는 선.
const double kAwardsContentMaxWidth = 600;

/// 흰 카드(라운드 18 · 테두리 gray100 · 안쪽 18).
class AwardsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? borderColor;
  final Color color;

  const AwardsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderColor,
    this.color = SDSColor.snowliveWhite,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(kAwardsRadius),
        border: Border.all(
          width: borderColor == null ? 1 : 1.5,
          color: borderColor ?? SDSColor.gray100,
        ),
      ),
      child: child,
    );
  }
}

/// 섹션 제목(19 extraBold).
class AwardsH2 extends StatelessWidget {
  final String text;
  final double size;
  const AwardsH2(this.text, {super.key, this.size = 19});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: SDSTextStyle.extraBold.copyWith(
          fontSize: size,
          height: 1.3,
          color: SDSColor.gray900,
          letterSpacing: -0.3,
        ),
      );
}

TextStyle awardsMuted({double size = 13, Color color = SDSColor.gray700}) =>
    SDSTextStyle.regular.copyWith(fontSize: size, height: 1.55, color: color);

TextStyle awardsTiny({Color color = SDSColor.gray500}) =>
    SDSTextStyle.regular.copyWith(fontSize: 12, height: 1.45, color: color);

/// 작은 회색 칩(`완성 도감 2개` 등).
class AwardsChip extends StatelessWidget {
  final String text;
  const AwardsChip(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F3F7),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: SDSTextStyle.bold.copyWith(fontSize: 11.5, height: 1.2, color: SDSColor.gray700),
        ),
      );
}

/// 난이도 배지(초급 초록 / 중급 파랑 / 상급 검정).
class AwardsLevelBadge extends StatelessWidget {
  final AwardsSlopeLevel level;
  const AwardsLevelBadge(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (level) {
      AwardsSlopeLevel.beginner => (kAwardsGreenSoft, kAwardsGreenInk),
      AwardsSlopeLevel.intermediate => (SDSColor.blue50, SDSColor.blue800),
      AwardsSlopeLevel.advanced => (const Color(0xFF1A1F2B), SDSColor.snowliveWhite),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        level.label,
        style: SDSTextStyle.bold.copyWith(fontSize: 11, height: 1.2, color: fg),
      ),
    );
  }
}

/// 작은 검정 배지(크루장 / MAX / NEW).
class AwardsBadge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const AwardsBadge(
    this.text, {
    super.key,
    this.bg = SDSColor.gray900,
    this.fg = SDSColor.snowliveWhite,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
        child: Text(
          text,
          style: SDSTextStyle.extraBold.copyWith(fontSize: 10, height: 1.3, color: fg),
        ),
      );
}

/// 노란 안내 박스(⚠ / ⓘ + 문구).
class AwardsNotice extends StatelessWidget {
  final InlineSpan text;
  final IconData icon;
  const AwardsNotice({super.key, required this.text, this.icon = Icons.info_outline});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: kAwardsNoticeBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: SDSColor.gray900),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                text,
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 12.5,
                  height: 1.5,
                  color: SDSColor.gray900,
                ),
              ),
            ),
          ],
        ),
      );
}

enum AwardsButtonKind { primary, disabled, ok, ghost }

/// 알약 버튼(목업 `.btn`). [pulse]면 주변으로 파란 링이 퍼진다(응모 가능 강조).
class AwardsButton extends StatefulWidget {
  final String label;
  final AwardsButtonKind kind;
  final VoidCallback? onTap;
  final bool block;
  final bool pulse;
  final IconData? icon;
  final double height;

  const AwardsButton({
    super.key,
    required this.label,
    required this.kind,
    this.onTap,
    this.block = false,
    this.pulse = false,
    this.icon,
    this.height = 44,
  });

  @override
  State<AwardsButton> createState() => _AwardsButtonState();
}

class _AwardsButtonState extends State<AwardsButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _anim.repeat();
  }

  @override
  void didUpdateWidget(covariant AwardsButton old) {
    super.didUpdateWidget(old);
    if (widget.pulse && !_anim.isAnimating) _anim.repeat();
    if (!widget.pulse && _anim.isAnimating) _anim.stop();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (widget.kind) {
      AwardsButtonKind.primary => (kAwardsBlue, SDSColor.snowliveWhite),
      AwardsButtonKind.disabled => (const Color(0xFFEEF1F5), const Color(0xFF9AA3B2)),
      AwardsButtonKind.ok => (kAwardsGreenSoft, kAwardsGreenInk),
      AwardsButtonKind.ghost => (const Color(0xFFF1F3F7), SDSColor.gray900),
    };
    final enabled = widget.kind == AwardsButtonKind.primary ||
        widget.kind == AwardsButtonKind.ghost;

    Widget body = Container(
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: widget.kind == AwardsButtonKind.primary
            ? [
                BoxShadow(
                  color: kAwardsBlue.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: widget.block ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            Icon(widget.icon, size: 18, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            widget.label,
            style: SDSTextStyle.bold.copyWith(
              fontSize: widget.block ? 16 : 14.5,
              height: 1.2,
              color: fg,
            ),
          ),
        ],
      ),
    );

    if (widget.pulse) {
      body = AnimatedBuilder(
        animation: _anim,
        builder: (_, child) {
          final t = _anim.value;
          final spread = t < 0.7 ? 10 * (t / 0.7) : 10.0;
          final alpha = t < 0.7 ? 0.45 * (1 - t / 0.7) : 0.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: kAwardsBlue.withValues(alpha: alpha),
                  spreadRadius: spread,
                ),
              ],
            ),
            child: child,
          );
        },
        child: body,
      );
    }

    if (!enabled || widget.onTap == null) {
      return MouseRegion(
        cursor: enabled ? SystemMouseCursors.basic : SystemMouseCursors.forbidden,
        child: body,
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: body,
      ),
    );
  }
}

/// 응모권 1장(스텁 모양). 채워지면 파란 그라데이션 + 양옆 흰 홈 + 별.
class AwardsTicket extends StatelessWidget {
  final bool on;
  const AwardsTicket({super.key, required this.on});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 42,
      child: CustomPaint(
        painter: _TicketPainter(on: on),
        child: on
            ? const Center(
                child: AwardsFlakeIcon(AwardsFlakeKind.star, size: 16, color: Colors.white),
              )
            : null,
      ),
    );
  }
}

class _TicketPainter extends CustomPainter {
  final bool on;
  _TicketPainter({required this.on});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(7));
    if (!on) {
      // 점선 테두리.
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFC7CFDB);
      final path = Path()..addRRect(rr.deflate(0.75));
      _drawDashed(canvas, path, paint, 4, 3);
      return;
    }
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B76FF), Color(0xFF1E4FD6)],
        ).createShader(rect),
    );
    // 양옆 홈.
    final hole = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(0, size.height / 2), 4, hole);
    canvas.drawCircle(Offset(size.width, size.height / 2), 4, hole);
  }

  @override
  bool shouldRepaint(covariant _TicketPainter old) => old.on != on;
}

/// 응모권 4장 줄.
class AwardsTicketRow extends StatelessWidget {
  final int count;
  final int max;
  const AwardsTicketRow({super.key, required this.count, required this.max});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < max; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            AwardsTicket(on: i < count),
          ],
        ],
      );
}

/// 눈송이 아이콘 5종(목업 SVG를 캔버스로 옮김). [color]가 선/면 색.
class AwardsFlakeIcon extends StatelessWidget {
  final AwardsFlakeKind kind;
  final double size;
  final Color color;
  const AwardsFlakeIcon(this.kind, {super.key, required this.size, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _FlakePainter(kind, color)),
      );
}

class _FlakePainter extends CustomPainter {
  final AwardsFlakeKind kind;
  final Color color;
  _FlakePainter(this.kind, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // 48×48 뷰박스 기준으로 그리고 스케일.
    final s = size.width / 48;
    canvas.scale(s, s);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    const c = Offset(24, 24);

    void arms() {
      for (var i = 0; i < 3; i++) {
        final a = -math.pi / 2 + i * math.pi / 3;
        canvas.drawLine(
          c + Offset(math.cos(a), math.sin(a)) * 20,
          c - Offset(math.cos(a), math.sin(a)) * 20,
          stroke,
        );
      }
    }

    switch (kind) {
      case AwardsFlakeKind.needle:
        arms();
        // 세로 팔 끝의 작은 가지.
        for (final sign in [-1.0, 1.0]) {
          final tip = Offset(24, 24 + sign * 14);
          canvas.drawLine(tip, tip + Offset(-4, sign * -4), stroke);
          canvas.drawLine(tip, tip + Offset(4, sign * -4), stroke);
        }
      case AwardsFlakeKind.star:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 18.0 : 7.5;
          final a = -math.pi / 2 + i * math.pi / 5;
          final p = c + Offset(math.cos(a), math.sin(a)) * r;
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        path.close();
        canvas.drawPath(path, fill);
      case AwardsFlakeKind.hexPlate:
        Path hex(double r) {
          final path = Path();
          for (var i = 0; i < 6; i++) {
            final a = -math.pi / 2 + i * math.pi / 3;
            final p = c + Offset(math.cos(a), math.sin(a)) * r;
            if (i == 0) {
              path.moveTo(p.dx, p.dy);
            } else {
              path.lineTo(p.dx, p.dy);
            }
          }
          return path..close();
        }
        canvas.drawPath(hex(18), stroke);
        canvas.drawPath(hex(10), Paint()..color = color.withValues(alpha: 0.35));
      case AwardsFlakeKind.fern:
        arms();
        // 팔마다 양쪽 가지 하나씩.
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * math.pi / 3;
          final dir = Offset(math.cos(a), math.sin(a));
          final base = c + dir * 10;
          final side = Offset(-dir.dy, dir.dx);
          canvas.drawLine(base, base + dir * 5 + side * 6, stroke);
          canvas.drawLine(base, base + dir * 5 - side * 6, stroke);
        }
      case AwardsFlakeKind.graupel:
        canvas.drawCircle(c, 5, fill);
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * math.pi / 3;
          canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 15, 4, fill);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _FlakePainter old) => old.kind != kind || old.color != color;
}

/// 크루 눈사람(150×190). 눈송이가 쌓인 만큼 아래부터 차오르고, 다 차면 얼굴·모자·목도리.
class AwardsSnowman extends StatelessWidget {
  final double progress; // 0~1
  const AwardsSnowman({super.key, required this.progress});

  @override
  Widget build(BuildContext context) => Container(
        width: 150,
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const RadialGradient(
            center: Alignment(0, 1),
            radius: 1.0,
            colors: [Color(0xFFE3ECFB), Color(0xFFF5F8FD), Colors.white],
            stops: [0, 0.6, 1],
          ),
        ),
        child: CustomPaint(painter: _SnowmanPainter(progress.clamp(0, 1))),
      );
}

class _SnowmanPainter extends CustomPainter {
  final double p;
  _SnowmanPainter(this.p);

  static const _balls = [(Offset(75, 146), 34.0), (Offset(75, 92), 25.0), (Offset(75, 50), 19.0)];

  @override
  void paint(Canvas canvas, Size size) {
    final done = p >= 1;
    // 바닥 그림자.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(75, 181), width: 96, height: 10),
      Paint()..color = const Color(0xFFD0DCEF),
    );
    // 점선 윤곽.
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFB9C8E2);
    for (final (c, r) in _balls) {
      _drawDashed(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: r)), dash, 4, 5);
    }
    // 채움(세 원으로 클립).
    final clip = Path();
    for (final (c, r) in _balls) {
      clip.addOval(Rect.fromCircle(center: c, radius: r));
    }
    final h = 170 * p;
    canvas.save();
    canvas.clipPath(clip);
    final fillRect = Rect.fromLTWH(0, 180 - h, 150, h);
    canvas.drawRect(
      fillRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFAFC6EE)],
        ).createShader(fillRect),
    );
    if (!done && p > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 180 - h, 150, 3),
        Paint()..color = kAwardsBlue.withValues(alpha: 0.8),
      );
    }
    canvas.restore();
    if (p > 0) {
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFC5D3EC);
      for (final (c, r) in _balls) {
        canvas.drawCircle(c, r, outline);
      }
    }
    if (!done) return;

    final ink = Paint()..color = const Color(0xFF1A1F2B);
    // 눈.
    canvas.drawCircle(const Offset(68, 46), 2.6, ink);
    canvas.drawCircle(const Offset(82, 46), 2.6, ink);
    // 당근 코.
    canvas.drawPath(
      Path()
        ..moveTo(75, 52)
        ..lineTo(86, 55)
        ..lineTo(75, 57)
        ..close(),
      Paint()..color = const Color(0xFFFF8A3D),
    );
    // 모자.
    canvas.drawRect(const Rect.fromLTWH(58, 28, 34, 5), ink);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(63, 12, 24, 17), const Radius.circular(2)),
      ink,
    );
    canvas.drawRect(const Rect.fromLTWH(63, 24, 24, 4), Paint()..color = kAwardsBlue);
    // 목도리.
    canvas.drawPath(
      Path()
        ..moveTo(57, 64)
        ..quadraticBezierTo(75, 73, 93, 64)
        ..lineTo(91, 71)
        ..quadraticBezierTo(75, 77, 59, 71)
        ..close(),
      Paint()..color = kAwardsBlue,
    );
    canvas.drawPath(
      Path()
        ..moveTo(84, 66)
        ..lineTo(89, 80)
        ..lineTo(95, 78)
        ..lineTo(91, 65)
        ..close(),
      Paint()..color = const Color(0xFF1E4FD6),
    );
    // 단추.
    canvas.drawCircle(const Offset(75, 88), 2.4, ink);
    canvas.drawCircle(const Offset(75, 99), 2.4, ink);
    canvas.drawCircle(const Offset(75, 140), 2.6, ink);
    // 나뭇가지 팔.
    final arm = Paint()
      ..color = const Color(0xFF7A5638)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(51, 90), const Offset(29, 78), arm);
    canvas.drawLine(const Offset(99, 90), const Offset(121, 78), arm);
  }

  @override
  bool shouldRepaint(covariant _SnowmanPainter old) => old.p != p;
}

void _drawDashed(Canvas canvas, Path path, Paint paint, double dash, double gap) {
  for (final metric in path.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      final end = math.min(d + dash, metric.length);
      canvas.drawPath(metric.extractPath(d, end), paint);
      d += dash + gap;
    }
  }
}
