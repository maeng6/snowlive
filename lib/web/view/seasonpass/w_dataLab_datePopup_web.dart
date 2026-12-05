import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 날짜 선택 팝업(피그마 202:93800) — 카드 390×490 고정.
///
/// 위에 시작/종료 두 칸, 아래 연·월·일 휠. 활성 칸만 파란 테두리를 두르고
/// 휠은 그 칸의 날짜를 고친다. `전체 기간 보기`는 기간을 아예 없앤다.
const double _kCardW = 390;
const double _kCardH = 435;

/// 휠 영역(카드 기준) — 위아래 페이드 20이 뷰포트 끝에 딱 붙는다.
///
/// 목업은 줄 높이 32·영역 132(201~333)인데 화면에서 빡빡해 보여 줄을 40으로
/// 키웠다. 다섯 줄이 그대로 보이게 영역도 160으로 늘리고, 중심(267)은 목업과
/// 같게 둬서 위아래 요소와의 간격은 유지한다.
const double _kWheelLeft = 30;
const double _kWheelTop = 187;
const double _kWheelH = 160;
const double _kItemH = 40;
const double _kFadeH = 20;

/// 선택 밴드 — 휠 안에서 가운데.
const double _kBandTop = (_kWheelH - _kItemH) / 2;

/// 휠 숫자 — 목업 15. 웹이 쓰는 단계에 맞춰 한 칸 올렸다.
const double _kWheelFont = 16;

/// 열 중심은 카드 기준 100 / 195 / 290 → 95폭 세 칸을 가운데 둔다.
const double _kColW = 95;

/// 입력칸 — 웹 공통 폼 필드([WebFormTextField])와 같게 맞춘다.
/// 바탕 gray50 · 라운드 6 · 좌우 12 · 값 15/줄높이 20 · **바깥 높이 44**.
/// 목업은 #F6F6F6에 상하 14(높이 46)지만, 토큰도 아니고 다른 화면 입력칸과
/// 2px 어긋나서 공통 쪽을 따른다. 테두리(1)까지 44에 맞추려 상하는 11이다.
const Color _kFieldBg = SDSColor.gray50;
const double _kFieldPadV = 11;
const double _kFieldLineH = 20;

/// 타이틀 줄 — PC 팝업은 닫기 버튼 줄이 있어 40이지만, 시트는 그 줄이 없어
/// 그만큼 비어 보인다. 목업(201:92039)대로 타이틀 28 / 입력칸 79로 올린다.
/// 휠(187)부터 아래는 PC와 같다.
const double _kTitleTop = 40;
const double _kSheetTitleTop = 28;
const double _kFieldTop = 89;
const double _kSheetFieldTop = 79;

/// 입력칸 세로 가운데(라벨 18 + 간격 8 + 칸 44의 절반).
const double _kDashOffset = 18 + 8 + 44 / 2 + 0.5;

/// 전체 기간 버튼 — 타이틀(글줄 20) 가운데에 맞춘다(34 높이).
const double _kAllPeriodDy = (20 - 34) / 2;

/// 비선택 숫자 불투명도.
const double _kDimOpacity = 0.3;

/// 고른 기간. [start]·[end]가 둘 다 null이면 **전체 기간**이다.
/// 팝업이 null을 돌려주면 취소(기간 그대로).
class DataLabDateRange {
  final DateTime? start;
  final DateTime? end;

  const DataLabDateRange(this.start, this.end);

  bool get isAll => start == null || end == null;
}

/// [sheet]면 화면 아래에 붙는 전체폭 바텀시트로 띄운다(모바일 목업 201:92039).
/// 내용·동작은 PC 팝업과 같고 껍데기와 가로 배치만 폭에 맞춘다.
Future<DataLabDateRange?> showDataLabDatePopup(
  BuildContext context, {
  DateTime? start,
  DateTime? end,
  required DateTime firstDate,
  required DateTime lastDate,
  bool sheet = false,
}) {
  return showWebOverlayModal<DataLabDateRange>(
    context: context,
    alignment: sheet ? Alignment.bottomCenter : Alignment.center,
    // 라이브톡 `게시글 올리기` 시트와 같이 전체폭으로 붙인다.
    padding: sheet ? EdgeInsets.zero : const EdgeInsets.all(24),
    builder: (_, close) => _DatePopup(
      start: start,
      end: end,
      firstDate: firstDate,
      lastDate: lastDate,
      onClose: close,
      sheet: sheet,
    ),
  );
}

