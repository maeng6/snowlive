import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/home/w_home_sections_web.dart' show HomeFooterWeb;
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_crew_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_demo_controls_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_list_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_solo_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_empty_state_web.dart';
import 'package:com.snowlive/web/widget/w_skeleton_web.dart';
import 'package:com.snowlive/web/widget/w_web_page_header_web.dart';
import 'package:com.snowlive/web/widget/w_web_stats_bar_web.dart';
import 'package:com.snowlive/web/widget/w_web_sticky_footer_scroll_web.dart';
import 'package:com.snowlive/web/widget/w_web_text_tabs_web.dart';
import 'package:com.snowlive/web/widget/w_web_title_row_link_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 경품 패널 두 장(개인전·크루전)의 머리말. 등수별 목록은 서버가 주는
/// [AwardsRoundDetail.prizes]를 `scope`로 나눠 넣고, 비어 있으면 [fallback] 한 줄만 보인다.
const List<({String scope, String title, String sub, String fallback})> kAwardsPrizeScopes = [
  (scope: 'individual', title: '개인전', sub: '매달 5명 추첨', fallback: '휘닉스파크 숙박권 (로얄 스위트 외)'),
  (scope: 'crew', title: '크루전', sub: '매달 1팀 추첨', fallback: '워크샵 지원 (200만원 상당)'),
];

/// 시즌 어워즈(휘닉스파크) — `#/phoenixpark-awards`.
///
/// 헤더(공용 [WebPageHeader] + 회차 탭 + 상태 한 줄 + 경품) → 탭(개인전·크루전·응모자
/// 명단·안내) → 탭 내용 → 하단 고지. 세로(폰) 흐름의 화면이라 PC에서도
/// [kAwardsContentMaxWidth] 한 줄을 가운데 띄운다.
/// 진입점(웹 GNB '시즌어워즈')은 어드민 '상점·이벤트 > 시즌어워즈' 공개 범위 토글로 제어된다.
///
/// 데이터는 지금 목업([MockSeasonAwardsRepository]) — 서버가 붙으면 바인딩만 바꾼다.
/// 응답 모양·엔드포인트 제안은 `docs/season_awards_web.md`.
class PhoenixAwardsViewWeb extends StatefulWidget {
  const PhoenixAwardsViewWeb({super.key});

  @override
  State<PhoenixAwardsViewWeb> createState() => _PhoenixAwardsViewWebState();
}

class _PhoenixAwardsViewWebState extends State<PhoenixAwardsViewWeb> {
  late final SeasonAwardsViewModelWeb vm = Get.find<SeasonAwardsViewModelWeb>();

