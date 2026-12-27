import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/home/w_home_sections_web.dart' show HomeFooterWeb;
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_crew_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_demo_controls_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_hero_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_list_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_skeleton_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_solo_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_empty_state_web.dart';
import 'package:com.snowlive/web/widget/w_web_sticky_footer_scroll_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 시즌 어워즈(휘닉스파크) — `#/phoenixpark-awards`.
///
/// 설원 배경 위에 히어로(제목·회차·카운트다운·경품) → 당첨자(추첨 후) → 내 현황 → 참여 방법 → 탭(개인전·
/// 크루전·명단) → 탭 내용 → 하단 로고 → 공용 푸터(흰 띠). 본문은 [kWebDesktopListMaxWidth]까지만 넓어지고
/// 배경은 화면 끝까지 이어진다. 디자인 기준은 피그마 61:1746.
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
  final AuthCheckViewModelWeb _auth = Get.find<AuthCheckViewModelWeb>();
  final GlobalKey _tabsKey = GlobalKey();
  Worker? _authWorker;

  static bool _isGuest(WebAuthStatus s) =>
      s == WebAuthStatus.unauthenticated || s == WebAuthStatus.needOnboarding;

  @override
  void initState() {
    super.initState();
    if (_isGuest(_auth.status) != vm.isGuest) vm.syncGuest(_isGuest(_auth.status));
    _authWorker = ever<WebAuthStatus>(_auth.statusRx, (s) {
      if (s != WebAuthStatus.checking) vm.syncGuest(_isGuest(s));
    });
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    super.dispose();
  }

  void _goLogin() => Get.toNamed(WebRoutes.login);

  Future<void> _apply(AwardsRoundDetail detail, AwardsSlope? slope) async {
    if (!detail.isLive) {
      showWebToast(context, '응모 기간이 끝났어요');
      return;
    }
    await showAwardsApplySheet(context, vm: vm, detail: detail, slope: slope);
  }

  /// 내 현황에서 탭으로 보낼 때 — 탭 내용이 화면 아래에 있어 탭 줄까지 함께 내려간다.
  void _goToTab(AwardsTab tab) {
    vm.selectTab(tab);
    final target = _tabsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.05,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = switch (context.screenType) {
      WebScreenType.desktop => webHomePagePadding(context, bottom: 80),
      WebScreenType.tablet => webHomePagePadding(context, bottom: 32),
      WebScreenType.mobile => webHomePagePadding(context, bottom: 40),
    };
    return Container(
      color: kAwardsSnow,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          return WebStickyFooterScroll(
            onRefresh: vm.load,
            // 눈 바닥이 짧은 화면에서도 화면 끝까지 차도록 최소 높이를 준다.
            content: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Obx(() {
                final home = vm.home;
                final hasError = vm.hasError;
                // 회차 목록만 온 상태로 그리면 경품 카드가 비어 화면이 한 번 더 밀린다.
                final ready = home != null && (vm.detail != null || hasError);
                return AwardsSnowBackground(
                  width: width,
                  showArt: home != null || !hasError,
                  child: Padding(
                    padding: padding,
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: kWebDesktopListMaxWidth),
                        child: ready
                            ? _content(home, width)
                            : hasError
                                ? _ErrorCard(
                                    onRetry: vm.load,
                                    // 남는 높이를 채워 안내가 화면 가운데에 온다.
                                    minHeight: box.maxHeight - padding.vertical,
                                  )
                                : _firstLoad(width),
                      ),
                    ),
                  ),
                );
              }),
            ),
            // 푸터 글자는 회색이라 눈 배경 위에서 흐려진다. 흰 띠 위에 둔다.
            footer: Container(
              color: SDSColor.snowliveWhite,
              padding: EdgeInsets.symmetric(horizontal: padding.left),
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kWebDesktopListMaxWidth),
                child: const HomeFooterWeb(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _content(SeasonAwardsHome home, double mainWidth) => Obx(() {
        // ⚠️ 분기 전에 관찰값을 모두 읽어야 Obx 구독이 걸린다.
        final detail = vm.detail;
        final isLoading = vm.isLoading;
        final hasError = vm.hasError;
        final roundId = vm.roundId;
        final tab = vm.tab;
        final round = vm.round;
        final isUpcoming = vm.isUpcomingRound;
        final isGuest = vm.isGuest;
        final winnersDetail = vm.winnersDetail;
        // 자동 로그인을 확인하는 동안에는 내 정보도 로그인 안내도 아직 보이지 않는다.
        final authPending = _auth.statusRx.value == WebAuthStatus.checking;
        // 불러오는 동안 이전 회차 내용을 남기면 다른 회차 기록이 섞여 보이고 응모 버튼도 눌린다.
        final waiting = detail == null || isLoading;
        final isMobile = context.screenType == WebScreenType.mobile;

        final loading = waiting || authPending;

        final winners = hasError || winnersDetail == null
            ? null
            : winnersDetail.round.id == roundId
                ? AwardsWinnersCard(detail: winnersDetail)
                : AwardsWinnersBanner(
                    round: winnersDetail.round,
                    onTap: () => vm.selectRound(winnersDetail.round.id),
                  );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: kAwardsGap,
          children: [
            AwardsHeroWeb(
              home: home,
              detail: detail,
              selectedRoundId: roundId,
              onRound: vm.selectRound,
              mainWidth: mainWidth,
              mobileAbovePrize: isMobile ? winners : null,
            ),
            if (!isMobile) ?winners,
            if (!isUpcoming && !hasError) _summary(loading: loading, needsLogin: isGuest && !authPending),
            AwardsHowTo(
              need: AwardsFlakeKind.values.length,
              maxTickets: detail?.maxTickets ?? 4,
              note: awardsExcludeNote(round, home.rounds),
            ),
            if (isUpcoming)
              _UpcomingCard(
                round: round,
                onBack: () => vm.selectRound(home.currentRoundId),
              )
            else ...[
              _tabs(tab),
              if (hasError)
                _ErrorCard(onRetry: vm.load)
              else
                _tabContent(tab, loading: loading, needsLogin: isGuest && !authPending),
            ],
            const AwardsFooterLogos(),
            if (vm.hasDemoControls)
              AwardsDemoControls(
                preset: vm.demoPreset,
                isLeader: vm.demoIsLeader,
                onPreset: vm.setDemoPreset,
                onLeader: vm.setDemoLeader,
                isGuest: isGuest,
                onGuest: vm.setDemoGuest,
              ),
          ],
        );
      });

  /// 처음 여는 중 — 서버와 상관없는 제목·참여 방법·탭은 바로 보여주고 나머지는 자리표시로 채운다.
  Widget _firstLoad(double mainWidth) => Obx(() {
        final needsLogin = vm.isGuest && _auth.statusRx.value != WebAuthStatus.checking;
        final tab = vm.tab;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: kAwardsGap,
          children: [
            AwardsHeroSkeleton(mainWidth: mainWidth),
            _summary(loading: true, needsLogin: needsLogin),
            AwardsHowTo(need: AwardsFlakeKind.values.length, maxTickets: 4),
            _tabs(tab),
            _tabContent(tab, loading: true, needsLogin: needsLogin),
            const AwardsFooterLogos(),
          ],
        );
      });

  Widget _tabs(AwardsTab tab) => Padding(
        // 카드 사이 간격은 이미 들어가 있어 모자란 만큼만 더한다.
        padding: const EdgeInsets.only(top: kAwardsTabsGap - kAwardsGap),
        child: AwardsChips<AwardsTab>(
          key: _tabsKey,
          values: AwardsTab.values,
          selected: tab,
          labelOf: (t) => t.label,
          onSelected: vm.selectTab,
          size: context.screenType == WebScreenType.mobile
              ? AwardsChipSize.medium
              : AwardsChipSize.large,
        ),
      );

  /// 불러오는 동안에는 높이만 잡을 상세를, 다 받으면 지금 회차 상세를 준다.
  AwardsRoundDetail _detailFor(bool loading) =>
      (loading ? vm.layoutDetail : vm.detail) ?? kAwardsSkeletonDetail;

  /// 내 현황 자리. 로그인 안내는 서버와 상관없어 불러오는 중에도 그대로 둔다.
  Widget _summary({required bool loading, required bool needsLogin}) {
    if (needsLogin) {
      return AwardsLoginCard(
        title: '로그인하면 내 응모권을 볼 수 있어요',
        body: '완주 횟수와 응모할 수 있는 슬로프, 우리 크루 기록까지 한눈에 볼 수 있어요.',
        onLogin: _goLogin,
        inline: true,
      );
    }
    return AwardsLoading(
      loading: loading,
      child: AwardsMySummary(detail: _detailFor(loading), onTab: _goToTab),
    );
  }

  Widget _tabContent(AwardsTab tab, {required bool loading, required bool needsLogin}) {
    if (needsLogin && tab != AwardsTab.list) {
      final solo = tab == AwardsTab.solo;
      return AwardsLoginCard(
        title: solo ? '로그인하면 슬로프별 완주 횟수를 볼 수 있어요' : '로그인하면 우리 크루 기록을 볼 수 있어요',
        body: solo
            ? '한 슬로프를 ${AwardsFlakeKind.values.length}회 완주하면 여기에서 바로 응모해요.'
            : '크루원들의 완주를 모아 크루 응모권에 도전해요.',
        onLogin: _goLogin,
      );
    }
    final detail = _detailFor(loading);
    return AwardsLoading(
      loading: loading,
      child: switch (tab) {
        AwardsTab.solo => AwardsSoloSection(detail: detail, onApply: (s) => _apply(detail, s)),
        AwardsTab.crew => AwardsCrewSection(
            detail: detail,
            membersSorted: loading ? detail.crew?.members ?? const [] : vm.crewMembersSorted,
            onApply: () => _apply(detail, null),
          ),
        AwardsTab.list => AwardsListSection(
            detail: detail,
            listTab: vm.listTab,
            query: vm.query,
            applicants: loading
                ? filterByName(detail.applicants, vm.query, (a) => a.nickname)
                : vm.visibleApplicants,
            crewApplicants: loading
                ? filterByName(detail.crewApplicants, vm.query, (a) => a.name)
                : vm.visibleCrewApplicants,
            totalTickets: vm.totalTickets,
            onListTab: vm.selectListTab,
            onQuery: vm.setQuery,
          ),
      },
    );
  }
}

