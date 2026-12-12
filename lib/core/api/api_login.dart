import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:com.snowlive/core/api/ApiResponse.dart';

class LoginAPI {
  static const String baseUrl = 'https://snowlive-api-c617725e2b78.herokuapp.com/api/accounts';

  // 응답 바디를 JSON으로 안전 디코드. 5xx가 HTML/빈 응답을 줘도 예외 없이 빈 맵.
  Map<String, dynamic> _safeJson(List<int> bodyBytes) {
    try {
      final decoded = json.decode(utf8.decode(bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded};
    } catch (_) {
      return {};
    }
  }

  Future<ApiResponse> registerUser(Map<String, dynamic> body) async {
    // 타임아웃 + try/catch — 네트워크 지연/끊김/비JSON 응답이어도 무한로딩 대신
    // 실패(ApiResponse.error)로 돌려줘, 호출부가 로딩을 닫고 안내할 수 있게 한다.
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/register/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 20));
      final data = _safeJson(response.bodyBytes);
      if (response.statusCode == 201) {
        return ApiResponse.success(data);
      }
      return ApiResponse.error(data);
    } catch (e) {
      return ApiResponse.error({'message': '회원가입 요청 실패', 'detail': '$e'});
    }
  }

  Future<ApiResponse> compareDeviceId(Map<String, dynamic> body) async {
    const maxRetries = 3;
    const timeout = Duration(seconds: 10);

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        final response = await http.put(
          Uri.parse('$baseUrl/compare-device-id/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        ).timeout(timeout);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          return ApiResponse.success(data);
        } else {
          final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          return ApiResponse.error(data);
        }
      } catch (e) {
        if (attempt == maxRetries) rethrow;
        await Future.delayed(Duration(seconds: attempt));
      }
    }
    throw Exception('Max retries exceeded');
  }

  Future<ApiResponse> findUser(Map<String, dynamic> body) async {
    // 로그인→홈/온보딩 분기의 핵심 호출 — 타임아웃/예외로 멈추면 로딩이 영영 안 닫힌다.
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/find-user/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      final data = _safeJson(response.bodyBytes);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResponse.success(data);
      }
      return ApiResponse.error(data);
    } catch (e) {
      return ApiResponse.error({'message': '로그인 조회 실패', 'detail': '$e'});
    }
  }

  Future<ApiResponse> checkDisplayName(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/check-display-name/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      final data = _safeJson(response.bodyBytes);
      if (response.statusCode == 200) {
        return ApiResponse.success(data);
      }
      return ApiResponse.error(data);
    } catch (e) {
      return ApiResponse.error({'message': '닉네임 확인 실패', 'detail': '$e'});
    }
  }

  Future<ApiResponse> deleteUser(int user_id) async {
    print(user_id);
    final response = await http.delete(
      Uri.parse('$baseUrl/delete-user/${user_id}/'),
    );

    if(response.statusCode==200){
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.success(data);
    } else{
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.error(data);
    }

  }

  /// 웹 전용 로그인: uid로만 유저 조회 (device_id/token 안 보냄).
  /// 성공(200/201): {message:'login'|'이관성공', user:{...}} / 404: {message:'온보딩이동'}
  /// 앱 소셜 로그인 — 네이티브 SDK access_token을 보내 Firebase 커스텀 토큰을 받는다.
  /// body: {provider:'kakao', access_token:'...'} → data: {ok, custom_token, email, nickname}
  Future<ApiResponse> socialLogin(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/social-login/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      final data = _safeJson(response.bodyBytes);
      if (response.statusCode == 200 && data['ok'] == true) {
        return ApiResponse.success(data, statusCode: response.statusCode);
      }
      return ApiResponse.error(data, statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error({'message': '소셜 로그인 실패', 'detail': '$e'}, statusCode: 0);
    }
  }

  /// 온보딩 미완료 이탈 시 미가입 소셜(카카오/네이버) Firebase 유저 정리 요청.
  /// 실패해도 조용히 무시(best-effort).
  Future<void> socialDiscard(Map<String, dynamic> body) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/social-discard/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
    } catch (_) {}
  }

  /// 인앱 웹뷰(데이터랩) 로그인 핸드오프 — 앱의 Firebase ID 토큰을 보내 같은 uid의
  /// 커스텀 토큰을 받는다. body: {id_token:'...'} → data: {ok, custom_token}.
  Future<ApiResponse> webviewToken(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$baseUrl/webview-token/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode == 200 && data['ok'] == true) {
      return ApiResponse.success(data, statusCode: response.statusCode);
    }
    return ApiResponse.error(data, statusCode: response.statusCode);
  }

  /// 테스트 로그인(아이디/비번) — 어드민 앱 설정에 지정한 테스트 ID/PW를 보내면
  /// 고정 테스트 유저(닉네임 test_snowlive_134)의 Firebase 커스텀 토큰을 받는다.
  /// body: {login_id:'...', password:'...'} → data: {ok, custom_token, uid, nickname}
  Future<ApiResponse> testLogin(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/test-login/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      final data = _safeJson(response.bodyBytes);
      if (response.statusCode == 200 && data['ok'] == true) {
        return ApiResponse.success(data, statusCode: response.statusCode);
      }
      return ApiResponse.error(data, statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error({'message': '테스트 로그인 실패', 'detail': '$e'}, statusCode: 0);
    }
  }

  Future<ApiResponse> webLogin(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$baseUrl/web-login/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.success(data, statusCode: response.statusCode);
    } else {
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return ApiResponse.error(data, statusCode: response.statusCode);
    }
  }
}




