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

/// 라이브로그(데이터랩) 진입점은 **프로덕션**(snowlive.kr)을 연다 — 결제 유저가
/// 실제 서비스로 들어가는 길이다. (QA 호스트는 테스트용으로만 쓴다.)
const String _kDataLabOrigin = 'https://snowlive.kr';

/// 진입점 노출 여부 — **실결제자(is_paid)에게만** 홈 진입점을 연다.
/// (라이브로그 결제는 웹에서만 받는다 — 앱 안엔 결제 UI를 두지 않는다. 결제한
/// 사람만 홈에서 들어와 '서비스 이용'만 한다. 테스트계정도 is_paid를 따른다.)
/// 비결제·게스트는 숨김.
Future<bool> dataLabVisible(dynamic userId) async {
  final uid = (userId is int) ? userId : int.tryParse('$userId');
  if (uid == null) return false;
  try {
    final res = await SeasonPassAPI().fetchStatus(userId: uid);
    return res.success && res.data is Map && res.data['is_paid'] == true;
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
  // inapp=1 마커 — 웹이 '앱 인앱 웹뷰'임을 알아 결제/관리 UI를 숨긴다(스토어 정책).
  var url = '$_kDataLabOrigin/#/season-pass?inapp=1';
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
            '?inapp=1&token=${Uri.encodeComponent(token)}';
      }
    }
  } catch (_) {
  } finally {
    CustomFullScreenDialog.cancelDialog();
  }
  Get.to(() => WebPage(url: url));
}
