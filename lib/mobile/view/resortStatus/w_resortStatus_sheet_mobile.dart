import 'package:flutter/material.dart';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';
import 'package:com.snowlive/core/api/api_resortStatus.dart';

/// 스키장 운영현황(슬로프/리프트) + 리프트 대기시간 바텀시트 — 앱.
///
/// 웹 모바일 바텀시트(w_resortStatus_dialog_web.dart)와 **동일 UI/동작**.
/// 코어 모델·API(m_resortStatus / api_resortStatus)는 웹과 공유한다.
/// 홈 '슬로프 현황' 버튼이 외부 URL 대신 이 시트를 띄운다.

/// 스키장 선택 목록 — 웹 homeResorts와 동일(알펜시아 index 4 제외).
List<ResortModel> _statusResorts() =>
    resortList.where((r) => r.index != 4).toList();

/// 홈 선택 스키장명(instant_resort_name)으로 ResortModel을 찾는다(없으면 첫 스키장).
ResortModel resortStatusResolveByName(String? name) {
  final n = (name ?? '').trim();
  if (n.isNotEmpty) {
    for (final r in _statusResorts()) {
      if (r.resortName == n || r.resortNickname == n) return r;
    }
  }
  return _statusResorts().first;
}

Future<void> showResortStatusSheet(
  BuildContext context, {
  required ResortModel initialResort,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ResortStatusSheet(initialResort: initialResort),
  );
}

class _ResortStatusSheet extends StatefulWidget {
  final ResortModel initialResort;
  const _ResortStatusSheet({required this.initialResort});

  @override
  State<_ResortStatusSheet> createState() => _ResortStatusSheetState();
}

class _ResortStatusSheetState extends State<_ResortStatusSheet> {
  late ResortModel _resort;
  bool _loading = true;
  ResortStatusData? _data;
  int _reqSeq = 0;

  // 대기시간 신호색(웹과 동일): ≤5분 초록 / 5~10분 노랑 / >10분 빨강.
  static const Color _waitGreen = Color(0xFF17B26A);
  static const Color _waitAmber = Color(0xFFF59E0B);
  static const Color _waitRed = Color(0xFFE5484D);

  @override
  void initState() {
    super.initState();
    _resort = widget.initialResort;
    _load();
  }