class _DatePopup extends StatefulWidget {
  final DateTime? start;
  final DateTime? end;
  final DateTime firstDate;
  final DateTime lastDate;
  final void Function([DataLabDateRange? result]) onClose;

  /// 바텀시트 모드(모바일) — 전체폭 + 위쪽만 둥글게.
  final bool sheet;

  const _DatePopup({
    required this.start,
    required this.end,
    required this.firstDate,
    required this.lastDate,
    required this.onClose,
    this.sheet = false,
  });

  @override
  State<_DatePopup> createState() => _DatePopupState();
}

class _DatePopupState extends State<_DatePopup> {
  late DateTime _start;
  late DateTime _end;

  /// 휠이 고치는 대상 — true면 시작일자.
  bool _editStart = true;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _start = _clamp(
      widget.start ?? DateTime(today.year, today.month, today.day),
    );
    _end = _clamp(widget.end ?? _start);
  }

  DateTime _clamp(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (day.isBefore(widget.firstDate)) return widget.firstDate;
    if (day.isAfter(widget.lastDate)) return widget.lastDate;
    return day;
  }

  int get _firstYear => widget.firstDate.year;
  int get _yearCount => widget.lastDate.year - _firstYear + 1;

  DateTime get _cur => _editStart ? _start : _end;

  static int _daysIn(int y, int m) => DateTime(y, m + 1, 0).day;

  /// 연·월을 바꾸면 없는 날짜가 생긴다(2월 30일) → 그 달 마지막 날로 깎는다.
  void _apply({int? year, int? month, int? day}) {
    final cur = _cur;
    final y = year ?? cur.year;
    final m = month ?? cur.month;
    final d = (day ?? cur.day).clamp(1, _daysIn(y, m));
    final next = _clamp(DateTime(y, m, d));
    if (next == cur) return;
    setState(() {
      if (_editStart) {
        _start = next;
      } else {
        _end = next;
      }
    });
  }

  void _switchTo(bool start) {
    if (_editStart == start) return;
    setState(() => _editStart = start);
  }

  /// 확인 — 시작이 종료보다 뒤면 서로 맞바꾼다(기본 범위 선택기가 막던 경우).
  void _confirm() {
    var s = _start, e = _end;
    if (s.isAfter(e)) {
      final t = s;
      s = e;
      e = t;
    }
    widget.onClose(DataLabDateRange(s, e));
  }

  // ───────────────────────── 빌드 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final sheet = widget.sheet;
    return Material(
      color: SDSColor.snowliveWhite,
      // 시트는 위만 둥글다(라이브톡 게시글 올리기와 동일) / PC 팝업은 네 모서리.
      borderRadius: sheet
          ? const BorderRadius.vertical(top: Radius.circular(16))
          : BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: sheet ? double.infinity : _kCardW,
        height: _kCardH,
        // 가로 좌표는 실제 폭에서 뽑는다 — 시트는 기기 폭(375 등)이라 카드
        // 기준 고정값(390)을 그대로 쓰면 넘친다.
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            // 시작·종료 칸: 좌우 24, 가운데 24를 띄우고 반씩 나눈다.
            final fieldW = (w - 24 * 2 - 24) / 2;
            final titleTop = sheet ? _kSheetTitleTop : _kTitleTop;
            final fieldTop = sheet ? _kSheetFieldTop : _kFieldTop;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: titleTop,
                  child: Text(
                    '날짜 선택',
                    textAlign: TextAlign.center,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 16,
                      color: SDSColor.gray900,
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  top: fieldTop,
                  width: fieldW,
                  child: _field(
                    '시작일자',
                    _start,
                    _editStart,
                    () => _switchTo(true),
                  ),
                ),
                Positioned(
                  left: 24 + fieldW + 24,
                  top: fieldTop,
                  width: fieldW,
                  child: _field(
                    '종료일자',
                    _end,
                    !_editStart,
                    () => _switchTo(false),
                  ),
                ),
                Positioned(
                  left: w / 2 - 5,
                  top: fieldTop + _kDashOffset,
                  child: const SizedBox(
                    width: 10,
                    height: 1,
                    child: ColoredBox(color: SDSColor.snowliveBlack),
                  ),
                ),
                Positioned(
                  left: _kWheelLeft,
                  top: _kWheelTop,
                  width: w - _kWheelLeft * 2,
                  height: _kWheelH,
                  child: _wheels(),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  top: 363,
                  height: 48,
                  child: _confirmButton(),
                ),
                // 타이틀 줄 오른쪽(목업 201:92039). 예전엔 하단 가운데였다.
                Positioned(
                  top: titleTop + _kAllPeriodDy,
                  right: 24,
                  child: _allPeriodButton(),
                ),
                if (!sheet) WebPopupCloseButton(onTap: widget.onClose),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 시작/종료 칸 — 활성만 파란 테두리, 비활성은 바탕색과 같은 테두리를 둬서
  /// 두께 때문에 칸 크기가 흔들리지 않게 한다(목업도 같은 방식).
  Widget _field(
    String label,
    DateTime value,
    bool active,
    VoidCallback onTap,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 18,
        child: Text(
          label,
          style: SDSTextStyle.regular.copyWith(
            fontSize: 14,
            color: SDSColor.gray900,
          ),
        ),
      ),
      const SizedBox(height: 8),
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        splashFactory: NoSplash.splashFactory,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: _kFieldPadV,
          ),
          decoration: BoxDecoration(
            color: _kFieldBg,
            border: Border.all(
              color: active ? SDSColor.snowliveBlue : _kFieldBg,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          // 글줄은 공통 필드와 같은 20 고정 — 폰트 메트릭에 따라 칸 높이가
          // 흔들리지 않게 한다.
          child: Text(
            _dotDate(value),
            style: SDSTextStyle.regular.copyWith(
              fontSize: 15,
              height: _kFieldLineH / 15,
              color: SDSColor.snowliveBlack,
            ),
          ),
        ),
      ),
    ],
  );

  /// 연·월·일 휠. 편집 대상이 바뀌면 키가 바뀌어 세 열이 새 날짜로 다시 선다.
  Widget _wheels() {
    final cur = _cur;
    return Stack(
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: _kBandTop,
          height: _kItemH,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: SDSColor.gray50,
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
        ),
        Positioned.fill(
          child: Center(
            child: SizedBox(
              width: _kColW * 3,
              // 웹의 기본 dragDevices에는 마우스가 없어서 끌어도 안 돌아간다.
              child: ScrollConfiguration(
                behavior: const _WheelScrollBehavior(),
                child: Row(
                  key: ValueKey(_editStart),
                  children: [
                    _DateWheel(
                      width: _kColW,
                      count: _yearCount,
                      selected: cur.year - _firstYear,
                      label: (i) => '${_firstYear + i}',
                      onChanged: (i) => _apply(year: _firstYear + i),
                    ),
                    _DateWheel(
                      width: _kColW,
                      count: 12,
                      selected: cur.month - 1,
                      label: (i) => '${i + 1}',
                      onChanged: (i) => _apply(month: i + 1),
                    ),
                    _DateWheel(
                      width: _kColW,
                      count: _daysIn(cur.year, cur.month),
                      selected: cur.day - 1,
                      label: (i) => '${i + 1}',
                      onChanged: (i) => _apply(day: i + 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 위아래 흰색 → 투명 페이드. 스크롤을 막지 않게 터치를 흘려보낸다.
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: _kFadeH,
          child: IgnorePointer(child: _Fade(down: true)),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _kFadeH,
          child: IgnorePointer(child: _Fade(down: false)),
        ),
      ],
    );
  }

  Widget _confirmButton() => ElevatedButton(
    onPressed: _confirm,
    style:
        ElevatedButton.styleFrom(
          backgroundColor: SDSColor.snowliveBlue,
          elevation: 0,
          splashFactory: NoSplash.splashFactory,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ).copyWith(
          // 밝은 바탕 버튼은 hover에 바탕을 살짝 어둡게 한다.
          overlayColor: const WidgetStatePropertyAll(DataLabStyle.hoverScrim),
        ),
    child: Text(
      '확인',
      style: SDSTextStyle.bold.copyWith(
        fontSize: 16,
        height: 20 / 16,
        color: SDSColor.snowliveWhite,
      ),
    ),
  );

  /// 전체 기간 — 기간 제한을 없앤다(start·end 모두 null).
  /// 전체 기간으로 되돌리는 라인 버튼. 웹 공통 라인 버튼(빈 상태 액션)과 같은
  /// 규격 — 높이 34(상하 9 + 글줄 16) · 좌우 12 · 라운드 20 · 테두리 gray200 ·
  /// ExtraBold 13. hover는 면이 gray50이 된다.
  Widget _allPeriodButton() => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: () => widget.onClose(const DataLabDateRange(null, null)),
      borderRadius: BorderRadius.circular(20),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: hovered ? SDSColor.gray50 : SDSColor.snowliveWhite,
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '전체',
          style: SDSTextStyle.extraBold.copyWith(
            fontSize: 13,
            height: 16 / 13,
            color: SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  /// 목업 표기(`2026. 6. 26`) — 0을 채우지 않는다.
  String _dotDate(DateTime d) => '${d.year}. ${d.month}. ${d.day}';
}

/// 휠 한 열. 컨트롤러를 스스로 들고 있어, 부모가 키를 바꾸면 새 날짜로 다시 선다.
class _DateWheel extends StatefulWidget {
  final double width;
  final int count;
  final int selected;
  final String Function(int index) label;
  final ValueChanged<int> onChanged;

  const _DateWheel({
    required this.width,
    required this.count,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  @override
  State<_DateWheel> createState() => _DateWheelState();
}

class _DateWheelState extends State<_DateWheel> {
  late final FixedExtentScrollController _ctrl = FixedExtentScrollController(
    initialItem: widget.selected,
  );

  @override
  void didUpdateWidget(_DateWheel old) {
    super.didUpdateWidget(old);
    // 달을 바꿔 31 → 28처럼 목록이 줄면 선택이 밖으로 나간다 → 되돌려 놓는다.
    // 사용자가 돌린 결과와 같은 값이면 아무 일도 하지 않는다(스크롤과 안 싸우게).
    if (widget.selected == old.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ctrl.hasClients) return;
      if (_ctrl.selectedItem != widget.selected) {
        _ctrl.jumpToItem(widget.selected);
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      child: ListWheelScrollView.useDelegate(
        controller: _ctrl,
        itemExtent: _kItemH,
        physics: const FixedExtentScrollPhysics(),
        diameterRatio: 1.8,
        perspective: 0.004,
        onSelectedItemChanged: widget.onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: widget.count,
          builder: (_, i) {
            final sel = i == widget.selected;
            // 가운데 회색 띠에 들어온 값만 굵게. 지나가면 레귤러로 돌아간다.
            // 색은 부드럽게 섞이고 굵기는 중간에서 바뀐다(굵기는 단계값이라
            // 중간값이 없다) — 그래서 짧은 시간을 준다.
            return Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                style: (sel ? SDSTextStyle.bold : SDSTextStyle.regular)
                    .copyWith(
                      fontSize: _kWheelFont,
                      color: SDSColor.gray900.withOpacity(
                        sel ? 1 : _kDimOpacity,
                      ),
                    ),
                child: Text(widget.label(i)),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 휠 끝을 흰색으로 흐리는 그라데이션(목업 Rectangle 96/97).
class _Fade extends StatelessWidget {
  /// true면 위에서 아래로 흐려진다(위쪽 페이드).
  final bool down;

  const _Fade({required this.down});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: down ? Alignment.topCenter : Alignment.bottomCenter,
        end: down ? Alignment.bottomCenter : Alignment.topCenter,
        colors: const [SDSColor.snowliveWhite, Color(0x00FFFFFF)],
      ),
    ),
  );
}

/// 휠을 마우스로도 끌 수 있게 한다. 웹/데스크탑 기본 [ScrollBehavior]는
/// dragDevices에 마우스를 넣지 않아, 휠이 손가락 입력에만 반응한다.
class _WheelScrollBehavior extends MaterialScrollBehavior {
  const _WheelScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
