import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:com.snowlive/mobile/test_polygon/slope_geometry.dart';
import 'package:com.snowlive/mobile/test_polygon/polygon_session_machine.dart';
import 'package:com.snowlive/mobile/service/auto_ride_task.dart';

// ── 좌표 하니스 (polygon_session_test.dart와 동일 규약: x=동/m, y=북/m) ──
const double _oLat = 37.6529, _oLng = 126.8967;
GeoPt pt(double xM, double yM) {
  final lat = _oLat + yM / 111320.0;
  final lng = _oLng + xM / (111320.0 * math.cos(_oLat * math.pi / 180));
  return GeoPt(lat, lng);
}

List<double> _ll(double x, double y) {
  final p = pt(x, y);
  return [p.lng, p.lat];
}

Map<String, dynamic> slopeJson(
    int id, String name, List<List<double>> ringM, List<List<double>> axisM) {
  final ring = ringM.map((xy) => _ll(xy[0], xy[1])).toList();
  ring.add(ring.first);
  return {
    'slope_id': id,
    'fullname': name,
    'area': {'type': 'Polygon', 'coordinates': [ring]},
    'axis': {'type': 'LineString', 'coordinates': axisM.map((xy) => _ll(xy[0], xy[1])).toList()},
    'center': null,
  };
}

List<GeoPt> walk(List<List<double>> wpsM, {double stepM = 5}) {
  final wps = wpsM.map((xy) => pt(xy[0], xy[1])).toList();
  final out = <GeoPt>[];
  for (int i = 0; i < wps.length - 1; i++) {
    final a = wps[i], b = wps[i + 1];
    final n = math.max(1, (metersBetween(a, b) / stepM).round());
    for (int k = 0; k < n; k++) {
      final t = k / n;
      out.add(GeoPt(a.lat + (b.lat - a.lat) * t, a.lng + (b.lng - a.lng) * t));
    }
  }
  out.add(wps.last);
  return out;
}

// 단일 슬로프 A: 사각형 x[0,40] y[0,100], 축 상단(20,100)→하단(20,0)
SlopePoly slopeA() => SlopePoly.fromJson(slopeJson(
    1, 'A', [[0, 0], [40, 0], [40, 100], [0, 100]], [[20, 100], [20, 0]]));

/// 핸드오프 시뮬: machine1(bg)이 splitIdx까지 기록하고 flush(인계),
/// machine2(ui)가 splitIdx부터 새로 기록(시간 연속). 두 머신의 커밋을 반환.
({List<CommitEvent> bg, List<CommitEvent> ui}) runSplit(
    List<SlopePoly> slopes, List<GeoPt> pts, int splitIdx) {
  var t = DateTime(2026, 1, 1, 10);
  final m1 = PolygonSessionMachine(slopes);
  for (int i = 0; i < splitIdx; i++) {
    m1.onPoint(pts[i], t);
    t = t.add(const Duration(seconds: 1));
  }
  m1.flush(t); // bg 핸드오프: 잔여 세션 정산

  final m2 = PolygonSessionMachine(slopes);
  for (int i = splitIdx; i < pts.length; i++) {
    m2.onPoint(pts[i], t);
    t = t.add(const Duration(seconds: 1));
  }
  m2.flush(t);
  return (bg: m1.commits, ui: m2.commits);
}

void main() {
  group('핸드오프 분할→서버병합 전제 (시나리오 4)', () {
    test('Q1a: UI 새 머신이 폴리곤 한가운데서 시작해도 세션이 생성된다', () {
      // 정상 하강 경로를 중간(≈slope 50%)에서 끊어 UI가 이어받음.
      final pts = walk([[20, 120], [20, -20]]);
      final r = runSplit([slopeA()], pts, pts.length ~/ 2);
      // bg·ui 각각 라이딩이 잡혀야 한다(= 폴리곤 안 시작도 세션 생성됨 → '잔여 손실' 아님).
      expect(r.bg.length, 1, reason: 'bg가 전반부를 커밋해야 함');
      expect(r.ui.length, 1, reason: 'UI가 폴리곤 안에서 시작해 후반부를 커밋해야 함');
      expect(r.bg.first.slopeId, 1);
      expect(r.ui.first.slopeId, 1);
    });

    test('분할된 두 커밋의 진행률이 연속이다(서버 _try_merge_commit 게이트 통과)', () {
      final pts = walk([[20, 120], [20, -20]]);
      final r = runSplit([slopeA()], pts, pts.length ~/ 2);
      final bgExit = r.bg.first.exitProgress;
      final uiEntry = r.ui.first.entryProgress;

      // 서버 넓은창 병합 게이트: 직전 exit<0.85 AND (exit-0.12) <= 새 entry <= (exit+0.33)
      expect(bgExit, lessThan(0.85), reason: '중간 분할이라 bg exit는 바닥 전');
      expect(uiEntry, greaterThanOrEqualTo(bgExit - 0.12));
      expect(uiEntry, lessThanOrEqualTo(bgExit + 0.33));

      // 합쳐서 슬로프 거의 전체를 덮어야 함(앞: 0 근처 시작, 뒤: 1 근처 종료).
      expect(r.bg.first.entryProgress, lessThan(0.15), reason: '상단에서 시작');
      expect(r.ui.first.exitProgress, greaterThan(0.85), reason: '바닥까지 내려감');
    });

    test('시나리오 1: 끊김 없이 한 번에 내려오면 bg 단독 1커밋', () {
      // 분할 없음(splitIdx=전체) → machine2는 입력 없음.
      final pts = walk([[20, 120], [20, -20]]);
      final r = runSplit([slopeA()], pts, pts.length);
      expect(r.bg.length, 1);
      expect(r.ui.length, 0);
    });
  });

  group('소유권 상태머신 (AutoRideOwnership) — 이중기록 방지', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
    });

    test('claimForUi → owner=ui + bgStop=true (시나리오 3: bg가 포기할 근거)', () async {
      await AutoRideOwnership.claimForUi();
      expect(await AutoRideOwnership.owner(), 'ui');
      final p = await SharedPreferences.getInstance();
      expect(p.getBool(kPrefBgStopRequested), true);
    });

    test('release → owner 비움 + bgStop=false (라이브오프 후 bg 재개 가능)', () async {
      await AutoRideOwnership.claimForUi();
      await AutoRideOwnership.release();
      expect(await AutoRideOwnership.owner(), '');
      final p = await SharedPreferences.getInstance();
      expect(p.getBool(kPrefBgStopRequested), false);
    });

    test('release는 bg 소유 중이면 소유권을 빼앗지 않는다', () async {
      final p = await SharedPreferences.getInstance();
      await p.setString(kPrefRecordingOwner, 'bg'); // bg가 기록 중
      await AutoRideOwnership.release(); // UI가 라이브오프(자기 게 아님)
      expect(await AutoRideOwnership.owner(), 'bg', reason: 'bg 소유는 유지돼야 함');
    });

    test('기본 상태는 소유자 없음', () async {
      expect(await AutoRideOwnership.owner(), '');
    });
  });
}