  Future<void> _load() async {
    final seq = ++_reqSeq;
    setState(() => _loading = true);
    final data = await ResortStatusAPI.fetchOverview((_resort.index ?? 0) + 1);
    if (!mounted || seq != _reqSeq) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _pickResort() async {
    final list = _statusResorts();
    final picked = await showModalBottomSheet<ResortModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final size = MediaQuery.of(ctx).size;
        return Container(
          constraints: BoxConstraints(maxHeight: size.height * 0.6),
          decoration: const BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _grabHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('스키장 선택',
                      style: SDSTextStyle.regular
                          .copyWith(fontSize: 13, color: SDSColor.gray500)),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    final sel = r.index == _resort.index;
                    return InkWell(
                      onTap: () => Navigator.of(ctx).pop(r),
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        child: Text(
                          r.resortName ?? '',
                          style: SDSTextStyle.bold.copyWith(
                            fontSize: 16,
                            color: sel ? SDSColor.snowliveBlue : SDSColor.gray900,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(height: MediaQuery.of(ctx).padding.bottom + 8),
            ],
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    if (picked.index != _resort.index) {
      setState(() => _resort = picked);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Container(
      // 고정 높이(탭 선택과 무관하게 항상 같은 높이) + 상단만 라운드.
      height: size.height * 0.72,
      decoration: const BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _grabHandle(),
          _header(),
          Container(height: 1, color: SDSColor.gray100),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _grabHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: SDSColor.gray200,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _pickResort,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _resort.resortName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SDSTextStyle.bold
                              .copyWith(fontSize: 18, color: SDSColor.gray900),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down,
                          size: 20, color: SDSColor.gray900),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: const Icon(Icons.close, size: 26, color: SDSColor.gray900),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '리프트 대기시간',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 13, color: SDSColor.gray500),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
              strokeWidth: 2.4, color: SDSColor.gray300),
        ),
      );
    }
    final d = _data;
    // 대기시간 데이터 있는 리프트 먼저(데이터 있는 순), 그 다음 운영중, 그 다음 이름순.
    final lifts = [...(d?.lifts ?? const <LiftStatusLine>[])]..sort((a, b) {
        if (a.hasWait != b.hasWait) return a.hasWait ? -1 : 1;
        if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
        return a.name.compareTo(b.name);
      });
    if (lifts.isEmpty) {
      return Center(
        child: Text('리프트 대기시간 정보가 아직 없어요.',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 14, color: SDSColor.gray500)),
      );
    }
    return Column(
      children: [
        _tableHeader(),
        Container(height: 1, color: SDSColor.gray100),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.only(bottom: 8 + MediaQuery.of(context).padding.bottom),
            itemCount: (lifts.length + 1) ~/ 2,
            separatorBuilder: (_, __) => Container(height: 1, color: SDSColor.gray50),
            itemBuilder: (_, i) {
              final left = lifts[i * 2];
              final right = (i * 2 + 1 < lifts.length) ? lifts[i * 2 + 1] : null;
              return _liftPairRow(left, right);
            },
          ),
        ),
      ],
    );
  }

  // 표 머리글: [리프트 … 대기시간] 2단.
  Widget _tableHeader() {
    final s = SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.gray400);
    Widget group() => Row(
          children: [
            Expanded(child: Text('리프트', style: s)),
            const SizedBox(width: 6),
            Text('대기시간', style: s),
          ],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Row(
        children: [
          Expanded(child: group()),
          const SizedBox(width: 25),
          Expanded(child: group()),
        ],
      ),
    );
  }

  // 한 줄에 리프트 2개(2단). 오른쪽이 없으면 빈 칸.
  Widget _liftPairRow(LiftStatusLine left, LiftStatusLine? right) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(child: _liftCell(left)),
            const SizedBox(width: 12),
            Container(width: 1, color: SDSColor.gray100),
            const SizedBox(width: 12),
            Expanded(
              child: right == null ? const SizedBox() : _liftCell(right),
            ),
          ],
        ),
      ),
    );
  }

  // 한 칸: 리프트명(왼쪽, 길면 폰트 축소) ↔ 대기시간(오른쪽) 양쪽맞춤.
  Widget _liftCell(LiftStatusLine l) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                l.name,
                maxLines: 1,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 15,
                  color: l.isOpen ? SDSColor.gray900 : SDSColor.gray400,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _waitCell(l.waitMin),
      ],
    );
  }

  // 대기시간: 있으면 신호색 텍스트, 없으면 '-'(회색).
  //  - 30분 이상: '30분+' / 1분 미만: '1분 미만' / 그 외: 'N분'(일의 자리 반올림)
  Widget _waitCell(double? waitMin) {
    if (waitMin == null) {
      return Text('-',
          style: SDSTextStyle.regular
              .copyWith(fontSize: 13, color: SDSColor.gray400));
    }
    final Color c =
        waitMin <= 5 ? _waitGreen : (waitMin <= 10 ? _waitAmber : _waitRed);
    final String label = waitMin >= 30
        ? '30분+'
        : (waitMin < 1 ? '1분 미만' : '${waitMin.round()}분');
    return Text(label,
        style: SDSTextStyle.bold.copyWith(fontSize: 13, color: c));
  }
}

/// 홈 '슬로프 현황' 아이콘 우상단에 붙는 빨간 깜빡이 점.
/// [resortId]에 대기시간 데이터가 하나라도 있으면 표시한다(없으면 아무것도 안 그림).
/// 스키장이 바뀌면 상위에서 `key: ValueKey(resortId)`로 리마운트해 재조회.
class ResortStatusWaitDot extends StatefulWidget {
  final int resortId;
  const ResortStatusWaitDot({super.key, required this.resortId});

  @override
  State<ResortStatusWaitDot> createState() => _ResortStatusWaitDotState();
}

class _ResortStatusWaitDotState extends State<ResortStatusWaitDot>
    with SingleTickerProviderStateMixin {
  static const Color _red = Color(0xFFFF1A1A);
  bool _show = false;
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _t =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final has = await ResortStatusAPI.hasAnyWait(widget.resortId);
    if (!mounted) return;
    setState(() => _show = has);
    if (has) _ctrl.repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    return FadeTransition(
      opacity: Tween<double>(begin: 0.15, end: 1.0).animate(_t),
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: _red,
          shape: BoxShape.circle,
          border: Border.all(color: SDSColor.snowliveWhite, width: 1.2),
          boxShadow: [
            BoxShadow(color: _red.withOpacity(0.9), blurRadius: 2, spreadRadius: 0.2),
          ],
        ),
      ),
    );
  }
}
