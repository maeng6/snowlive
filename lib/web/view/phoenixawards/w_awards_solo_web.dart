import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_skeleton_web.dart';
import 'package:flutter/material.dart';

/// 개인전 탭: 휘닉스파크 슬로프 목록 카드 1장.
///
/// 시즌 어워즈는 휘닉스파크에서만 열리므로 스키장 선택이 없다. 슬로프를 카드 하나 안에
/// 행으로 쌓고, 묶음 머리띠로 `지금 응모 가능 → 완주 진행 중 → 응모 완료`를 가른다.
class AwardsSoloSection extends StatelessWidget {
  final AwardsRoundDetail detail;
  final ValueChanged<AwardsSlope> onApply;

  const AwardsSoloSection({super.key, required this.detail, required this.onApply});

  @override
  Widget build(BuildContext context) {
    // 시즌 어워즈는 휘닉스파크 한 곳 — 서버가 준 첫 스키장(휘닉스파크)만 쓴다.
    final slopes = detail.resorts.isEmpty ? const <AwardsSlope>[] : detail.resorts.first.slopes;
    // 아직 안 열린 회차도 '완주 진행 중'으로 보여준다(마감·추첨 끝난 회차만 '응모하지 않은 슬로프').
    final groups = awardsSlopeGroups(slopes, isLive: detail.showsProgress);

    if (slopes.isEmpty) {
      return AwardsCard(
        child: Text('아직 집계 전이에요', textAlign: TextAlign.center, style: awardsMuted()),
      );
    }
    return AwardsCard(
      padding: EdgeInsets.zero,
      skeleton: AwardsSkeletonRows(padding: awardsCardPadding(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in groups)
            if (g.slopes.isNotEmpty) ...[
              _GroupHeader(label: g.label, count: g.slopes.length),
              for (var i = 0; i < g.slopes.length; i++) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, color: SDSColor.gray100),
                AwardsSlopeCard(
                  slope: g.slopes[i],
                  isLive: detail.showsProgress,
                  isDrawn: detail.phase == AwardsPhase.drawn,
                  ticketsFull: detail.ticketsFull,
                  maxTickets: detail.maxTickets,
                  onApply: () => onApply(g.slopes[i]),
                ),
              ],
            ],
          Padding(
            padding: EdgeInsets.fromLTRB(
                awardsCardSide(context), 14, awardsCardSide(context), 16),
            child: Text(
              '※ 파크(휘)·파이프·크로스는 완주 집계에서 제외돼요.',
              style: awardsRegular(12, 18, color: SDSColor.gray500),
            ),
          ),
        ],
      ),
    );
  }
}

/// 묶음 머리띠 — 옅은 파랑 띠에 `지금 응모 가능 2`.
class _GroupHeader extends StatelessWidget {
  final String label;
  final int count;
  const _GroupHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) => Container(
        color: kAwardsBlueText.withValues(alpha: 0.06),
        padding: EdgeInsets.symmetric(horizontal: awardsCardSide(context), vertical: 10),
        child: Row(
          children: [
            Text(label, style: awardsBold(12, 16)),
            const SizedBox(width: 6),
            Text('$count', style: awardsBold(12, 16, color: kAwardsBlueText)),
          ],
        ),
      );
}

/// 슬로프 목록을 '지금 응모 가능 → 완주 진행 중 → 응모 완료' 순으로 묶는다. 각 묶음 안에서는
/// 서버가 준 순서(슬로프 지도 순) 그대로. 회차가 끝났으면 더 할 일이 없으므로 완주했든
/// 아니든 '응모하지 않은 슬로프' 한 묶음에 둔다.
List<({String label, List<AwardsSlope> slopes})> awardsSlopeGroups(
  List<AwardsSlope> slopes, {
  bool isLive = true,
}) {
  final ready = <AwardsSlope>[];
  final going = <AwardsSlope>[];
  final done = <AwardsSlope>[];
  for (final s in slopes) {
    if (s.entered) {
      done.add(s);
    } else if (s.isComplete && isLive) {
      ready.add(s);
    } else {
      going.add(s);
    }
  }
  return [
    (label: '지금 응모 가능', slopes: ready),
    (label: isLive ? '완주 진행 중' : '응모하지 않은 슬로프', slopes: going),
    (label: '응모 완료', slopes: done),
  ];
}

/// 지금 응모할 수 있는 슬로프 수.
int awardsActionableCount(List<AwardsSlope> slopes, bool isLive) =>
    isLive ? slopes.where((s) => s.isComplete && !s.entered).length : 0;

/// 슬로프 행 1개: `이름 난이도 [NEW] ──── 상태/버튼` 위에 `5칸 구간바 + 안내 문구`.
///
/// 오른쪽 상태 우선순위: 응모 완료 > 응모 마감(완주했는데 회차 종료) > 응모권 소진 > 응모하기.
/// 미달이면 버튼 대신 `n/5`만 둔다 — 비활성 버튼이 줄줄이 보이면 소음만 된다.
class AwardsSlopeCard extends StatelessWidget {
  final AwardsSlope slope;
  final bool isLive;

  /// 추첨까지 끝났는지(응모 완료 안내를 지난 일로 말한다).
  final bool isDrawn;
  final bool ticketsFull;
  final int maxTickets;
  final VoidCallback onApply;

  const AwardsSlopeCard({
    super.key,
    required this.slope,
    required this.isLive,
    this.isDrawn = false,
    required this.ticketsFull,
    required this.maxTickets,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final n = slope.count;
    final done = slope.isComplete;
    final total = AwardsFlakeKind.values.length;
    final muted = awardsBold(13, 16, color: SDSColor.gray500);

    final Widget trailing;
    final InlineSpan text;
    if (slope.entered) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 14, color: SDSColor.snowliveBlue),
          const SizedBox(width: 3),
          Text('응모 완료', style: awardsBold(13, 16, color: SDSColor.snowliveBlue)),
        ],
      );
      text = TextSpan(text: isDrawn ? '응모권 1장으로 추첨에 참여했어요' : '응모권 1장으로 추첨에 참여해요');
    } else if (done && !isLive) {
      trailing = Text('응모 마감', style: muted);
      text = const TextSpan(text: '마감 전에 응모하지 않았어요');
    } else if (done && ticketsFull) {
      trailing = Text('응모권 소진', style: muted);
      text = TextSpan(text: '응모권은 1인 최대 $maxTickets장까지예요');
    } else if (done) {
      trailing = AwardsButton(
        label: '응모하기',
        kind: AwardsButtonKind.primary,
        small: true,
        onTap: onApply,
      );
      text = TextSpan(children: [
        TextSpan(text: '$total회 완주', style: awardsBold(12, 16, color: kAwardsBlueText)),
        const TextSpan(text: ' · 지금 응모할 수 있어요'),
      ]);
    } else {
      trailing = Text('$n/$total', style: awardsBold(13, 16));
      text = TextSpan(text: isLive ? '${total - n}번 더 완주하면 응모할 수 있어요' : '응모가 끝났어요');
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: awardsCardSide(context), vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  spacing: 6,
                  children: [
                    Flexible(
                      child: Text(
                        slope.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: awardsBold(15, 20),
                      ),
                    ),
                    AwardsBadge(slope.level.label),
                    if (slope.latestIsNew && !slope.entered) const AwardsBadge('NEW', accent: true),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              trailing,
            ],
          ),
          Row(
            children: [
              AwardsSegments(count: n, max: total),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(text,
                    style: awardsTiny(), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
