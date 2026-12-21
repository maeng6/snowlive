import 'package:flutter/material.dart';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';
import 'package:com.snowlive/core/api/api_resortStatus.dart';
import 'package:com.snowlive/web/view/home/home_sections_web.dart' show homeResorts;
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';

/// 리조트 리프트 대기시간 다이얼로그 — 웹.
///
/// 홈 '대기시간' 링크가 이 다이얼로그를 띄운다. 기본은 [initialResort]
/// (홈에서 선택된 스키장), 내부 드롭다운으로 다른 스키장을 골라 재조회할 수 있다.
/// 모든 UI 요소(오버레이 모달·닫기버튼·텍스트탭·필터메뉴·SDS 토큰)는 기존 것을 재사용.
Future<void> showResortStatusDialog(
  BuildContext context, {
  required ResortModel initialResort,
}) {
  // 모바일 사이즈에서는 하단 바텀시트, 그 외(태블릿·데스크탑)는 중앙 다이얼로그.
  final bool sheet = context.screenType == WebScreenType.mobile;
  return showWebOverlayModal<void>(
    context: context,
    alignment: sheet ? Alignment.bottomCenter : Alignment.center,
    padding: sheet ? EdgeInsets.zero : const EdgeInsets.all(24),
    builder: (ctx, close) => _ResortStatusDialog(
      initialResort: initialResort,
      onClose: () => close(),
      bottomSheet: sheet,
    ),
  );
}

class _ResortStatusDialog extends StatefulWidget {
  final ResortModel initialResort;
  final VoidCallback onClose;
  final bool bottomSheet;

  const _ResortStatusDialog({
    required this.initialResort,
    required this.onClose,
    this.bottomSheet = false,
  });

  @override
  State<_ResortStatusDialog> createState() => _ResortStatusDialogState();
}

class _ResortStatusDialogState extends State<_ResortStatusDialog> {
  late ResortModel _resort;
  bool _loading = true;
  ResortStatusData? _data;
  int _reqSeq = 0; // 리조트 빠르게 바꿀 때 오래된 응답이 최신을 덮지 않게

  @override
  void initState() {
    super.initState();
    _resort = widget.initialResort;
    _load();
  }

  Future<void> _load() async {
    final seq = ++_reqSeq;
    setState(() => _loading = true);
    final resortId = (_resort.index ?? 0) + 1;
    final data = await ResortStatusAPI.fetchOverview(resortId);
    if (!mounted || seq != _reqSeq) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _pickResort() async {
    final names = [for (final r in homeResorts) r.resortName ?? ''];
    // 앵커 드롭다운(LayerLink) 대신 앵커 없는 시트를 쓴다 — 이 다이얼로그는
    // _ModalOpenTransition(Opacity+Transform) 안에 떠 있어서, 그 안에 LeaderLayer
    // (CompositedTransformTarget)를 두면 CanvasKit paint에서 레이어 타입 캐스트가
    // 터진다. 시트는 화면 중앙 모달로 띄워 데스크탑/모바일 공통으로 쓴다.
    final picked = await showWebFilterSheet<String>(
      context: context,
      values: names,
      labelOf: (n) => n,
      title: '스키장 선택',
      showTitle: true,
      centerOnTablet: true,
      centerOnDesktop: true,
    );
    if (picked == null || !mounted) return;
    for (final r in homeResorts) {
      if (r.resortName == picked) {
        if (r.index != _resort.index) {
          setState(() => _resort = r);
          _load();
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool sheet = widget.bottomSheet;
    final BorderRadius radius = sheet
        ? const BorderRadius.vertical(top: Radius.circular(18))
        : BorderRadius.circular(16);

    final card = Container(
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: radius,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        // 바텀시트는 고정 높이를 꽉 채우고(탭 전환해도 높이 불변), 본문이 스크롤.
        // 다이얼로그는 내용만큼(min).
        mainAxisSize: sheet ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sheet) _grabHandle(),
          _header(),
          Container(height: 1, color: SDSColor.gray100),
          sheet ? Expanded(child: _body()) : Flexible(child: _body()),
        ],
      ),
    );

    // Overlay 직삽이라 Material 조상이 없다 → 투명 Material로 감싸고(텍스트 노란
    // 밑줄 폴백 방지), 표면(흰 배경·라운드·클립)은 Container가 그린다. 기본(canvas)
    // Material에 borderRadius+clip을 주면 PhysicalShape 레이어가 생겨 CanvasKit
    // paint에서 타입 캐스트가 터진다 → 기존 웹 팝업과 동일한 패턴으로 통일.
    return Material(
      type: MaterialType.transparency,
      // 바텀시트: 화면 전폭 + 고정 높이(탭 선택과 무관하게 항상 같은 높이).
      child: sheet
          ? SizedBox(
              width: size.width,
              height: size.height * 0.72,
              child: card,
            )
          : ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: size.width < 460 ? size.width - 48 : 420,
                maxHeight: size.height * 0.72,
              ),
              child: card,
            ),
    );
  }

  // 바텀시트 상단 손잡이(끌어내림 affordance).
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
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 스키장 드롭다운 트리거(탭하면 중앙 시트로 스키장 선택).
              Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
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
              ),
              // 닫기 — WebPopupCloseButton은 Positioned라 Row에 못 넣는다(Stack 전용).
              // Row 흐름에 맞는 인라인 아이콘으로 같은 모양만 재현한다.
              _CloseIcon(onTap: widget.onClose),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '리프트 대기시간',
            style: SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray500),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const SizedBox(
        height: 220,
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: SDSColor.gray300),
          ),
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
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            '리프트 대기시간 정보가 아직 없어요.',
            style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500),
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tableHeader(),
        Container(height: 1, color: SDSColor.gray100),
        Flexible(
          child: ListView.separated(
            padding: EdgeInsets.only(
              bottom: 8 +
                  (widget.bottomSheet
                      ? MediaQuery.of(context).padding.bottom
                      : 0),
            ),
            shrinkWrap: true,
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

  // 대기시간 신호색: ≤5분 초록 / 5~10분 노랑 / >10분 빨강.
  static const Color _waitGreen = Color(0xFF17B26A);
  static const Color _waitAmber = Color(0xFFF59E0B);
  static const Color _waitRed = Color(0xFFE5484D);

  // 대기시간: 있으면 신호색 텍스트, 없으면 '-'(회색).
  //  - 30분 이상: '30분+'
  //  - 1분 미만: '1분 미만'
  //  - 그 외: 'N분'(일의 자리 반올림)
  Widget _waitCell(double? waitMin) {
    if (waitMin == null) {
      return Text(
        '-',
        maxLines: 1,
        style: SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray400),
      );
    }
    final Color c = waitMin <= 5
        ? _waitGreen
        : (waitMin <= 10 ? _waitAmber : _waitRed);
    final String label = waitMin >= 30
        ? '30분+'
        : (waitMin < 1 ? '1분 미만' : '${waitMin.round()}분');
    return Text(
      label,
      style: SDSTextStyle.bold.copyWith(fontSize: 13, color: c),
    );
  }
}

/// Row 흐름에 들어가는 닫기 아이콘(WebPopupCloseButton의 생김새만 재현, Positioned 없음).
class _CloseIcon extends StatefulWidget {
  final VoidCallback onTap;
  const _CloseIcon({required this.onTap});

  @override
  State<_CloseIcon> createState() => _CloseIconState();
}

class _CloseIconState extends State<_CloseIcon> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedOpacity(
          opacity: _hovered ? 1 : 0.5,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: const Icon(Icons.close, size: 26, color: SDSColor.gray900),
        ),
      ),
    );
  }
}
