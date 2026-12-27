import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_skeleton_web.dart';
import 'package:com.snowlive/web/widget/w_skeleton_web.dart';
import 'package:flutter/material.dart';

/// 시즌 어워즈 공용 토큰·위젯.
///
/// 카드·칩·버튼 규격은 웹 공통을 따르고, 전용 그래픽(설원 배경 · 응모권 티켓 · 하늘색
/// 그라데이션)만 여기서 정의한다. 기준 화면은 피그마 61:1746.
const double kAwardsRadius = 8;

/// 버튼·번호·메달 그라데이션의 끝색(시작은 [SDSColor.snowliveBlue]).
const Color kAwardsButtonEnd = Color(0xFF2FA3E6);

/// 진행바 그라데이션의 끝색.
const Color kAwardsSky = Color(0xFF62CBF7);

/// 작은 글자용 파랑 — 흰 바탕에서 snowliveBlue보다 대비가 높다.
const Color kAwardsBlueText = Color(0xFF2B6FD6);

/// 옅은 하늘 면(참여 방법 카드 · 명단의 내 줄).
const Color kAwardsPale = Color(0xFFF2F6FD);

/// 경품 카드의 1등 칸과 당첨자 칸 배경 — 흰 카드 위에서 또렷하도록 [kAwardsPale]보다 진하다.
const Color kAwardsPrizeTile = Color(0xFFE7F3FF);

const LinearGradient kAwardsButtonGradient =
    LinearGradient(colors: [SDSColor.snowliveBlue, kAwardsButtonEnd]);

const LinearGradient kAwardsBarGradient =
    LinearGradient(colors: [SDSColor.snowliveBlue, kAwardsSky]);

/// 카드 사이 간격 — 모든 폭 공통.
const double kAwardsGap = 16;

/// 본문 탭(개인전 · 크루전 · 응모자 명단) 위 간격 — 위쪽 안내와 탭 내용을 나눈다.
const double kAwardsTabsGap = 30;

/// 카드 안쪽 좌우 여백 — PC 30 / 태블릿 24 / 모바일 20.
double awardsCardSide(BuildContext context) => switch (context.screenType) {
      WebScreenType.desktop => 30,
      WebScreenType.tablet => 24,
      WebScreenType.mobile => 20,
    };

/// 카드 안쪽 여백 — 상하는 PC·태블릿 24 / 모바일 20.
EdgeInsets awardsCardPadding(BuildContext context) => EdgeInsets.symmetric(
      horizontal: awardsCardSide(context),
      vertical: context.screenType == WebScreenType.mobile ? 20 : 24,
    );

/// 한글이 단어 중간에서 줄바꿈되지 않게 글자 사이를 붙인다(단어 결합 문자 U+2060).
/// 줄바꿈은 원래 있던 공백에서만 일어난다.
String awardsKeepWords(String text) => text.replaceAllMapped(
      RegExp(r'(\S)(?=\S)', unicode: true),
      (m) => '${m[1]}\u2060',
    );

/// 이름 뒤 주격 조사를 붙인다(`눈길크루가` · `주말스키단이`). 한글로 끝나지 않으면 `이(가)`.
String awardsSubject(String name) {
  final last = name.isEmpty ? 0 : name.runes.last;
  if (last < 0xAC00 || last > 0xD7A3) return '$name이(가)';
  return (last - 0xAC00) % 28 == 0 ? '$name가' : '$name이';
}

/// 흰 카드(라운드 8 · 테두리 gray100). [AwardsLoading] 아래에서는 높이를 유지한 채 자리표시를 보여준다.
class AwardsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;

  /// 불러오는 동안 내용 자리에 보일 모양.
  final Widget skeleton;

  const AwardsCard({
    super.key,
    required this.child,
    this.padding,
    this.skeleton = const AwardsSkeletonRows(),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? awardsCardPadding(context),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(kAwardsRadius),
        border: Border.all(color: SDSColor.gray100),
      ),
      child: AwardsLoading.of(context)
          ? AwardsSkeletonCover(skeleton: skeleton, child: child)
          : child,
    );
  }
}

