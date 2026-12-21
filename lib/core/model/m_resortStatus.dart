// 스키장 슬로프/리프트 운영현황 + 리프트 대기시간 — 앱/웹 공용 모델.
// 백엔드 3종 API(slope-status / lift-status / lift-wait)를 합쳐 다이얼로그·바텀시트에서 쓴다.
//  - 운영중 판정: status == '운영중'
//  - 리프트 정렬: ①운영중 먼저 ②운영중 중 대기데이터 있는 것 먼저 ③이름순
//  - 슬로프 정렬: ①운영중 먼저 ②이름순

const String kStatusOpen = '운영중';

/// 스키장이 운영현황을 공개하지 않아 운영 여부를 모르는 상태.
const String kStatusUnknown = '알수없음';

/// 슬로프 한 줄(운영현황).
class SlopeStatusLine {
  final String name;
  final String status; // 운영중 / 준비중 / 마감 등
  final bool? day;
  final bool? night;

  const SlopeStatusLine({required this.name, required this.status, this.day, this.night});

  bool get isOpen => status == kStatusOpen;

  factory SlopeStatusLine.fromJson(Map<String, dynamic> j) => SlopeStatusLine(
        name: (j['name'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        day: j['day'] is bool ? j['day'] as bool : null,
        night: j['night'] is bool ? j['night'] as bool : null,
      );
}

/// 리프트 한 줄(운영현황 + 대기시간 병합).
class LiftStatusLine {
  final String name;
  final String status;
  final bool? day;
  final bool? night;
  final double? waitMin; // 대기 평균(분, 소수1자리). 대기 데이터 없으면 null.

  const LiftStatusLine({
    required this.name,
    required this.status,
    this.day,
    this.night,
    this.waitMin,
  });

  bool get isOpen => status == kStatusOpen;
  bool get isUnknown => status == kStatusUnknown;
  bool get hasWait => waitMin != null;

  LiftStatusLine copyWith({double? waitMin}) => LiftStatusLine(
        name: name,
        status: status,
        day: day,
        night: night,
        waitMin: waitMin ?? this.waitMin,
      );

  factory LiftStatusLine.fromJson(Map<String, dynamic> j) => LiftStatusLine(
        name: (j['name'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        day: j['day'] is bool ? j['day'] as bool : null,
        night: j['night'] is bool ? j['night'] as bool : null,
      );
}

/// 한 스키장의 운영현황 스냅샷(슬로프 + 리프트 + 대기).
class ResortStatusData {
  final List<SlopeStatusLine> slopes; // 정렬 완료
  final List<LiftStatusLine> lifts; // 정렬 완료(대기 병합)
  final bool slopeSourceOk;
  final bool liftSourceOk;
  final String? slopeScrapedAt;
  final String? liftScrapedAt;
  // 스키장 운영시간 — 서버가 오늘 날짜·요일로 성수기/비수기 × 주중/주말 카테고리를 자동
  // 선택해 해당 주간/야간/심야 값을 내려준다. 주간/야간/심야 헤더 아래에 표기. 빈 문자열이면 미표기.
  final String dayHours;
  final String nightHours;
  final String lateHours;
  // 적용 중인 카테고리 라벨(예 '성수기 주말'). op_hours 미설정이면 빈 문자열.
  final String hoursLabel;

  const ResortStatusData({
    required this.slopes,
    required this.lifts,
    this.slopeSourceOk = false,
    this.liftSourceOk = false,
    this.slopeScrapedAt,
    this.liftScrapedAt,
    this.dayHours = '',
    this.nightHours = '',
    this.lateHours = '',
    this.hoursLabel = '',
  });

  int get slopeOpenCount => slopes.where((s) => s.isOpen).length;
  int get liftOpenCount => lifts.where((l) => l.isOpen).length;

  /// 3개 API의 raw 응답(각각 {resorts:[...]})을 합쳐 1개 스키장 데이터로 조립한다.
  factory ResortStatusData.fromApis({
    required Map<String, dynamic>? slopeResort,
    required Map<String, dynamic>? liftResort,
    required Map<String, dynamic>? waitResort,
  }) {
    // 슬로프
    final rawSlopes = (slopeResort?['slopes'] as List?) ?? const [];
    final slopes = rawSlopes
        .whereType<Map>()
        .map((e) => SlopeStatusLine.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort(_slopeCompare);

    // 대기시간 맵(정규화된 이름→분). 운영현황과 대기시간의 리프트명 표기가 달라서
    // ("호크" vs "호크리프트") 공백·"리프트" 접미사를 떼고 맞춘다. 0분(1분 미만
    // 반올림 포함)도 유효한 값이라 버리지 않는다(대기 없음=0분).
    final waitMap = <String, double>{};
    final rawWaits = (waitResort?['lifts'] as List?) ?? const [];
    for (final w in rawWaits.whereType<Map>()) {
      final key = _normLiftName((w['name'] ?? '').toString());
      final avg = w['avg_min'];
      if (key.isEmpty || avg == null) continue;
      final m = (avg is num) ? avg.toDouble() : double.tryParse(avg.toString());
      if (m != null && m >= 0) waitMap[key] = m;
    }

    // 리프트 + 대기 병합
    final rawLifts = (liftResort?['lifts'] as List?) ?? const [];
    final lifts = rawLifts
        .whereType<Map>()
        .map((e) {
          final l = LiftStatusLine.fromJson(Map<String, dynamic>.from(e));
          return l.copyWith(waitMin: waitMap[_normLiftName(l.name)]);
        })
        .toList()
      ..sort(_liftCompare);

    // 운영시간은 스키장 단위 값 — 슬로프/리프트 응답 중 비어있지 않은 쪽을 쓴다.
    String pickHours(String key) {
      final a = (slopeResort?[key] ?? '').toString().trim();
      if (a.isNotEmpty) return a;
      return (liftResort?[key] ?? '').toString().trim();
    }

    return ResortStatusData(
      slopes: slopes,
      lifts: lifts,
      slopeSourceOk: (slopeResort?['source_ok'] ?? false) == true,
      liftSourceOk: (liftResort?['source_ok'] ?? false) == true,
      slopeScrapedAt: slopeResort?['scraped_at']?.toString(),
      liftScrapedAt: liftResort?['scraped_at']?.toString(),
      dayHours: pickHours('day_hours'),
      nightHours: pickHours('night_hours'),
      lateHours: pickHours('late_hours'),
      hoursLabel: pickHours('hours_label'),
    );
  }

  /// 리프트명 정규화: 공백 제거 + 끝의 "리프트" 접미사 제거.
  /// 운영현황("호크")과 대기시간("호크리프트") 표기 차이를 흡수한다.
  /// "곤돌라"는 그 자체가 리프트명이므로 건드리지 않는다.
  static String _normLiftName(String raw) {
    var s = raw.replaceAll(' ', '').trim();
    if (s.length > 2 && s.endsWith('리프트')) {
      s = s.substring(0, s.length - 3);
    }
    return s;
  }

  static int _slopeCompare(SlopeStatusLine a, SlopeStatusLine b) {
    // ①운영중 먼저 ②이름순
    if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
    return a.name.compareTo(b.name);
  }

  static int _liftCompare(LiftStatusLine a, LiftStatusLine b) {
    // ①운영중 먼저
    if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
    // ②운영중 그룹 안에서 대기데이터 있는 것 먼저
    if (a.isOpen) {
      if (a.hasWait != b.hasWait) return a.hasWait ? -1 : 1;
    }
    // ③이름순
    return a.name.compareTo(b.name);
  }
}
