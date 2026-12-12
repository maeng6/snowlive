/// 여러 경로 보기의 **기록 고르는 목록** — 날짜 그룹마다 [체크·시간·슬로프·소요시간]
/// 표를 그린다.
///
/// PC·타블렛은 팝업 오른쪽 패널(`w_dataLab_multiRoutePopup_web.dart`), 모바일은
/// 바텀시트(`v_dataLabMultiRouteFull_web.dart`)에서 같은 표를 쓴다. 열 폭·행 높이가
/// 조금씩 달라 **치수는 전부 파라미터**로 받고, 기본값은 PC 값이다 —
/// 팝업은 아무것도 안 넘겨야 예전 그대로 나온다.
library;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:flutter/material.dart';

/// 목록에 쓰는 raw 행에서 값을 꺼내는 함수들 — 양쪽이 같은 규칙을 쓰도록 모았다.
String dataLabRideWhen(Map<String, dynamic> t) =>
    (t['pass_time'] ?? t['created_at'] ?? '').toString();

String dataLabRideDatePart(String when) {
  final s = when.replaceAll('T', ' ');
  return s.length >= 10 ? s.substring(0, 10) : s;
}

String dataLabRideHm(String when) {
  final s = when.replaceAll('T', ' ');
  return s.length >= 16 ? s.substring(11, 16) : '-';
}

String dataLabRideDuration(double sec) {
  final s = sec.round();
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
  if (h > 0) return '$h시간 $m분';
  if (m > 0) return '$m분 $ss초';
  return '$ss초';
}

int dataLabRideId(Map<String, dynamic> t) =>
    (t['riding_track_id'] as num).toInt();

/// 궤적이 없거나 못 보는 기록은 **목록에서 뺀다**(체크할 수 없으니 자리만 차지한다).
List<Map<String, dynamic>> dataLabSelectableRides(
  List<Map<String, dynamic>> tracks,
) => tracks
    .where((r) => r['has_track'] == true && r['viewable'] == true)
    .toList();

/// 날짜(yyyy-MM-dd)별 묶음, 최신 날짜부터.
List<MapEntry<String, List<Map<String, dynamic>>>> dataLabRidesByDate(
  List<Map<String, dynamic>> rows,
) {
  final map = <String, List<Map<String, dynamic>>>{};
  for (final t in rows) {
    map.putIfAbsent(dataLabRideDatePart(dataLabRideWhen(t)), () => []).add(t);
  }
  final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final k in keys) MapEntry(k, map[k]!)];
}

/// 한 날짜 그룹(날짜 + 표). 여러 그룹을 쌓는 건 쓰는 쪽이 한다 —
/// 팝업은 스크롤뷰 안에, 시트는 시트 안에 넣어야 해서 바깥 구조가 다르다.
class DataLabRideSelectGroup extends StatelessWidget {
  final MapEntry<String, List<Map<String, dynamic>>> group;
  final Set<int> selected;

  /// 행 하나 토글.
  final void Function(int id) onToggle;

  /// 표 헤더 체크 — 그 날짜 그룹만 전체 선택/해제.
  final void Function(List<Map<String, dynamic>> group) onToggleGroup;

  /// 열 배치 — 기본값은 PC 팝업 값이다.
  final double insetL;
  final double insetR;
  final double checkSize;
  final double gapCheckTime;
  final double colTimeW;
  final double gapTimeSlope;
  final double gapSlopeDur;
  final double colDurW;

  final double headerH;
  final double rowH;
  final double listFont;
  final double dateFont;

  /// 날짜 ↔ 표 간격.
  final double dateGap;

  const DataLabRideSelectGroup({
    super.key,
    required this.group,
    required this.selected,
    required this.onToggle,
    required this.onToggleGroup,
    this.insetL = 12,
    this.insetR = 20,
    this.checkSize = 20,
    this.gapCheckTime = 18,
    this.colTimeW = 60,
    this.gapTimeSlope = 20,
    this.gapSlopeDur = 18,
    this.colDurW = 72,
    this.headerH = 42,
    this.rowH = 41,
    this.listFont = 14,
    this.dateFont = 16,
    this.dateGap = 16,
  });

  @override
  Widget build(BuildContext context) {
    final rows = group.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          dataLabDotDate(group.key),
          style: SDSTextStyle.bold.copyWith(
            fontSize: dateFont,
            color: SDSColor.snowliveBlack,
          ),
        ),
        SizedBox(height: dateGap),
        _header(rows),
        for (var i = 0; i < rows.length; i++)
          _row(rows[i], index: i, last: i == rows.length - 1),
      ],
    );
  }

  Widget _header(List<Map<String, dynamic>> rows) {
    final ids = rows.map(dataLabRideId);
    final allOn = ids.isNotEmpty && ids.every(selected.contains);
    return InkWell(
      onTap: () => onToggleGroup(rows),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: headerH,
        color: SDSColor.gray50,
        child: _cells(
          check: _check(allOn, () => onToggleGroup(rows)),
          time: _headText('시간'),
          slope: _headText('슬로프'),
          dur: _headText('소요시간'),
        ),
      ),
    );
  }

  /// 한 줄 걸러 깔리는 바탕 — 바깥 '내 라이딩' 표와 같은 규칙.
  static final Color _stripe = SDSColor.gray100.withOpacity(0.4);

  Widget _row(Map<String, dynamic> t, {required bool last, int index = 0}) {
    final id = dataLabRideId(t);
    final on = selected.contains(id);
    return InkWell(
      onTap: () => onToggle(id),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: rowH,
        decoration: BoxDecoration(
          color: index.isOdd ? _stripe : null,
          border: last
              ? null
              : const Border(bottom: BorderSide(color: SDSColor.gray100)),
        ),
        child: _cells(
          check: _check(on, () => onToggle(id)),
          time: _bodyText(dataLabRideHm(dataLabRideWhen(t))),
          slope: _bodyText('${t['slope'] ?? '-'}'),
          dur: _bodyText(
            dataLabRideDuration((t['duration_s'] as num?)?.toDouble() ?? 0),
          ),
        ),
      ),
    );
  }

  Widget _cells({
    required Widget check,
    required Widget time,
    required Widget slope,
    required Widget dur,
  }) => Row(
    children: [
      SizedBox(width: insetL),
      check,
      SizedBox(width: gapCheckTime),
      SizedBox(width: colTimeW, child: time),
      SizedBox(width: gapTimeSlope),
      // 슬로프는 남는 폭을 먹는다 — 목록 폭이 화면마다 달라서,
      // 고정폭이면 '소요시간'이 오른쪽 끝에 안 붙는다.
      Expanded(child: slope),
      SizedBox(width: gapSlopeDur),
      SizedBox(width: colDurW, child: dur),
      SizedBox(width: insetR),
    ],
  );

  Widget _headText(String s) => Text(
    s,
    style: SDSTextStyle.bold.copyWith(
      fontSize: listFont,
      color: SDSColor.gray500,
    ),
  );

  Widget _bodyText(String s) => Text(
    s,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: SDSTextStyle.regular.copyWith(
      fontSize: listFont,
      color: SDSColor.snowliveBlack,
    ),
  );

  /// 체크 — 온보딩 약관과 같은 에셋(파란 원/회색 원 + 흰 체크).
  /// 행 전체가 같은 동작이라 여기서는 탭을 가로채기만 한다(동작은 동일).
  Widget _check(bool on, VoidCallback onTap) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: DataLabCheck(checked: on, size: checkSize, onDark: false),
  );
}
