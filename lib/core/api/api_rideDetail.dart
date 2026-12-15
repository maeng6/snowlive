import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:com.snowlive/core/api/ApiResponse.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart'
    show RideTrackLine;

/// 유료 궤적 상세 조회 API. 유료 게이트는 서버에서(그 시즌 PAID 시즌권 보유).
class RideDetailAPI {
  static const String baseUrl =
      'https://snowlive-api-c617725e2b78.herokuapp.com/api/payment/season';

  /// 데이터랩 **체험(목업)** 훅 — 비구독자 체험 화면에서 웹이 설정한다.
  /// non-null이고 해당 kind에 대해 non-null을 돌려주면 네트워크 대신 그 데이터를
  /// 쓴다. kind: 'list' | 'stats' | 'tracks' | 'detail'. 앱에선 항상 null이라
  /// 실동작에 영향이 없다(그리드·경로·여러경로·통계 전부 이 API만 거친다).
  static dynamic Function(String kind, Map<String, dynamic> args)? demoResolver;

  Future<ApiResponse> fetchRideDetail(
      {required int userId, required int trackId}) async {
    final _demo = demoResolver?.call('detail', {'trackId': trackId});
    if (_demo != null) return ApiResponse.success(_demo);
    final uri = Uri.parse('$baseUrl/ride-detail/$trackId/')
        .replace(queryParameters: {'user_id': userId.toString()});
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return ApiResponse.success(json.decode(utf8.decode(response.bodyBytes)));
    }
    return ApiResponse.error(json.decode(utf8.decode(response.bodyBytes)));
  }

  /// 내 궤적 목록(상세 진입용).
  Future<ApiResponse> fetchRideList({required int userId}) async {
    final _demo = demoResolver?.call('list', {});
    if (_demo != null) return ApiResponse.success(_demo);
    final uri = Uri.parse('$baseUrl/ride-list/')
        .replace(queryParameters: {'user_id': userId.toString()});
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return ApiResponse.success(json.decode(utf8.decode(response.bodyBytes)));
    }
    return ApiResponse.error(json.decode(utf8.decode(response.bodyBytes)));
  }

  /// 선택한 다수 기록의 궤적 좌표(누적 궤적용). ids=ranking_id 목록.
  Future<ApiResponse> fetchRideTracks(
      {required int userId, required List<int> ids}) async {
    final _demo = demoResolver?.call('tracks', {'ids': ids});
    if (_demo != null) return ApiResponse.success(_demo);
    final uri = Uri.parse('$baseUrl/ride-tracks/').replace(queryParameters: {
      'user_id': userId.toString(),
      'ids': ids.join(','),
    });
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return ApiResponse.success(json.decode(utf8.decode(response.bodyBytes)));
    }
    return ApiResponse.error(json.decode(utf8.decode(response.bodyBytes)));
  }

  /// 여러 경로 보기용 — [ids]를 [chunk]개씩 나눠 받고, 받는 즉시 가벼운 사본([RideTrackLine.lite])
  /// 으로 바꿔 원본은 버린다. 100개 넘게 한 번에 받으면 응답·파싱 원본이 한꺼번에 메모리에 올라가
  /// 휴대폰에서 튕겼다. 응답 순서는 [ids] 순서를 따른다(요청 단위로 이어 붙인다).
  Future<List<RideTrackLine>> fetchRideTrackLinesLite(
      {required int userId,
      required List<int> ids,
      int chunk = 25,
      void Function(int done, int total)? onProgress}) async {
    final out = <RideTrackLine>[];
    for (var i = 0; i < ids.length; i += chunk) {
      final part = ids.sublist(i, math.min(i + chunk, ids.length));
      final res = await fetchRideTracks(userId: userId, ids: part);
      if (res.success && res.data is Map && res.data['tracks'] is List) {
        for (final e in (res.data['tracks'] as List)) {
          out.add(RideTrackLine.fromJson(Map<String, dynamic>.from(e)).lite());
        }
      }
      onProgress?.call(math.min(i + chunk, ids.length), ids.length);
    }
    return out;
  }

  /// 프로모션(쿠폰) 코드 적용. 성공 시 해당 시즌 유료기능 해금.
  /// 응답: {ok, message, season, is_paid, ...} 또는 실패 {ok:false, error, message}.
  Future<ApiResponse> redeemPromotionCode(
      {required int userId, required String code}) async {
    final uri = Uri.parse('$baseUrl/redeem-coupon/');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'user_id': userId, 'code': code}),
    );
    final decoded = json.decode(utf8.decode(response.bodyBytes));
    if (response.statusCode == 200) {
      return ApiResponse.success(decoded);
    }
    return ApiResponse.error(decoded);
  }

  /// 데이터랩 대시보드 분포/백분위 통계. resortId가 있으면 그 스키장만.
  /// 응답: slope_count/ride_time/ride_distance/avg_speed/max_speed/score 각
  /// {bins,my_value,my_bin,top_pct,n,min,max} + radar(6축).
  Future<ApiResponse> fetchRideStats(
      {required int userId, int? resortId}) async {
    final _demo = demoResolver?.call('stats', {'resortId': resortId});
    if (_demo != null) return ApiResponse.success(_demo);
    final qp = {'user_id': userId.toString()};
    if (resortId != null) qp['resort_id'] = resortId.toString();
    final uri = Uri.parse('$baseUrl/ride-stats/').replace(queryParameters: qp);
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return ApiResponse.success(json.decode(utf8.decode(response.bodyBytes)));
    }
    return ApiResponse.error(json.decode(utf8.decode(response.bodyBytes)));
  }
}
