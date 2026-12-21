import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:com.snowlive/core/model/m_resortStatus.dart';

/// 스키장 운영현황(슬로프/리프트) + 리프트 대기시간 조회 — 앱/웹 공용.
///
/// 백엔드에 이미 있는 3개 공개 엔드포인트(AllowAny, 60초 캐시)를 resort_id로 한 번에
/// 병렬 호출해 [ResortStatusData]로 합친다. 별도 백엔드 변경 없음.
class ResortStatusAPI {
  static const String _base =
      'https://snowlive-api-c617725e2b78.herokuapp.com/api/resort';

  /// [resortId] (= 정적 ResortModel.index + 1)의 운영현황 스냅샷.
  /// 어느 한 종류가 비어도(수집 전 등) 나머지는 그대로 반환한다.
  static Future<ResortStatusData> fetchOverview(int resortId) async {
    Map<String, dynamic>? firstResort(http.Response? r) {
      if (r == null || r.statusCode != 200) return null;
      try {
        final body = jsonDecode(r.body);
        final list = (body is Map) ? (body['resorts'] as List?) : null;
        if (list == null || list.isEmpty) return null;
        return Map<String, dynamic>.from(list.first as Map);
      } catch (_) {
        return null;
      }
    }

    Future<http.Response?> get(String path) async {
      try {
        return await http
            .get(Uri.parse('$_base/$path/?resort_id=$resortId'))
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait([
      get('slope-status'),
      get('lift-status'),
      get('lift-wait'),
    ]);

    return ResortStatusData.fromApis(
      slopeResort: firstResort(results[0]),
      liftResort: firstResort(results[1]),
      waitResort: firstResort(results[2]),
    );
  }
}
