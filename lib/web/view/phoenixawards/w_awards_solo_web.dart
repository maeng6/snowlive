import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 개인전 탭: 안내 → 휘닉스파크 슬로프 목록 카드 1장.
///
/// 시즌 어워즈는 휘닉스파크에서만 열리므로 스키장 선택이 없다. 슬로프 8개를 카드 하나 안에
/// 행으로 쌓고(듀오링고 퀘스트 카드처럼 "제목 + 진행 + 할 일 목록"), 묶음 머리띠로
/// `지금 응모 가능 → 완주 진행 중 → 응모 완료`를 가른다. 행마다 5칸 구간 진행바가 스탬프 카드
/// 역할을 하고, 응모 가능 행만 파란색이라 할 일이 바로 보인다.
class AwardsSoloSection extends StatelessWidget {
  final AwardsRoundDetail detail;
  final ValueChanged<AwardsSlope> onApply;

  const AwardsSoloSection({super.key, required this.detail, required this.onApply});

  @override
  Widget build(BuildContext context) {
    final t = detail.ticketCount;
    final waiting = detail.waitingCount;
    final need = AwardsFlakeKind.values.length;
    final bold = SDSTextStyle.bold.copyWith(color: SDSColor.gray900);

    Widget? tip;
    if (!detail.isLive) {
      tip = AwardsNotice(
        text: TextSpan(children: [
          TextSpan(text: '${detail.round.label} 집계와 응모가 끝났어요. 내 응모권 '),
          TextSpan(text: '$t장', style: bold),
          const TextSpan(text: '으로 추첨에 참여해요.'),
        ]),
      );
    } else if (detail.ticketsFull && waiting > 0) {
      tip = AwardsNotice(
        text: TextSpan(children: [
          TextSpan(text: '응모권 ${detail.maxTickets}장을 모두 썼어요. ', style: bold),
          TextSpan(text: '$need회 완주한 슬로프 $waiting개는 더 응모할 수 없어요.'),
        ]),
      );
    } else if (waiting > 0 && !detail.ticketsFull) {
      tip = AwardsNotice(
        text: TextSpan(children: [
          TextSpan(text: '$need회 완주한 슬로프 '),
          TextSpan(text: '$waiting개', style: bold),
          const TextSpan(text: '가 아직 응모 전이에요. '),
          TextSpan(text: '응모하기', style: bold),
          const TextSpan(text: '를 눌러야 추첨에 들어가요.'),
        ]),
      );
    }

    // 시즌 어워즈는 휘닉스파크 한 곳 — 서버가 준 첫 스키장(휘닉스파크)만 쓴다.
    final slopes = detail.resorts.isEmpty ? const <AwardsSlope>[] : detail.resorts.first.slopes;
    final groups = awardsSlopeGroups(slopes, isLive: detail.isLive);
    final actionable = awardsActionableCount(slopes, detail.isLive);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tip != null) ...[tip, const SizedBox(height: 16)],
        AwardsCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: AwardsH2('휘닉스파크 슬로프')),
                        if (actionable > 0)
                          Text(
                            '응모 가능 $actionable',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 13,
                              height: 16 / 13,
                              color: SDSColor.snowliveBlue,
                            ),
                          )
                        else
                          Text(
                            '슬로프 ${slopes.length}개',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 13,
                              height: 16 / 13,
                              color: SDSColor.gray500,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$need회 완주한 슬로프마다 응모권 1장, 최대 ${detail.maxTickets}장이에요.',
                      style: awardsTiny(),
                    ),
                  ],
                ),
              ),
              if (slopes.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                  child: Text(
                    '아직 집계 전이에요',
                    textAlign: TextAlign.center,
                    style: awardsMuted(),
                  ),
                )
              else
                for (final g in groups)
                  if (g.slopes.isNotEmpty) ...[
                    _GroupHeader(label: g.label, count: g.slopes.length),
                    for (var i = 0; i < g.slopes.length; i++) ...[
                      if (i > 0) const Divider(height: 1, thickness: 1, color: SDSColor.gray100),
                      AwardsSlopeCard(
                        slope: g.slopes[i],
                        isLive: detail.isLive,
                        ticketsFull: detail.ticketsFull,
                        maxTickets: detail.maxTickets,
                        onApply: () => onApply(g.slopes[i]),
                      ),
                    ],
                  ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 묶음 머리띠 — 카드 안에서 gray50 띠로 `지금 응모 가능 2`처럼 묶음을 가른다.
class _GroupHeader extends StatelessWidget {
  final String label;
  final int count;
  const _GroupHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) => Container(
        color: SDSColor.gray50,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: label),
            TextSpan(
              text: '  $count',
              style: SDSTextStyle.regular.copyWith(color: SDSColor.gray500),
            ),
          ]),
          style: SDSTextStyle.bold.copyWith(fontSize: 12, height: 16 / 12, color: SDSColor.gray600),
        ),
      );
}

