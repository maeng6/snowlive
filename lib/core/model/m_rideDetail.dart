import 'dart:math' as math;

/// 유료 궤적 상세 단일 원천(백엔드 /api/payment/season/ride-detail/<id>).
/// 앱·웹 공통 위젯이 이 모델을 그린다.
class RideDetail {
  final int ridingTrackId;
  final String? season;
  final List<List<double>> track; // [[lng,lat], ...]
  final RideSamples? samples;
  final RideSlope? slope;
  final RideRecord? record;
  final List<RideImuEvent> imuEvents; // 자이로 턴점(파란 점/반경) — 어드민과 동일 필터

  RideDetail({
    required this.ridingTrackId,
    this.season,
    required this.track,
    this.samples,
    this.slope,
    this.record,
    this.imuEvents = const [],
  });

  factory RideDetail.fromJson(Map<String, dynamic> j) {
    return RideDetail(
      ridingTrackId: (j['riding_track_id'] as num).toInt(),
      season: j['season']?.toString(),
      track: _coordList(j['track']),
      samples: j['samples'] is Map
          ? RideSamples.fromJson(Map<String, dynamic>.from(j['samples']))
          : null,
      slope: j['slope'] is Map
          ? RideSlope.fromJson(Map<String, dynamic>.from(j['slope']))
          : null,
      record: j['record'] is Map
          ? RideRecord.fromJson(Map<String, dynamic>.from(j['record']))
          : null,
      imuEvents: RideImuEvent.listFrom(j['imu_events']),
    );
  }
}

/// 자이로(IMU) 턴 피크 한 개. 어드민 분석 오버레이의 파란 점/반경선 원천.
/// t=상대ms, radius=턴 반경(m, null이면 '·'), side=곡률중심 좌(+1)/우(-1).
class RideImuEvent {
  final double t;
  final double? radius;
  final int side;

  RideImuEvent({required this.t, this.radius, this.side = 1});

  factory RideImuEvent.fromJson(Map<String, dynamic> j) {
    double? d(dynamic v) => (v is num) ? v.toDouble() : null;
    return RideImuEvent(
      t: d(j['t']) ?? 0,
      radius: d(j['radius']),
      side: (j['side'] is num) ? (j['side'] as num).toInt() : 1,
    );
  }

  static List<RideImuEvent> listFrom(dynamic v) {
    if (v is! List) return const [];
    final out = <RideImuEvent>[];
    for (final e in v) {
      if (e is Map) out.add(RideImuEvent.fromJson(Map<String, dynamic>.from(e)));
    }
    return out;
  }
}

List<List<double>> _coordList(dynamic v) {
  if (v is! List) return const [];
  final out = <List<double>>[];
  for (final e in v) {
    if (e is List && e.length >= 2) {
      final a = (e[0] as num?)?.toDouble();
      final b = (e[1] as num?)?.toDouble();
      if (a != null && b != null) out.add([a, b]);
    }
  }
  return out;
}

List<double> _numList(dynamic v) {
  if (v is! List) return const [];
  return v.map((e) => (e is num) ? e.toDouble() : double.nan).toList();
}

class RideSamples {
  final List<double> t; // ms
  final List<double> lat;
  final List<double> lng;
  final List<double?> alt; // m (nullable)
  final List<double> spd; // km/h (smoothed)

  RideSamples({
    required this.t,
    required this.lat,
    required this.lng,
    required this.alt,
    required this.spd,
  });

  int get length => lat.length;
  bool get hasData => length >= 2;

  factory RideSamples.fromJson(Map<String, dynamic> j) {
    final altRaw = j['alt'];
    final alt = (altRaw is List)
        ? altRaw.map<double?>((e) => (e is num) ? e.toDouble() : null).toList()
        : <double?>[];
    return RideSamples(
      t: _numList(j['t']),
      lat: _numList(j['lat']),
      lng: _numList(j['lng']),
      alt: alt,
      spd: _numList(j['spd']),
    );
  }
}

class RideSlope {
  final int? slopeId;
  final String? fullname;
  final String? nickname;
  final List<List<double>> area; // 외곽 링 [[lng,lat], ...]
  final List<List<double>> axis; // 진행축(상단 entry → 하단 exit)

  RideSlope({
    this.slopeId,
    this.fullname,
    this.nickname,
    required this.area,
    required this.axis,
  });

  bool get hasPolygon => area.length >= 3 && axis.length >= 2;

  factory RideSlope.fromJson(Map<String, dynamic> j) {
    // area: Polygon.coords → [ [ [lng,lat], ... ] ] (링 리스트). 외곽 링만 사용.
    List<List<double>> ring = const [];
    final a = j['area'];
    if (a is List && a.isNotEmpty) {
      if (a.first is List && (a.first as List).isNotEmpty && (a.first as List).first is List) {
        ring = _coordList(a.first); // [ring][point][xy]
      } else {
        ring = _coordList(a); // 이미 [point][xy]
      }
    }
    return RideSlope(
      slopeId: (j['slope_id'] as num?)?.toInt(),
      fullname: j['fullname']?.toString(),
      nickname: j['nickname']?.toString(),
      area: ring,
      axis: _coordList(j['axis']),
    );
  }
}

class RideRecord {
  final double? score;
  final double? distance;
  final double? avgSpeed;
  final double? maxSpeed;
  final double? verticalDrop;
  final double? gradient;
  // 턴 지표(어드민 라이딩조회와 동일). 분류: 숏<5m / 미들 5~10m / 롱≥10m.
  final int? turnCount;
  final int? turnShort;
  final int? turnMedium;
  final int? turnLong;
  final double? turnRadiusAvg; // 중앙 턴반경(m)
  final int? turnSymmetry; // 좌우 턴밸런스 0~100
  final String? turnSrc; // imu/gps/fused
  // 라이딩 시각(KST 네이티브). 이미지 저장 파일명 등에 쓴다. pass_time=하강 완료 시각.
  final DateTime? startedAt;
  final DateTime? passTime;

