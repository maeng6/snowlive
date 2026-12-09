/// 데이터랩 궤적에 겹쳐 보여줄 **지표 칩** 공용 정의/위젯.
///
/// 단일 경로 팝업·여러 경로 팝업이 같은 토글 목록과 같은 칩 모양을 쓰도록
/// 한곳에 모았다. 값은 라이딩 기록(RideRecord)·누적 라인(RideTrackLine)에서 뽑는다.
library;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:flutter/material.dart';

/// 지표 키 → 화면 라벨(토글 목록·칩에 공용).
const List<(String, String)> kDataLabMetricDefs = [
  ('max', '최고속도'),
  ('avg', '평균속도'),
  ('count', '턴 갯수'),
  ('short', '숏턴'),
  ('medium', '미들턴'),
  ('long', '롱턴'),
  ('radius', '평균반경'),
  ('balance', '턴밸런스'),
];

/// 라이딩 기록에서 지표 값을 문자열로 뽑는다. 값이 없으면 null(칩 생략).
String? dataLabMetricValue(RideRecord? r, String key) {
  if (r == null) return null;
  switch (key) {
    case 'max':
      return r.maxSpeed == null ? null : '${_n(r.maxSpeed!)}km/h';
    case 'avg':
      return r.avgSpeed == null ? null : '${_n(r.avgSpeed!)}km/h';
    case 'count':
      return r.turnCount?.toString();
    case 'short':
      return r.turnShort?.toString();
    case 'medium':
      return r.turnMedium?.toString();
    case 'long':
      return r.turnLong?.toString();
    case 'radius':
      return r.turnRadiusAvg == null
          ? null
          : '${r.turnRadiusAvg!.toStringAsFixed(1)}m';
    case 'balance':
      return r.turnSymmetry == null ? null : '${r.turnSymmetry}%';
  }
  return null;
}

String _n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// 어두운 캔버스 위에 떠서 선택된 지표를 보여주는 칩 묶음(세로 쌓기).
class DataLabMetricOverlay extends StatelessWidget {
  final RideRecord? record;
  final Set<String> metrics;

  const DataLabMetricOverlay({
    super.key,
    required this.record,
    required this.metrics,
  });

  @override
  Widget build(BuildContext context) {
    // 정의 순서대로 쌓는다(선택 순서와 무관하게 항상 같은 배치).
    final rows = <Widget>[];
    for (final def in kDataLabMetricDefs) {
      if (!metrics.contains(def.$1)) continue;
      final v = dataLabMetricValue(record, def.$1);
      rows.add(_chip(def.$2, v ?? '-'));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          rows[i],
        ],
      ],
    );
  }

  Widget _chip(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.55),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: SDSTextStyle.regular.copyWith(
                fontSize: 12,
                color: SDSColor.snowliveWhite.withOpacity(0.7),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              value,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 12,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ],
        ),
      );
}

/// 지표 선택 체크리스트 패널(흰 박스). 단일/멀티 팝업이 공용으로 쓴다.
class DataLabMetricMenu extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const DataLabMetricMenu({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(10),
      elevation: 6,
      child: Container(
        width: 180,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: Text(
                '표시 지표',
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 13,
                  color: SDSColor.gray900,
                ),
              ),
            ),
            for (final (key, label) in kDataLabMetricDefs)
              Builder(builder: (_) {
                // 선택된 지표는 **파란 체크 + 옅은 파란 바탕 + 굵은 글씨**로,
                // 선택 안 된 지표는 빈 네모 + 회색으로 또렷하게 구분한다.
                final on = selected.contains(key);
                return InkWell(
                  onTap: () => onToggle(key),
                  child: Container(
                    color: on
                        ? SDSColor.snowliveBlue.withOpacity(0.08)
                        : Colors.transparent,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(
                      children: [
                        Icon(
                          on
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 18,
                          color: on ? SDSColor.snowliveBlue : SDSColor.gray400,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          label,
                          style: (on ? SDSTextStyle.bold : SDSTextStyle.regular)
                              .copyWith(
                            fontSize: 13,
                            color: on ? SDSColor.snowliveBlue : SDSColor.gray600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
