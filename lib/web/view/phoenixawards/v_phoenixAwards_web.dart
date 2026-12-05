import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/home/w_home_sections_web.dart' show HomeFooterWeb;
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_crew_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_demo_controls_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_guide_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_hero_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_list_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_solo_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_empty_state_web.dart';
import 'package:com.snowlive/web/widget/w_skeleton_web.dart';
import 'package:com.snowlive/web/widget/w_web_sticky_footer_scroll_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 시즌 어워즈(휘닉스파크) — `#/phoenixpark-awards`.
///
/// 히어로 → 탭(개인전·크루전·응모자 명단·안내) → 탭 내용 → 하단 고지. 세로(폰) 흐름의
/// 화면이라 PC에서도 [kAwardsContentMaxWidth] 한 줄을 가운데 띄운다.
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
              final resortIndex = vm.resortIndex;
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
                  AwardsHeroWeb(
                    home: home,
                    detail: detail,
                    selectedRoundId: roundId,
                    onRound: vm.selectRound,
                  ),
                  const SizedBox(height: 12),
                  if (isUpcoming)
                    _UpcomingCard(
                      detail: detail,
                      onBack: () => vm.selectRound(home.currentRoundId),
                    )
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
                          : const _AwardsSkeleton(hero: false)
                    else
                      Opacity(
                        opacity: isLoading ? 0.6 : 1,
                        child: switch (tab) {
                          AwardsTab.solo => AwardsSoloSection(
                              detail: detail,
                              resortIndex: resortIndex,
                              onResort: vm.selectResort,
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
                          AwardsTab.guide => AwardsGuideSection(detail: detail),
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
              children: [SizedBox(height: webFooterTopGap(context)), const HomeFooterWeb()],
            ),
          ),
        ),
      ),
    );
  }
}

/// 탭 줄(목업 `.tabs`): bold 15, 선택은 gray900 + 아래 2.5px 밑줄, 명단 탭에 수 배지.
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
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: SDSColor.gray100)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final t in AwardsTab.values)
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(t),
                  child: Container(
                    margin: const EdgeInsets.only(right: 18),
                    padding: const EdgeInsets.fromLTRB(2, 10, 2, 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2.5,
                          color: t == selected ? SDSColor.gray900 : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          t.label,
                          style: SDSTextStyle.bold.copyWith(
                            fontSize: 15,
                            height: 1.3,
                            color: t == selected ? SDSColor.gray900 : SDSColor.gray500,
                          ),
                        ),
                        if (t == AwardsTab.list) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: SDSColor.gray900,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              '$applicantCount',
                              style: SDSTextStyle.extraBold.copyWith(
                                fontSize: 11,
                                height: 1.3,
                                color: SDSColor.snowliveWhite,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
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
      padding: const EdgeInsets.fromLTRB(22, 40, 22, 40),
      child: Column(
        children: [
          const AwardsFlakeIcon(AwardsFlakeKind.fern, size: 64, color: Color(0xFFC9D6EE)),
          const SizedBox(height: 12),
          AwardsH2('$label는 $start에 열려요'),
          const SizedBox(height: 6),
          Text(
            '회차가 바뀌면 눈송이 수집 기록이 초기화되고\n처음부터 다시 모아요. 이전 회차 당첨자는 다음 추첨에서 제외돼요.',
            textAlign: TextAlign.center,
            style: awardsMuted(),
          ),
          const SizedBox(height: 18),
          AwardsButton(label: '진행 중인 회차 보기', kind: AwardsButtonKind.ghost, onTap: onBack),
        ],
      ),
    );
  }
}

/// 하단 고지(목업 `.foot`).
class _FootNotes extends StatelessWidget {
  const _FootNotes();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          '· 라이브온을 켜고 슬로프를 끝까지 내려와야 눈송이가 지급됩니다.\n'
          '· 비정상적인 기록(차량 이동, GPS 조작 등)은 응모에서 제외될 수 있습니다.\n'
          '· 경품은 본인 확인 후 전달되며, 응모 정보는 경품 전달 후 파기합니다.\n'
          '· 주관 134크리에이티브랩 · 경품 협찬 휘닉스파크',
          style: SDSTextStyle.regular.copyWith(fontSize: 11.5, height: 1.6, color: SDSColor.gray500),
        ),
      );
}

class _AwardsSkeleton extends StatelessWidget {
  final bool hero;
  const _AwardsSkeleton({this.hero = true});

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hero) ...[
              const SkeletonBox(height: 360, radius: kAwardsRadius),
              const SizedBox(height: 12),
              const SkeletonBox(height: 44, radius: 8),
              const SizedBox(height: 18),
            ],
            const SkeletonBox(height: 120, radius: kAwardsRadius),
            const SizedBox(height: 12),
            const SkeletonBox(height: 180, radius: kAwardsRadius),
            const SizedBox(height: 10),
            const SkeletonBox(height: 180, radius: kAwardsRadius),
          ],
        ),
      );
}
