import 'dart:math' as math;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/friend/w_friend_page_scaffold_web.dart' show goBackOr;
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_skeleton_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_skeleton_web.dart';
import 'package:com.snowlive/web/widget/w_web_page_header_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const String _kArt = 'assets/imgs/awards';

/// 설원 그림의 바탕색 — 이미지가 뜨기 전과 스크롤 끝에서 보인다.
const Color kAwardsSnow = Color(0xFFD9E3EE);

/// 히어로 배치. 화면 폭이 아니라 **본문 폭**(사이드바 제외)으로 고른다 —
/// 사이드바를 접으면 같은 창에서도 본문이 넓어진다.
enum AwardsHeroLayout {
  /// 본문 1200 이상: 사람·로고 그림을 가운데 두고 제목 왼쪽, 경품 오른쪽.
  wide,

  /// 그보다 좁은 PC와 태블릿: 그림을 제목과 경품 사이에 둔다.
  medium,

  /// 모바일: 위에서 아래로 쌓는다.
  mobile;

  static AwardsHeroLayout of(BuildContext context, double mainWidth) {
    if (context.screenType == WebScreenType.mobile) return mobile;
    return mainWidth >= 1200 ? wide : medium;
  }
}

/// 모바일 전용 세로 그림을 쓰는 최대 폭. 넘으면 그림이 지나치게 커져서 가운데형을 쓴다.
const double _kMobileArtMaxWidth = 480;

/// 태블릿 전용 그림(좌우가 화면 끝까지 차는 768 기준)을 쓰는 최대 폭.
const double _kTabletArtMaxWidth = 800;

/// 설원 배경 — 반복되는 눈 바닥 위에 사람·로고 그림(위쪽)과 나무(오른쪽 위)를 얹는다.
/// 페이지 길이가 상태마다 달라 한 장으로 만들지 않고 조각으로 나눴다.
class AwardsSnowBackground extends StatelessWidget {
  final double width;

  /// 사람·로고 그림을 그릴지. 실패 화면은 바닥만 쓴다.
  final bool showArt;
  final Widget child;

