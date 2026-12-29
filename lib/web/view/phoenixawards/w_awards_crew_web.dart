import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 크루전 탭: 크루 카드(완주 진행 + 조건 + CTA) → 내 기여 → 크루원별 기여.
/// PC는 크루 카드를 왼쪽, 나머지를 오른쪽에 두는 2열이다.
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
        padding: EdgeInsets.symmetric(horizontal: 30, vertical: context.isDesktop ? 60 : 30),
        child: Column(
          children: [
            const AwardsH2('아직 크루가 없어요'),
            const SizedBox(height: 6),
            Text(
              awardsKeepWords('크루에 가입하면 내 완주가${context.isDesktop ? ' ' : '\n'}크루 완주에도 함께 쌓여요.'),
              textAlign: TextAlign.center,
              style: awardsMuted(),
            ),
            const SizedBox(height: 20),
            // 라이브크루 홈의 '크루 없음' 버튼과 같은 짝 — 왼쪽 회색 가입, 오른쪽 파란 만들기.
            // 이 카드는 로그인한 사람에게만 보이므로 로그인 확인 없이 바로 보낸다.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: AwardsButton(
                      label: '크루 가입하기',
                      kind: AwardsButtonKind.secondary,
                      block: true,
                      onTap: () => Get.toNamed(WebRoutes.crewJoin),
                    ),
                  ),
                  Expanded(
                    child: AwardsButton(
                      label: '크루 만들기',
                      kind: AwardsButtonKind.primary,
                      block: true,
                      onTap: () => Get.toNamed(WebRoutes.crewCreate),
                    ),
                  ),
                ],
              ),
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
        icon: Icons.check_rounded,
        block: true,
      );
    } else if (!detail.showsProgress) {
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

    final crewCard = AwardsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AwardsH2(crew.name),
          Text(
            '크루원 ${crew.memberCount}명 · ${crew.isLeader ? '내가 크루장' : '크루원'}',
            style: awardsTiny(),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text('크루 완주', style: awardsMuted())),
              Text('$total', style: awardsBold(20, 26)),
              Text(' / ${crew.goal}회', style: awardsRegular(14, 23, color: SDSColor.gray500)),
            ],
          ),
          const SizedBox(height: 10),
          AwardsProgressBar(value: total / crew.goal, height: 8),
          const SizedBox(height: 12),
          _Req(ok: people >= crew.minMembers, text: '참여 크루원 $people/${crew.minMembers}명'),
          const SizedBox(height: 6),
          _Req(ok: done, text: '크루 완주 ${crew.goal}회'),
          const SizedBox(height: 30),
          cta,
        ],
      ),
    );

    final myCard = AwardsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          _Head(title: '내 기여', sub: '1인 최대 ${crew.perMember}회'),
          Row(
            children: [
              Expanded(child: AwardsProgressBar(value: mine / crew.perMember)),
              const SizedBox(width: 10),
              Text('$mine/${crew.perMember}회', style: awardsBold(13, 18)),
            ],
          ),
          Text(
            awardsKeepWords(!detail.showsProgress
                ? '이번 회차 기여 집계가 끝났어요.'
                : mine >= crew.perMember
                    ? '내 기여는 최대예요. 이제 다른 크루원의 완주가 필요해요.'
                    : '내 완주는 개인 기록과 크루 기여에 함께 쌓여요. ${crew.perMember - mine}회 더 기여할 수 있어요.'),
            style: awardsTiny(),
          ),
        ],
      ),
    );

    final membersCard = AwardsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Head(title: '크루원별 기여', sub: '$people명 참여'),
          const SizedBox(height: 4),
          _MemberList(members: membersSorted, perMember: crew.perMember),
        ],
      ),
    );

    if (!context.isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: kAwardsGap,
        children: [crewCard, myCard, membersCard],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kAwardsGap,
      children: [
        Expanded(child: crewCard),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: kAwardsGap,
            children: [myCard, membersCard],
          ),
        ),
      ],
    );
  }
}

/// 카드 머리 — 왼쪽 제목, 오른쪽 보조 글(아래 정렬).
class _Head extends StatelessWidget {
  final String title;
  final String sub;
  const _Head({required this.title, required this.sub});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: AwardsH2(title)),
          Text(sub, style: awardsTiny()),
        ],
      );
}

class _Req extends StatelessWidget {
  final bool ok;
  final String text;
  const _Req({required this.ok, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.check_rounded, size: 16, color: ok ? SDSColor.gray900 : SDSColor.gray300),
          const SizedBox(width: 7),
          Text(
            text,
            style: awardsBold(13, 16, color: ok ? SDSColor.snowliveBlack : SDSColor.gray500),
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
            isLast: i == shown.length - 1,
          ),
        if (folded)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            // 위 크루 카드의 비활성 버튼(회색 면)과 헷갈리지 않게 라인 버튼으로 둔다.
            child: AwardsButton(
              label: '크루원 ${all.length}명 모두 보기',
              kind: AwardsButtonKind.secondary,
              block: true,
              onTap: () => setState(() => _open = true),
            ),
          ),
      ],
    );
  }
}

/// 이름·배지 왼쪽, `10 /10` 오른쪽, 그 아래 진행바가 카드 폭을 꽉 채운다.
class _MemberRow extends StatelessWidget {
  final AwardsCrewMember member;
  final int perMember;
  final bool isLast;
  const _MemberRow({required this.member, required this.perMember, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final v = member.count < perMember ? member.count : perMember;
    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 4),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(bottom: BorderSide(color: SDSColor.gray100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  spacing: 5,
                  children: [
                    Flexible(
                      child: Text(
                        member.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: awardsBold(
                          14,
                          20,
                          color: member.isMe ? SDSColor.snowliveBlack : const Color(0xFF4D4D4D),
                        ),
                      ),
                    ),
                    if (member.isMe) const AwardsBadge('나', accent: true),
                    if (member.isLeader) const AwardsBadge('크루장'),
                    if (v >= perMember) const AwardsBadge('MAX'),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text('$v', style: awardsBold(13, 18)),
              const SizedBox(width: 5),
              Text('/$perMember', style: awardsBold(11, 18, color: SDSColor.gray500)),
            ],
          ),
          AwardsProgressBar(value: v / perMember, height: 4),
        ],
      ),
    );
  }
}
