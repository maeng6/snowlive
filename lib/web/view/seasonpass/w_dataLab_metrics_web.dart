/// 데이터랩 궤적에 겹쳐 보여줄 **지표 칩** 공용 정의/위젯.
///
/// 단일 경로 팝업·여러 경로 팝업이 같은 토글 목록과 같은 칩 모양을 쓰도록
/// 한곳에 모았다. 값은 라이딩 기록(RideRecord)·누적 라인(RideTrackLine)에서 뽑는다.
library;

import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart'
    show kakaoMapLight;
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:flutter/material.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';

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

/// 여러 경로 보기의 '스키장 · 슬로프' 이름 — 고른 기록들에서 뽑는다(고른 순서 유지).
/// - 슬로프 1개: `용평` / `핑크`
/// - 한 스키장의 슬로프 여러 개: `용평` / `핑크 외 2개`
/// - 스키장 여러 곳: `용평 외 1곳` / ''(슬로프는 섞여 의미가 없어 뺀다)
({String resort, String slope}) dataLabMultiNames(
  Iterable<({String? resort, String? slope})> picks,
) {
  final resorts = <String>[];
  final slopes = <String>[];
  for (final p in picks) {
    final r = p.resort?.trim() ?? '';
    final s = p.slope?.trim() ?? '';
    if (r.isNotEmpty && !resorts.contains(r)) resorts.add(r);
    if (s.isNotEmpty && !slopes.contains(s)) slopes.add(s);
  }
  if (resorts.length > 1) {
    return (resort: '${resorts.first} 외 ${resorts.length - 1}곳', slope: '');
  }
  final resort = resorts.isEmpty ? '' : resorts.first;
  final slope = slopes.isEmpty
      ? ''
      : slopes.length == 1
      ? slopes.first
      : '${slopes.first} 외 ${slopes.length - 1}개';
  return (resort: resort, slope: slope);
}

/// [dataLabMultiNames]를 경로 보기 제목과 같은 `스키장 · 슬로프` 한 줄로.
String dataLabMultiTitle(Iterable<({String? resort, String? slope})> picks) {
  final n = dataLabMultiNames(picks);
  if (n.resort.isEmpty) return n.slope;
  if (n.slope.isEmpty) return n.resort;
  return '${n.resort} · ${n.slope}';
}

/// 지표 위 '스키장 · 슬로프' 제목 한 줄의 높이. 휴대폰은 같은 줄 오른쪽의 로고를
/// 이 높이의 세로 가운데에 맞춘다.
const double kDataLabMetricTitleH = 20;

/// 어두운 캔버스 위에 떠서 선택된 지표를 보여주는 칩 묶음(세로 쌓기).
class DataLabMetricOverlay extends StatelessWidget {
  final RideRecord? record;
  final Set<String> metrics;

  /// 칩을 어느 쪽에 맞춰 쌓을지. 우상단에 띄울 때는 오른쪽(기본), 좌상단에
  /// 둘 때는 왼쪽에 맞춘다.
  final bool alignEnd;

  /// 지표 칩 위에 얹을 '스키장 · 슬로프' 제목. 비면 숨김. 지표가 없어도 제목은 보인다.
  final String title;

  /// 제목과 첫 지표 칩 사이 간격.
  final double titleGap;

  /// 제목 글자 크기. 줄 높이는 [kDataLabMetricTitleH]로 고정이라 로고와 세로 가운데가 맞는다.
  final double titleSize;

  /// 제목 색은 스노우라이브 로고([DataLabBrandLogo])와 같은 규칙이다.
  /// 카카오 지도 위인지 — 그렇다면 밝은 일반 지도일 때 검정으로 바꾼다.
  final bool onMap;

  /// 밝은 배경(지형 3D 눈밭) 위 — 항상 검정.
  final bool dark;

  /// 검은 배경 저장본용 — 칩 바탕 없이 글자만 두어 제목과 왼쪽 끝을 맞춘다(줄 간격 10).
  final bool plain;

  const DataLabMetricOverlay({
    super.key,
    required this.record,
    required this.metrics,
    this.alignEnd = true,
    this.title = '',
    this.titleGap = 6,
    this.titleSize = 16,
    this.onMap = false,
    this.dark = false,
    this.plain = false,
  });

  @override
  Widget build(BuildContext context) {
    // 정의 순서대로 쌓는다(선택 순서와 무관하게 항상 같은 배치).
    final rows = <Widget>[];
    for (final def in kDataLabMetricDefs) {
      if (!metrics.contains(def.$1)) continue;
      final v = dataLabMetricValue(record, def.$1);
      rows.add(plain ? _plainRow(def.$2, v ?? '-') : _chip(def.$2, v ?? '-'));
    }
    final hasTitle = title.trim().isNotEmpty;
    if (rows.isEmpty && !hasTitle) return const SizedBox.shrink();
    // 내용 높이만큼만 — 부모가 세로로 늘려 주면(경로 보기의 세로 가운데 정렬)
    // 칩이 위에 붙지 않고 그 안에서 가운데에 놓인다.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        // 스키장 · 슬로프명 — 지표 위(지표 없으면 첫 지표 자리).
        if (hasTitle) ...[
          if (onMap && !dark)
            ValueListenableBuilder<bool>(
              valueListenable: kakaoMapLight,
              builder: (_, light, __) => _titleLine(light),
            )
          else
            _titleLine(dark),
          if (rows.isNotEmpty) SizedBox(height: titleGap),
        ],
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: plain ? 10 : 4),
          rows[i],
        ],
      ],
    );
  }

  Widget _titleLine(bool black) => Text(
    title.trim(),
    style: SDSTextStyle.bold.copyWith(
      fontSize: titleSize,
      height: kDataLabMetricTitleH / titleSize,
      leadingDistribution: TextLeadingDistribution.even,
      color: black ? SDSColor.gray900 : SDSColor.snowliveWhite,
      // 검정 글씨는 밝은 배경 위라 그림자를 두지 않는다.
      shadows: black
          ? null
          : const [
              Shadow(
                color: Color(0x80000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
    ),
  );

  Widget _chip(String label, String value) => dataLabMetricChip(label, value);

  /// 줄 높이를 글자 크기와 같게 두어 줄 사이 간격이 글자 사이 간격과 같다.
  Widget _plainRow(String label, String value) {
    TextStyle style(TextStyle base, double opacity) => base.copyWith(
      fontSize: 12,
      height: 1,
      leadingDistribution: TextLeadingDistribution.even,
      color: SDSColor.snowliveWhite.withOpacity(opacity),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: style(SDSTextStyle.regular, 0.9)),
        const SizedBox(width: 8),
        Text(value, style: style(SDSTextStyle.bold, 1)),
      ],
    );
  }
}