  const AwardsSnowBackground({
    super.key,
    required this.width,
    required this.showArt,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final layout = AwardsHeroLayout.of(context, width);
    final isMobile = layout == AwardsHeroLayout.mobile;
    final isDesktop = context.isDesktop;

    // 태블릿·모바일 전용 그림에는 나무가 이미 들어 있다.
    final fullBleed =
        isMobile ? width <= _kMobileArtMaxWidth : !isDesktop && width <= _kTabletArtMaxWidth;

    Widget? art;
    if (!showArt) {
      art = null;
    } else if (layout == AwardsHeroLayout.wide) {
      art = _art('awards_snow_hero_pc', left: (width - 1240) / 2, top: 0, w: 1240, h: 700);
    } else if (fullBleed && isMobile) {
      // 375보다 좁은 폰에서 그림까지 줄이면 로고가 회차 칩 밑으로 들어간다.
      // 그림은 375로 두고 넘치는 폭을 양옆에서 잘라낸다(로고가 있는 왼쪽을 덜 자른다).
      final w = math.max(width, 375.0);
      art = _art('awards_snow_hero_mobile',
          left: (width - w) * 0.3, top: 0, w: w, h: w * 600 / 375);
    } else if (fullBleed) {
      art = _art('awards_snow_hero_tablet', left: 0, top: 0, w: width, h: width * 560 / 768);
    } else if (isMobile) {
      art = _art('awards_snow_hero_mid', left: (width - 530) / 2, top: 0, w: 530, h: 560);
    } else {
      // 본문이 넓어질수록 제목과 경품 사이 가운데로 옮긴다(824 → 28, 1080 → 138).
      final left = 28 + (width - 824) * 110 / 256;
      art = _art('awards_snow_hero_mid', left: left, top: isDesktop ? 38 : 0, w: 530, h: 560);
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: kAwardsSnow,
              image: DecorationImage(
                image: AssetImage('$_kArt/awards_snow_floor.webp'),
                repeat: ImageRepeat.repeat,
                alignment: Alignment.topLeft,
                scale: 2,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
        if (isDesktop || (showArt && !fullBleed))
          _art('awards_snow_tree', right: 0, top: 0, w: 365, h: 250),
        ?art,
        child,
      ],
    );
  }

  Widget _art(String name,
          {double? left, double? right, required double top, required double w, required double h}) =>
      Positioned(
        left: left,
        right: right,
        top: top,
        width: w,
        height: h,
        child: IgnorePointer(
          child: Image.asset(
            '$_kArt/$name.webp',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
      );
}

/// 모바일 제목 줄. 링크로 바로 들어와 돌아갈 화면이 없으면 홈으로 보낸다.
class _MobileHeader extends StatelessWidget {
  const _MobileHeader();

  @override
  Widget build(BuildContext context) => WebPageHeader(
        title: '시즌 어워즈',
        onBack: () => goBackOr(context, WebRoutes.home),
        useHomeTitle: true,
      );
}

/// 히어로 — 제목 · 회차 칩 · 카운트다운 · 경품.
class AwardsHeroWeb extends StatelessWidget {
  final SeasonAwardsHome home;
  final AwardsRoundDetail? detail;
  final String selectedRoundId;
  final ValueChanged<String> onRound;

  /// 사이드바를 뺀 본문 폭(배경 그림과 같은 기준).
  final double mainWidth;

  /// 모바일에서 카운트다운과 경품 카드 사이에 넣을 카드(추첨 후 당첨자).
  /// 모바일은 경품 카드가 세로로 길어 그 아래에 두면 한참 내려야 보인다.
  final Widget? mobileAbovePrize;

  /// 테스트용 '오늘'. 비우면 [DateTime.now].
  final DateTime? now;

  const AwardsHeroWeb({
    super.key,
    required this.home,
    required this.detail,
    required this.selectedRoundId,
    required this.onRound,
    required this.mainWidth,
    this.mobileAbovePrize,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final layout = AwardsHeroLayout.of(context, mainWidth);
    final round = home.rounds.firstWhere(
      (r) => r.id == selectedRoundId,
      orElse: () => home.rounds.first,
    );
    final countdown = awardsCountdown(
      round: round,
      detail: detail,
      now: now ?? DateTime.now(),
      rounds: home.rounds,
    );
    // 경품은 탭(개인전·크루전) 안으로 옮겼다. 히어로는 제목·회차·카운트다운만 둔다.
    final season = home.seasonLabel.isEmpty ? '' : ' · ${home.seasonLabel} 시즌';
    final labelOf = {for (final r in home.rounds) r.id: r.label};

    Widget chips(AwardsChipSize size) => AwardsChips<String>(
          values: [for (final r in home.rounds) r.id],
          selected: selectedRoundId,
          labelOf: (id) => labelOf[id] ?? id,
          onSelected: onRound,
          size: size,
          inactiveColor: _allOpen ? const Color(0xFF465268) : SDSColor.gray500,
        );

    if (layout == AwardsHeroLayout.mobile) {
      // 그림 속 사람들이 끝나는 높이에 카운트다운이 오도록 그림 크기를 따라 띄운다.
      final countdownTop =
          mainWidth <= _kMobileArtMaxWidth ? 493 * math.max(mainWidth, 375.0) / 375 : 560.0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: countdownTop - 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _MobileHeader(),
                const SizedBox(height: 22),
                Text('휘닉스파크 × SNOWLIVE$season', style: awardsBold(14, 19.4)),
                const SizedBox(height: 14),
                chips(AwardsChipSize.small),
              ],
            ),
          ),
          _Countdown(data: countdown, spread: true),
          if (mobileAbovePrize != null) ...[
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: mobileAbovePrize),
          ],
        ],
      );
    }

    final wide = layout == AwardsHeroLayout.wide;
    final isDesktop = context.isDesktop;
    return SizedBox(
      height: wide ? 620 : 470,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: wide ? 0 : 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('휘닉스파크 × SNOWLIVE$season',
                    style: isDesktop ? awardsBold(16, 18) : awardsBold(14, 20)),
                SizedBox(height: isDesktop ? 12 : 8),
                Text(
                  '시즌 어워즈',
                  style: SDSTextStyle.extraBold.copyWith(
                    fontSize: wide ? 40 : 24,
                    height: wide ? 48 / 40 : 32 / 24,
                    color: SDSColor.snowliveBlack,
                  ),
                ),
                const SizedBox(height: 20),
                chips(AwardsChipSize.large),
              ],
            ),
          ),
          Positioned(
            left: 0,
            top: wide ? 488 : 352,
            child: _Countdown(data: countdown, spread: false),
          ),
        ],
      ),
    );
  }

  /// 모든 회차가 열렸는지. 아직 안 열린 회차 칩은 더 흐리게 보인다.
  bool get _allOpen => !home.rounds.any((r) => r.phase == AwardsPhase.upcoming);
}

/// 히어로 자리표시. 제목은 늘 같아서 바로 보여주고, 회차·카운트다운·경품 자리만 비워 둔다.
/// 높이를 [AwardsHeroWeb]과 맞춰 다 불러왔을 때 아래 카드가 밀리지 않는다.
class AwardsHeroSkeleton extends StatelessWidget {
  final double mainWidth;
  const AwardsHeroSkeleton({super.key, required this.mainWidth});

