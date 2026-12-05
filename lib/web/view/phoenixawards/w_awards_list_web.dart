import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:flutter/material.dart';

/// 응모자 명단 탭: 당첨자(추첨 후) → 이의 신청 안내(마감 중) → 개인/크루 세그먼트 →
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
  void didUpdateWidget(covariant AwardsListSection old) {
    super.didUpdateWidget(old);
    // 탭을 바꾸면 뷰모델이 검색어를 비운다 — 입력창도 따라 비운다.
    if (widget.query != _search.text) _search.text = widget.query;
  }

  @override
  void dispose() {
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
                style: SDSTextStyle.bold.copyWith(fontSize: 12.5, color: SDSColor.gray900),
              ),
              TextSpan(
                text: ' · 누락이나 오류가 있으면 고객센터로 알려주세요. 명단 확정 후 ${d.drawDateLabel} 인스타그램 라이브로 추첨해요.',
              ),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        _Segment(
          left: '개인 $soloCount',
          right: '크루 $crewCount',
          leftOn: solo,
          onLeft: () => widget.onListTab(AwardsListTab.solo),
          onRight: () => widget.onListTab(AwardsListTab.crew),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SumBox(
                label: solo ? '응모자' : '응모 크루',
                value: solo ? '$soloCount명' : '$crewCount팀',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SumBox(
                label: solo ? '전체 응모권' : '추첨 인원',
                value: solo ? '${widget.totalTickets}장' : '1팀',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SDSColor.gray100),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, size: 18, color: SDSColor.gray500),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: widget.onQuery,
                  style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray900),
                  cursorHeight: 16,
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: solo ? '닉네임 검색' : '크루명 검색',
                    hintStyle: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray400),
                  ),
                ),
              ),
            ],
          ),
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
                          trailing: _TicketBars(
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
                          sub: '크루원 ${widget.crewApplicants[i].memberCount}명 · 눈사람 완성',
                          trailing: const AwardsFlakeIcon(
                            AwardsFlakeKind.fern,
                            size: 22,
                            color: kAwardsBlue,
                          ),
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

class _Segment extends StatelessWidget {
  final String left;
  final String right;
  final bool leftOn;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  const _Segment({
    required this.left,
    required this.right,
    required this.leftOn,
    required this.onLeft,
    required this.onRight,
  });

  Widget _btn(String label, bool on, VoidCallback onTap) => Expanded(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? SDSColor.snowliveWhite : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: on
                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 3, offset: const Offset(0, 1))]
                    : null,
              ),
              child: Text(
                label,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 14,
                  color: on ? SDSColor.gray900 : SDSColor.gray700,
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFE7EBF1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [_btn(left, leftOn, onLeft), _btn(right, !leftOn, onRight)]),
      );
}

class _SumBox extends StatelessWidget {
  final String label;
  final String value;
  const _SumBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => AwardsCard(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: awardsTiny()),
            Text(
              value,
              style: SDSTextStyle.extraBold.copyWith(
                fontSize: 21,
                height: 1.3,
                color: SDSColor.gray900,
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
  Widget build(BuildContext context) {
    return Container(
      margin: isMe ? const EdgeInsets.symmetric(vertical: 2) : null,
      padding: EdgeInsets.symmetric(horizontal: isMe ? 8 : 4, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFFF2F6FF) : null,
        borderRadius: isMe ? BorderRadius.circular(12) : null,
        border: isMe || isLast
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFEDF0F4))),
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
                  style: SDSTextStyle.bold.copyWith(fontSize: 14.5, height: 1.3, color: SDSColor.gray900),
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

class _TicketBars extends StatelessWidget {
  final int count;
  final int max;
  const _TicketBars({required this.count, required this.max});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var k = 0; k < max; k++) ...[
            if (k > 0) const SizedBox(width: 3),
            Container(
              width: 9,
              height: 13,
              decoration: BoxDecoration(
                color: k < count ? kAwardsBlue : const Color(0xFFE2E6ED),
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
          ],
        ],
      );
}

class _Winners extends StatelessWidget {
  final String title;
  final List<AwardsWinner> winners;
  const _Winners({required this.title, required this.winners});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kAwardsRadius),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kAwardsNavy, Color(0xFF203F84)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: SDSTextStyle.extraBold.copyWith(fontSize: 16, color: Colors.white),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < winners.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: kAwardsGold, shape: BoxShape.circle),
                      child: Text(
                        winners[i].rank?.toString() ?? '★',
                        style: SDSTextStyle.extraBold.copyWith(fontSize: 13, color: SDSColor.gray900),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        winners[i].name,
                        style: SDSTextStyle.bold.copyWith(fontSize: 14, color: Colors.white),
                      ),
                    ),
                    Text(
                      winners[i].prize,
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}