  /// 대표 라이딩 시각(종료 시각 우선, 없으면 시작 시각).
  DateTime? get rideTime => passTime ?? startedAt;

  RideRecord({
    this.score,
    this.distance,
    this.avgSpeed,
    this.maxSpeed,
    this.verticalDrop,
    this.gradient,
    this.turnCount,
    this.turnShort,
    this.turnMedium,
    this.turnLong,
    this.turnRadiusAvg,
    this.turnSymmetry,
    this.turnSrc,
    this.startedAt,
    this.passTime,
  });

  factory RideRecord.fromJson(Map<String, dynamic> j) {
    double? d(dynamic v) => (v is num) ? v.toDouble() : null;
    int? i(dynamic v) => (v is num) ? v.toInt() : null;
    return RideRecord(
      score: d(j['score']),
      distance: d(j['distance']),
      avgSpeed: d(j['avg_speed']),
      maxSpeed: d(j['max_speed']),
      verticalDrop: d(j['vertical_drop']),
      gradient: d(j['gradient']),
      turnCount: i(j['turn_count']),
      turnShort: i(j['turn_short']),
      turnMedium: i(j['turn_medium']),
      turnLong: i(j['turn_long']),
      turnRadiusAvg: d(j['turn_radius_avg']),
      turnSymmetry: i(j['turn_symmetry']),
      turnSrc: j['turn_src']?.toString(),
      startedAt: rideDateTimeFromJson(j['started_at']),
      passTime: rideDateTimeFromJson(j['pass_time']),
    );
  }
}

/// 백엔드 라이딩 시각 문자열("2026-01-15 09:23:45", KST 네이티브) → DateTime.
/// USE_TZ=False·TIME_ZONE=Asia/Seoul 이라 값 자체가 이미 KST — 그대로 파싱해 쓴다.
DateTime? rideDateTimeFromJson(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return DateTime.tryParse(v.replaceFirst(' ', 'T'));
}

/// 라이딩 시각 → 파일명용 스탬프 'yyyyMMdd_HHmmss'(없으면 현재시각).
String rideFileStamp(DateTime? t) {
  final ts = t ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${ts.year}${two(ts.month)}${two(ts.day)}_'
      '${two(ts.hour)}${two(ts.minute)}${two(ts.second)}';
}

/// 서버 _render_track_svg_slope와 동일한 좌표 변환:
/// 진행축(axis)이 화면 '위→아래'가 되도록 회전 투영한 뒤 bbox에 맞춰 스케일.
class RideProjection {
  final double kx;
  final double a0x, a0y;
  final double ux, uy, vx, vy;
  final double minsx, minsy, spanx, spany;

  RideProjection._(this.kx, this.a0x, this.a0y, this.ux, this.uy, this.vx,
      this.vy, this.minsx, this.minsy, this.spanx, this.spany);

  /// ring(외곽)·axis·track(궤적)으로 투영을 구성. 폴리곤 없으면 북쪽 위 기본.
  factory RideProjection.build({
    required List<List<double>> ring,
    required List<List<double>> axis,
    required List<List<double>> track,
  }) {
    final all = <List<double>>[...ring, ...track];
    if (all.isEmpty) {
      return RideProjection._(1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 1);
    }
    final meanLat = all.map((p) => p[1]).reduce((a, b) => a + b) / all.length;
    final kx = math.cos(meanLat * math.pi / 180);
    final kxv = kx == 0 ? 1e-9 : kx;

    double px(List<double> p) => p[0] * kxv;
    double py(List<double> p) => p[1];

    double ux, uy, vx, vy, a0x, a0y;
    if (axis.length >= 2) {
      a0x = px(axis.first);
      a0y = py(axis.first);
      final a1x = px(axis.last);
      final a1y = py(axis.last);
      final dx = a1x - a0x, dy = a1y - a0y;
      final l = math.sqrt(dx * dx + dy * dy);
      final ll = l == 0 ? 1e-9 : l;
      vx = dx / ll;
      vy = dy / ll; // 진행 = 아래(+sy)
      ux = vy;
      uy = -vx; // 오른쪽(+sx)
    } else {
      a0x = px(all.first);
      a0y = py(all.first);
      ux = 1;
      uy = 0;
      vx = 0;
      vy = 1;
    }

    List<double> rot(List<double> p) {
      final rx = px(p) - a0x, ry = py(p) - a0y;
      return [rx * ux + ry * uy, rx * vx + ry * vy];
    }

    final bb = <List<double>>[...ring.map(rot), ...track.map(rot)];
    double minsx = bb.first[0], maxsx = bb.first[0];
    double minsy = bb.first[1], maxsy = bb.first[1];
    for (final s in bb) {
      if (s[0] < minsx) minsx = s[0];
      if (s[0] > maxsx) maxsx = s[0];
      if (s[1] < minsy) minsy = s[1];
      if (s[1] > maxsy) maxsy = s[1];
    }
    final spanx = (maxsx - minsx) == 0 ? 1e-9 : (maxsx - minsx);
    final spany = (maxsy - minsy) == 0 ? 1e-9 : (maxsy - minsy);
    return RideProjection._(
        kxv, a0x, a0y, ux, uy, vx, vy, minsx, minsy, spanx, spany);
  }

  /// 경위도 → 회전 투영 좌표(스케일 전).
  List<double> rot(List<double> p) {
    final rx = p[0] * kx - a0x, ry = p[1] - a0y;
    return [rx * ux + ry * uy, rx * vx + ry * vy];
  }
}