  /// 눈 배경 위에 바로 놓는 조각은 회색이 묻혀서 흰색으로 둔다.
  static Widget _onSnow(double width, double height, double radius) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(radius),
        ),
      );

  static Widget _chips(double height) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [for (var i = 0; i < 2; i++) _onSnow(84, height, height / 2)],
      );

  @override
  Widget build(BuildContext context) {
    final layout = AwardsHeroLayout.of(context, mainWidth);
    if (layout == AwardsHeroLayout.mobile) {
      final countdownTop =
          mainWidth <= _kMobileArtMaxWidth ? 493 * math.max(mainWidth, 375.0) / 375 : 560.0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: countdownTop - 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _MobileHeader(),
                const SizedBox(height: 22),
                Text('휘닉스파크 × SNOWLIVE', style: awardsBold(14, 19.4)),
                const SizedBox(height: 14),
                _chips(34),
              ],
            ),
          ),
          // 문구 18 + 간격 8 + 숫자 64.
          SizedBox(
            height: 90,
            child: Align(alignment: Alignment.centerLeft, child: _onSnow(130, 76, 8)),
          ),
        ],
      );
    }
    final wide = layout == AwardsHeroLayout.wide;
    final isDesktop = context.isDesktop;
    return SizedBox(
      height: wide ? 620 : 470,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: wide ? 0 : 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('휘닉스파크 × SNOWLIVE',
                    style: isDesktop ? awardsBold(16, 18) : awardsBold(14, 20)),
                SizedBox(height: isDesktop ? 12 : 8),
                Text(
                  '시즌 어워즈',
                  style: SDSTextStyle.extraBold.copyWith(
                    fontSize: wide ? 40 : 24,
                    height: wide ? 48 / 40 : 32 / 24,
                    color: SDSColor.snowliveBlack,
                  ),
                ),
                const SizedBox(height: 20),
                _chips(38),
              ],
            ),
          ),
          Positioned(left: 0, top: wide ? 488 : 352, child: _onSnow(150, 88, 8)),
        ],
      ),
    );
  }
}

/// 카운트다운에 넣을 글자. [big]이 비면 숫자를 그리지 않는다.
typedef AwardsCountdownData = ({
  String label,
  String big,
  String caption,
  String when,
  String caption2,
  String when2,
});

/// 회차 상태별 카운트다운 — 진행 중은 마감까지, 오픈 전은 시작까지, 마감 후는 추첨까지.
AwardsCountdownData awardsCountdown({
  required AwardsRound round,
  required AwardsRoundDetail? detail,
  required DateTime now,
  List<AwardsRound> rounds = const [],
}) {
  // 회차를 막 바꾼 직후에는 이전 회차의 상세가 남아 있다.
  final d = detail?.round.id == round.id ? detail : null;
  String dday(int days) => days <= 0 ? 'D-DAY' : 'D-$days';
  switch (round.phase) {
    case AwardsPhase.live:
      return (
        label: '${round.label} 응모 마감까지',
        big: dday(awardsDaysLeft(round, now)),
        caption: '마감',
        when: '${awardsShortDate(round.endDate)} 24:00',
        caption2: '',
        when2: '',
      );
    case AwardsPhase.upcoming:
      return (
        label: '${round.label} 시작까지',
        big: dday(awardsDaysUntil(round.startDate, now)),
        caption: '시작',
        when: '${awardsShortDate(round.startDate)} 00:00',
        caption2: '종료',
        when2: '${awardsShortDate(round.endDate)} 24:00',
      );
    case AwardsPhase.closed:
      final draw = d?.drawDateLabel ?? '';
      final drawDate = awardsParseMonthDay(draw, after: round.endDate);
      return (
        label: draw.isEmpty ? '${round.label} 마감' : '${round.label} 마감 · $draw 인스타 라이브 추첨',
        big: drawDate == null ? '' : dday(awardsDaysUntil(drawDate, now)),
        caption: '이의 신청',
        when: d?.objectionPeriodLabel ?? '',
        caption2: '',
        when2: '',
      );
    case AwardsPhase.drawn:
      // 추첨일은 다음 회차가 열린 뒤일 수 있다. 이미 열렸으면 시작일 대신 진행 중으로 알린다.
      final label = '${round.label} 당첨자 발표';
      final open = rounds
          .where((r) => r.phase == AwardsPhase.live && r.startDate.isAfter(round.startDate))
          .firstOrNull;
      if (open != null) {
        return (label: label, big: 'WINNERS', caption: open.label, when: '응모 중', caption2: '', when2: '');
      }
      final waiting = rounds.isEmpty || rounds.any((r) => r.phase == AwardsPhase.upcoming);
      final next = waiting ? d?.nextRoundStartLabel ?? '' : '';
      return (
        label: label,
        big: 'WINNERS',
        caption: next.isEmpty ? '' : '다음 회차',
        when: next.isEmpty ? '' : '$next부터',
        caption2: '',
        when2: '',
      );
  }
}

/// 문구 한 줄 + `[큰 숫자] [일시]`를 아래쪽에 맞춰 나란히 둔다.
/// [spread]면 숫자와 일시를 양끝으로 벌린다(모바일).
class _Countdown extends StatelessWidget {
  final AwardsCountdownData data;
  final bool spread;
  const _Countdown({required this.data, required this.spread});

