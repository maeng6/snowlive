import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/core/api/api_login.dart';
import 'package:com.snowlive/core/api/ApiResponse.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/util/web_in_app.dart';

/// 웹 자동로그인 상태. UI(팀원)는 스플래시/가드에서 이 값으로 라우팅한다.
enum WebAuthStatus { checking, authenticated, unauthenticated, needOnboarding }

/// 웹 전용 자동로그인 뷰모델 (UI 없음).
///
/// Firebase가 브라우저에 세션을 자동 유지하므로, 앱 로드 시 세션을 확인해
/// 로그인 상태를 복원한다. secure_storage/device 불필요.
///
/// [UI 연결 가이드]
///  - 앱 진입(스플래시)에서 `checkAuth()` 호출 후 `status` 관찰
///  - authenticated → 홈 / unauthenticated → 로그인 / needOnboarding → 온보딩
class AuthCheckViewModelWeb extends GetxController {
  final LoginAPI _loginAPI = LoginAPI();
  UserViewModel get _userVM => Get.find<UserViewModel>();

  final Rx<WebAuthStatus> _status = WebAuthStatus.checking.obs;
  WebAuthStatus get status => _status.value;
  Rx<WebAuthStatus> get statusRx => _status;

  @override
  void onInit() {
    super.onInit();
    checkAuth();
  }

  Future<void> checkAuth() async {
    _status.value = WebAuthStatus.checking;
    // ⚠️ 앱 인앱 웹뷰(안드로이드 시스템 WebView) 대응 — 일부 기기에서 WebView의
    // IndexedDB가 불안정해 Firebase Auth persistence 초기화가 막히면, 아래
    // authStateChanges().first 가 첫 이벤트를 영영 못 받아 무한 대기한다(화면이
    // 로딩 스켈레톤에 고착). 인앱에서는 세션을 메모리에만 두어 IndexedDB 의존을
    // 없앤다(앱이 진입할 때마다 커스텀 토큰을 새로 넘겨주므로 영속이 불필요).
    if (webIsInApp()) {
      try {
        await FirebaseAuth.instance.setPersistence(Persistence.NONE);
      } catch (_) {}
    }
    // 앱 인앱 웹뷰 로그인 핸드오프 — URL에 ?token=<customToken>이 있으면(앱이 자기
    // Firebase ID토큰을 백엔드에 넘겨 받아온 커스텀 토큰), authStateChanges 확인 전에
    // 먼저 로그인시켜 같은 계정으로 세션을 만든다. 일반 웹 접속엔 token이 없어 무시된다.
    await _consumeWebviewToken();
    // authStateChanges().first: Firebase가 저장된 세션을 복원할 때까지 대기 (currentUser는 초기에 null일 수 있음)
    // 안전망 — 웹뷰 저장소 문제 등으로 첫 이벤트가 안 오면 무한 대기하지 않게 타임아웃.
    // (토큰 로그인에 성공했으면 currentUser로 폴백해 그대로 진행한다.)
    User? fbUser;
    try {
      fbUser = await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      fbUser = FirebaseAuth.instance.currentUser;
    }
    // 과거에 쓰던 익명 세션이 브라우저에 남아 있으면, 그 계정이 콘솔에서 삭제됐거나
    // 익명 공급자가 꺼진 경우 토큰 갱신이 identitytoolkit 400으로 계속 실패한다.
    // 더 이상 익명 로그인을 쓰지 않으므로, 남아 있으면 조용히 정리(로그아웃)한다.
    if (fbUser != null && fbUser.isAnonymous) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      _status.value = WebAuthStatus.unauthenticated;
      return;
    }
    if (fbUser == null) {
      _status.value = WebAuthStatus.unauthenticated;
      return;
    }
    try {
      final ApiResponse res = await _loginAPI.webLogin({'uid': fbUser.uid});
      if (res.success) {
        final user = (res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
        await _userVM.updateUserModel_api(_asInt(user['user_id']));
        _status.value = WebAuthStatus.authenticated;
      } else {
        final err = res.error as Map<String, dynamic>?;
        _status.value = (err != null && err['message'] == '온보딩이동')
            ? WebAuthStatus.needOnboarding
            : WebAuthStatus.unauthenticated;
      }
    } catch (_) {
      _status.value = WebAuthStatus.unauthenticated;
    }
  }

  /// 로그인/회원가입이 끝난 직후 호출한다.
  ///
  /// ⚠️ [checkAuth]는 `onInit`에서 **앱 로드 때 한 번만** 돌고, 그 뒤 상태를 바꾸는 건
  /// [signOut]뿐이었다. 그래서 세션 중에 로그인해도 `status`가 `unauthenticated`에
  /// 머물러, 이 값을 보는 화면들이 전부 로그인 전 상태로 남았다
  /// (키워드 알림 설정이 로그인 후에도 로그인 유도를 계속 띄우던 문제,
  ///  커뮤니티·중고거래 상세의 `ever(statusRx)` 재조회가 안 걸리던 문제).
  ///
  /// 호출 시점에 [LoginViewModelWeb]/온보딩이 이미 서버 조회와 [UserViewModel]
  /// 세팅을 마쳤으므로 다시 네트워크를 타지 않고 상태만 맞춘다.
  void markAuthenticated() {
    if (_status.value == WebAuthStatus.authenticated) return;
    _status.value = WebAuthStatus.authenticated;
  }

  /// 로그아웃 공통 — Firebase 세션 · `status` · **[UserViewModel]까지 한 번에** 비운다.
  ///
  /// ⚠️ 예전에는 유저 모델을 호출부가 각자 지웠다(GNB 3곳만 `resetUser()`를 불렀다).
  /// 그래서 설정 화면의 로그아웃·회원탈퇴는 세션만 끊고 모델이 남아, GNB가
  /// 계속 로그인 상태(프로필·마이페이지)로 보였다. 로그인 여부를 보는 화면은
  /// `status`가 아니라 `userVM.user.user_id`를 읽는 곳이 많아서 체감상 "로그아웃이
  /// 안 되는" 상태가 된다.
  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    _userVM.resetUser();
    _status.value = WebAuthStatus.unauthenticated;
  }

  /// URL의 `token`(커스텀 토큰)을 소비해 signInWithCustomToken.
  ///
  /// 해시 라우팅이라 토큰은 실제 쿼리(`/?token=..#/season-pass`)나 프래그먼트 쿼리
  /// (`/#/season-pass?token=..`) 어디에든 올 수 있어 둘 다 확인한다. 한 번 쓰면
  /// 주소에서 지워(히스토리·재로드 시 재사용 방지) 깔끔하게 둔다. 실패해도
  /// 조용히 넘어가(일반 로그인 플로우로 폴백) 전체가 막히지 않게 한다.
  Future<void> _consumeWebviewToken() async {
    try {
      final base = Uri.base;
      String? token = base.queryParameters['token'];
      if (token == null || token.isEmpty) {
        final frag = base.fragment; // 예: '/season-pass?token=xxx&inapp=1'
        final qi = frag.indexOf('?');
        if (qi >= 0) {
          token = Uri.splitQueryString(frag.substring(qi + 1))['token'];
        }
      }
      if (token == null || token.isEmpty) return;
      await FirebaseAuth.instance.signInWithCustomToken(token);
    } catch (_) {
      // 토큰이 만료/위조/오류여도 일반 세션 확인으로 폴백한다.
    }
  }

  int _asInt(dynamic v) => v is int ? v : int.parse('$v');
}