  Future<void> _apply(AwardsRoundDetail detail, AwardsSlope? slope) async {
    if (!detail.isLive) {
      showWebToast(context, '응모 기간이 끝났어요');
      return;
    }
    await showAwardsApplySheet(context, vm: vm, detail: detail, slope: slope);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SDSColor.snowliveWhite,
      child: WebStickyFooterScroll(
        onRefresh: vm.load,
        padding: webHomePagePadding(context),
        content: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kAwardsContentMaxWidth),
            child: Obx(() {
              // ⚠️ 분기 전에 관찰값을 모두 읽어야 Obx 구독이 걸린다.
              final home = vm.home;
              final detail = vm.detail;
              final isLoading = vm.isLoading;
              final hasError = vm.hasError;
              final roundId = vm.roundId;
              final tab = vm.tab;
              final listTab = vm.listTab;
              final query = vm.query;
              final isUpcoming = vm.isUpcomingRound;
              final applicants = vm.visibleApplicants;
              final crewApplicants = vm.visibleCrewApplicants;
              final totalTickets = vm.totalTickets;
              final members = vm.crewMembersSorted;
              final applicantCount = vm.applicantCount;
              final hasDemo = vm.hasDemoControls;
              final demoPreset = vm.demoPreset;
              final demoLeader = vm.demoIsLeader;

              if (home == null) {
                if (hasError) return WebErrorState(onRetry: vm.load);
                return const _AwardsSkeleton();
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AwardsHeaderWeb(
                    home: home,
                    detail: detail,
                    selectedRoundId: roundId,
                    onRound: vm.selectRound,
                  ),
                  const SizedBox(height: 20),
                  if (!isUpcoming && detail != null) ...[
                    AwardsMySummary(detail: detail, onTab: vm.selectTab),
                    const SizedBox(height: 20),
                  ],
                  if (isUpcoming)
                    _UpcomingCard(detail: detail, onBack: () => vm.selectRound(home.currentRoundId))
                  else ...[
                    _AwardsTabs(
                      selected: tab,
                      applicantCount: applicantCount,
                      onSelected: vm.selectTab,
                    ),
                    const SizedBox(height: 18),
                    if (detail == null)
                      hasError
                          ? WebErrorState(onRetry: vm.load)
                          : const _AwardsSkeleton(header: false)
                    else
                      Opacity(
                        opacity: isLoading ? 0.6 : 1,
                        child: switch (tab) {
                          AwardsTab.solo => AwardsSoloSection(
                            detail: detail,
                            onApply: (s) => _apply(detail, s),
                          ),
                          AwardsTab.crew => AwardsCrewSection(
                            detail: detail,
                            membersSorted: members,
                            onApply: () => _apply(detail, null),
                          ),
                          AwardsTab.list => AwardsListSection(
                            detail: detail,
                            listTab: listTab,
                            query: query,
                            applicants: applicants,
                            crewApplicants: crewApplicants,
                            totalTickets: totalTickets,
                            onListTab: vm.selectListTab,
                            onQuery: vm.setQuery,
                          ),
                        },
                      ),
                  ],
                  const SizedBox(height: 24),
                  const _FootNotes(),
                  if (hasDemo) ...[
                    const SizedBox(height: 24),
                    AwardsDemoControls(
                      preset: demoPreset,
                      isLeader: demoLeader,
                      onPreset: vm.setDemoPreset,
                      onLeader: vm.setDemoLeader,
                    ),
                  ],
                ],
              );
            }),
          ),
        ),
        footer: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kWebDesktopListMaxWidth),
            child: Column(
              children: [
                SizedBox(height: webFooterTopGap(context)),
                const HomeFooterWeb(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 상단: 공용 페이지 헤더 → 회차 텍스트 탭 → 상태 한 줄 → 리드 → 경품 두 줄.
class AwardsHeaderWeb extends StatelessWidget {
  final SeasonAwardsHome home;
  final AwardsRoundDetail? detail;
  final String selectedRoundId;
  final ValueChanged<String> onRound;

  /// 테스트용 '오늘'. 비우면 [DateTime.now].
  final DateTime? now;

  const AwardsHeaderWeb({
    super.key,
    required this.home,
    required this.detail,
    required this.selectedRoundId,
    required this.onRound,
    this.now,
  });

  /// 상태 문구는 '진행 중인 회차'(마지막 upcoming이 아닌 회차) 기준 —
  /// 2월 회차를 눌러도 1월 회차 상태를 보여준다. 강조할 부분(D-day·발표)만 진하게.
  InlineSpan _status() {
    AwardsRound? active;
    for (final r in home.rounds) {
      if (r.phase != AwardsPhase.upcoming) active = r;
    }
    if (active == null) {
      for (final r in home.rounds) {
        if (r.id == selectedRoundId) active = r;
      }
    }
    if (active == null) return const TextSpan(text: '');
    final strong = SDSTextStyle.bold.copyWith(color: SDSColor.gray900);
    final objection = detail?.objectionPeriodLabel ?? '';
    final draw = detail?.drawDateLabel ?? '';
    final nextStart = detail?.nextRoundStartLabel ?? '';
    switch (active.phase) {
      case AwardsPhase.live:
        final d = awardsDaysLeft(active, now ?? DateTime.now());
        return TextSpan(
          children: [
            TextSpan(text: '${active.label} 진행 중 · ${awardsShortDate(active.endDate)} 자정 마감 · '),
            TextSpan(text: 'D-$d', style: strong),
            if (d <= 3) TextSpan(text: ' 마감 임박', style: strong),
          ],
        );
      case AwardsPhase.closed:
        return TextSpan(
          children: [
            TextSpan(text: '${active.label} 마감 · 명단 공개', style: strong),
            TextSpan(text: ' · $objection 이의 신청 · $draw 인스타 라이브 추첨'),
          ],
        );
      case AwardsPhase.drawn:
        return TextSpan(
          children: [
            TextSpan(text: '${active.label} 당첨자 발표', style: strong),
            TextSpan(text: ' · 다음 회차는 $nextStart부터'),
          ],
        );
      case AwardsPhase.upcoming:
        return TextSpan(text: '${active.label}는 ${awardsShortDate(active.startDate)} 오픈');
    }
  }

  @override
  Widget build(BuildContext context) {
    final labelOf = {for (final r in home.rounds) r.id: r.label};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WebPageHeader(title: '시즌 어워즈', onBack: Get.back, useHomeTitle: true),
        const SizedBox(height: 6),
        Text('휘닉스파크 슬로프를 완주한 횟수로 자격을 얻고, 공개 추첨으로 수상자를 정해요. 순위는 보지 않아요.', style: awardsMuted()),
        const SizedBox(height: 16),
        WebTextTabs<String>(
          values: [for (final r in home.rounds) r.id],
          selected: selectedRoundId,
          labelOf: (id) => labelOf[id] ?? id,
          onSelected: onRound,
          fontSize: 16,
          inactiveBold: true,
          inactiveColor: SDSColor.gray200,
          lineDivider: true,
          dividerGap: 10,
        ),
        const SizedBox(height: 8),
        Text.rich(
          _status(),
          style: SDSTextStyle.regular.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray600),
        ),
        const SizedBox(height: 14),
        _HowTo(need: AwardsFlakeKind.values.length, maxTickets: detail?.maxTickets ?? 4),
        const SizedBox(height: 10),
        _PrizeBlock(prizes: detail?.prizes ?? const []),
      ],
    );
  }
}