  @override
  Widget build(BuildContext context) {
    final winners = data.big == 'WINNERS';
    // WINNERS는 글자가 길어 크기와 간격을 줄여야 그림 속 스키어와 겹치지 않는다.
    final size = spread || winners ? 68.0 : 78.0;
    final big = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [SDSColor.snowliveBlue, Color(0xFF35B0EE)],
      ).createShader(rect),
      child: Text(
        data.big,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'BebasNeue',
          fontSize: size,
          height: 64 / size,
          letterSpacing: 1,
          color: Colors.white,
        ),
      ),
    );
    final when = Padding(
      padding: EdgeInsets.only(bottom: spread ? 8 : 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: spread ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(data.caption, style: awardsRegular(12, 16, color: const Color(0xFF4A5D80))),
          const SizedBox(height: 2),
          Text(data.when, style: awardsBold(15, 20)),
          if (data.when2.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(data.caption2, style: awardsRegular(12, 16, color: const Color(0xFF4A5D80))),
            const SizedBox(height: 2),
            Text(data.when2, style: awardsBold(15, 20)),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(color: kAwardsSky, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(data.label, style: awardsRegular(13, 18)),
          ],
        ),
        SizedBox(height: spread ? 8 : 15),
        Row(
          mainAxisSize: spread ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (data.big.isNotEmpty) big,
            if (!spread && data.big.isNotEmpty) SizedBox(width: winners ? 10 : 27),
            if (data.when.isNotEmpty) when,
          ],
        ),
      ],
    );
  }
}

/// 경품 카드(종목별). [scope]가 `crew`면 크루 경품만, 아니면 개인 경품만 그린다.
/// 개인전·크루전 탭 각각에 해당 종목 경품만 들어간다.
/// 개인은 1등을 색 칸으로 띄우고 나머지 등수는 얇은 줄로 쌓고, 크루는 색 칸으로 띄운다.
class AwardsPrizeCard extends StatelessWidget {
  final String title;

  /// `individual` | `crew`.
  final String scope;
  final List<AwardsPrize> prizes;

  /// 옆 카드(참여 방법)와 높이를 맞춰 늘어날 때 true — 크루 경품 칸이 남는 높이를 채운다.
  final bool fill;
  const AwardsPrizeCard({
    super.key,
    required this.title,
    required this.scope,
    required this.prizes,
    this.fill = false,
  });

  static const Color _navy = Color(0xFF22355C);

  /// `개인 4·5등` → 2명, `크루 1팀` → 1팀.
  static int _count(AwardsPrize p) {
    final body = _rank(p);
    if (p.scope == 'crew') return int.tryParse(body.replaceAll(RegExp(r'\D'), '')) ?? 1;
    return body.split('·').length;
  }

  static String _rank(AwardsPrize p) => p.rankLabel.replaceFirst(RegExp(r'^(개인|크루)\s*'), '');