/// 지표 값 칩 한 개 — 검정 72% · 라운드 8 · 이름 12 regular(흰 70%) + 값 12 bold.
/// 경로 보기([DataLabMetricOverlay])와 여러 경로 보기 평균이 같이 쓴다.
/// [value]가 null이면 이름만(머리말 칩).
Widget dataLabMetricChip(String label, String? value) => _MetricChipBox(
  label: label,
  value: value,
);

class _MetricChipBox extends StatelessWidget {
  final String label;
  final String? value;
  const _MetricChipBox({required this.label, this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      // 위성지도·밝은 궤적 위에서도 읽히게 0.55보다 진하게.
      color: Colors.black.withOpacity(0.72),
      borderRadius: BorderRadius.circular(8),
      boxShadow: kDataLabMapShadow,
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
        if (value != null) ...[
          const SizedBox(width: 8),
          Text(
            value!,
            style: SDSTextStyle.bold.copyWith(
              fontSize: 12,
              color: SDSColor.snowliveWhite,
            ),
          ),
        ],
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
              // 맨 위 '전체'(굵게) — 하나라도 꺼져 있으면 꺼진 모양이고, 누르면
              // 전부 켠다. 다 켜져 있으면 전부 끈다(표시할 필드 팝업과 같다).
              // 구분선은 두지 않는다.
              _row(
                label: '전체',
                on: kDataLabMetricDefs.every((d) => selected.contains(d.$1)),
                bold: true,
                onTap: () {
                  final allOn =
                      kDataLabMetricDefs.every((d) => selected.contains(d.$1));
                  for (final (key, _) in kDataLabMetricDefs) {
                    if (allOn || !selected.contains(key)) onToggle(key);
                  }
                },
              ),
              for (final (key, label) in kDataLabMetricDefs)
                _row(
                  label: label,
                  on: selected.contains(key),
                  onTap: () => onToggle(key),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 체크 한 줄 — 체크는 앱과 같은 에셋을 쓴다(머티리얼 아이콘 금지).
  Widget _row({
    required String label,
    required bool on,
    required VoidCallback onTap,
    bool bold = false,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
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
            style: (bold ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
              fontSize: 14,
              // 꺼진 항목도 글자는 또렷하게 — 상태는 체크 아이콘으로만 구분한다.
              color: SDSColor.gray900,
            ),
          ),
        ],
      ),
    ),
  );
}


/// 모바일 지표 선택 — 웹 공통 모바일 시트 규격(대시보드 '표시할 필드'와 같다):
/// 전체폭 + 위만 라운드 16, 가운데 제목 16 bold, 체크 줄(맨 위 '전체'),
/// 하단 파란 '확인'. 체크는 누르는 즉시 반영된다([onToggle]).
Future<void> showDataLabMetricSheet(
  BuildContext context, {
  required Set<String> selected,
  required ValueChanged<String> onToggle,
}) {
  return showWebOverlayModal<void>(
    context: context,
    alignment: Alignment.bottomCenter,
    padding: EdgeInsets.zero,
    builder: (_, close) => StatefulBuilder(
      builder: (ctx, setLocal) {
        bool allOn() =>
            kDataLabMetricDefs.every((d) => selected.contains(d.$1));
        Widget row(String label, bool on, VoidCallback onTap, {bool bold = false}) =>
            InkWell(
              onTap: () {
                onTap();
                setLocal(() {});
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                child: Row(
                  children: [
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
                      style: (bold ? SDSTextStyle.bold : SDSTextStyle.regular)
                          .copyWith(fontSize: 14, color: SDSColor.gray900),
                    ),
                  ],
                ),
              ),
            );
        return Material(
          color: SDSColor.snowliveWhite,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Text(
                  '표시 지표',
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    height: 24 / 16,
                    color: SDSColor.gray900,
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      row('전체', allOn(), () {
                        final on = allOn();
                        for (final (key, _) in kDataLabMetricDefs) {
                          if (on || !selected.contains(key)) onToggle(key);
                        }
                      }, bold: true),
                      for (final (key, label) in kDataLabMetricDefs)
                        row(label, selected.contains(key), () => onToggle(key)),
                    ],
                  ),
                ),
              ),
              Padding(
                // 흰 바탕은 바닥까지, 버튼만 하단 safe area 위로.
                padding: EdgeInsets.fromLTRB(
                  10,
                  20,
                  10,
                  10 + MediaQuery.of(ctx).padding.bottom,
                ),
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => close(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SDSColor.snowliveBlue,
                      elevation: 0,
                      splashFactory: NoSplash.splashFactory,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    child: Text(
                      '확인',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.snowliveWhite,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
