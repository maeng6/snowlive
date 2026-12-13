import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 날짜 선택 팝업(피그마 202:93800) — 카드 390×490 고정.
///
/// 위에 시작/종료 두 칸, 아래 연·월·일 휠. 활성 칸만 파란 테두리를 두르고
/// 휠은 그 칸의 날짜를 고친다. `전체 기간 보기`는 기간을 아예 없앤다.
const double _kCardW = 390;

/// 달력(피그마 202:93611) — 월 이동줄 + 요일줄 + 6주 그리드.
/// 6주로 못 박아야 달을 넘길 때 카드 높이가 들썩이지 않는다.
const double _kCalTop = 187;
const double _kSheetCalTop = 177;
const double _kCalSide = 24;
const double _kCalNavH = 32;
const double _kCalNavGap = 10;
const double _kCalWeekH = 24;
const double _kCalRowH = 46;
const int _kCalRows = 6;
const double _kCalH =
    _kCalNavH + _kCalNavGap + _kCalWeekH + _kCalRowH * _kCalRows;

/// 달력 아래 확인 버튼. 좌우·아래 여백은 **바텀시트에서만** 좁다 —
/// PC·타블렛 팝업은 다른 팝업과 같은 24를 쓴다.
const double _kConfirmGap = 30;
const double _kConfirmH = 48;
const double _kConfirmSide = 24;
const double _kSheetConfirmSide = 10;
const double _kCardBottom = 24;
const double _kSheetCardBottom = 10;

double _cardHeight(bool sheet) =>
    (sheet ? _kSheetCalTop : _kCalTop) +
    _kCalH +
    _kConfirmGap +
    _kConfirmH +
    (sheet ? _kSheetCardBottom : _kCardBottom);

/// 날짜 알약. 칸 폭(카드 390 기준 ≈49)보다 **작아야** 양옆으로 연결 띠가
/// 드러난다 — 칸을 꽉 채우면 띠가 알약에 다 가려 범위가 안 보인다.
const double _kDayBox = 38;
const double _kDayGap = 2;
const double _kDayRadius = 8;