  @override
  Widget build(BuildContext context) {
    final isCrew = scope == 'crew';
    final items = [for (final p in prizes) if ((p.scope == 'crew') == isCrew) p];
    if (items.isEmpty) return const SizedBox.shrink();
    final count = items.fold<int>(0, (n, p) => n + _count(p));
    final rest = isCrew ? const <AwardsPrize>[] : items.skip(1).toList();
    final side = context.screenType == WebScreenType.mobile ? 16.0 : 20.0;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: side, vertical: 24),
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Color(0x241B3A6B), offset: Offset(0, 8), blurRadius: 28),
        ],
      ),
      child: _covered(context, Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: awardsBold(14, 20))),
              Text(isCrew ? '크루 $count팀 추첨' : '개인 $count명 추첨',
                  style: awardsTiny(color: const Color(0xFF48556D))),
            ],
          ),
          if (!isCrew)
            _cell(
              color: kAwardsPrizeTile,
              medal: Text('1', style: awardsBold(18, 20, color: Colors.white)),
              label: items.first.rankLabel,
              labelColor: const Color(0xFF2564C4),
              title: items.first.title,
            ),
          if (rest.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  for (var i = 0; i < rest.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        border: i == rest.length - 1
                            ? null
                            : const Border(bottom: BorderSide(color: Color(0x1A0F1E3C))),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 48,
                            child: Text(_rank(rest[i]),
                                style: awardsBold(13, 20, color: kAwardsBlueText)),
                          ),
                          Expanded(
                            child: Text(awardsKeepWords(rest[i].title),
                                style: awardsRegular(13, 20)),
                          ),
                          const SizedBox(width: 8),
                          Text('${_count(rest[i])}명', style: awardsBold(13, 20)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (isCrew)
            for (final p in items)
              if (fill)
                Expanded(
                  child: _showcaseCell(
                    label: p.rankLabel,
                    title: p.title.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), ''),
                    sub: RegExp(r'\(([^)]*)\)\s*$').firstMatch(p.title)?.group(1),
                  ),
                )
              else
                _cell(
                  color: const Color(0xFFECF1FB),
                  navyMedal: true,
                  medal: Text(
                    '크루',
                    style: SDSTextStyle.extraBold
                        .copyWith(fontSize: 11, height: 20 / 11, color: Colors.white),
                  ),
                  label: p.rankLabel,
                  labelColor: _navy,
                  // `200만원 상당 워크샵 지원 (객실 + 식사)` — 괄호 안은 아랫줄로 내린다.
                  title: p.title.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), ''),
                  sub: RegExp(r'\(([^)]*)\)\s*$').firstMatch(p.title)?.group(1),
                ),
          if (!isCrew)
            Text(
              awardsKeepWords('1~5등은 기록 순위가 아니라 추첨 순서예요'),
              textAlign: TextAlign.center,
              style: awardsBold(11, 16),
            ),
        ],
      )),
    );
  }

  /// [fill](옆 참여 방법 카드에 높이를 맞춰 늘어날 때)용 크루 경품 칸 — 한 줄짜리 칸을
  /// 그대로 늘리면 큰 빈 칸 왼쪽에 작은 글자만 남았다. 가운데에 크게 세워 보여 준다.
  Widget _showcaseCell({required String label, required String title, String? sub}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: const Color(0xFFECF1FB),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _navy),
              child: Text(
                '크루',
                style: SDSTextStyle.extraBold
                    .copyWith(fontSize: 15, height: 20 / 15, color: Colors.white),
              ),
            ),
            const SizedBox(height: 14),
            Text(label, style: awardsBold(14, 20, color: _navy)),
            const SizedBox(height: 4),
            Text(awardsKeepWords(title),
                textAlign: TextAlign.center, style: awardsBold(22, 30)),
            if (sub != null) ...[
              const SizedBox(height: 6),
              Text(sub,
                  textAlign: TextAlign.center,
                  style: awardsRegular(14, 20, color: const Color(0xFF4A5D80))),
            ],
          ],
        ),
      );

  Widget _covered(BuildContext context, Widget content) => !AwardsLoading.of(context)
      ? content
      : AwardsSkeletonCover(
          skeleton: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonLine(width: 90, height: 16),
              SizedBox(height: 16),
              SkeletonBox(width: double.infinity, height: 62, radius: 8),
              SizedBox(height: 24),
              SkeletonLine(width: 190, height: 14),
              SizedBox(height: 25),
              SkeletonLine(width: 170, height: 14),
              SizedBox(height: 25),
              SkeletonLine(width: 190, height: 14),
              SizedBox(height: 24),
              SkeletonBox(width: double.infinity, height: 80, radius: 8),
            ],
          ),
          child: content,
        );

  Widget _cell({
    required Color color,
    required Widget medal,
    required String label,
    required Color labelColor,
    required String title,
    String? sub,
    bool navyMedal = false,
  }) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: navyMedal ? _navy : null,
                gradient: navyMedal ? null : kAwardsButtonGradient,
              ),
              child: medal,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                // [fill]로 칸이 늘어나도 글자가 배지와 같은 세로 가운데에 오게.
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(label, style: awardsBold(12, 16, color: labelColor)),
                  Text(awardsKeepWords(title), style: awardsBold(15, 21)),
                  if (sub != null) Text(sub, style: awardsTiny(color: const Color(0xFF4A5D80))),
                ],
              ),
            ),
          ],
        ),
      );
}

/// 로그인하지 않은 사람에게 내 현황·개인전·크루전 자리에 보이는 안내.
class AwardsLoginCard extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onLogin;

  /// PC·태블릿에서 글과 버튼을 한 줄에 둔다(내 현황 자리).
  final bool inline;
  const AwardsLoginCard({
    super.key,
    required this.title,
    required this.body,
    required this.onLogin,
    this.inline = false,
  });

  @override
  Widget build(BuildContext context) {
    final row = inline && context.screenType != WebScreenType.mobile;
    final align = row ? TextAlign.left : TextAlign.center;
    final text = Column(
      crossAxisAlignment: row ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      spacing: 6,
      children: [
        Text(awardsKeepWords(title), textAlign: align, style: awardsBold(16, 24)),
        Text(awardsKeepWords(body), textAlign: align, style: awardsMuted()),
      ],
    );
    if (row) {
      return AwardsCard(
        child: Row(
          spacing: 24,
          children: [
            Expanded(child: text),
            AwardsButton(label: '로그인하기', kind: AwardsButtonKind.primary, onTap: onLogin),
          ],
        ),
      );
    }
    return AwardsCard(
      padding: EdgeInsets.symmetric(horizontal: 22, vertical: inline ? 24 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          text,
          if (inline)
            AwardsButton(
                label: '로그인하기', kind: AwardsButtonKind.primary, block: true, onTap: onLogin)
          else
            Center(
              child: AwardsButton(
                  label: '로그인하기', kind: AwardsButtonKind.secondary, onTap: onLogin),
            ),
        ],
      ),
    );
  }
}

/// 내 현황 카드 — 응모권 티켓 | 크루 완주 | 지금 할 수 있는 일.
class AwardsMySummary extends StatelessWidget {
  final AwardsRoundDetail detail;

  /// 탭으로 보낸다(응모 버튼 · 응모권 칸 · 크루 칸).
  final ValueChanged<AwardsTab> onTab;
  const AwardsMySummary({super.key, required this.detail, required this.onTab});

  /// 지금 할 수 있는 응모. 없으면 버튼을 두지 않는다.
  ({String label, AwardsTab tab})? get _action {
    final crew = detail.crew;
    if (!detail.isLive) return null;
    if (detail.waitingCount > 0 && !detail.ticketsFull) {
      return (label: '응모 가능한 슬로프 ${detail.waitingCount}개 보기', tab: AwardsTab.solo);
    }
    if (crew != null && crew.isComplete && !crew.entered && crew.isLeader) {
      return (label: '크루전에서 응모하기', tab: AwardsTab.crew);
    }
    return null;
  }

