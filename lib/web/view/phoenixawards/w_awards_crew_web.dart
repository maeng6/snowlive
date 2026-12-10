import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 크루전 탭: 크루 카드(완주 진행 + 조건 + CTA) → 내 기여 → 크루원별 기여.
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
            const AwardsH2('아직 크루가 없어요'),
            const SizedBox(height: 6),
            Text(
              '크루에 가입하면 내 완주가\n크루 완주에도 함께 쌓여요.',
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

    final Widget cta;
    if (crew.entered) {
      cta = const AwardsButton(
        label: '크루 응모 완료 · 응모권 1장',
        kind: AwardsButtonKind.secondary,
        icon: Icons.check,
        block: true,
      );
    } else if (done && !detail.isLive) {
      cta = const AwardsButton(
          label: '응모 마감', kind: AwardsButtonKind.disabled, block: true);
    } else if (done && crew.isLeader) {
      cta = AwardsButton(
        label: '크루 응모하기',
        kind: AwardsButtonKind.primary,
        block: true,
        onTap: onApply,
      );
    } else if (done) {
      cta = const AwardsButton(
          label: '크루장이 응모할 수 있어요', kind: AwardsButtonKind.disabled, block: true);
    } else {
      cta = AwardsButton(
        label: '크루 완주 ${crew.remaining}회 더 필요해요',
        kind: AwardsButtonKind.disabled,
        block: true,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                crew.name,
                style: SDSTextStyle.bold.copyWith(fontSize: 16, height: 24 / 16, color: SDSColor.gray900),
              ),
              Text(
                '크루원 ${crew.memberCount}명 · ${crew.isLeader ? '내가 크루장' : '크루원'}',
                style: awardsTiny(),
              ),
              const SizedBox(height: 16),
              AwardsStat(label: '크루 완주', value: '$total', unit: '/ ${crew.goal}회'),
              const SizedBox(height: 10),
              AwardsProgressBar(value: total / crew.goal, height: 8),
              const SizedBox(height: 12),
              _Req(ok: people >= crew.minMembers, text: '참여 크루원 $people/${crew.minMembers}명'),
              const SizedBox(height: 6),
              _Req(ok: done, text: '크루 완주 ${crew.goal}회'),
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
                  const Expanded(child: AwardsH2('내 기여')),
                  Text('1인 최대 ${crew.perMember}회', style: awardsTiny()),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: AwardsProgressBar(value: mine / crew.perMember)),
                  const SizedBox(width: 10),
                  Text(
                    '$mine/${crew.perMember}회',
                    style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray900),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                mine >= crew.perMember
                    ? '내 기여는 최대예요. 이제 다른 크루원의 완주가 필요해요.'
                    : '내 완주는 개인 기록과 크루 기여에 함께 쌓여요. ${crew.perMember - mine}회 더 기여할 수 있어요.',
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
                  const Expanded(child: AwardsH2('크루원별 기여')),
                  Text('$people명 참여', style: awardsTiny()),
                ],
              ),
              const SizedBox(height: 4),
              _MemberList(members: membersSorted, perMember: crew.perMember),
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
          Icon(Icons.check, size: 16, color: ok ? SDSColor.gray900 : SDSColor.gray300),
          const SizedBox(width: 7),
          Text(
            text,
            style: SDSTextStyle.bold.copyWith(
              fontSize: 13,
              height: 16 / 13,
              color: ok ? SDSColor.gray900 : SDSColor.gray500,
            ),
          ),
        ],
      );
}

/// 크루원 줄 목록. 길면 상위 [_kFold]명만 보이고 '모두 보기'로 편다(나는 항상 맨 위).
class _MemberList extends StatefulWidget {
  final List<AwardsCrewMember> members;
  final int perMember;
  const _MemberList({required this.members, required this.perMember});

  static const int _kFold = 5;

  @override
  State<_MemberList> createState() => _MemberListState();
}

class _MemberListState extends State<_MemberList> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final all = widget.members;
    final folded = !_open && all.length > _MemberList._kFold + 1;
    final shown = folded ? all.take(_MemberList._kFold).toList() : all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < shown.length; i++)
          _MemberRow(
            member: shown[i],
            perMember: widget.perMember,
            isLast: i == shown.length - 1 && !folded,
          ),
        if (folded)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _open = true),
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 2),
                child: Text(
                  '크루원 ${all.length}명 모두 보기',
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.bold.copyWith(fontSize: 13, height: 16 / 13, color: SDSColor.gray600),
                ),
              ),
            ),
          ),
      ],
    );
  }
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(bottom: BorderSide(color: SDSColor.gray100)),
      ),
      child: Row(
        children: [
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
                          fontSize: 14,
                          height: 20 / 14,
                          color: member.isMe ? SDSColor.gray900 : SDSColor.gray700,
                        ),
                      ),
                    ),
                    if (member.isMe) ...[
                      const SizedBox(width: 5),
                      const AwardsBadge('나'),
                    ],
                    if (member.isLeader) ...[
                      const SizedBox(width: 5),
                      const AwardsBadge('크루장', subtle: true),
                    ],
                    if (full) ...[
                      const SizedBox(width: 5),
                      const AwardsBadge('MAX', subtle: true),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                AwardsProgressBar(value: v / perMember, height: 4),
              ],
            ),
          ),
          const SizedBox(width: 12),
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
