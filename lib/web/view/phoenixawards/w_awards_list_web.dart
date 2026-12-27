import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:flutter/material.dart';

/// 명단 탭: 이의 신청 안내(마감 중) → 명단 카드 한 장
/// (개인/크루 칩 · 요약 두 칸 · 검색 · 목록 · 개인정보 안내).
class AwardsListSection extends StatefulWidget {
  final AwardsRoundDetail detail;
  final AwardsListTab listTab;
  final String query;
  final List<AwardsApplicant> applicants;
  final List<AwardsCrewApplicant> crewApplicants;
  final int totalTickets;
  final ValueChanged<AwardsListTab> onListTab;
  final ValueChanged<String> onQuery;

  const AwardsListSection({
    super.key,
    required this.detail,
    required this.listTab,
    required this.query,
    required this.applicants,
    required this.crewApplicants,
    required this.totalTickets,
    required this.onListTab,
    required this.onQuery,
  });

  @override
  State<AwardsListSection> createState() => _AwardsListSectionState();
}

class _AwardsListSectionState extends State<AwardsListSection> {
  late final TextEditingController _search = TextEditingController(text: widget.query);

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    if (_search.text != widget.query) widget.onQuery(_search.text);
  }

  @override
  void didUpdateWidget(covariant AwardsListSection old) {
    super.didUpdateWidget(old);
    // 탭을 바꾸면 뷰모델이 검색어를 비운다 — 입력창도 따라 비운다.
    if (widget.query != _search.text) _search.text = widget.query;
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final solo = widget.listTab == AwardsListTab.solo;
    final soloCount = d.applicants.length;
    final crewCount = d.crewApplicants.length;
    final shownCount = solo ? widget.applicants.length : widget.crewApplicants.length;

    final side = awardsCardSide(context);
    final vertical = awardsCardPadding(context).vertical / 2;

    final List<Widget> rows;
    if (shownCount == 0) {
      rows = [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            widget.query.trim().isEmpty ? '아직 응모자가 없어요' : '검색 결과가 없어요',
            textAlign: TextAlign.center,
            style: awardsMuted(),
          ),
        ),
      ];
    } else if (solo) {
      rows = [
        for (var i = 0; i < widget.applicants.length; i++)
          _Row(
            index: _indexLabel(widget.applicants, i, (a) => a.isMe),
            isMe: widget.applicants[i].isMe,
            name: widget.applicants[i].nickname,
            sub: '응모권 ${widget.applicants[i].tickets}장',
            trailing: AwardsDots(
              count: widget.applicants[i].tickets,
              max: d.maxTickets,
              emptyColor:
                  widget.applicants[i].isMe ? const Color(0xFFCFD6E1) : const Color(0xFFDFDFDF),
            ),
            isLast: i == widget.applicants.length - 1,
          ),
      ];
    } else {
      rows = [
        for (var i = 0; i < widget.crewApplicants.length; i++)
          _Row(
            index: _indexLabel(widget.crewApplicants, i, (a) => a.isMe),
            isMe: widget.crewApplicants[i].isMe,
            name: widget.crewApplicants[i].name,
            sub: '크루원 ${widget.crewApplicants[i].memberCount}명 · 100회 달성',
            trailing: Text('응모권 1장', style: awardsTiny(color: SDSColor.gray700)),
            isLast: i == widget.crewApplicants.length - 1,
          ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: kAwardsGap,
      children: [
        if (d.phase == AwardsPhase.closed)
          AwardsNotice(
            text: TextSpan(children: [
              TextSpan(
                text: awardsKeepWords('이의 신청 ${d.objectionPeriodLabel}'),
                style: awardsBold(14, 20),
              ),
              TextSpan(
                text: awardsKeepWords(
                    ' · 누락이나 오류가 있으면 고객센터로 알려주세요. 명단 확정 후 ${d.drawDateLabel} 인스타그램 라이브로 추첨해요.'),
              ),
            ]),
          ),
        AwardsCard(
          padding: EdgeInsets.symmetric(horizontal: side, vertical: vertical),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AwardsChips<AwardsListTab>(
                values: AwardsListTab.values,
                selected: widget.listTab,
                labelOf: (t) => t == AwardsListTab.solo ? '개인 $soloCount' : '크루 $crewCount',
                onSelected: widget.onListTab,
                size: AwardsChipSize.small,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat(
                    label: solo ? '응모자' : '응모 크루',
                    value: solo ? '$soloCount명' : '$crewCount팀',
                  ),
                  Container(width: 1, height: 30, color: const Color(0xFFD9D9D9)),
                  _Stat(
                    label: solo ? '전체 응모권' : '추첨',
                    value: solo ? '${widget.totalTickets}장' : '1팀',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SearchField(controller: _search, hint: solo ? '닉네임 검색' : '크루명 검색'),
              const SizedBox(height: 16),
              ...rows,
              const SizedBox(height: 12),
              Text(
                awardsKeepWords(
                    '명단에는 닉네임·크루명과 응모권 수만 공개돼요.${context.screenType == WebScreenType.mobile ? '\n' : ' '}이름과 연락처는 공개되지 않아요.'),
                style: awardsTiny(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 내 줄은 `MY`, 나머지는 1부터(내 줄은 번호에서 뺀다 — 검색 중에도 동일).
  String _indexLabel<T>(List<T> items, int i, bool Function(T) isMe) {
    if (isMe(items[i])) return 'MY';
    var n = 0;
    for (var k = 0; k <= i; k++) {
      if (!isMe(items[k])) n++;
    }
    return '$n';
  }
}

/// 요약 한 칸 — 라벨 아래 숫자, 가운데 정렬.
class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          spacing: 2,
          children: [
            Text(label, style: awardsTiny()),
            Text(value, style: awardsBold(18, 22)),
          ],
        ),
      );
}

/// 명단 검색창 — 높이 44 · 회색 면 · 라운드 8. 글자를 넣을 때마다 바로 걸러진다.
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  const _SearchField({required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: SDSColor.gray50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Image.asset('assets/imgs/icons/icon_search.png', width: 18, height: 18),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.search,
                style: awardsRegular(14, 20),
                // 커서 높이 = 글자 크기 + 2(웹 공통 규칙).
                cursorHeight: 16,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: awardsRegular(14, 20, color: SDSColor.gray500),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
        ),
      );
}

class _Row extends StatelessWidget {
  final String index;
  final bool isMe;
  final String name;
  final String sub;
  final Widget trailing;
  final bool isLast;
  const _Row({
    required this.index,
    required this.isMe,
    required this.name,
    required this.sub,
    required this.trailing,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isMe ? kAwardsPale : null,
          borderRadius: isMe ? BorderRadius.circular(8) : null,
          border:
              isMe || isLast ? null : const Border(bottom: BorderSide(color: SDSColor.gray100)),
        ),
        child: Row(
          spacing: 10,
          children: [
            SizedBox(
              width: 28,
              child: Text(
                index,
                textAlign: TextAlign.center,
                style: awardsBold(12, 16, color: isMe ? SDSColor.snowliveBlue : SDSColor.gray500),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: awardsBold(14, 20)),
                  Text(sub, style: awardsTiny()),
                ],
              ),
            ),
            trailing,
          ],
        ),
      );
}

/// 추첨이 끝난 회차의 당첨자 카드. 탭을 누르지 않아도 보이도록 내 현황 위에 둔다
/// (모바일은 경품 위).
/// 개인/크루 칩은 카드 안에서만 쓰는 상태라 명단 탭의 칩과 따로 움직인다.
class AwardsWinnersCard extends StatefulWidget {
  final AwardsRoundDetail detail;
  const AwardsWinnersCard({super.key, required this.detail});

  @override
  State<AwardsWinnersCard> createState() => _AwardsWinnersCardState();
}

class _AwardsWinnersCardState extends State<AwardsWinnersCard> {
  AwardsListTab _tab = AwardsListTab.solo;

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final items = _tab == AwardsListTab.solo ? d.winners : d.crewWinners;
    return AwardsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AwardsH2('${d.round.label} 당첨자'),
          const SizedBox(height: 12),
          AwardsChips<AwardsListTab>(
            values: AwardsListTab.values,
            selected: _tab,
            labelOf: (t) => t == AwardsListTab.solo
                ? '개인 ${d.winners.length}명'
                : '크루 ${d.crewWinners.length}팀',
            onSelected: (t) => setState(() => _tab = t),
            size: AwardsChipSize.small,
          ),
          const SizedBox(height: 16),
          // 넓은 카드에서 한 줄 목록이면 이름과 상품이 멀어진다 — PC·태블릿은 칸을 나란히 둔다.
          // 모바일은 다섯 칸이 들어갈 폭이 없어 한 줄짜리 칸을 쌓는다.
          if (context.screenType == WebScreenType.mobile)
            Column(
              spacing: 8,
              children: [
                for (final w in items)
                  _tab == AwardsListTab.solo
                      ? _WinnerRow(winner: w)
                      // 크루 경품은 이름이 길어 한 줄에 안 들어간다 — PC와 같은 칸을 쓴다.
                      : SizedBox(width: double.infinity, child: _WinnerTile(winner: w)),
              ],
            )
          else
            Row(
              spacing: context.isDesktop ? 10 : 8,
              children: [for (final w in items) Expanded(child: _WinnerTile(winner: w))],
            ),
        ],
      ),
    );
  }
}

