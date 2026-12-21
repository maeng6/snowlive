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
  int _tab = 0; // 0=리프트(기본), 1=슬로프
  bool _loading = true;
  ResortStatusData? _data;
  int _reqSeq = 0;

  // 표 컬럼 비율: 이름(절반) : 대기시간 : 주간 : 야간 : 심야.
  // 리프트 4:1:1:1:1, 슬로프 3:1:1:1 (이름이 전체 폭의 절반).
  static const int _nameFlexLift = 4;
  static const int _nameFlexSlope = 3;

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
          const SizedBox(height: 14),
          _tabs(),
        ],
      ),
    );
  }

  Widget _tabs() {
    Widget tab(String label, int v) {
      final active = _tab == v;
      return GestureDetector(
        onTap: () => setState(() => _tab = v),
        child: Text(
          label,
          style: (active ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
            fontSize: 16,
            color: active ? SDSColor.gray900 : SDSColor.gray300,
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        tab('리프트', 0),
        const SizedBox(width: 12),
        Text('|',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 15, color: SDSColor.gray200)),
        const SizedBox(width: 12),
        tab('슬로프', 1),
      ],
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
    final isLift = _tab == 0;
    final rows = isLift ? (d?.lifts ?? const []) : (d?.slopes ?? const []);
    if (rows.isEmpty) {
      return Center(
        child: Text('운영현황 정보가 아직 없어요.',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 14, color: SDSColor.gray500)),
      );
    }
    return Column(
      children: [
        if ((d?.hoursLabel ?? '').isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('운영시간 · ${d!.hoursLabel} 기준',
                  style: SDSTextStyle.regular
                      .copyWith(fontSize: 10, color: SDSColor.gray400)),
            ),
          ),
        _tableHeader(isLift, d?.dayHours ?? '', d?.nightHours ?? '', d?.lateHours ?? ''),
        Container(height: 1, color: SDSColor.gray100),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.only(bottom: 8 + MediaQuery.of(context).padding.bottom),
            itemCount: rows.length,
            separatorBuilder: (_, __) => Container(height: 1, color: SDSColor.gray50),
            itemBuilder: (_, i) =>
                isLift ? _liftRow(d!.lifts[i]) : _slopeRow(d!.slopes[i]),
          ),
        ),
      ],
    );
  }

  // 주간/야간/심야 헤더 아래에 스키장 대표 운영시간(있으면)을 작은 회색으로 표기.
  Widget _tableHeader(bool isLift, String dayHours, String nightHours, String lateHours) {
    final s = SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.gray400);
    final hs = SDSTextStyle.regular.copyWith(fontSize: 9, color: SDSColor.gray300);
    Widget col(String label, String hours) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: s),
              if (hours.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(hours,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: hs),
                ),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              flex: isLift ? _nameFlexLift : _nameFlexSlope,
              child: Text(isLift ? '리프트' : '슬로프', style: s)),
          if (isLift)
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('대기시간', style: s),
              ),
            ),
          Expanded(child: col('주간', dayHours)),
          Expanded(child: col('야간', nightHours)),
          Expanded(child: col('심야', lateHours)),
        ],
      ),
    );
  }

  Widget _liftRow(LiftStatusLine l) => _dataRow(
        name: l.name,
        isOpen: l.isOpen,
        day: l.day,
        night: l.night,
        wait: _waitCell(l.waitMin),
      );

  Widget _slopeRow(SlopeStatusLine s) => _dataRow(
        name: s.name,
        isOpen: s.isOpen,
        day: s.day,
        night: s.night,
      );

  Widget _dataRow({
    required String name,
    required bool isOpen,
    bool? day,
    bool? night,
    Widget? wait,
  }) {
    final bool anyOpen = (day == true) || (night == true);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      child: Row(
        children: [
          Expanded(
            flex: wait != null ? _nameFlexLift : _nameFlexSlope,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 15,
                color: isOpen ? SDSColor.gray900 : SDSColor.gray400,
              ),
            ),
          ),
          if (wait != null)
            Expanded(child: Align(alignment: Alignment.centerRight, child: wait)),
          Expanded(child: Center(child: _opText(day, anyOpen))),
          Expanded(child: Center(child: _opText(night, anyOpen))),
          // 심야는 리프트/슬로프별 운영 여부를 수집하지 않아 '-'(심야 시간만 헤더 표기).
          Expanded(
            child: Center(
              child: Text('-',
                  style: SDSTextStyle.regular
                      .copyWith(fontSize: 13, color: SDSColor.gray400)),
            ),
          ),
        ],
      ),
    );
  }

  // 운영중(브랜드블루) / 미운영(다른 시간대 운영 중이면 빨강 강조, 완전 미운영이면 회색).
  Widget _opText(bool? on, bool anyOpen) {
    final bool open = on == true;
    final Color color = open
        ? SDSColor.snowliveBlue
        : (anyOpen ? _waitRed : SDSColor.gray400);
    return Text(
      open ? '운영중' : '미운영',
      style: (open ? SDSTextStyle.bold : SDSTextStyle.regular)
          .copyWith(fontSize: 13, color: color),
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
