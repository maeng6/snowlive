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

String _n(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// 어두운 캔버스 위에 떠서 선택된 지표를 보여주는 칩 묶음(세로 쌓기).
class DataLabMetricOverlay extends StatelessWidget {
  final RideRecord? record;
  final Set<String> metrics;

  /// 칩을 어느 쪽에 맞춰 쌓을지. 우상단에 띄울 때는 오른쪽(기본), 좌상단에
  /// 둘 때는 왼쪽에 맞춘다.
  final bool alignEnd;

  const DataLabMetricOverlay({
    super.key,
    required this.record,
    required this.metrics,
    this.alignEnd = true,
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
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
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
    // 껍데기는 웹 공통 드롭다운 패널([WebFilterDropdownPanel])과 같은 규격 —
    // 라운드 6 · gray100 테두리 · 옅은 그림자 · 좌우 16/상하 14 여백.
    return Container(
      width: 180,
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: SDSColor.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // Material 조상이 없으면 Text에 노란 밑줄이 생긴다(투명 Material로 감싼다).
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 공통 패널 머리말과 같은 12 / gray400.
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '표시 지표',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 12,
                    color: SDSColor.gray400,
                  ),
                ),
              ),
              for (final (key, label) in kDataLabMetricDefs)
                Builder(
                  builder: (_) {
                    final on = selected.contains(key);
                    return InkWell(
                      onTap: () => onToggle(key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            // 체크는 앱과 같은 에셋을 쓴다(머티리얼 아이콘 금지).
                            Image.asset(
                              on
                                  ? 'assets/imgs/icons/icon_check_filled.png'
                                  : 'assets/imgs/icons/icon_check_unfilled.png',
                              width: 20,
                              height: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              label,
                              style: SDSTextStyle.regular.copyWith(
                                fontSize: 14,
                                // 꺼진 항목도 글자는 또렷하게 — 상태는
                                // 체크 아이콘으로만 구분한다.
                                color: SDSColor.gray900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
