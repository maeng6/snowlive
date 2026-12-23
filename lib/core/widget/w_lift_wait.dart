import 'package:flutter/material.dart';

import 'package:com.snowlive/core/api/api_resortStatus.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';

/// 리프트 대기시간 목록 — 앱 시트와 웹 다이얼로그가 같이 쓴다.
/// 대기시간이 있는 리프트는 카드, 없는 리프트는 이름만 두 칸으로 보여준다.
class LiftWaitList extends StatelessWidget {
  final List<LiftStatusLine> lifts;
  final double bottomInset;
  final ScrollController? controller;

  const LiftWaitList({
    super.key,
    required this.lifts,
    this.controller,
    this.bottomInset = 0,
  });

  // 대기시간 카드 색(배경, 시간 글씨): ≤5분 초록 / 5~10분 노랑 / >10분 빨강 / 미운영 회색.
  static const _toneGreen = (bg: Color(0xFFE8F7EF), time: Color(0xFF0B7A47));
  static const _toneAmber = (bg: Color(0xFFFEF3DC), time: Color(0xFFA84B00));
  static const _toneRed = (bg: Color(0xFFFDECEC), time: Color(0xFFC9303A));
  static const _toneClosed = (bg: SDSColor.gray50, time: SDSColor.gray500);

  @override
  Widget build(BuildContext context) {
    if (lifts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text('리프트 대기시간 정보가 아직 없어요.',
              style: SDSTextStyle.regular
                  .copyWith(fontSize: 14, color: SDSColor.gray500)),
        ),
      );
    }
    // 대기시간 있는 리프트 먼저, 그 다음 운영중, 그 다음 이름순.
    final sorted = [...lifts]..sort((a, b) {
        if (a.hasWait != b.hasWait) return a.hasWait ? -1 : 1;
        if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
        return a.name.compareTo(b.name);
      });
    final timed = sorted.where((l) => l.hasWait).toList();
    final untimed = sorted.where((l) => !l.hasWait).toList();
    return ListView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
      children: [
        if (timed.isEmpty)
          _noWaitNotice()
        else if (timed.length == 1)
          _waitCardWide(timed.first)
        else
          for (int i = 0; i < timed.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: _waitCardRow(
                  timed[i], i + 1 < timed.length ? timed[i + 1] : null),
            ),
        // 줄마다 위아래 여백 7이 있어 카드와의 간격은 12만 더한다.
        if (untimed.isNotEmpty) const SizedBox(height: 12),
        for (int i = 0; i < untimed.length; i += 2)
          _untimedRow(
              untimed[i], i + 1 < untimed.length ? untimed[i + 1] : null),
      ],
    );
  }

  // 운영 정보를 공개하지 않는 스키장은 종료로 보지 않는다.
  bool _isClosed(LiftStatusLine l) => !l.isOpen && !l.isUnknown;

  ({Color bg, Color time}) _tone(LiftStatusLine l) {
    if (_isClosed(l)) return _toneClosed;
    final m = l.waitMin!;
    return m <= 5 ? _toneGreen : (m <= 10 ? _toneAmber : _toneRed);
  }

  // 30분 이상: '30분+' / 1분 미만: '1분 미만' / 그 외: 'N분'(일의 자리 반올림)
  String _waitLabel(double m) =>
      m >= 30 ? '30분+' : (m < 1 ? '1분 미만' : '${m.round()}분');

  // 칸보다 긴 이름만 글자를 줄여 한 줄에 맞춘다.
  Widget _fitText(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, style: style),
      );

  Widget _cardName(LiftStatusLine l, double fontSize) => _fitText(
        l.name,
        SDSTextStyle.bold.copyWith(
          fontSize: fontSize,
          height: 1.4,
          color: _isClosed(l) ? SDSColor.gray500 : SDSColor.gray900,
        ),
      );

  Widget _cardTime(LiftStatusLine l) => Text(
        _waitLabel(l.waitMin!),
        maxLines: 1,
        style: SDSTextStyle.bold
            .copyWith(fontSize: 20, height: 1.4, color: _tone(l).time),
      );

  // 대기시간이 있는 리프트 카드 2개. 오른쪽이 없으면 빈 칸.
  Widget _waitCardRow(LiftStatusLine left, LiftStatusLine? right) {
    return Row(
      children: [
        Expanded(child: _waitCard(left)),
        const SizedBox(width: 8),
        Expanded(child: right == null ? const SizedBox() : _waitCard(right)),
      ],
    );
  }

  Widget _waitCard(LiftStatusLine l) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _tone(l).bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardName(l, 14),
          const SizedBox(height: 2),
          _cardTime(l),
        ],
      ),
    );
  }

  // 대기시간이 있는 리프트가 하나뿐일 때: 가로로 넓은 카드.
  Widget _waitCardWide(LiftStatusLine l) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: _tone(l).bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(child: _cardName(l, 16)),
          const SizedBox(width: 12),
          _cardTime(l),
        ],
      ),
    );
  }

  // 대기시간이 있는 리프트가 하나도 없을 때 카드 자리에 두는 안내.
  Widget _noWaitNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SDSColor.gray50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '지금은 대기시간 정보가 없어요',
        textAlign: TextAlign.center,
        style: SDSTextStyle.regular
            .copyWith(fontSize: 14, height: 1.4, color: SDSColor.gray600),
      ),
    );
  }

  // 대기시간이 없는 리프트 2개. 오른쪽이 없으면 빈 칸.
  // 칸 간격은 위 카드와 같은 8이라 오른쪽 이름이 오른쪽 카드 왼쪽 끝에 맞는다.
  Widget _untimedRow(LiftStatusLine left, LiftStatusLine? right) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(child: _untimedCell(left)),
          const SizedBox(width: 8),
          Expanded(
              child: right == null ? const SizedBox() : _untimedCell(right)),
        ],
      ),
    );
  }

  // 이름 색으로만 구분: 운영 검정 / 운영 여부 모름 진회색 / 미운영 회색.
  Widget _untimedCell(LiftStatusLine l) => _fitText(
        l.name,
        SDSTextStyle.bold.copyWith(
          fontSize: 14,
          height: 1.4,
          color: l.isOpen
              ? SDSColor.gray900
              : (l.isUnknown ? SDSColor.gray700 : SDSColor.gray400),
        ),
      );
}