  InlineSpan _status() {
    final need = AwardsFlakeKind.values.length;
    final waiting = detail.waitingCount;
    final tickets = detail.ticketCount;
    const blue = TextStyle(color: kAwardsBlueText);
    TextSpan t(String s) => TextSpan(text: awardsKeepWords(s));
    TextSpan b(String s) => TextSpan(text: awardsKeepWords('$s\u2060'), style: blue);
    if (!detail.showsProgress) {
      final head = '${detail.round.label} 집계와 응모가 끝났어요. ';
      if (tickets == 0) return t('$head이번 회차에는 응모하지 않았어요.');
      return TextSpan(children: [t('$head내 응모권 '), b('$tickets장'), t(detail.phase == AwardsPhase.drawn ? '으로 추첨에 참여했어요.' : '으로 추첨에 참여해요.')]);
    }
    if (detail.ticketsFull) {
      return TextSpan(children: [
        t('응모권 '),
        b('${detail.maxTickets}장'),
        t('을 모두 썼어요.${waiting > 0 ? ' $need회 완주한 슬로프 $waiting개는 더 응모할 수 없어요.' : ''}'),
      ]);
    }
    if (waiting > 0) {
      return TextSpan(children: [t('$need회 완주한 슬로프 '), b('$waiting'), t('개가 응모를 기다려요')]);
    }
    return t('한 슬로프를 $need회 완주하면 응모할 수 있어요');
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    final isMobile = context.screenType == WebScreenType.mobile;

    final tickets = _Tap(
      onTap: () => onTab(AwardsTab.solo),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('내 응모권', style: awardsBold(16, 24)),
              const SizedBox(width: 8),
              Text('${detail.ticketCount}', style: awardsBold(14, 24, color: kAwardsBlueText)),
              const SizedBox(width: 4),
              Text('/ ${detail.maxTickets}장', style: awardsRegular(14, 24)),
              const SizedBox(width: 8),
              Text('1인 최대 ${detail.maxTickets}장', style: awardsTiny()),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
              spacing: isMobile ? 8 : 12,
              children: [
                for (var i = 0; i < detail.maxTickets; i++)
                  if (isMobile)
                    // 폭이 남으면 68까지만 커지고, 좁은 폰에서는 같이 줄어든다.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) => Align(
                          alignment: Alignment(
                              detail.maxTickets < 2 ? -1 : -1 + 2 * i / (detail.maxTickets - 1), 0),
                          heightFactor: 1,
                          child: AwardsTicket(
                            filled: i < detail.ticketCount,
                            width: c.maxWidth < 68 ? c.maxWidth : 68,
                          ),
                        ),
                      ),
                    )
                  else
                    AwardsTicket(filled: i < detail.ticketCount),
              ],
            ),
          ),
          Text.rich(_status(), style: awardsBold(14, 20)),
        ],
      ),
    );

    final crew = _Tap(onTap: () => onTab(AwardsTab.crew), child: _crew());

    final button = action == null
        ? null
        : (bool block) => AwardsButton(
              label: action.label,
              kind: AwardsButtonKind.primary,
              block: block,
              onTap: () => onTab(action.tab),
            );

    if (isMobile) {
      return AwardsCard(
        skeleton: _skeleton(isMobile: true, hasButton: button != null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            tickets,
            const Divider(height: 1, thickness: 1, color: SDSColor.gray100),
            crew,
            if (button != null) button(true),
          ],
        ),
      );
    }

    return AwardsCard(
      skeleton: _skeleton(isMobile: false, hasButton: button != null),
      child: LayoutBuilder(
        builder: (context, c) {
          final inline = c.maxWidth >= _inlineWidth;
          final gap = inline ? 32.0 : 28.0;
          final row = Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                child: tickets,
              ),
              SizedBox(width: gap),
              Container(width: 1, height: inline ? 120 : 100, color: SDSColor.gray100),
              SizedBox(width: gap),
              Expanded(child: crew),
              if (inline && button != null) ...[SizedBox(width: gap), button(false)],
            ],
          );
          if (inline || button == null) return row;
          return Column(children: [row, const SizedBox(height: 20), button(true)]);
        },
      ),
    );
  }

  /// 이 폭부터 버튼까지 한 줄에 들어간다. 좁으면 버튼을 아랫줄로 내린다.
  static const double _inlineWidth = 860;

  /// 실제 카드와 같은 자리에 응모권 · 크루 · 버튼 막대를 놓는다.
  Widget _skeleton({required bool isMobile, required bool hasButton}) {
    final tickets = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 3),
        const SkeletonLine(width: 140, height: 18),
        const SizedBox(height: 17),
        Row(
          mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
          spacing: isMobile ? 8 : 12,
          children: [
            for (var i = 0; i < detail.maxTickets; i++)
              if (isMobile)
                const Expanded(child: SkeletonBox(height: 44))
              else
                const SkeletonBox(width: 68, height: 44),
          ],
        ),
        const SizedBox(height: 29),
        const SkeletonLine(width: 220, height: 14),
        const SizedBox(height: 3),
      ],
    );
    final crew = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        const SkeletonLine(width: 130, height: 16),
        if (detail.crew != null)
          const SkeletonBox(width: double.infinity, height: 6, radius: 3),
        const SkeletonLine(width: 200),
      ],
    );
    const block = SkeletonBox(width: double.infinity, height: 48, radius: 6);
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tickets,
          const Spacer(),
          crew,
          if (hasButton) ...[const SizedBox(height: 14), block],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final inline = c.maxWidth >= _inlineWidth;
        return Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  tickets,
                  const SizedBox(width: 64),
                  Expanded(child: crew),
                  if (inline && hasButton) ...const [
                    SizedBox(width: 32),
                    SkeletonBox(width: 214, height: 44, radius: 6),
                  ],
                ],
              ),
            ),
            if (!inline && hasButton) ...const [SizedBox(height: 20), block],
          ],
        );
      },
    );
  }

  Widget _crew() {
    final crew = detail.crew;
    if (crew == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text('크루 완주', style: awardsBold(14, 20)),
          Text(awardsKeepWords('아직 크루가 없어요. 크루에 가입하면 내 완주가 함께 쌓여요.'), style: awardsTiny()),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text('${crew.name} 크루 완주',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: awardsBold(14, 20)),
            ),
            const SizedBox(width: 8),
            Text('${crew.total}', style: awardsBold(16, 22)),
            const SizedBox(width: 3),
            Text('/${crew.goal}회', style: awardsRegular(16, 22, color: SDSColor.gray500)),
          ],
        ),
        AwardsProgressBar(value: crew.total / crew.goal),
        Text(
          awardsKeepWords(
              '1인 최대 ${crew.perMember}회씩 기여 · ${crew.goal}회 채우면 크루 응모권 1장'),
          style: awardsTiny(),
        ),
      ],
    );
  }
}