/// 섹션 제목 — Bold 16(lh 24).
class AwardsH2 extends StatelessWidget {
  final String text;
  const AwardsH2(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(text, style: awardsBold(16, 24));
}

/// Bold 글자. 기본 검정.
TextStyle awardsBold(double size, double lineHeight, {Color color = SDSColor.snowliveBlack}) =>
    SDSTextStyle.bold.copyWith(fontSize: size, height: lineHeight / size, color: color);

/// Regular 글자. 기본 검정.
TextStyle awardsRegular(double size, double lineHeight, {Color color = SDSColor.snowliveBlack}) =>
    SDSTextStyle.regular.copyWith(fontSize: size, height: lineHeight / size, color: color);

/// 본문 — Regular 14 gray600(lh 20).
TextStyle awardsMuted() => awardsRegular(14, 20, color: SDSColor.gray600);

/// 보조 글 — Regular 12 gray500(lh 16).
TextStyle awardsTiny({Color color = SDSColor.gray500}) => awardsRegular(12, 16, color: color);

/// 작은 배지. 기본은 연회색(난이도·크루장·MAX), [accent]면 파랑(나·NEW).
class AwardsBadge extends StatelessWidget {
  final String text;
  final bool accent;
  const AwardsBadge(this.text, {super.key, this.accent = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: accent ? kAwardsBlueText.withValues(alpha: 0.1) : SDSColor.gray50,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          style: awardsBold(10, 14, color: accent ? kAwardsBlueText : SDSColor.gray600),
        ),
      );
}

/// 회색 안내 박스.
class AwardsNotice extends StatelessWidget {
  final InlineSpan text;
  const AwardsNotice({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final content = Text.rich(text, style: awardsRegular(14, 20));
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: awardsCardSide(context), vertical: 12),
      decoration: BoxDecoration(
        color: SDSColor.gray50,
        borderRadius: BorderRadius.circular(kAwardsRadius),
      ),
      child: AwardsLoading.of(context)
          ? AwardsSkeletonCover(
              skeleton: const Align(
                alignment: Alignment.centerLeft,
                child: SkeletonLine(width: 220, height: 14),
              ),
              child: content,
            )
          : content,
    );
  }
}

/// 칩 줄(회차 · 본문 탭 · 명단 개인/크루). 선택은 검정 채움, 나머지는 흰 바탕 + 선.
class AwardsChips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  /// 선택 안 된 글자색.
  final Color inactiveColor;
  final AwardsChipSize size;

  const AwardsChips({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    required this.size,
    this.inactiveColor = const Color(0xFF465268),
  });

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (final v in values) _chip(v)],
      );

  Widget _chip(T v) {
    final on = v == selected;
    return Semantics(
      button: true,
      selected: on,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelected(v),
          child: Container(
            height: size.height,
            padding: EdgeInsets.symmetric(horizontal: size.side),
            decoration: BoxDecoration(
              color: on ? SDSColor.snowliveBlack : SDSColor.snowliveWhite,
              borderRadius: BorderRadius.circular(size.height / 2),
              border: Border.all(color: on ? SDSColor.snowliveBlack : const Color(0xFFD6DEE9)),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                labelOf(v),
                style: awardsBold(
                  size.font,
                  size.font * 1.2,
                  color: on ? SDSColor.snowliveWhite : inactiveColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum AwardsChipSize {
  /// PC·태블릿의 회차와 본문 탭.
  large(15, 38, 16),

  /// 모바일 본문 탭.
  medium(14, 36, 14),

  /// 모바일 회차, 명단 안 개인/크루.
  small(13, 34, 14);

  final double font;
  final double height;
  final double side;
  const AwardsChipSize(this.font, this.height, this.side);
}

enum AwardsButtonKind { primary, secondary, disabled }

/// 버튼. primary = 하늘색 그라데이션(hover 검정 10%), secondary = 라인(gray200, hover gray50),
/// disabled = gray50 면 + gray500 글자.
/// 높이는 `webActionButtonHeight`(PC 44 / 그 외 48), [small]이면 32(목록 줄 안 버튼).
class AwardsButton extends StatelessWidget {
  final String label;
  final AwardsButtonKind kind;
  final VoidCallback? onTap;

  /// 부모 폭을 꽉 채울지.
  final bool block;
  final bool small;
  final IconData? icon;

  const AwardsButton({
    super.key,
    required this.label,
    required this.kind,
    this.onTap,
    this.block = false,
    this.small = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final height = small ? 32.0 : webActionButtonHeight(context);
    final radius = BorderRadius.circular(6);
    final enabled = kind != AwardsButtonKind.disabled && onTap != null;
    final fg = switch (kind) {
      AwardsButtonKind.primary => SDSColor.snowliveWhite,
      AwardsButtonKind.secondary => SDSColor.snowliveBlack,
      AwardsButtonKind.disabled => SDSColor.gray500,
    };

    final button = TextButton(
      onPressed: enabled ? onTap : null,
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        animationDuration: Duration.zero,
        visualDensity: VisualDensity.standard,
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: small ? 16 : 24)),
        minimumSize: WidgetStatePropertyAll(Size(block ? double.infinity : 0, height)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: radius)),
        side: kind == AwardsButtonKind.secondary
            ? const WidgetStatePropertyAll(BorderSide(color: SDSColor.gray200))
            : null,
        backgroundColor: WidgetStateProperty.resolveWith((st) {
          final hovered = st.contains(WidgetState.hovered);
          return switch (kind) {
            AwardsButtonKind.primary =>
              hovered ? Colors.black.withValues(alpha: 0.1) : Colors.transparent,
            AwardsButtonKind.secondary => hovered ? SDSColor.gray50 : SDSColor.snowliveWhite,
            AwardsButtonKind.disabled => SDSColor.gray50,
          };
        }),
        mouseCursor: WidgetStatePropertyAll(
          enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small ? awardsBold(13, 16, color: fg) : awardsBold(15, 20, color: fg),
            ),
          ),
        ],
      ),
    );
    return Container(
      height: height,
      width: block ? double.infinity : null,
      decoration: kind == AwardsButtonKind.primary
          ? BoxDecoration(gradient: kAwardsButtonGradient, borderRadius: radius)
          : null,
      child: button,
    );
  }
}

