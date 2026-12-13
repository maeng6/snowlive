import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:flutter/material.dart';

/// 값 목록 하나를 고르는 공용 메뉴.
///
/// 데스크탑은 앵커에 붙는 드롭다운(딤 없음), 태블릿/모바일은 화면 전체를 덮는 딤 패널.
/// 이 "폭에 따라 형태가 갈리는" 규칙이 지금 필터 pill(중고거래·랭킹), 정렬 pill,
/// 검색바 안의 검색범위 버튼처럼 **트리거 모양이 다른 여러 곳**에서 필요해서,
/// 트리거 위젯과 분리해 여기 모아둔다. 트리거의 생김새는 호출자가 정한다.
///
/// 데스크탑 패널과 딤 패널은 정렬·항목 스타일이 실제로 달라서 하나로 합치지 않고
/// 브레이크포인트로 고른다.
Future<T?> showWebFilterMenu<T>({
  required BuildContext context,
  required LayerLink link,
  required List<T> values,
  required String Function(T value) labelOf,

  /// 항목 활성 여부. null이면 전부 활성(기존 호출자 회귀 없음).
  /// false면 회색 비활성으로 그리고 탭해도 선택되지 않는다.
  bool Function(T value)? enabledOf,

  /// 회색 헤더 문구. null이면 헤더를 그리지 않는다.
  String? title,

  /// 딤 패널에도 헤더를 그릴지. **기본값 false로 두는 게 중요하다** —
  /// true로 통일하면 기존 중고거래·랭킹 바텀시트에 없던 헤더가 생겨 회귀가 된다.
  bool showTitleInSheet = false,

  /// 딤 패널에서 태블릿은 화면 중앙, 모바일은 하단에 붙인다(목업).
  /// 기존 호출자(중고거래·랭킹)는 항상 하단이었으므로 기본값은 false.
  bool centerSheetOnTablet = false,

  /// 태블릿에서도 데스크탑처럼 앵커 드롭다운을 띄울지. 중고거래
  /// 카테고리/거래장소 pill만 true다 — 기본값을 바꾸면 다른 호출자
  /// (랭킹·커뮤니티 등)의 태블릿 딤 시트가 전부 바뀌는 회귀가 된다.
  bool dropdownOnTablet = false,
}) {
  if (context.isDesktop ||
      (dropdownOnTablet && context.screenType == WebScreenType.tablet)) {
    return showWebAnchoredDropdown<T>(
      context: context,
      link: link,
      builder: (_, close, anchorWidth) => WebFilterDropdownPanel<T>(
        title: title,
        values: values,
        labelOf: labelOf,
        enabledOf: enabledOf,
        onPick: close,
        minWidth: anchorWidth,
      ),
    );
  }

  return showWebFilterSheet<T>(
    context: context,
    values: values,
    labelOf: labelOf,
    enabledOf: enabledOf,
    title: title,
    showTitle: showTitleInSheet,
    centerOnTablet: centerSheetOnTablet,
  );
}

