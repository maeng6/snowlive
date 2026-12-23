import 'package:flutter/material.dart';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';
import 'package:com.snowlive/core/widget/w_lift_wait.dart';
import 'package:com.snowlive/core/api/api_resortStatus.dart';

/// 스키장 운영현황(슬로프/리프트) + 리프트 대기시간 바텀시트 — 앱.
///
/// 본문(카드·이름 목록)과 스키장 선택은 웹 다이얼로그와 공용 위젯(w_lift_wait.dart)을 쓴다.
/// 홈 '대기시간' 아이콘이 이 시트를 띄운다.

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
  static const double _heightFactor = 0.72;

  late ResortModel _resort;
  bool _loading = true;
  ResortStatusData? _data;
  int _reqSeq = 0;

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
        final bottom = MediaQuery.of(ctx).padding.bottom;
        return Container(
          // 뒤의 현황 시트와 같은 높이로 덮는다.
          height: MediaQuery.of(ctx).size.height * _heightFactor,
          decoration: const BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _grabHandle(),
              Expanded(
                child: LiftWaitResortPicker(
                  resorts: list,
                  selected: _resort,
                  bottomInset: bottom,
                  onPick: (r) => Navigator.of(ctx).pop(r),
                ),
              ),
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
      height: size.height * _heightFactor,
      decoration: const BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _grabHandle(),
          _header(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  // 앱 공통 시트 규격: 상단 라운드 16, 위 여백 12, 핸들 36×4.
  Widget _grabHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 3),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: SDSColor.gray200,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 1, 5, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 스키장 선택·닫기는 누르는 영역을 높이 44로 잡는다. 내용은 아래로 붙여
          // '리프트 대기시간'과의 간격을 6으로 맞춘다.
          SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pickResort,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _resort.resortName ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SDSTextStyle.bold.copyWith(
                                    fontSize: 18, color: SDSColor.gray900),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down,
                                size: 20, color: SDSColor.gray900),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 44,
                    padding: const EdgeInsets.only(top: 10),
                    child: const Icon(Icons.close,
                        size: 26, color: SDSColor.gray900),
                  ),
                ),
              ],
            ),
          ),
          Text(
            '리프트 대기시간',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 15, color: SDSColor.gray600),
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
    return LiftWaitList(
      lifts: _data?.lifts ?? const [],
      bottomInset: MediaQuery.of(context).padding.bottom,
    );
  }
}

/// 홈 '대기시간' 아이콘 우상단에 붙는 빨간 깜빡이 점.
/// [resortId]에 대기시간 데이터가 하나라도 있으면 표시한다(없으면 아무것도 안 그림).
/// 스키장이 바뀌면 상위에서 `key: ValueKey(resortId)`로 리마운트해 재조회.
class ResortStatusWaitDot extends StatefulWidget {
  final int resortId;
  const ResortStatusWaitDot({super.key, required this.resortId});

  @override
  State<ResortStatusWaitDot> createState() => _ResortStatusWaitDotState();
}

class _ResortStatusWaitDotState extends State<ResortStatusWaitDot> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final has = await ResortStatusAPI.hasAnyWait(widget.resortId);
    if (!mounted) return;
    setState(() => _show = has);
  }

  @override
  Widget build(BuildContext context) =>
      _show ? const LiftWaitDot() : const SizedBox.shrink();
}
