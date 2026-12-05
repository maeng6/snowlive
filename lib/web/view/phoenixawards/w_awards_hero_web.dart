import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:flutter/material.dart';

/// 히어로 경품 요약(두 칸). 회차별 상세 경품은 안내 탭의 표([AwardsRoundDetail.prizes]).
const List<({String eyebrow, String title, String sub})> kAwardsHeroPrizes = [
  (eyebrow: '개인 · 매달 5명', title: '휘닉스파크 숙박권', sub: '로얄 스위트 외'),
  (eyebrow: '크루 · 매달 1팀', title: '워크샵 지원', sub: '200만원 상당'),
];

/// 네이비 히어로: 시즌 라벨 → 제목 → 리드 → 회차 버튼 → 상태 띠 → 경품 두 칸.
class AwardsHeroWeb extends StatelessWidget {
  final SeasonAwardsHome home;
  final AwardsRoundDetail? detail;
  final String selectedRoundId;
  final ValueChanged<String> onRound;

  /// 테스트용 '오늘'. 비우면 [DateTime.now].
  final DateTime? now;

  const AwardsHeroWeb({
    super.key,
    required this.home,
    required this.detail,
    required this.selectedRoundId,
    required this.onRound,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = context.screenType == WebScreenType.mobile;
    final pad = isMobile ? 22.0 : 28.0;
    AwardsRound? selected;
    for (final r in home.rounds) {
      if (r.id == selectedRoundId) selected = r;
    }
    // 상태 띠는 '진행 중인 회차'(마지막 upcoming이 아닌 회차) 기준으로 그린다 —
    // 2월 회차를 눌러도 띠는 1월 회차 상태를 보여준다(목업과 동일).
    AwardsRound? active;
    for (final r in home.rounds) {
      if (r.phase != AwardsPhase.upcoming) active = r;
    }
    active ??= selected;

    return ClipRRect(
      borderRadius: BorderRadius.circular(kAwardsRadius),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(1, -1),
            end: Alignment(-0.6, 1),
            colors: [kAwardsNavy3, kAwardsNavy2, kAwardsNavy],
            stops: [0, 0.4, 1],
          ),
        ),
        child: Stack(
          children: [
            // 배경 장식 눈송이.
            const Positioned(
              right: -6, top: 18,
              child: Opacity(
                opacity: 0.28,
                child: AwardsFlakeIcon(AwardsFlakeKind.fern, size: 120, color: Color(0xFFBFD3FF)),
              ),
            ),
            const Positioned(
              left: 40, top: 10,
              child: Opacity(
                opacity: 0.18,
                child: AwardsFlakeIcon(AwardsFlakeKind.fern, size: 32, color: Color(0xFFBFD3FF)),
              ),
            ),
            const Positioned(
              right: 120, bottom: 40,
              child: Opacity(
                opacity: 0.16,
                child: AwardsFlakeIcon(AwardsFlakeKind.fern, size: 44, color: Color(0xFFBFD3FF)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad, pad - 4, pad, pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    home.seasonLabel,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 12,
                      letterSpacing: 2,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '시즌 어워즈',
                    style: SDSTextStyle.extraBold.copyWith(
                      fontSize: isMobile ? 32 : 36,
                      height: 1.12,
                      letterSpacing: -1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '순위가 아니라 수집으로 자격을 얻고,\n공개 추첨으로 수상자를 정해요.',
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 14.5,
                      height: 1.55,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      for (var i = 0; i < home.rounds.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _RoundButton(
                            round: home.rounds[i],
                            selected: home.rounds[i].id == selectedRoundId,
                            activePhase: active?.phase ?? AwardsPhase.live,
                            onTap: () => onRound(home.rounds[i].id),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (active != null)
                    _StatusStrip(round: active, detail: detail, now: now ?? DateTime.now()),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < kAwardsHeroPrizes.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _PrizeCard(kAwardsHeroPrizes[i])),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final AwardsRound round;
  final bool selected;
  final AwardsPhase activePhase;
  final VoidCallback onTap;
  const _RoundButton({
    required this.round,
    required this.selected,
    required this.activePhase,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final upcoming = round.phase == AwardsPhase.upcoming;
    // 추첨이 끝났으면 다음 회차는 '오픈 예정'이 아니라 '2/1 오픈'.
    final sub = upcoming
        ? (activePhase == AwardsPhase.drawn
            ? '${round.startDate.month}/${round.startDate.day} 오픈'
            : '${awardsPeriod(round)} · 오픈 예정')
        : awardsPeriod(round);
    final fg = selected ? SDSColor.gray900 : Colors.white;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                round.label,
                style: SDSTextStyle.extraBold.copyWith(fontSize: 15, height: 1.3, color: fg),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 11.5,
                  height: 1.3,
                  color: fg.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusStrip extends StatelessWidget {
  final AwardsRound round;
  final AwardsRoundDetail? detail;
  final DateTime now;
  const _StatusStrip({required this.round, required this.detail, required this.now});

  @override
  Widget build(BuildContext context) {
    final white = SDSTextStyle.regular.copyWith(fontSize: 13, height: 1.4, color: Colors.white);
    final boldWhite = SDSTextStyle.bold.copyWith(fontSize: 13, height: 1.4, color: Colors.white);
    final dim = SDSTextStyle.regular.copyWith(
      fontSize: 12,
      height: 1.4,
      color: Colors.white.withValues(alpha: 0.75),
    );
    final objection = detail?.objectionPeriodLabel ?? '';
    final draw = detail?.drawDateLabel ?? '';
    final nextStart = detail?.nextRoundStartLabel ?? '';

    final Widget text;
    Widget? trailing;
    final Color dotColor;
    switch (round.phase) {
      case AwardsPhase.live:
        dotColor = const Color(0xFF5BE3A6);
        text = Text.rich(TextSpan(children: [
          TextSpan(text: '${round.label} 수집 중', style: boldWhite),
          TextSpan(text: ' · ${awardsShortDate(round.endDate)} 자정 마감', style: white),
        ]));
        trailing = Text(
          'D-${awardsDaysLeft(round, now)}',
          style: SDSTextStyle.extraBold.copyWith(fontSize: 15, color: Colors.white),
        );
      case AwardsPhase.closed:
        dotColor = kAwardsGold;
        text = Text.rich(TextSpan(children: [
          TextSpan(text: '수집 마감 · 명단 공개\n', style: boldWhite),
          TextSpan(text: '$objection 이의 신청 · $draw 인스타 라이브 추첨', style: dim),
        ]));
      case AwardsPhase.drawn:
        dotColor = kAwardsGold;
        text = Text.rich(TextSpan(children: [
          TextSpan(text: '${round.label} 당첨자 발표\n', style: boldWhite),
          TextSpan(text: '다음 회차는 $nextStart부터 새로 시작', style: dim),
        ]));
      case AwardsPhase.upcoming:
        dotColor = Colors.white54;
        text = Text('${round.label}는 ${awardsShortDate(round.startDate)} 오픈', style: boldWhite);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: dotColor.withValues(alpha: 0.2), spreadRadius: 4)],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: text),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    );
  }
}

class _PrizeCard extends StatelessWidget {
  final ({String eyebrow, String title, String sub}) prize;
  const _PrizeCard(this.prize);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAwardsGold.withValues(alpha: 0.35)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kAwardsGold.withValues(alpha: 0.22), kAwardsGold.withValues(alpha: 0.06)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              prize.eyebrow,
              style: SDSTextStyle.regular.copyWith(
                fontSize: 11.5,
                height: 1.3,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              prize.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SDSTextStyle.extraBold.copyWith(fontSize: 15, height: 1.3, color: Colors.white),
            ),
            const SizedBox(height: 1),
            Text(
              prize.sub,
              style: SDSTextStyle.regular.copyWith(
                fontSize: 12,
                height: 1.3,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      );
}
