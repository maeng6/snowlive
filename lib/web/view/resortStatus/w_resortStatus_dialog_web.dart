import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';
import 'package:com.snowlive/core/api/api_resortStatus.dart';
import 'package:com.snowlive/web/view/home/home_sections_web.dart' show homeResorts;
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/core/widget/w_lift_wait.dart';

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
  // 다이얼로그 높이. 처음 연 스키장의 목록이 길면 다 보이게 한 번만 키우고,
  // 그 뒤 스키장을 바꿔도 유지한다.
  double _dialogHeight = _minDialogHeight;
  bool _heightFixed = false;
  final ScrollController _listScroll = ScrollController();

  int _reqSeq = 0; // 리조트 빠르게 바꿀 때 오래된 응답이 최신을 덮지 않게

  @override
  void initState() {
    super.initState();
    _resort = widget.initialResort;
    _load();
  }

  @override
  void dispose() {
    _listScroll.dispose();
    super.dispose();
  }

  void _fitHeightToList() {
    if (_heightFixed || widget.bottomSheet) return;
    _heightFixed = true;
    if (_resort.index != widget.initialResort.index) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listScroll.hasClients) return;
      final hidden = _listScroll.position.maxScrollExtent;
      if (hidden <= 0) return;
      final shown = _fitHeight(MediaQuery.of(context).size, _dialogHeight);
      if (shown + hidden <= _dialogHeight) return;
      setState(() => _dialogHeight = shown + hidden);
    });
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
    _fitHeightToList();
  }

  Future<void> _pickResort() async {
    // 앵커 드롭다운(LayerLink) 대신 앵커 없는 모달을 쓴다 — 이 다이얼로그는
    // _ModalOpenTransition(Opacity+Transform) 안에 떠 있어서, 그 안에 LeaderLayer
    // (CompositedTransformTarget)를 두면 CanvasKit paint에서 레이어 타입 캐스트가
    // 터진다.
    final sheet = widget.bottomSheet;
    final picked = await showWebOverlayModal<ResortModel>(
      context: context,
      alignment: sheet ? Alignment.bottomCenter : Alignment.center,
      padding: sheet ? EdgeInsets.zero : const EdgeInsets.all(24),
      builder: (ctx, close) {
        final size = MediaQuery.of(ctx).size;
        // 제목 47 + 12곳 × 44 + 아래 여백 12. 뒤의 창이 더 크면 그 높이로 덮는다.
        final height = sheet
            ? size.height * _heightFactor
            : _fitHeight(size, math.max(587, _dialogHeight));
        return Material(
          type: MaterialType.transparency,
          child: Container(
            width: sheet ? size.width : _dialogWidth(size),
            height: height,
            decoration: BoxDecoration(
              color: SDSColor.snowliveWhite,
              borderRadius: _radius,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sheet) _grabHandle(),
                Expanded(
                  child: LiftWaitResortPicker(
                    resorts: homeResorts,
                    selected: _resort,
                    bottomInset:
                        sheet ? MediaQuery.of(ctx).padding.bottom : 12,
                    onPick: (r) => close(r),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted || picked.index == _resort.index) return;
    setState(() => _resort = picked);
    _load();
  }

  static const double _heightFactor = 0.72;
  static const double _minDialogHeight = 560;

  BorderRadius get _radius => widget.bottomSheet
      ? const BorderRadius.vertical(top: Radius.circular(16))
      : BorderRadius.circular(16);

  // 화면이 낮으면 모달 위아래 여백(24씩)을 뺀 만큼만 쓴다.
  double _fitHeight(Size size, double height) =>
      height.clamp(0.0, size.height - 48);

  double _dialogWidth(Size size) => size.width < 460 ? size.width - 48 : 420;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool sheet = widget.bottomSheet;
    final card = Container(
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: _radius,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sheet) _grabHandle(),
          _header(),
          Expanded(child: _body()),
        ],
      ),
    );

    // Overlay 직삽이라 Material 조상이 없다 → 투명 Material로 감싸고(텍스트 노란
    // 밑줄 폴백 방지), 표면(흰 배경·라운드·클립)은 Container가 그린다. 기본(canvas)
    // Material에 borderRadius+clip을 주면 PhysicalShape 레이어가 생겨 CanvasKit
    // paint에서 타입 캐스트가 터진다 → 기존 웹 팝업과 동일한 패턴으로 통일.
    return Material(
      type: MaterialType.transparency,
      // 스키장을 바꾸거나 불러오는 동안에도 높이가 변하지 않게 고정하고,
      // 넘치는 목록은 본문만 스크롤한다.
      child: AnimatedContainer(
        duration: sheet ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: sheet ? size.width : _dialogWidth(size),
        height: sheet
            ? size.height * _heightFactor
            : _fitHeight(size, _dialogHeight),
        child: card,
      ),
    );
  }

  // 바텀시트 상단 손잡이(끌어내림 affordance).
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
      // 다이얼로그는 X 아이콘이 웹 공통 위치(위 16·오른쪽 16)에 오는 값이다.
      padding: widget.bottomSheet
          ? const EdgeInsets.fromLTRB(20, 1, 5, 4)
          : const EdgeInsets.fromLTRB(20, 2, 7, 4),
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
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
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
                ),
                // 닫기 — WebPopupCloseButton은 Positioned라 Row에 못 넣는다(Stack 전용).
                // Row 흐름에 맞는 인라인 아이콘으로 같은 모양만 재현한다.
                _CloseIcon(onTap: widget.onClose),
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
          child: CircularProgressIndicator(strokeWidth: 2.4, color: SDSColor.gray300),
        ),
      );
    }
    return LiftWaitList(
      lifts: _data?.lifts ?? const [],
      controller: _listScroll,
      bottomInset:
          widget.bottomSheet ? MediaQuery.of(context).padding.bottom : 4,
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
          child: Container(
            width: 44,
            padding: const EdgeInsets.only(top: 10),
            child: const Icon(Icons.close, size: 26, color: SDSColor.gray900),
          ),
        ),
      ),
    );
  }
}