class _Tap extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const _Tap({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
      );
}

/// 참여 방법 3줄. 모든 탭에서 보이므로 한 줄씩만 적는다.
/// 내 응모권 카드(개인전 탭 전용). 티켓 수 + 티켓 칸 + 안내 문구.
/// AwardsMySummary의 응모권 부분만 떼어낸 것 — 크루 완주는 크루전 탭(AwardsCrewSection)에 있다.
class AwardsTicketCard extends StatelessWidget {
  final AwardsRoundDetail detail;
  const AwardsTicketCard({super.key, required this.detail});

  InlineSpan _status() {
    final need = AwardsFlakeKind.values.length;
    final waiting = detail.waitingCount;
    final tickets = detail.ticketCount;
    const blue = TextStyle(color: kAwardsBlueText);
    TextSpan t(String s) => TextSpan(text: awardsKeepWords(s));
    TextSpan b(String s) => TextSpan(text: awardsKeepWords('$s⁠'), style: blue);
    if (!detail.showsProgress) {
      final head = '${detail.round.label} 집계와 응모가 끝났어요. ';
      if (tickets == 0) return t('$head이번 회차에는 응모하지 않았어요.');
      return TextSpan(children: [
        t('$head내 응모권 '),
        b('$tickets장'),
        t(detail.phase == AwardsPhase.drawn ? '으로 추첨에 참여했어요.' : '으로 추첨에 참여해요.'),
      ]);
    }
    if (detail.ticketsFull) {
      return TextSpan(children: [
        t('응모권 '),
        b('${detail.maxTickets}장'),
        t('을 모두 썼어요.${waiting > 0 ? ' $need회 완주한 슬로프 $waiting개는 더 응모할 수 없어요.' : ''}'),
      ]);
    }
    if (waiting > 0) {
      return TextSpan(children: [t('$need회 완주한 슬로프 '), b('$waiting'), t('개가 응모를 기다려요')]);
    }
    return t('한 슬로프를 $need회 완주하면 응모할 수 있어요');
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = context.screenType == WebScreenType.mobile;
    return AwardsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('내 응모권', style: awardsBold(16, 24)),
              const SizedBox(width: 8),
              Text('${detail.ticketCount}', style: awardsBold(14, 24, color: kAwardsBlueText)),
              const SizedBox(width: 4),
              Text('/ ${detail.maxTickets}장', style: awardsRegular(14, 24)),
              const SizedBox(width: 8),
              Text('1인 최대 ${detail.maxTickets}장', style: awardsTiny()),
            ],
          ),
          Row(
            mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
            spacing: isMobile ? 8 : 12,
            children: [
              for (var i = 0; i < detail.maxTickets; i++)
                if (isMobile)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, c) => Align(
                        alignment: Alignment(
                            detail.maxTickets < 2 ? -1 : -1 + 2 * i / (detail.maxTickets - 1), 0),
                        heightFactor: 1,
                        child: AwardsTicket(
                          filled: i < detail.ticketCount,
                          width: c.maxWidth < 68 ? c.maxWidth : 68,
                        ),
                      ),
                    ),
                  )
                else
                  AwardsTicket(filled: i < detail.ticketCount),
            ],
          ),
          Text.rich(_status(), style: awardsBold(14, 20)),
        ],
      ),
    );
  }
}

