import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/home/w_home_sections_web.dart' show HomeFooterWeb;
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_crew_web.dart';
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
      showWebToast(context, detail.notStarted ? '아직 응모 기간이 아니에요' : '응모 기간이 끝났어요');
      return;
    }
    await showAwardsApplySheet(context, vm: vm, detail: detail, slope: slope);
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

        final needsLogin = isGuest && !authPending;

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
            // 개인전·크루전 탭을 맨 위로. 내 현황·참여방법·경품은 각 탭 안으로 분기해 넣는다.
            _tabs(tab),
            // 아직 안 열린 회차(진행 중 회차를 보다가 다음 회차 칩을 누른 경우)에는 안내 카드를 탭 아래에 덧댄다.
            if (isUpcoming && !hasError && roundId != home.currentRoundId)
              _UpcomingCard(
                round: round,
                onBack: () => vm.selectRound(home.currentRoundId),
              ),
            if (hasError)
              _ErrorCard(onRetry: vm.load)
            else
              _tabContent(tab,
                  loading: loading,
                  needsLogin: needsLogin,
                  note: awardsExcludeNote(round, home.rounds)),
            const AwardsFooterLogos(),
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

  /// 이 폭 이상(태블릿·PC)이면 참여 방법과 경품 카드를 나란히 둔다.
  static const double _kSideBySideMinWidth = 640;

  /// 탭 내용. 개인전 = 내 응모권 + 참여방법(개인) + 개인 경품 + 슬로프 완주현황 + 개인 명단.
  /// 크루전 = 크루 완주현황 + 참여방법(크루) + 크루 경품 + 크루 명단.
  /// 비로그인은 내 현황(응모권·슬로프·크루 카드)을 빼고 참여방법(로그인 CTA)·경품·명단만 둔다.
  Widget _tabContent(AwardsTab tab,
      {required bool loading, required bool needsLogin, String? note}) {
    final detail = _detailFor(loading);
    final prizes = detail.prizes;
    final maxTickets = detail.maxTickets;
    bool hasScopePrize(bool crew) => prizes.any((p) => (p.scope == 'crew') == crew);

    AwardsListSection roster(AwardsListTab side) => AwardsListSection(
          detail: detail,
          side: side,
          query: vm.query,
          applicants: loading
              ? filterByName(detail.applicants, vm.query, (a) => a.nickname)
              : vm.visibleApplicants,
          crewApplicants: loading
              ? filterByName(detail.crewApplicants, vm.query, (a) => a.name)
              : vm.visibleCrewApplicants,
          totalTickets: vm.totalTickets,
          onQuery: vm.setQuery,
        );

    AwardsHowTo howTo(String scope, {bool fill = false}) => AwardsHowTo(
          need: AwardsFlakeKind.values.length,
          maxTickets: maxTickets,
          scope: scope,
          note: note,
          needsLogin: needsLogin,
          onLogin: _goLogin,
          fill: fill,
        );

    // 참여 방법 + 경품. 휴대폰 폭은 위아래로, 태블릿·PC는 나란히 두고 높이를 맞춘다
    // (한 줄씩 늘이면 두 카드 모두 오른쪽이 텅 비었다). 나란히 둘 때 참여 방법은 단계 칸으로
    // 남는 높이를 채운다.
    Widget howToWithPrize(String scope) {
      final crew = scope == 'crew';
      AwardsPrizeCard prize({bool fill = false}) => AwardsPrizeCard(
          scope: scope, title: crew ? '크루 경품' : '개인 경품', prizes: prizes, fill: fill);
      if (!hasScopePrize(crew)) return howTo(scope);
      return LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < _kSideBySideMinWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: kAwardsGap,
              children: [howTo(scope), prize()],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: kAwardsGap,
              children: [
                Expanded(child: howTo(scope, fill: true)),
                Expanded(child: prize(fill: true)),
              ],
            ),
          );
        },
      );
    }

    return AwardsLoading(
      loading: loading,
      child: switch (tab) {
        AwardsTab.solo => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: kAwardsGap,
            children: [
              // 참여방법·경품을 맨 위로. 그 아래 내 응모권·완주 현황.
              howToWithPrize('individual'),
              if (!needsLogin) AwardsTicketCard(detail: detail),
              if (!needsLogin)
                AwardsSoloSection(detail: detail, onApply: (s) => _apply(detail, s)),
              roster(AwardsListTab.solo),
            ],
          ),
        AwardsTab.crew => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: kAwardsGap,
            children: [
              // 참여방법·경품을 맨 위로. 그 아래 크루 완주 현황.
              howToWithPrize('crew'),
              if (!needsLogin)
                AwardsCrewSection(
                  detail: detail,
                  membersSorted: loading ? detail.crew?.members ?? const [] : vm.crewMembersSorted,
                  onApply: () => _apply(detail, null),
                ),
              roster(AwardsListTab.crew),
            ],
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