/// 참여 방법 3줄 — 안내 탭을 없애고 헤더로 올렸다. 모든 탭에서 보이므로 한 줄씩만.
class _HowTo extends StatelessWidget {
  final int need;
  final int maxTickets;
  const _HowTo({required this.need, required this.maxTickets});

  @override
  Widget build(BuildContext context) {
    final rows = [
      '라이브온을 켜고 휘닉스파크 슬로프를 끝까지 내려오면 완주 1회',
      '한 슬로프를 $need회 완주하면 응모권 1장, 1인 최대 $maxTickets장',
      '크루는 1인 최대 10회씩 기여해 100회를 채우면 크루 응모권 1장',
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: SDSColor.gray50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 18,
                    child: Text(
                      '${i + 1}',
                      style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      rows[i],
                      style: SDSTextStyle.regular.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 경품 — 개인전·크루전 패널을 나란히 두고 등수별 목록을 한 번에 보여준다(PC 2열, 모바일 1열).
/// 로열티 티어 카드 패턴: 패널 머리에 구분·추첨 인원, 그 아래 `등수 칩 + 경품` 행, 1등만 진하게.
class _PrizeBlock extends StatelessWidget {
  final List<AwardsPrize> prizes;
  const _PrizeBlock({required this.prizes});

  @override
  Widget build(BuildContext context) {
    final stacked = context.screenType == WebScreenType.mobile;
    final panels = [
      for (final sc in kAwardsPrizeScopes)
        _PrizePanel(
          title: sc.title,
          sub: sc.sub,
          rows: [
            for (final p in prizes.where((p) => p.scope == sc.scope))
              (rank: p.rankLabel.replaceFirst(RegExp(r'^(개인|크루)\s*'), ''), title: p.title),
            if (!prizes.any((p) => p.scope == sc.scope)) (rank: '', title: sc.fallback),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stacked)
          for (var i = 0; i < panels.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            panels[i],
          ]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < panels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: panels[i]),
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          '1~5등은 기록 순위가 아니라 추첨에서 뽑힌 순서예요. 두 회차를 합치면 개인 10명, 크루 2팀이 받아요.',
          style: awardsTiny(),
        ),
      ],
    );
  }
}

/// 경품 패널 한 장 — gray50 · 라운드 8. 행은 `등수 칩(흰 바탕) + 경품명`, 첫 행(1등)만 Bold.
class _PrizePanel extends StatelessWidget {
  final String title;
  final String sub;
  final List<({String rank, String title})> rows;
  const _PrizePanel({required this.title, required this.sub, required this.rows});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: SDSColor.gray50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  title,
                  style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(sub, style: awardsTiny()),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (rows[i].rank.isNotEmpty) ...[
                      Container(
                        constraints: const BoxConstraints(minWidth: 40),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: SDSColor.snowliveWhite,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: SDSColor.gray100),
                        ),
                        child: Text(
                          rows[i].rank,
                          textAlign: TextAlign.center,
                          style: SDSTextStyle.bold.copyWith(
                            fontSize: 12,
                            height: 16 / 12,
                            color: i == 0 ? SDSColor.gray900 : SDSColor.gray600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        rows[i].title,
                        style: (i == 0 ? SDSTextStyle.bold : SDSTextStyle.regular)
                            .copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}

/// 탭 위 지표 바([WebStatsBar], 랭킹·크루홈과 같은 규격): `내 응모권 n/4장 | 크루 완주 n/100회`.
/// 칸을 누르면 해당 탭으로, 오른쪽 링크는 지금 할 수 있는 일(응모)로 보낸다.
class AwardsMySummary extends StatelessWidget {
  final AwardsRoundDetail detail;
  final ValueChanged<AwardsTab> onTab;
  const AwardsMySummary({super.key, required this.detail, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final crew = detail.crew;
    final waiting = detail.waitingCount;

    String? link;
    AwardsTab? linkTab;
    if (detail.isLive && waiting > 0 && !detail.ticketsFull) {
      link = '응모 가능 $waiting개';
      linkTab = AwardsTab.solo;
    } else if (detail.isLive && crew != null && crew.isComplete && !crew.entered && crew.isLeader) {
      link = '크루 응모 가능';
      linkTab = AwardsTab.crew;
    }

    return WebStatsBar(
      items: [
        WebStatItem(
          label: '내 응모권',
          value: '${detail.ticketCount}/${detail.maxTickets}장',
          onTap: () => onTab(AwardsTab.solo),
        ),
        WebStatItem(
          label: '크루 완주',
          value: crew == null ? '크루 없음' : '${crew.total}/${crew.goal}회',
          onTap: () => onTab(AwardsTab.crew),
        ),
      ],
      trailing: link == null ? null : WebTitleRowLink(label: link, onTap: () => onTab(linkTab!)),
    );
  }
}

/// 탭 줄 — 공용 [WebTextTabs](키워드 알림 규격: bold 16 · 세로선 구분). 명단 탭엔 수를 붙인다.
class _AwardsTabs extends StatelessWidget {
  final AwardsTab selected;
  final int applicantCount;
  final ValueChanged<AwardsTab> onSelected;
  const _AwardsTabs({
    required this.selected,
    required this.applicantCount,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: WebTextTabs<AwardsTab>(
        values: AwardsTab.values,
        selected: selected,
        labelOf: (t) => t == AwardsTab.list ? '${t.label} $applicantCount' : t.label,
        onSelected: onSelected,
        fontSize: 16,
        inactiveBold: true,
        inactiveColor: SDSColor.gray200,
        lineDivider: true,
        dividerGap: 10,
      ),
    );
  }
}

/// 아직 안 열린 회차(2월 회차)를 눌렀을 때.
class _UpcomingCard extends StatelessWidget {
  final AwardsRoundDetail? detail;
  final VoidCallback onBack;
  const _UpcomingCard({required this.detail, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final r = detail?.round;
    final label = r?.label ?? '다음 회차';
    final start = r == null ? '' : '${r.startDate.month}월 ${r.startDate.day}일';
    return AwardsCard(
      padding: const EdgeInsets.fromLTRB(22, 36, 22, 36),
      child: Column(
        children: [
          AwardsH2('$label는 $start에 열려요'),
          const SizedBox(height: 6),
          Text(
            '회차가 바뀌면 완주 횟수가 0부터 다시 시작돼요.\n이전 회차 당첨자는 다음 추첨에서 제외돼요.',
            textAlign: TextAlign.center,
            style: awardsMuted(),
          ),
          const SizedBox(height: 18),
          AwardsButton(label: '진행 중인 회차 보기', kind: AwardsButtonKind.secondary, onTap: onBack),
        ],
      ),
    );
  }
}

/// 하단 고지.
class _FootNotes extends StatelessWidget {
  const _FootNotes();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      '· 라이브온을 켜고 슬로프를 끝까지 내려와야 완주로 인정됩니다.\n'
      '· 비정상적인 기록(차량 이동, GPS 조작 등)은 응모에서 제외될 수 있습니다.\n'
      '· 경품은 본인 확인 후 전달되며, 응모 정보는 경품 전달 후 파기합니다.\n'
      '· 주관 134크리에이티브랩 · 경품 협찬 휘닉스파크',
      style: SDSTextStyle.regular.copyWith(fontSize: 12, height: 18 / 12, color: SDSColor.gray500),
    ),
  );
}

class _AwardsSkeleton extends StatelessWidget {
  final bool header;
  const _AwardsSkeleton({this.header = true});

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 160, height: 32, radius: 6),
          ),
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 220, height: 20, radius: 6),
          ),
          const SizedBox(height: 10),
          const SkeletonBox(height: 16, radius: 6),
          const SizedBox(height: 24),
          const SkeletonBox(height: 54, radius: 16),
          const SizedBox(height: 18),
        ],
        const SkeletonBox(height: 120, radius: kAwardsRadius),
        const SizedBox(height: 12),
        const SkeletonBox(height: 160, radius: kAwardsRadius),
        const SizedBox(height: 10),
        const SkeletonBox(height: 160, radius: kAwardsRadius),
      ],
    ),
  );
}