/// 다음 회차를 보는 동안 지난 회차 당첨자로 보내는 한 줄 배너.
/// 당첨자 카드를 그대로 두면 지금 회차의 결과로 읽혀서, 여기서는 이동만 시킨다.
class AwardsWinnersBanner extends StatelessWidget {
  final AwardsRound round;
  final VoidCallback onTap;
  const AwardsWinnersBanner({super.key, required this.round, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isMobile = context.screenType == WebScreenType.mobile;
    final month = awardsMonth(round);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : awardsCardSide(context),
            vertical: 14,
          ),
          decoration: BoxDecoration(
            gradient: kAwardsButtonGradient,
            borderRadius: BorderRadius.circular(kAwardsRadius),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  // 좁은 폰에서도 오른쪽 글과 한 줄에 들어가도록 모바일은 짧게 쓴다.
                  isMobile ? '$month 당첨자 발표' : '${round.label} 당첨자가 발표됐어요',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: awardsBold(14, 20, color: SDSColor.snowliveWhite),
                ),
              ),
              const SizedBox(width: 8),
              Text('$month 당첨자 보러가기', style: awardsBold(13, 20, color: SDSColor.snowliveWhite)),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 18, color: SDSColor.snowliveWhite),
            ],
          ),
        ),
      ),
    );
  }
}

