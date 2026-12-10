import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_web_search_field_web.dart';
import 'package:com.snowlive/web/widget/w_web_stats_bar_web.dart';
import 'package:com.snowlive/web/widget/w_web_text_tabs_web.dart';
import 'package:flutter/material.dart';

/// 응모자 명단 탭: 당첨자(추첨 후) → 이의 신청 안내(마감 중) → 개인/크루 탭 →
/// 요약 두 칸 → 검색 → 목록 → 개인정보 안내.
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
    // 공용 검색창은 onSubmitted만 있어 글자 입력마다 걸러지도록 컨트롤러를 듣는다.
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.phase == AwardsPhase.drawn) ...[
          _Winners(
            title: solo ? '${d.round.label} 개인 당첨자' : '${d.round.label} 크루 당첨',
            winners: solo ? d.winners : d.crewWinners,
          ),
          const SizedBox(height: 12),
        ],
        if (d.phase == AwardsPhase.closed) ...[
          AwardsNotice(
            text: TextSpan(children: [
              TextSpan(
                text: '이의 신청 ${d.objectionPeriodLabel}',
                style: SDSTextStyle.bold.copyWith(color: SDSColor.gray900),
              ),
              TextSpan(
                text: ' · 누락이나 오류가 있으면 고객센터로 알려주세요. 명단 확정 후 ${d.drawDateLabel} 인스타그램 라이브로 추첨해요.',
              ),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        WebTextTabs<AwardsListTab>(
          values: AwardsListTab.values,
          selected: widget.listTab,
          labelOf: (t) => t == AwardsListTab.solo ? '개인 $soloCount' : '크루 $crewCount',
          onSelected: widget.onListTab,
          fontSize: 16,
          inactiveBold: true,
          inactiveColor: SDSColor.gray200,
          lineDivider: true,
          dividerGap: 10,
        ),
        const SizedBox(height: 12),
        WebStatsBar(
          items: [
            WebStatItem(label: solo ? '응모자' : '응모 크루', value: solo ? '$soloCount명' : '$crewCount팀'),
            WebStatItem(
              label: solo ? '전체 응모권' : '추첨',
              value: solo ? '${widget.totalTickets}장' : '1팀',
            ),
          ],
        ),
        const SizedBox(height: 10),
        WebSearchField(
          controller: _search,
          hint: solo ? '닉네임 검색' : '크루명 검색',
          onSubmitted: widget.onQuery,
          borderRadius: 8,
        ),
        const SizedBox(height: 10),
        AwardsCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: shownCount == 0
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    widget.query.trim().isEmpty ? '아직 응모자가 없어요' : '검색 결과가 없어요',
                    textAlign: TextAlign.center,
                    style: awardsMuted(),
                  ),
                )
              : Column(
                  children: [
                    if (solo)
                      for (var i = 0; i < widget.applicants.length; i++)
                        _Row(
                          index: _indexLabel(widget.applicants, i, (a) => a.isMe),
                          isMe: widget.applicants[i].isMe,
                          name: widget.applicants[i].nickname,
                          sub: '응모권 ${widget.applicants[i].tickets}장',
                          trailing: AwardsDots(
                            count: widget.applicants[i].tickets,
                            max: d.maxTickets,
                          ),
                          isLast: i == widget.applicants.length - 1,
                        )
                    else
                      for (var i = 0; i < widget.crewApplicants.length; i++)
                        _Row(
                          index: _indexLabel(widget.crewApplicants, i, (a) => a.isMe),
                          isMe: widget.crewApplicants[i].isMe,
                          name: widget.crewApplicants[i].name,
                          sub: '크루원 ${widget.crewApplicants[i].memberCount}명 · 100회 달성',
                          trailing: Text('응모권 1장', style: awardsTiny(color: SDSColor.gray700)),
                          isLast: i == widget.crewApplicants.length - 1,
                        ),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        Text(
          '명단에는 닉네임·크루명과 응모권 수만 공개돼요. 이름과 연락처는 공개되지 않아요.',
          style: awardsTiny(),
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
  Widget build(BuildContext context) {
    return Container(
      margin: isMe ? const EdgeInsets.symmetric(vertical: 2) : null,
      padding: EdgeInsets.symmetric(horizontal: isMe ? 8 : 4, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? SDSColor.gray50 : null,
        borderRadius: isMe ? BorderRadius.circular(8) : null,
        border: isMe || isLast ? null : const Border(bottom: BorderSide(color: SDSColor.gray100)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              index,
              textAlign: TextAlign.center,
              style: SDSTextStyle.bold.copyWith(fontSize: 12, color: SDSColor.gray500),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                ),
                const SizedBox(height: 2),
                Text(sub, style: awardsTiny()),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }
}

class _Winners extends StatelessWidget {
  final String title;
  final List<AwardsWinner> winners;
  const _Winners({required this.title, required this.winners});

  @override
  Widget build(BuildContext context) => AwardsCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AwardsH2(title),
            const SizedBox(height: 6),
            for (var i = 0; i < winners.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  border: i == 0 ? null : const Border(top: BorderSide(color: SDSColor.gray100)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        winners[i].rank == null ? '당첨' : '${winners[i].rank}등',
                        style: SDSTextStyle.bold.copyWith(fontSize: 13, height: 16 / 13, color: SDSColor.gray500),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        winners[i].name,
                        style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 20 / 14, color: SDSColor.gray900),
                      ),
                    ),
                    Text(
                      winners[i].prize,
                      style: SDSTextStyle.regular.copyWith(fontSize: 13, height: 16 / 13, color: SDSColor.gray600),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}