/// 슬로프 목록을 '지금 응모 가능 → 완주 진행 중 → 응모 완료' 순으로 묶는다. 각 묶음 안에서는
/// 서버가 준 순서(슬로프 지도 순) 그대로. 회차가 끝났으면 미응모 완주도 '진행 중'이 아니라
/// 응모 가능 묶음에 두지 않고 진행 중에 둔다(버튼이 '응모 마감'이라 할 일이 없어서).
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
    (label: '완주 진행 중', slopes: going),
    (label: '응모 완료', slopes: done),
  ];
}

/// 스키장 칩에 붙일 '응모 가능' 수.
int awardsActionableCount(List<AwardsSlope> slopes, bool isLive) =>
    isLive ? slopes.where((s) => s.isComplete && !s.entered).length : 0;

/// 슬로프 행 1개: `이름 난이도 [NEW] ──── 상태/버튼` 위에 `5칸 구간바 + 안내 문구`.
///
/// 오른쪽 상태 우선순위: 응모 완료 > 응모 마감(완주했는데 회차 종료) > 응모권 소진 > 응모하기.
/// 미달이면 버튼 대신 `n/5`만 둔다 — 비활성 버튼이 줄줄이 보이면 소음만 된다.
class AwardsSlopeCard extends StatelessWidget {
  final AwardsSlope slope;
  final bool isLive;
  final bool ticketsFull;
  final int maxTickets;
  final VoidCallback onApply;

  const AwardsSlopeCard({
    super.key,
    required this.slope,
    required this.isLive,
    required this.ticketsFull,
    required this.maxTickets,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final n = slope.count;
    final done = slope.isComplete;
    final total = AwardsFlakeKind.values.length;
    final muted = SDSTextStyle.bold.copyWith(fontSize: 13, height: 16 / 13, color: SDSColor.gray500);

    final Widget trailing;
    final InlineSpan text;
    var bar = SDSColor.gray900;
    if (slope.entered) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check, size: 16, color: SDSColor.gray900),
          const SizedBox(width: 2),
          Text('응모 완료', style: muted.copyWith(color: SDSColor.gray900)),
        ],
      );
      text = const TextSpan(text: '응모권 1장으로 추첨에 참여해요');
    } else if (done && !isLive) {
      trailing = Text('응모 마감', style: muted);
      text = const TextSpan(text: '마감 전에 응모하지 않았어요');
    } else if (done && ticketsFull) {
      trailing = Text('응모권 소진', style: muted);
      text = TextSpan(text: '응모권은 1인 최대 $maxTickets장까지예요');
    } else if (done) {
      bar = SDSColor.snowliveBlue;
      trailing = AwardsButton(label: '응모하기', kind: AwardsButtonKind.primary, onTap: onApply);
      text = TextSpan(children: [
        TextSpan(
          text: '$total회 완주 · ',
          style: SDSTextStyle.bold.copyWith(color: SDSColor.gray900),
        ),
        const TextSpan(text: '지금 응모할 수 있어요'),
      ]);
    } else {
      trailing = Text.rich(
        TextSpan(children: [
          TextSpan(text: '$n', style: muted.copyWith(color: SDSColor.gray900)),
          TextSpan(text: '/$total'),
        ]),
        style: muted,
      );
      text = TextSpan(text: '${total - n}번 더 완주하면 응모할 수 있어요');
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        slope.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 15,
                          height: 20 / 15,
                          color: SDSColor.gray900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AwardsLevelBadge(slope.level),
                    if (slope.latestIsNew && !done) ...[
                      const SizedBox(width: 6),
                      const AwardsBadge('NEW', subtle: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              trailing,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              AwardsSegments(count: n, max: total, color: bar),
              const SizedBox(width: 10),
              Expanded(child: Text.rich(text, style: awardsTiny(), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ],
      ),
    );
  }
}
