import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 개인전 탭: 안내 → 내 응모권 카드 → 슬로프 도감(스키장 칩 + 슬로프 카드).
class AwardsSoloSection extends StatelessWidget {
  final AwardsRoundDetail detail;
  final int resortIndex;
  final ValueChanged<int> onResort;
  final ValueChanged<AwardsSlope> onApply;

  const AwardsSoloSection({
    super.key,
    required this.detail,
    required this.resortIndex,
    required this.onResort,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final t = detail.ticketCount;
    final waiting = detail.waitingCount;
    final bold = SDSTextStyle.bold.copyWith(fontSize: 12.5, color: SDSColor.gray900);

    Widget? tip;
    if (!detail.isLive) {
      tip = AwardsNotice(
        text: TextSpan(children: [
          TextSpan(text: '${detail.round.label} 수집과 응모가 마감됐어요. 내 응모권 '),
          TextSpan(text: '$t장', style: bold),
          const TextSpan(text: '으로 추첨에 참여해요.'),
        ]),
      );
    } else if (waiting > 0 && !detail.ticketsFull) {
      tip = AwardsNotice(
        icon: Icons.warning_amber_rounded,
        text: TextSpan(children: [
          const TextSpan(text: '완성한 도감 '),
          TextSpan(text: '$waiting개', style: bold),
          const TextSpan(text: '가 아직 응모 전이에요. '),
          TextSpan(text: '응모하기', style: bold),
          const TextSpan(text: '를 눌러야 추첨에 들어가요.'),
        ]),
      );
    }

    final resorts = detail.resorts;
    final resort = resortIndex < resorts.length ? resorts[resortIndex] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tip != null) ...[tip, const SizedBox(height: 12)],
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('내 응모권', style: awardsTiny()),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: '$t',
                              style: SDSTextStyle.extraBold.copyWith(
                                fontSize: 30,
                                height: 1.2,
                                letterSpacing: -1,
                                color: SDSColor.gray900,
                              ),
                            ),
                            TextSpan(
                              text: ' / ${detail.maxTickets}장',
                              style: SDSTextStyle.bold.copyWith(
                                fontSize: 16,
                                color: SDSColor.gray500,
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                  AwardsTicketRow(count: t, max: detail.maxTickets),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AwardsChip('완성 도감 ${detail.completedCount}개'),
                  const AwardsChip('도감 1개 = 응모권 1장'),
                  const AwardsChip('난이도 무관'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const AwardsH2('슬로프 도감'),
        const SizedBox(height: 4),
        Text('슬로프마다 눈송이 5종. 완주할 때마다 아직 없는 눈송이가 1개씩 나와요.',
            style: awardsMuted()),
        const SizedBox(height: 12),
        _ResortChips(
          names: [for (final r in resorts) r.name],
          selected: resortIndex,
          onSelected: onResort,
        ),
        const SizedBox(height: 12),
        if (resort == null || resort.slopes.isEmpty)
          AwardsCard(
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                Text(
                  '${resort?.name ?? ''} 슬로프 목록 자리',
                  textAlign: TextAlign.center,
                  style: awardsMuted(),
                ),
                Text('목업에서는 휘닉스파크만 채워 두었어요',
                    textAlign: TextAlign.center, style: awardsTiny()),
              ],
            ),
          )
        else
          for (var i = 0; i < resort.slopes.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            AwardsSlopeCard(
              slope: resort.slopes[i],
              isLive: detail.isLive,
              ticketsFull: detail.ticketsFull,
              maxTickets: detail.maxTickets,
              onApply: () => onApply(resort.slopes[i]),
            ),
          ],
      ],
    );
  }
}

class _ResortChips extends StatelessWidget {
  final List<String> names;
  final int selected;
  final ValueChanged<int> onSelected;
  const _ResortChips({required this.names, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < names.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: i == selected ? SDSColor.gray900 : SDSColor.snowliveWhite,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: i == selected ? SDSColor.gray900 : SDSColor.gray200,
                    ),
                  ),
                  child: Text(
                    names[i],
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      color: i == selected ? SDSColor.snowliveWhite : SDSColor.gray700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 슬로프 도감 카드 1개: 이름·난이도·n/5 → 눈송이 5칸 → 상태 문구 + 버튼.
///
/// 버튼 상태(목업과 동일한 우선순위):
/// 응모 완료 > 응모 마감(완성했는데 회차 종료) > 응모권 소진 > 응모하기 > 비활성(미완성).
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

    final Widget button;
    final InlineSpan text;
    if (slope.entered) {
      button = const AwardsButton(label: '응모 완료', kind: AwardsButtonKind.ok, icon: Icons.check);
      text = const TextSpan(text: '응모권 1장이 추첨함에 들어갔어요');
    } else if (done && !isLive) {
      button = const AwardsButton(label: '응모 마감', kind: AwardsButtonKind.disabled);
      text = const TextSpan(text: '마감 전에 응모하지 않은 도감이에요');
    } else if (done && ticketsFull) {
      button = const AwardsButton(label: '응모권 소진', kind: AwardsButtonKind.disabled);
      text = TextSpan(text: '응모권은 1인 최대 $maxTickets장까지예요');
    } else if (done) {
      button = AwardsButton(
        label: '응모하기',
        kind: AwardsButtonKind.primary,
        pulse: true,
        onTap: onApply,
      );
      text = TextSpan(children: [
        TextSpan(
          text: '도감 완성! ',
          style: SDSTextStyle.bold.copyWith(color: SDSColor.gray900),
        ),
        const TextSpan(text: '지금 응모할 수 있어요'),
      ]);
    } else {
      button = const AwardsButton(label: '응모하기', kind: AwardsButtonKind.disabled);
      text = TextSpan(text: '${total - n}번 더 완주하면 도감 완성');
    }

    return AwardsCard(
      padding: const EdgeInsets.all(16),
      borderColor: done && !slope.entered ? kAwardsBlue : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                slope.name,
                style: SDSTextStyle.extraBold.copyWith(
                  fontSize: 16.5,
                  height: 1.3,
                  letterSpacing: -0.3,
                  color: SDSColor.gray900,
                ),
              ),
              const SizedBox(width: 8),
              AwardsLevelBadge(slope.level),
              const Spacer(),
              Text(
                '$n/$total',
                style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var k = 0; k < total; k++) ...[
                if (k > 0) const SizedBox(width: 6),
                Expanded(
                  child: _FlakeCell(
                    kind: AwardsFlakeKind.values[k],
                    got: k < n,
                    isNew: slope.latestIsNew && k == n - 1,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text.rich(text, style: awardsTiny())),
              const SizedBox(width: 10),
              button,
            ],
          ),
        ],
      ),
    );
  }
}

class _FlakeCell extends StatelessWidget {
  final AwardsFlakeKind kind;
  final bool got;
  final bool isNew;
  const _FlakeCell({required this.kind, required this.got, required this.isNew});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: got ? null : kAwardsCellBg,
                gradient: got
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFEAF1FF), Color(0xFFD5E3FF)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: LayoutBuilder(
                builder: (_, c) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Opacity(
                      opacity: got ? 1 : 0.18,
                      child: AwardsFlakeIcon(kind, size: c.maxWidth * 0.52, color: SDSColor.gray900),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      kind.label,
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 10.5,
                        height: 1.2,
                        color: got ? SDSColor.gray900 : SDSColor.gray500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isNew)
            const Positioned(
              top: -5,
              right: -3,
              child: AwardsBadge('NEW', bg: kAwardsOrange),
            ),
        ],
      ),
    );
  }
}