String _rankLabel(AwardsWinner w) => w.rank == null ? '당첨' : '${w.rank}등';

/// PC·태블릿 당첨자 한 칸: 등수 · 이름 · 상품 뱃지를 가운데로 쌓는다. 배경은 모든 등수가 같다.
/// 칸보다 긴 이름·상품은 자르지 않고 줄여서 보여 준다.
class _WinnerTile extends StatelessWidget {
  final AwardsWinner winner;
  const _WinnerTile({required this.winner});

  @override
  Widget build(BuildContext context) => Container(
        // 태블릿 칸은 좁아서 상품 뱃지가 줄지 않게 좌우 여백을 덜어 낸다.
        padding: EdgeInsets.symmetric(horizontal: context.isDesktop ? 8 : 4, vertical: 22),
        decoration: BoxDecoration(
          color: kAwardsPrizeTile,
          borderRadius: BorderRadius.circular(kAwardsRadius),
        ),
        child: Column(
          children: [
            Text(_rankLabel(winner), style: awardsBold(16, 20, color: kAwardsBlueText)),
            const SizedBox(height: 8),
            // 글자가 줄어도 칸 높이가 서로 같도록 높이를 고정한다.
            SizedBox(
              height: 26,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(winner.name, maxLines: 1, style: awardsBold(20, 26)),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: _PrizeBadge.height,
              child: FittedBox(fit: BoxFit.scaleDown, child: _PrizeBadge(winner.prize)),
            ),
          ],
        ),
      );
}

/// 상품 뱃지 — 버튼과 같은 그라데이션, 버튼과 헷갈리지 않게 알약 모양.
class _PrizeBadge extends StatelessWidget {
  static const double height = 30;

  final String text;
  const _PrizeBadge(this.text);

  @override
  Widget build(BuildContext context) {
    final compact = context.isTabletOrMobile;
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
      decoration: BoxDecoration(
        gradient: kAwardsButtonGradient,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Align(
        widthFactor: 1,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: awardsBold(compact ? 13 : 14, 20, color: SDSColor.snowliveWhite),
        ),
      ),
    );
  }
}

/// 모바일 당첨자 한 줄 칸. 상품 뱃지는 오른쪽 끝에 맞춘다.
/// 이름과 뱃지가 한 줄에 다 안 들어가면 이름을 자르지 않고 뱃지를 아래로 내린다.
class _WinnerRow extends StatelessWidget {
  final AwardsWinner winner;
  const _WinnerRow({required this.winner});

  @override
  Widget build(BuildContext context) {
    // 등수·이름은 뱃지와 같은 높이 안에서 가운데를 맞춘다.
    const height = _PrizeBadge.height;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 12, 16),
      decoration: BoxDecoration(
        color: kAwardsPrizeTile,
        borderRadius: BorderRadius.circular(kAwardsRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Container(
            width: 34,
            height: height,
            alignment: Alignment.centerLeft,
            child: Text(_rankLabel(winner), style: awardsBold(16, 24, color: kAwardsBlueText)),
          ),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                SizedBox(
                  height: height,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: Text(
                      winner.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: awardsBold(18, 24),
                    ),
                  ),
                ),
                _PrizeBadge(winner.prize),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
