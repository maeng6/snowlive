import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'ApiResponse.dart';

class UserAPI {
  static const String baseUrl = 'https://snowlive-api-c617725e2b78.herokuapp.com/api/accounts';

  Future<ApiResponse> getUserInfo(int user_id, {String? fcm_token}) async {
    final Map<String, String> queryParams = {
      'user_id': user_id.toString(),
    };
    if (fcm_token != null && fcm_token.isNotEmpty) {
      queryParams['fcm_token'] = fcm_token;
    }
    // 앱 시작 시 설치 앱 버전(예: "3.5.6")을 함께 보내 서버 User.app_version 갱신.
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) queryParams['app_version'] = info.version;
    } catch (_) {}
    final Uri uri = Uri.parse('$baseUrl/get-user-info/').replace(
      queryParameters: queryParams,
    );

  print('📡 getUserInfo URL: $uri');
  print('📡 fcm_token 전달: ${fcm_token != null && fcm_token.isNotEmpty}');

    // 로그인 직후 유저모델 로딩의 핵심 — 타임아웃/예외로 멈추면 로딩 스피너가
    // 영영 안 닫혀 홈으로 못 넘어간다. 15초 타임아웃 + 안전 디코드.
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      Map<String, dynamic> data;
      try {
        final decoded = json.decode(utf8.decode(response.bodyBytes));
        data = decoded is Map<String, dynamic> ? decoded : {'data': decoded};
      } catch (_) {
        data = {};
      }
      if (response.statusCode == 200) {
        return ApiResponse.success(data);
      }
      return ApiResponse.error(data);
    } catch (e) {
      return ApiResponse.error({'message': '유저 정보 조회 실패', 'detail': '$e'});
    }
  }

  Future<ApiResponse> updateUserInfo(Map<String, dynamic> body) async {
    final response = await http.put(
      Uri.parse('https://snowlive-api-c617725e2b78.herokuapp.com/api/friend-detail-page/update-user/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if(response.statusCode==200){
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.success(data);
    } else{
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.error(data);
    }

  }

  Future<ApiResponse> blockUser(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('https://snowlive-api-c617725e2b78.herokuapp.com/api/community/block/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if(response.statusCode==201 || response.statusCode==400){
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.success(data);
    } else{
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.error(data);
    }
  }

  // 사용자 차단 해제
  Future<ApiResponse<Map<String, dynamic>>> unblockUser(String userId,
      String blockUserId) async {
    final response = await http.delete(
      Uri.parse('https://snowlive-api-c617725e2b78.herokuapp.com/api/community/block-user/'),
      body: json.encode({'user_id': userId, 'block_user_id': blockUserId}),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      return ApiResponse.success(json.decode(response.body));
    } else {
      return ApiResponse.error(json.decode(response.body));
    }
  }

}

