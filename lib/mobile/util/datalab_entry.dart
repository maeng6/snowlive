/// 데이터랩(유료 라이딩 데이터) 진입 — 노출 판정과 웹뷰 열기.
///
/// 데이터랩 화면 자체는 **웹에만** 있다(스라웹 `/season-pass`). 앱은 인앱
/// 웹뷰로 그대로 띄운다. 진입점이 리조트홈·더보기 두 곳이라, 토큰 핸드오프가
/// 양쪽에 복사되면 한쪽만 고쳐져 어긋난다 → 여기 한 벌만 둔다.
library;

import 'package:com.snowlive/core/api/api_login.dart';
import 'package:com.snowlive/core/api/api_seasonPass.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:com.snowlive/mobile/view/v_webPage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

/// 데이터랩 개선은 웹 **QA**에 먼저 배포된다 — 테스터가 최신본을 보게 QA 호스트를 쓴다.
const String _kDataLabOrigin = 'https://snowlive-web-qa.web.app';

/// 진입점 노출 여부 — 웹과 동일하게 서버 `show_paid`로 판정한다
/// (테스트 대상 OR 어드민 출시 토글). 비대상·게스트는 숨김.
Future<bool> dataLabVisible(dynamic userId) async {
  if (userId is! int) return false;
  try {
    final res = await SeasonPassAPI().fetchVisibility(userId: userId);
    return res.success && res.data is Map && res.data['show_paid'] == true;
  } catch (_) {
    return false;
  }
}

/// 데이터랩(웹)을 인앱 웹뷰로 연다 — 로그인 핸드오프 포함.
///
/// 웹뷰는 앱의 로그인 세션을 공유하지 못하므로, 앱의 Firebase ID 토큰을
/// 백엔드에 넘겨 같은 uid의 **커스텀 토큰**을 받아 URL로 전달한다. 웹은 이
/// 토큰으로 signInWithCustomToken 해서 같은 계정으로 로그인된다.
/// 토큰 발급에 실패해도 데이터랩은 열어준다(웹 로그인 화면으로 폴백).
Future<void> openDataLabWeb() async {
  var url = '$_kDataLabOrigin/#/season-pass';
  CustomFullScreenDialog.showDialog();
  try {
    final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (idToken != null && idToken.isNotEmpty) {
      final res = await LoginAPI().webviewToken({'id_token': idToken});
      final token = (res.success && res.data is Map)
          ? res.data['custom_token'] as String?
          : null;
      if (token != null && token.isNotEmpty) {
        url = '$_kDataLabOrigin/#/season-pass'
            '?token=${Uri.encodeComponent(token)}';
      }
    }
  } catch (_) {
  } finally {
    CustomFullScreenDialog.cancelDialog();
  }
  Get.to(() => WebPage(url: url));
}
