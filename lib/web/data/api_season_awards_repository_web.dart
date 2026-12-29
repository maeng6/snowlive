import 'dart:convert';

import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

/// 시즌 어워즈 서버 연동 저장소. `/api/awards/` 공개 API를 호출한다.
/// 완주(응모권)·크루 완주는 서버가 라이딩 기록으로 집계한다. 응답 JSON = 모델 fromJson 계약.
class ApiSeasonAwardsRepository implements SeasonAwardsRepository {
  static const String _base =
      'https://snowlive-api-c617725e2b78.herokuapp.com/api/awards';
  static const Duration _timeout = Duration(seconds: 20);

  int? get _uid {
    if (!Get.isRegistered<UserViewModel>()) return null;
    final id = Get.find<UserViewModel>().user?.user_id;
    return (id is int) ? id : int.tryParse('$id');
  }

  Map<String, String> _q([Map<String, String>? extra]) {
    final m = <String, String>{};
    final uid = _uid;
    if (uid != null) m['user_id'] = '$uid';
    if (extra != null) m.addAll(extra);
    return m;
  }

  Map<String, dynamic> _decode(http.Response r) {
    try {
      final b = json.decode(utf8.decode(r.bodyBytes));
      return b is Map<String, dynamic> ? b : {'data': b};
    } catch (_) {
      return {'message': '서버 응답을 해석할 수 없습니다. (${r.statusCode})'};
    }
  }

  @override
  Future<SeasonAwardsHome> fetchHome() async {
    final uri = Uri.parse('$_base/home/').replace(queryParameters: _q());
    final r = await http.get(uri).timeout(_timeout);
    if (r.statusCode != 200) {
      throw Exception('시즌 어워즈 정보를 불러오지 못했어요. (${r.statusCode})');
    }
    return SeasonAwardsHome.fromJson(_decode(r));
  }

  @override
  Future<AwardsRoundDetail> fetchRound(String roundId) async {
    final uri = Uri.parse('$_base/rounds/$roundId/').replace(queryParameters: _q());
    final r = await http.get(uri).timeout(_timeout);
    if (r.statusCode != 200) {
      throw Exception('회차 정보를 불러오지 못했어요. (${r.statusCode})');
    }
    return AwardsRoundDetail.fromJson(_decode(r));
  }

  Future<AwardsRoundDetail> _apply(String roundId, Map<String, dynamic> body) async {
    final uri = Uri.parse('$_base/rounds/$roundId/apply/')
        .replace(queryParameters: _q());
    final r = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(body))
        .timeout(_timeout);
    final data = _decode(r);
    if (r.statusCode != 200) {
      // 서버 메시지를 그대로 토스트로 보여주기 위해 메시지만 담아 던진다.
      throw Exception(data['message'] ?? '응모에 실패했어요.');
    }
    return AwardsRoundDetail.fromJson(data);
  }

  @override
  Future<AwardsRoundDetail> applySlope({
    required String roundId,
    required String slopeId,
    required AwardsApplyInfo info,
  }) =>
      _apply(roundId, {
        'type': 'slope',
        'slope_id': slopeId,
        'name': info.name,
        'phone': info.phone,
        'agreed': true,
      });

  @override
  Future<AwardsRoundDetail> applyCrew({
    required String roundId,
    required AwardsApplyInfo info,
  }) =>
      _apply(roundId, {
        'type': 'crew',
        'name': info.name,
        'phone': info.phone,
        'agreed': true,
      });
}