/// 시작~종료를 잇는 띠 — 칸을 가로로 꽉 채워 주 단위로 이어진다.
const double _kBandOpacity = 0.1;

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

  /// 달력이 고치는 대상 — true면 시작일자.
  bool _editStart = true;

  /// 달력에서 시작일을 막 고른 상태 — 포커스(파란 테두리)는 **시작 칸**에
  /// 둔 채 다음 탭만 종료로 받는다. 고른 날짜와 하이라이트된 칸이 어긋나지
  /// 않게 하려는 것이다.
  bool _awaitEnd = false;

  /// 지금 펼쳐 둔 달(1일 기준). 화살표로 넘기고, 칸을 바꾸면 그 날짜의 달로 간다.
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _start = _clamp(
      widget.start ?? DateTime(today.year, today.month, today.day),
    );
    _end = _clamp(widget.end ?? _start);
    _month = DateTime(_start.year, _start.month);
  }

  DateTime _clamp(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (day.isBefore(widget.firstDate)) return widget.firstDate;
    if (day.isAfter(widget.lastDate)) return widget.lastDate;
    return day;
  }

  void _switchTo(bool start) {
    if (_editStart == start) return;
    setState(() {
      _editStart = start;
      _awaitEnd = false;
      final d = start ? _start : _end;
      _month = DateTime(d.year, d.month);
    });
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 달력에서 하루를 고른다. 시작을 고르면 바로 종료 칸으로 넘어가고,
  /// 시작보다 앞을 고르면 그날을 **새 시작**으로 잡는다(범위가 뒤집히지 않게).
  void _tapDay(DateTime d) {
    final day = _clamp(d);
    setState(() {
      // 종료 칸을 직접 눌러 고치는 중.
      if (!_editStart) {
        if (day.isBefore(_start)) {
          // 시작보다 앞을 고르면 그날이 새 시작이다 → 포커스도 시작 칸으로.
          _start = day;
          _end = day;
          _editStart = true;
          _awaitEnd = true;
        } else {
          _end = day;
        }
        return;
      }
      // 시작을 고른 직후 — 이번 탭이 종료다.
      if (_awaitEnd) {
        if (day.isBefore(_start)) {
          _start = day;
          _end = day;
        } else {
          _end = day;
          _awaitEnd = false;
          _editStart = false;
        }
        return;
      }
      // 기간을 새로 잡는 첫 탭 — 전에 고른 종료일은 지운다.
      _start = day;
      _end = day;
      _awaitEnd = true;
    });
  }

  void _moveMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isBefore(
      DateTime(widget.firstDate.year, widget.firstDate.month),
    )) {
      return;
    }
    if (next.isAfter(DateTime(widget.lastDate.year, widget.lastDate.month))) {
      return;
    }
    setState(() => _month = next);
  }

  bool get _canPrev => !DateTime(
    _month.year,
    _month.month,
  ).isAtSameMomentAs(DateTime(widget.firstDate.year, widget.firstDate.month));
  bool get _canNext => !DateTime(
    _month.year,
    _month.month,
  ).isAtSameMomentAs(DateTime(widget.lastDate.year, widget.lastDate.month));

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
        // 시트는 하단 safe area만큼 길어진다 — 버튼은 그 위, 흰 바탕은 바닥까지.
        height:
            _cardHeight(sheet) +
            (sheet ? MediaQuery.of(context).padding.bottom : 0),
        // 가로 좌표는 실제 폭에서 뽑는다 — 시트는 기기 폭(375 등)이라 카드
        // 기준 고정값(390)을 그대로 쓰면 넘친다.
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            // 시작·종료 칸: 좌우 24, 가운데 24를 띄우고 반씩 나눈다.
            final fieldW = (w - 24 * 2 - 24) / 2;
            final titleTop = sheet ? _kSheetTitleTop : _kTitleTop;
            final fieldTop = sheet ? _kSheetFieldTop : _kFieldTop;
            final calTop = sheet ? _kSheetCalTop : _kCalTop;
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
                  left: _kCalSide,
                  top: calTop,
                  width: w - _kCalSide * 2,
                  height: _kCalH,
                  child: _calendar(),
                ),
                Positioned(
                  left: sheet ? _kSheetConfirmSide : _kConfirmSide,
                  right: sheet ? _kSheetConfirmSide : _kConfirmSide,
                  top: calTop + _kCalH + _kConfirmGap,
                  height: _kConfirmH,
                  child: _confirmButton(),
                ),
                // 타이틀 줄 오른쪽(목업 201:92039). 예전엔 하단 가운데였다.
                Positioned(
                  top: titleTop + _kAllPeriodDy,
                  right: 24,
                  child: _allPeriodButton(),
                ),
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

  /// 달력 — 월 이동줄 + 요일줄(월~일) + 6주 그리드.
  Widget _calendar() {
    // 그 달 1일이 무슨 요일인지로 앞 칸 수를 정한다(월=1 … 일=7).
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday - 1;
    final gridStart = first.subtract(Duration(days: lead));
    return Column(
      children: [
        SizedBox(height: _kCalNavH, child: _monthNav()),
        const SizedBox(height: _kCalNavGap),
        SizedBox(
          height: _kCalWeekH,
          child: Row(
            children: [
              for (final w in const ['월', '화', '수', '목', '금', '토', '일'])
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: 12,
                        color: SDSColor.gray400,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var r = 0; r < _kCalRows; r++)
          SizedBox(
            height: _kCalRowH,
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: _dayCell(
                      gridStart.add(Duration(days: r * 7 + c)),
                      col: c,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _monthNav() => Row(
    children: [
      _navArrow('chevron_left', _canPrev, () => _moveMonth(-1)),
      Expanded(
        child: Center(
          child: Text(
            '${_month.year}년 ${_month.month}월',
            style: SDSTextStyle.bold.copyWith(
              fontSize: 16,
              color: SDSColor.gray900,
            ),
          ),
        ),
      ),
      _navArrow('chevron_right', _canNext, () => _moveMonth(1)),
    ],
  );

  Widget _navArrow(String icon, bool on, VoidCallback onTap) => SizedBox(
    width: 32,
    height: 32,
    child: IconButton(
      padding: EdgeInsets.zero,
      splashRadius: 18,
      onPressed: on ? onTap : null,
      icon: DataLabIcon(
        icon,
        size: 22,
        color: on ? SDSColor.gray900 : SDSColor.gray300,
      ),
    ),
  );

  /// 날짜 한 칸. 시작·종료는 검은 알약, 그 사이는 칸을 가로로 꽉 채운 띠로
  /// 이어 붙인다(주가 바뀌어도 줄 끝까지 이어진다).
  Widget _dayCell(DateTime d, {required int col}) {
    final inMonth = d.month == _month.month && d.year == _month.year;
    final outOfRange =
        d.isBefore(widget.firstDate) || d.isAfter(widget.lastDate);
    final isStart = _sameDay(d, _start);
    final isEnd = _sameDay(d, _end);
    final picked = isStart || isEnd;
    // 띠는 칸의 반쪽 단위로 그린다 — 시작은 오른쪽만, 종료는 왼쪽만.
    final bandLeft = d.isAfter(_start) && !d.isAfter(_end);
    final bandRight = !d.isBefore(_start) && d.isBefore(_end);
    final band = SDSColor.snowliveBlue.withOpacity(_kBandOpacity);
    // 띠가 줄 끝에서 잘릴 때만 모서리를 둥글게 한다 — 범위 양 끝은 알약
    // 가운데에서 시작·끝나므로 거기에 라운드를 줘도 알약에 가려 안 보인다.
    const r = Radius.circular(_kDayRadius);

    Color fg;
    if (picked) {
      fg = SDSColor.snowliveBlue;
    } else if (outOfRange || !inMonth) {
      fg = SDSColor.gray300;
    } else {
      fg = SDSColor.gray900;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: outOfRange ? null : () => _tapDay(d),
      child: Center(
        child: SizedBox(
          height: _kDayBox,
          width: double.infinity,
          child: Stack(
            children: [
              if (bandLeft || bandRight)
                Positioned.fill(
                  child: Row(
                    // ColoredBox는 자식이 없으면 크기가 0이다 — Row 기본
                    // 정렬(center)이면 높이를 못 받아 띠가 아예 안 보인다.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: bandLeft ? band : Colors.transparent,
                            borderRadius: col == 0
                                ? const BorderRadius.horizontal(left: r)
                                : null,
                          ),
                        ),
                      ),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: bandRight ? band : Colors.transparent,
                            borderRadius: col == 6
                                ? const BorderRadius.horizontal(right: r)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Center(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final box = math.min(_kDayBox, c.maxWidth - _kDayGap);
                    return Container(
                      width: box,
                      height: _kDayBox,
                      alignment: Alignment.center,
                      decoration: picked
                          ? BoxDecoration(
                              color: SDSColor.snowliveBlack,
                              borderRadius: BorderRadius.circular(_kDayRadius),
                            )
                          : null,
                      child: Text(
                        '${d.day}',
                        style:
                            (picked ? SDSTextStyle.bold : SDSTextStyle.regular)
                                .copyWith(fontSize: 15, color: fg),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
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
