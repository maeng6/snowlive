import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 크루전 탭: 크루 카드(눈사람 + 조건 + CTA) → 내가 보탠 눈송이 → 크루원 기여.
class AwardsCrewSection extends StatelessWidget {
  final AwardsRoundDetail detail;
  final List<AwardsCrewMember> membersSorted;
  final VoidCallback onApply;

  const AwardsCrewSection({
    super.key,
    required this.detail,
    required this.membersSorted,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final crew = detail.crew;
    if (crew == null) {
      return AwardsCard(
        padding: const EdgeInsets.all(30),
        child: Column(
          children: [
            const AwardsFlakeIcon(AwardsFlakeKind.fern, size: 48, color: Color(0xFFC9D6EE)),
            const SizedBox(height: 12),
            const AwardsH2('아직 크루가 없어요'),
            const SizedBox(height: 6),
            Text(
              '크루에 가입하면 완주로 얻는 눈송이가\n크루 눈사람에도 함께 쌓여요.',
              textAlign: TextAlign.center,
              style: awardsMuted(),
            ),
          ],
        ),
      );
    }

    final total = crew.total;
    final people = crew.participants;
    final done = crew.isComplete;
    final myCount = crew.me?.count ?? 0;
    final mine = myCount < crew.perMember ? myCount : crew.perMember;
    final isMobile = context.screenType == WebScreenType.mobile;

    final Widget cta;
    if (crew.entered) {
      cta = const AwardsButton(
        label: '크루 응모 완료 · 응모권 1장',
        kind: AwardsButtonKind.ok,
        icon: Icons.check,
        block: true,
        height: 52,
      );
    } else if (done && !detail.isLive) {
      cta = const AwardsButton(
          label: '응모 마감', kind: AwardsButtonKind.disabled, block: true, height: 52);
    } else if (done && crew.isLeader) {
      cta = AwardsButton(
        label: '눈사람 완성! 크루로 응모하기',
        kind: AwardsButtonKind.primary,
        block: true,
        height: 52,
        pulse: true,
        onTap: onApply,
      );
    } else if (done) {
      cta = const AwardsButton(
          label: '크루장이 응모할 수 있어요', kind: AwardsButtonKind.disabled, block: true, height: 52);
    } else {
      cta = AwardsButton(
        label: '눈송이 ${crew.remaining}개 더 모으면 응모 가능',
        kind: AwardsButtonKind.disabled,
        block: true,
        height: 52,
      );
    }

    final stats = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('크루 눈사람', style: awardsTiny()),
        Text.rich(TextSpan(children: [
          TextSpan(
            text: '$total',
            style: SDSTextStyle.extraBold.copyWith(
              fontSize: 36,
              height: 1.1,
              letterSpacing: -1,
              color: SDSColor.gray900,
            ),
          ),
          TextSpan(
            text: ' / ${crew.goal}',
            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray500),
          ),
        ])),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Stack(
              children: [
                Container(color: const Color(0xFFEDF0F5)),
                FractionallySizedBox(
                  widthFactor: (total / crew.goal).clamp(0, 1).toDouble(),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFF7FA6FF), kAwardsBlue]),
                      borderRadius: BorderRadius.all(Radius.circular(5)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Req(ok: people >= crew.minMembers, text: '참여 크루원 $people/${crew.minMembers}명'),
        const SizedBox(height: 6),
        _Req(ok: done, text: '눈송이 ${crew.goal}개'),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [kAwardsNavy, kAwardsNavy3],
                      ),
                    ),
                    child: Text(
                      crew.name.length > 2 ? crew.name.substring(0, 2) : crew.name,
                      style: SDSTextStyle.extraBold.copyWith(fontSize: 17, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          crew.name,
                          style: SDSTextStyle.extraBold.copyWith(
                            fontSize: 17,
                            height: 1.3,
                            color: SDSColor.gray900,
                          ),
                        ),
                        Text(
                          '크루원 ${crew.memberCount}명 · ${crew.isLeader ? '내가 크루장' : '크루원'}',
                          style: awardsTiny(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: AwardsSnowman(progress: total / crew.goal)),
                    const SizedBox(height: 16),
                    stats,
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AwardsSnowman(progress: total / crew.goal),
                    const SizedBox(width: 20),
                    Expanded(child: stats),
                  ],
                ),
              const SizedBox(height: 16),
              cta,
            ],
          ),
        ),
        const SizedBox(height: 12),
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Expanded(child: AwardsH2('내가 보탠 눈송이', size: 16)),
                  Text('1인 최대 ${crew.perMember}개', style: awardsTiny()),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < crew.perMember; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            color: i < mine ? null : kAwardsCellBg,
                            gradient: i < mine
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFFEAF1FF), Color(0xFFD5E3FF)],
                                  )
                                : null,
                          ),
                          child: LayoutBuilder(
                            builder: (_, c) => Center(
                              child: Opacity(
                                opacity: i < mine ? 1 : 0.15,
                                child: AwardsFlakeIcon(
                                  AwardsFlakeKind.fern,
                                  size: c.maxWidth * 0.6,
                                  color: SDSColor.gray900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                mine >= crew.perMember
                    ? '최대치를 채웠어요. 이제 다른 크루원의 참여가 필요해요.'
                    : '완주로 얻는 눈송이가 개인 도감과 크루 눈사람에 동시에 쌓여요. ${crew.perMember - mine}개 더 보탤 수 있어요.',
                style: awardsTiny(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Expanded(child: AwardsH2('크루원 기여', size: 16)),
                  Text('$people명 참여', style: awardsTiny()),
                ],
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < membersSorted.length; i++)
                _MemberRow(
                  member: membersSorted[i],
                  perMember: crew.perMember,
                  isLast: i == membersSorted.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Req extends StatelessWidget {
  final bool ok;
  final String text;
  const _Req({required this.ok, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: ok ? kAwardsGreen : const Color(0xFFE3E7EE),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 11, color: Colors.white),
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: SDSTextStyle.bold.copyWith(fontSize: 12.5, color: SDSColor.gray700),
          ),
        ],
      );
}

class _MemberRow extends StatelessWidget {
  final AwardsCrewMember member;
  final int perMember;
  final bool isLast;
  const _MemberRow({required this.member, required this.perMember, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final v = member.count < perMember ? member.count : perMember;
    final full = v >= perMember;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFF1F3F6))),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: member.isMe ? SDSColor.gray900 : const Color(0xFFE8EEF8),
              shape: BoxShape.circle,
            ),
            child: Text(
              member.nickname.isEmpty ? '' : member.nickname.substring(0, 1),
              style: SDSTextStyle.extraBold.copyWith(
                fontSize: 12,
                color: member.isMe ? Colors.white : SDSColor.gray700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.nickname,
                        overflow: TextOverflow.ellipsis,
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 13.5,
                          height: 1.3,
                          color: SDSColor.gray900,
                        ),
                      ),
                    ),
                    if (member.isLeader) ...[
                      const SizedBox(width: 5),
                      const AwardsBadge('크루장'),
                    ],
                    if (full) ...[
                      const SizedBox(width: 5),
                      const AwardsBadge('MAX', bg: Color(0xFFF1F3F7), fg: SDSColor.gray700),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 5,
                    child: Stack(
                      children: [
                        Container(color: const Color(0xFFEDF0F5)),
                        FractionallySizedBox(
                          widthFactor: v / perMember,
                          child: Container(color: full ? SDSColor.gray900 : kAwardsBlue),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text.rich(TextSpan(children: [
            TextSpan(
              text: '$v',
              style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray900),
            ),
            TextSpan(
              text: '/$perMember',
              style: SDSTextStyle.bold.copyWith(fontSize: 11, color: SDSColor.gray500),
            ),
          ])),
        ],
      ),
    );
  }
}