/// 딤 패널(바텀시트) 단독 버전. 앵커가 없어서 데스크탑에서도 드롭다운을 띄울 수
/// 없는 자리(전체폭 폼 선택 필드 등)에서 쓴다.
Future<T?> showWebFilterSheet<T>({
  required BuildContext context,
  required List<T> values,
  required String Function(T value) labelOf,
  bool Function(T value)? enabledOf,
  String? title,
  bool showTitle = false,
  bool centerOnTablet = false,

  /// 항목을 좌측 정렬할지. 기존 호출자(중고거래·랭킹·폼 필드)는 모두 중앙 정렬이라
  /// **기본값을 바꾸면 회귀**가 된다. 온보딩 목업의 드롭다운 시트만 좌측 정렬이다.
  bool alignItemsStart = false,

  /// 데스크탑에서도 화면 중앙에 띄울지. 기본값(false)은 하단이다 — 데스크탑에서
  /// 이 함수를 직접 부르는 곳은 앵커를 못 잡는 자리뿐이라 그동안 하단이었다.
  /// 키워드 알림 목업은 데스크탑도 중앙 모달이다.
  bool centerOnDesktop = false,
}) {
  final screenType = context.screenType;
  final centered =
      (centerOnTablet && screenType == WebScreenType.tablet) ||
      (centerOnDesktop && screenType == WebScreenType.desktop);
  // 카드·행 규격은 피그마 comp_popup(62:96775) — 중앙 모달·하단 시트 공통.
  return showWebOverlayModal<T>(
    context: context,
    alignment: centered ? Alignment.center : Alignment.bottomCenter,
    // 바닥에 뜨는 카드는 하단 safe area(홈 인디케이터 등)만큼 더 띄운다.
    padding: EdgeInsets.fromLTRB(
      16,
      16,
      16,
      16 + (centered ? 0 : MediaQuery.of(context).padding.bottom),
    ),
    // Overlay 직삽이라 Material 조상이 없다 — 없으면 텍스트가 노란 밑줄
    // 폴백 스타일로 그려지므로 투명 Material로 감싼다(표면은 Container가 그림).
    builder: (_, close) => Material(
      type: MaterialType.transparency,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 351),
        child: Container(
          decoration: BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SDSColor.gray100),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                offset: const Offset(0, 2),
                blurRadius: 8,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null && showTitle) ...[
                  SizedBox(
                    height: 28,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        style: SDSTextStyle.regular.copyWith(
                          fontSize: 13,
                          color: SDSColor.gray500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                for (var i = 0; i < values.length; i++) ...[
                  // 항목 사이 간격 2 (눈으로 맞춘 확정값).
                  if (i > 0) const SizedBox(height: 2),
                  _FilterSheetRow(
                    label: labelOf(values[i]),
                    alignStart: alignItemsStart,
                    enabled: enabledOf?.call(values[i]) ?? true,
                    onTap: () => close(values[i]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// 시트 항목 한 행 — 높이 44, bold 16 (피그마 62:96780).
/// hover 시 텍스트 60% 투명 즉시 적용(웹 공통 텍스트 hover 규칙).
class _FilterSheetRow extends StatefulWidget {
  final String label;
  final bool alignStart;
  final bool enabled;
  final VoidCallback onTap;

  const _FilterSheetRow({
    required this.label,
    required this.alignStart,
    required this.onTap,
    this.enabled = true,
  });

  @override
  State<_FilterSheetRow> createState() => _FilterSheetRowState();
}

class _FilterSheetRowState extends State<_FilterSheetRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    // 비활성: 회색(gray300) + 클릭 불가(탭 무시, 커서 기본).
    if (!widget.enabled) {
      return Container(
        height: 44,
        alignment:
            widget.alignStart ? Alignment.centerLeft : Alignment.center,
        color: Colors.transparent,
        child: Text(
          widget.label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 16,
            color: SDSColor.gray300,
          ),
        ),
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 44,
          alignment: widget.alignStart
              ? Alignment.centerLeft
              : Alignment.center,
          color: Colors.transparent,
          child: Opacity(
            opacity: _hovered ? 0.6 : 1.0,
            child: Text(
              widget.label,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 16,
                color: SDSColor.gray900,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 데스크탑 앵커 드롭다운 패널. 헤더 한 줄(선택) + 항목 목록.
class WebFilterDropdownPanel<T> extends StatelessWidget {
  final String? title;
  final List<T> values;
  final String Function(T value) labelOf;
  final bool Function(T value)? enabledOf;
  final void Function(T value) onPick;

  /// 최소한 앵커 폭만큼은 확보하고, 항목 라벨이 길면 그만큼 넓어진다.
  final double minWidth;

  const WebFilterDropdownPanel({
    super.key,
    required this.title,
    required this.values,
    required this.labelOf,
    required this.onPick,
    required this.minWidth,
    this.enabledOf,
  });

  @override
  Widget build(BuildContext context) {
    // 피그마 comp_popup: 화이트 + 1px 보더 + radius 6 + 은은한 그림자(0,2,8/8%).
    // 보더는 피그마 실측 #ECECEC 대신 gray100(#EFEFEF)으로 통일(밝기 차 3/255라 육안 구분 불가).
    return Container(
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: SDSColor.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      // Material 조상이 없으면 Text에 노란 밑줄이 생긴다(투명 Material로 감싼다).
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            // 앵커가 아무리 좁아도 최소 180은 확보하고(피그마 기준), 앵커가 아주
            // 넓어도(크루원 관리처럼 **행 전체**가 앵커일 때) 280을 넘기지 않는다.
            // ⚠️ clamp가 없으면 minWidth > maxWidth가 되어 "BoxConstraints has
            // non-normalized width constraints"로 패널이 아예 안 뜬다(실측).
            minWidth: minWidth.clamp(180.0, 280.0),
            maxWidth: 280,
            // 항목이 많아도 짧은 뷰포트에서는 스크롤된다.
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          // 항목 중 가장 긴 라벨에 폭을 맞춘다(고정폭이면 긴 라벨이 잘린다).
          child: IntrinsicWidth(
            child: SingleChildScrollView(
              // 패널 여백: 좌우 16, 상하 14 (피그마 기준).
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          title!,
                          style: SDSTextStyle.regular.copyWith(
                            fontSize: 12,
                            color: SDSColor.gray400,
                          ),
                        ),
                      ),
                    // 항목: 높이 28, 항목 사이 간격 6 (피그마 기준).
                    // 별도 등장 애니메이션은 없다 — 패널 박스가 펼쳐지며(마스킹)
                    // 제자리의 텍스트가 그 속도 그대로 드러난다.
                    for (int i = 0; i < values.length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      _WebFilterMenuItem(
                        label: labelOf(values[i]),
                        enabled: enabledOf?.call(values[i]) ?? true,
                        onTap: () => onPick(values[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 데스크탑 드롭다운 항목 한 줄. hover 시 텍스트 투명도 80%.
class _WebFilterMenuItem extends StatefulWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _WebFilterMenuItem({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  @override
  State<_WebFilterMenuItem> createState() => _WebFilterMenuItemState();
}

class _WebFilterMenuItemState extends State<_WebFilterMenuItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    // 비활성: 회색(gray300) + 클릭 불가.
    if (!widget.enabled) {
      return Container(
        height: 28,
        alignment: Alignment.centerLeft,
        child: Text(
          widget.label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 14,
            color: SDSColor.gray300,
          ),
        ),
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 28,
          // 좌우 여백은 패널 패딩(16)이 담당한다.
          alignment: Alignment.centerLeft,
          child: Text(
            widget.label,
            style: SDSTextStyle.bold.copyWith(
              fontSize: 14,
              color: _hovered
                  ? SDSColor.gray900.withOpacity(0.6)
                  : SDSColor.gray900,
            ),
          ),
        ),
      ),
    );
  }
}

/// "텍스트 + ⌄" 형태의 드롭다운 트리거. pill이 아니라 텍스트로 보여야 하는 자리
/// (검색바 안의 검색범위, 모바일 카테고리 선택)에 쓴다.
///
/// 자기 자신에만 [LayerLink]를 감는다 — 부모 컨테이너(예: 검색바 전체)에 감으면
/// 앵커 폭이 커져서 드롭다운이 엉뚱한 위치에 뜬다.
class WebDropdownTextButton<T> extends StatefulWidget {
  final String label;
  final List<T> values;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final String? title;
  final bool showTitleInSheet;
  final bool centerSheetOnTablet;
  final TextStyle? labelStyle;
  final double iconSize;

  /// 라벨 길이가 바뀔 때 옆에 있는 입력창 폭이 흔들리지 않게 고정폭을 줄 수 있다.
  final double? labelWidth;

  /// 메뉴를 열기 직전에 호출한다. 검색바의 최근검색어 오버레이처럼 다른 오버레이가
  /// 열려 있으면 투명 배리어가 서로를 삼키므로, 여기서 먼저 닫는 용도.
  final VoidCallback? onBeforeOpen;

  /// 태블릿에서도 데스크탑처럼 앵커 드롭다운을 띄울지(커뮤니티 검색범위 등).
  /// 기본값을 바꾸면 다른 호출자의 태블릿 딤 시트가 전부 바뀌는 회귀가 된다.
  final bool dropdownOnTablet;

  const WebDropdownTextButton({
    super.key,
    required this.label,
    required this.values,
    required this.labelOf,
    required this.onSelected,
    this.title,
    this.showTitleInSheet = false,
    this.centerSheetOnTablet = false,
    this.labelStyle,
    this.iconSize = 18,
    this.labelWidth,
    this.onBeforeOpen,
    this.dropdownOnTablet = false,
  });

  @override
  State<WebDropdownTextButton<T>> createState() =>
      _WebDropdownTextButtonState<T>();
}

class _WebDropdownTextButtonState<T> extends State<WebDropdownTextButton<T>> {
  final LayerLink _link = LayerLink();

  Future<void> _open() async {
    widget.onBeforeOpen?.call();
    final selected = await showWebFilterMenu<T>(
      context: context,
      link: _link,
      values: widget.values,
      labelOf: widget.labelOf,
      title: widget.title,
      showTitleInSheet: widget.showTitleInSheet,
      centerSheetOnTablet: widget.centerSheetOnTablet,
      dropdownOnTablet: widget.dropdownOnTablet,
    );
    if (selected != null) widget.onSelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final style =
        widget.labelStyle ??
        SDSTextStyle.bold.copyWith(fontSize: 14, color: SDSColor.gray900);
    final labelText = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );

    return CompositedTransformTarget(
      link: _link,
      // ElevatedButton은 최소 높이 48을 강제해서 44px 검색바 안에서 넘친다.
      // InkWell도 쓰지 않는다 — 검색바처럼 TextField와 같은 Row에 놓이면 탭이
      // 잡히지 않는 경우가 있었다. behavior: opaque인 GestureDetector가 자기 박스
      // 전체에서 탭을 확실히 받는다.
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.labelWidth != null)
                  SizedBox(width: widget.labelWidth, child: labelText)
                else
                  labelText,
                Icon(
                  Icons.keyboard_arrow_down,
                  size: widget.iconSize,
                  color: style.color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