/// 스키장 선택 목록(제목 포함) — 높이가 정해진 부모 안에 넣는다.
class LiftWaitResortPicker extends StatefulWidget {
  final List<ResortModel> resorts;
  final ResortModel selected;
  final double bottomInset;
  final ValueChanged<ResortModel> onPick;

  const LiftWaitResortPicker({
    super.key,
    required this.resorts,
    required this.selected,
    required this.onPick,
    this.bottomInset = 0,
  });

  @override
  State<LiftWaitResortPicker> createState() => _LiftWaitResortPickerState();
}

class _LiftWaitResortPickerState extends State<LiftWaitResortPicker> {
  late final Future<Set<int>> _waitIds = ResortStatusAPI.fetchResortIdsWithWait();

  @override
  Widget build(BuildContext context) {
    final list = widget.resorts;
    final bottom = widget.bottomInset;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 17, 20, 8),
          child: Text('스키장 선택',
              textAlign: TextAlign.center,
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 16, color: SDSColor.gray900)),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) {
              // 한 화면에 다 들어오도록 줄 높이를 44~48 사이에서 맞춘다.
              final rowHeight = ((box.maxHeight - bottom) / list.length)
                  .clamp(44.0, 48.0)
                  .toDouble();
              return FutureBuilder<Set<int>>(
                future: _waitIds,
                builder: (_, snap) => ListView.builder(
                  padding: EdgeInsets.only(bottom: bottom),
                  itemExtent: rowHeight,
                  itemCount: list.length,
                  itemBuilder: (_, i) => _resortRow(
                    list[i],
                    hasWait: (snap.data ?? const {})
                        .contains((list[i].index ?? 0) + 1),
                    onTap: () => widget.onPick(list[i]),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _resortRow(ResortModel r,
      {required bool hasWait, required VoidCallback onTap}) {
    final sel = r.index == widget.selected.index;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      r.resortName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (sel ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
                        fontSize: 15,
                        color: sel ? SDSColor.snowliveBlue : SDSColor.gray900,
                      ),
                    ),
                  ),
                  if (hasWait) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: LiftWaitList._toneGreen.bg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('대기시간 있음',
                          style: SDSTextStyle.bold
                              .copyWith(fontSize: 12, color: LiftWaitList._toneGreen.time)),
                    ),
                  ],
                ],
              ),
            ),
            if (sel)
              const Icon(Icons.check, size: 22, color: SDSColor.snowliveBlue),
          ],
        ),
      ),
    );
  }
}

/// 대기시간이 있을 때 홈 아이콘에 얹는 깜빡이는 빨간 점.
class LiftWaitDot extends StatefulWidget {
  const LiftWaitDot({super.key});

  @override
  State<LiftWaitDot> createState() => _LiftWaitDotState();
}

class _LiftWaitDotState extends State<LiftWaitDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true);
  late final Animation<double> _t =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.15, end: 1.0).animate(_t),
      child: Container(
        width: 7,
        height: 7,
        decoration: const BoxDecoration(
            color: Color(0xFFFF1A1A), shape: BoxShape.circle),
      ),
    );
  }
}
