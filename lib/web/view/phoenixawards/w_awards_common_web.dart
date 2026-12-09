import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:flutter/material.dart';

/// 시즌 어워즈 공용 토큰·위젯.
///
/// 디자이너 손이 필요한 요소(그라데이션·커스텀 페인터·애니메이션·전용 색)는 두지 않고
/// 웹 공통 규칙을 그대로 따른다 — 테두리 카드 라운드 8(gray100), 채움 버튼
/// snowliveBlue·라운드 6·hover 검정 10%, 라인 버튼 gray200·hover gray50, 칩은
/// 알약(선택 검정), 지표는 [WebStatsBar], 제목 Bold 16(lh 24), 본문 Regular 14 gray600(lh 20).
const double kAwardsRadius = 8;

/// 세로(폰) 흐름의 화면이라 PC에서도 가운데 한 줄로 띄운다.
const double kAwardsContentMaxWidth = 600;

/// 흰 카드(라운드 8 · 테두리 gray100 · 안쪽 18).
class AwardsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const AwardsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(kAwardsRadius),
        border: Border.all(color: SDSColor.gray100),
      ),
      child: child,
    );
  }
}

/// 섹션 제목 — 웹 공통 Bold 16(lh 24).
class AwardsH2 extends StatelessWidget {
  final String text;
  final double size;
  const AwardsH2(this.text, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: SDSTextStyle.bold.copyWith(
          fontSize: size,
          height: 24 / 16,
          color: SDSColor.gray900,
        ),
      );
}

/// 본문 — Regular 14 gray600(lh 20), 팝업 본문과 같은 규격.
TextStyle awardsMuted({double size = 14, Color color = SDSColor.gray600}) =>
    SDSTextStyle.regular.copyWith(fontSize: size, height: 20 / 14, color: color);

/// 보조 글 — Regular 12 gray500(lh 16).
TextStyle awardsTiny({Color color = SDSColor.gray500}) =>
    SDSTextStyle.regular.copyWith(fontSize: 12, height: 16 / 12, color: color);

/// 작은 회색 칩(`5회 완주 슬로프 2개` 등).
class AwardsChip extends StatelessWidget {
  final String text;
  const AwardsChip(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: SDSColor.gray50,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          style: SDSTextStyle.bold.copyWith(fontSize: 12, height: 16 / 12, color: SDSColor.gray700),
        ),
      );
}

/// 난이도 — 글자만(초급 / 중급 / 상급).
class AwardsLevelBadge extends StatelessWidget {
  final AwardsSlopeLevel level;
  const AwardsLevelBadge(this.level, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        level.label,
        style: SDSTextStyle.regular.copyWith(fontSize: 12, height: 16 / 12, color: SDSColor.gray500),
      );
}

/// 작은 배지(크루장 / MAX / NEW / DEMO). 기본 검정, [subtle]이면 연회색.
class AwardsBadge extends StatelessWidget {
  final String text;
  final bool subtle;
  const AwardsBadge(this.text, {super.key, this.subtle = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: subtle ? SDSColor.gray100 : SDSColor.gray900,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 11,
            height: 14 / 11,
            color: subtle ? SDSColor.gray700 : SDSColor.snowliveWhite,
          ),
        ),
      );
}

/// 회색 안내 박스.
class AwardsNotice extends StatelessWidget {
  final InlineSpan text;
  const AwardsNotice({super.key, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: SDSColor.gray50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text.rich(
          text,
          style: SDSTextStyle.regular.copyWith(
            fontSize: 14,
            height: 20 / 14,
            color: SDSColor.gray900,
          ),
        ),
      );
}

enum AwardsButtonKind { primary, secondary, disabled }

/// 버튼 — 웹 공통 규격.
/// primary = 채움(snowliveBlue, hover 검정 10% 블렌드), secondary = 라인(gray200, hover gray50),
/// disabled = 채움 gray200 + 흰 글자(중고거래 판매하기와 동일). 리플·그림자·애니메이션 없음.
/// [block]이면 전체폭 · 높이 `webActionButtonHeight`(PC 44 / 그 외 48) · 라운드 6,
/// 아니면 높이 40 · 좌우 16 · 라운드 5(중고거래 헤더 버튼).
class AwardsButton extends StatelessWidget {
  final String label;
  final AwardsButtonKind kind;
  final VoidCallback? onTap;
  final bool block;
  final IconData? icon;