/// 점 [max]개 중 [count]개 채움(명단의 응모권 n/4).
class AwardsDots extends StatelessWidget {
  final int count;
  final int max;
  final Color emptyColor;
  const AwardsDots({
    super.key,
    required this.count,
    required this.max,
    this.emptyColor = const Color(0xFFDFDFDF),
  });

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$max개 중 $count개',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            for (var i = 0; i < max; i++)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i < count ? SDSColor.snowliveBlue : emptyColor,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      );
}

/// 진행바(0~1).
class AwardsProgressBar extends StatelessWidget {
  final double value;
  final double height;
  const AwardsProgressBar({super.key, required this.value, this.height = 6});

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 1).toDouble();
    final radius = BorderRadius.circular(height / 2);
    return Semantics(
      label: '${(v * 100).round()}%',
      child: Container(
        height: height,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: SDSColor.gray100, borderRadius: radius),
        child: FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: kAwardsBarGradient, borderRadius: radius),
          ),
        ),
      ),
    );
  }
}

/// 스탬프식 구간 진행바 — [max]칸 중 [count]칸을 채운다(완주 n/5).
class AwardsSegments extends StatelessWidget {
  final int count;
  final int max;

  const AwardsSegments({super.key, required this.count, required this.max});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$max회 중 $count회',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            for (var i = 0; i < max; i++)
              Container(
                width: 16,
                height: 4,
                decoration: BoxDecoration(
                  color: i < count ? SDSColor.snowliveBlue : SDSColor.gray100,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      );
}

/// 응모권 한 장(68×44 비율). 채워지면 유화 티켓 그림, 비면 점선 테두리만.
class AwardsTicket extends StatelessWidget {
  final bool filled;
  final double width;
  const AwardsTicket({super.key, required this.filled, this.width = 68});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 44 / 68,
        child: filled
            ? Image.asset(
                'assets/imgs/awards/awards_ticket.webp',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
              )
            : const CustomPaint(painter: _EmptyTicketPainter()),
      );
}

class _EmptyTicketPainter extends CustomPainter {
  const _EmptyTicketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 68×44 기준 좌표 — 모서리 3.5, 절취부 홈(중심 x 48, 반지름 3.7)이 위아래에 있다.
    canvas.scale(size.width / 68, size.height / 44);
    canvas.translate(0.5, 0.5);
    const r = Radius.circular(3.5);
    const notch = Radius.circular(3.7);
    final path = Path()
      ..moveTo(3.5, 0)
      ..lineTo(43.8, 0)
      ..arcToPoint(const Offset(51.2, 0), radius: notch, clockwise: false)
      ..lineTo(63.5, 0)
      ..arcToPoint(const Offset(67, 3.5), radius: r)
      ..lineTo(67, 39.5)
      ..arcToPoint(const Offset(63.5, 43), radius: r)
      ..lineTo(51.2, 43)
      ..arcToPoint(const Offset(43.8, 43), radius: notch, clockwise: false)
      ..lineTo(3.5, 43)
      ..arcToPoint(const Offset(0, 39.5), radius: r)
      ..lineTo(0, 3.5)
      ..arcToPoint(const Offset(3.5, 0), radius: r)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF4F7FB));
    final line = Paint()
      ..color = const Color(0xFFD9E0E9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), line);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EmptyTicketPainter oldDelegate) => false;
}
