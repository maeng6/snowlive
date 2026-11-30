import 'dart:math' as math;

/// 궤적 말미 '역행 꼬리' 트림 길이.
///
/// 바닥에서 멈춰 리프트 쪽으로 미끄러지거나(드리프트) 되돌아가는 꼬리는 축 진행률이
/// **최대점 이후 역행**한다. 속도 임계로는 '느린 바닥 활강'(정상)과 '느린 역행'(꼬리)을
/// 구분 못 하므로, 축 진행률 역행량으로 판정한다.
///
/// - [track]: [[lng,lat], ...]
/// - [axis] : 진행축 [[lng,lat], ...] (상단→하단)
/// - 최대 진행 지점 이후 [retreatTolM] 이상 역행하면 그 최대점까지만 유지(역행 꼬리 컷).
///   미미하면(카빙 흔들림 등) 전체 유지.
/// 반환: 유지할 점 개수(keep). 축 없거나 점<6이면 전체 유지.
int rideTailKeepLenByRetreat(List<List<double>> track, List<List<double>> axis,
    {double retreatTolM = 10.0}) {
  final n = track.length;
  if (n < 6 || axis.length < 2) return n;
  final cum = List<double>.filled(axis.length, 0.0);
  for (int i = 1; i < axis.length; i++) {
    cum[i] = cum[i - 1] + _havM(axis[i - 1], axis[i]);
  }
  final axisLen = cum.last;
  if (axisLen <= 0) return n;

  final prog = <double>[for (final p in track) _projAlongM(p, axis, cum)];
  int iMax = 0;
  double mx = prog[0];
  for (int i = 1; i < n; i++) {
    if (prog[i] > mx) {
      mx = prog[i];
      iMax = i;
    }
  }
  if (iMax >= n - 1) return n; // 최대가 마지막 → 역행 없음
  final retreat = mx - prog[n - 1];
  if (retreat < retreatTolM) return n; // 미미한 흔들림 → 전체 유지
  return iMax + 1; // 역행 꼬리 컷(최대 진행 지점까지만)
}

double _havM(List<double> a, List<double> b) {
  const r = 6371000.0;
  final la1 = a[1] * math.pi / 180, la2 = b[1] * math.pi / 180;
  final dla = (b[1] - a[1]) * math.pi / 180, dlo = (b[0] - a[0]) * math.pi / 180;
  final h = math.sin(dla / 2) * math.sin(dla / 2) +
      math.cos(la1) * math.cos(la2) * math.sin(dlo / 2) * math.sin(dlo / 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(h)));
}

/// 점 p를 축 폴리라인에 투영한 '시작부터의 거리(m)'. 평면근사(위도 코사인 스케일).
double _projAlongM(List<double> p, List<List<double>> axis, List<double> cum) {
  final kx = math.cos(p[1] * math.pi / 180) * 111320.0;
  const ky = 111320.0;
  final px = p[0] * kx, py = p[1] * ky;
  double bestD2 = double.infinity, bestAlong = 0.0;
  for (int i = 0; i < axis.length - 1; i++) {
    final ax = axis[i][0] * kx, ay = axis[i][1] * ky;
    final bx = axis[i + 1][0] * kx, by = axis[i + 1][1] * ky;
    final dx = bx - ax, dy = by - ay;
    final seg2 = dx * dx + dy * dy;
    double t = seg2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / seg2 : 0.0;
    if (t < 0) t = 0;
    if (t > 1) t = 1;
    final qx = ax + dx * t, qy = ay + dy * t;
    final d2 = (px - qx) * (px - qx) + (py - qy) * (py - qy);
    if (d2 < bestD2) {
      bestD2 = d2;
      bestAlong = cum[i] + math.sqrt(seg2) * t;
    }
  }
  return bestAlong;
}