/// 아직 안 열린 회차(2월 회차)를 눌렀을 때.
class _UpcomingCard extends StatelessWidget {
  final AwardsRound? round;
  final VoidCallback onBack;
  const _UpcomingCard({required this.round, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final r = round;
    final label = r?.label ?? '다음 회차';
    final start = r == null ? '' : '${r.startDate.month}월 ${r.startDate.day}일에 ';
    return AwardsCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 36),
      child: Column(
        children: [
          AwardsH2('$label는 $start열려요'),
          const SizedBox(height: 6),
          Text(
            awardsKeepWords('회차가 바뀌면 완주 횟수가 0부터 다시 시작돼요.\n이전 회차 당첨자는 다음 추첨에서 제외돼요.'),
            textAlign: TextAlign.center,
            style: awardsMuted(),
          ),
          const SizedBox(height: 24),
          AwardsButton(label: '진행 중인 회차 보기', kind: AwardsButtonKind.secondary, onTap: onBack),
        ],
      ),
    );
  }
}

/// 조회 실패 안내. 눈 배경 위에서도 읽히도록 흰 카드 안에 둔다.
class _ErrorCard extends StatelessWidget {
  final VoidCallback onRetry;
  final double minHeight;
  const _ErrorCard({required this.onRetry, this.minHeight = 0});

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: math.max(0, minHeight)),
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(kAwardsRadius),
        ),
        child: Center(heightFactor: 1, child: WebErrorState(onRetry: onRetry)),
      );
}