class AwardsHowTo extends StatelessWidget {
  final int need;
  final int maxTickets;

  /// 번호 없이 아래에 덧붙이는 안내(지난 회차 당첨자 제외 등). 없으면 두지 않는다.
  final String? note;

  /// 로그인 안내·버튼을 이 박스 맨 아래에 붙일지(비로그인일 때만). 흩어져 있던 로그인 CTA를 여기로 모은다.
  final bool needsLogin;
  final VoidCallback? onLogin;
  /// 'individual' = 완주·응모권 2줄, 'crew' = 크루 100회 1줄, 'all' = 3줄 전부.
  final String scope;

  /// 옆 경품 카드와 높이를 맞춰 늘어날 때(태블릿·PC) true — 단계마다 흰 칸으로 나눠
  /// 남는 높이를 고르게 채운다. 짧은 단계 두 줄 아래가 텅 비어 어색하던 자리.
  final bool fill;
  const AwardsHowTo({
    super.key,
    required this.need,
    required this.maxTickets,
    this.scope = 'all',
    this.note,
    this.needsLogin = false,
    this.onLogin,
    this.fill = false,
  });

  Widget _badge(int n, double size) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kAwardsButtonGradient),
        child: Text('$n', style: awardsBold(size >= 24 ? 13 : 11, 14, color: Colors.white)),
      );

  /// [fill]용 단계 칸 — 흰 바탕 · 라운드 10, 번호와 문구를 세로 가운데에.
  Widget _stepTile(int i, String text) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _badge(i + 1, 26),
              const SizedBox(width: 12),
              Expanded(child: Text(awardsKeepWords(text), style: awardsBold(14, 21))),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final baseRows = [
      '라이브온을 켜고 휘닉스파크 슬로프를 끝까지 내려오면 완주 1회',
      '한 슬로프를 $need회 완주하면 응모권 1장, 1인\u00a0최대\u00a0$maxTickets장',
      '크루는 1인 최대 10회씩 기여해 100회를 채우면 크루 응모권 1장',
    ];
    // 개인전=완주·응모권. 크루전=완주방법(개인 1번 복사)+크루 목표+크루장 응모.
    final rows = switch (scope) {
      'individual' => baseRows.sublist(0, 2),
      'crew' => [baseRows[0], baseRows[2], '응모는 크루장이 할 수 있어요'],
      _ => baseRows,
    };
    return Container(
      padding: awardsCardPadding(context),
      decoration: BoxDecoration(
        color: kAwardsPale,
        borderRadius: BorderRadius.circular(kAwardsRadius),
      ),
      child: Column(
        crossAxisAlignment: fill ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
        spacing: fill ? 8 : 6,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: fill ? 4 : 0),
            child: Text(
            switch (scope) {
              'individual' => '시즌 어워즈 개인전 참여 방법',
              'crew' => '시즌 어워즈 크루전 참여 방법',
              _ => '시즌 어워즈 참여 방법',
            },
            style: awardsBold(14, 20),
          ),
          ),
          for (var i = 0; i < rows.length; i++)
            if (fill)
              _stepTile(i, rows[i])
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _badge(i + 1, 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(awardsKeepWords(rows[i]), style: awardsRegular(14, 20))),
                ],
              ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(awardsKeepWords(note!), style: awardsBold(13, 18, color: kAwardsBlueText)),
            ),
          if (needsLogin && onLogin != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(height: 1, color: SDSColor.snowliveBlack.withValues(alpha: 0.06)),
                  const SizedBox(height: 16),
                  // 전체 폭 버튼 위에 왼쪽 정렬 두 줄이 붙어 한쪽으로 쏠려 보였다 →
                  // 버튼과 같은 축(가운데)에 맞추고, 버튼보다 한 단계 가볍게.
                  Text(
                    awardsKeepWords('로그인하면 내 완주 현황과 응모권,\n우리 크루 기록을 볼 수 있어요'),
                    textAlign: TextAlign.center,
                    style: awardsRegular(14, 21, color: const Color(0xFF48556D)),
                  ),
                  const SizedBox(height: 14),
                  AwardsButton(
                    label: '로그인하기',
                    kind: AwardsButtonKind.primary,
                    block: true,
                    onTap: onLogin,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 하단 로고 `SNOWLIVE | phoenix PARK` — PC 237×38 / 태블릿·모바일 168.5×26.5.
class AwardsFooterLogos extends StatelessWidget {
  const AwardsFooterLogos({super.key});

  @override
  Widget build(BuildContext context) {
    final height = context.isDesktop ? 38.0 : 26.5;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: SvgPicture.asset(
          '$_kArt/awards_logo_snowlive_phoenix.svg',
          height: height,
          semanticsLabel: 'SNOWLIVE, phoenix PARK',
        ),
      ),
    );
  }
}