  const AwardsButton({
    super.key,
    required this.label,
    required this.kind,
    this.onTap,
    this.block = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final height = block ? webActionButtonHeight(context) : 40.0;
    final radius = BorderRadius.circular(block ? 6 : 5);
    final enabled = kind != AwardsButtonKind.disabled && onTap != null;
    final fg = kind == AwardsButtonKind.secondary ? SDSColor.gray900 : SDSColor.snowliveWhite;

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: SDSTextStyle.bold.copyWith(fontSize: block ? 15 : 14, color: fg),
        ),
      ],
    );

    final common = ButtonStyle(
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(0),
      animationDuration: Duration.zero,
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      minimumSize: WidgetStatePropertyAll(Size(block ? double.infinity : 0, height)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: radius)),
      // 비활성은 커서만 금지 표시(색은 아래서 정한다).
      mouseCursor: WidgetStatePropertyAll(
        enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      ),
    );

    final Widget button;
    if (kind == AwardsButtonKind.secondary) {
      button = OutlinedButton(
        onPressed: enabled ? onTap : null,
        style: common.copyWith(
          side: const WidgetStatePropertyAll(BorderSide(color: SDSColor.gray200)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.hovered) ? SDSColor.gray50 : SDSColor.snowliveWhite,
          ),
          foregroundColor: const WidgetStatePropertyAll(SDSColor.gray900),
        ),
        child: child,
      );
    } else {
      button = ElevatedButton(
        onPressed: enabled ? onTap : null,
        style: common.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((st) {
            if (!enabled) return SDSColor.gray200;
            return st.contains(WidgetState.hovered)
                ? Color.alphaBlend(Colors.black.withValues(alpha: 0.1), SDSColor.snowliveBlue)
                : SDSColor.snowliveBlue;
          }),
          foregroundColor: const WidgetStatePropertyAll(SDSColor.snowliveWhite),
        ),
        child: child,
      );
    }
    return SizedBox(height: height, width: block ? double.infinity : null, child: button);
  }
}

/// 점 [max]개 중 [count]개 채움(완주 n/5, 응모권 n/4).
class AwardsDots extends StatelessWidget {
  final int count;
  final int max;
  final double size;
  const AwardsDots({super.key, required this.count, required this.max, this.size = 8});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$max개 중 $count개',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < max; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: i < count ? SDSColor.gray900 : SDSColor.gray200,
                  shape: BoxShape.circle,
                ),
              ),
            ],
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
    return Semantics(
      label: '${(v * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Container(color: SDSColor.gray100),
              FractionallySizedBox(
                widthFactor: v,
                child: Container(color: SDSColor.gray900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 목록 안 작은 구분 라벨(`지금 응모 가능 2` 등). 수는 회색으로 뒤에 붙는다.
/// 스탬프식 구간 진행바 — [max]칸 중 [count]칸을 채운다(완주 n/5). 점보다 한눈에 비율이
/// 읽히고(세그먼트 진행바), 빈 칸이 "남은 일"로 보인다. 색은 상태에 따라 밖에서 준다.
class AwardsSegments extends StatelessWidget {
  final int count;
  final int max;
  final double width;
  final double height;
  final Color color;

  const AwardsSegments({
    super.key,
    required this.count,
    required this.max,
    this.width = 112,
    this.height = 6,
    this.color = SDSColor.gray900,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$max회 중 $count회',
        child: SizedBox(
          width: width,
          height: height,
          child: Row(
            // stretch가 없으면 Expanded 칸이 세로 0으로 그려져 바가 안 보인다.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < max; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i < count ? color : SDSColor.gray200,
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}

/// 큰 수 + 단위(`1 / 4장`). 요약 줄과 카드에서 같이 쓴다.
class AwardsStat extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final double size;
  const AwardsStat({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: awardsTiny()),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(children: [
              TextSpan(
                text: value,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: size,
                  height: 32 / 24,
                  color: SDSColor.gray900,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray500),
              ),
            ]),
          ),
        ],
      );
}
