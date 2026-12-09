
import 'package:com.snowlive/core/api/api_seasonPass.dart';
import 'package:com.snowlive/core/api/api_login.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_licenseListPage.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_notificationSetting_moreTab.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:com.snowlive/mobile/service/field_log.dart';
import 'package:share_plus/share_plus.dart';
import 'package:com.snowlive/mobile/view/v_webPage.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_authcheck.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_login.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';

class Setting_moreTabView extends StatelessWidget {

  final AuthCheckViewModel _authCheckViewModel = Get.find<AuthCheckViewModel>();
  final LoginViewModel _loginViewModel = Get.find<LoginViewModel>();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();

  /// 데이터랩(유료 라이딩 데이터) 진입점 노출 여부 — 웹과 동일하게 서버 show_paid로
  /// 판정한다(테스트 대상 OR 어드민 출시 토글). 비대상·게스트는 숨김.
  /// 데이터랩(웹)을 인앱 웹뷰로 연다 — 로그인 핸드오프 포함.
  ///
  /// 웹뷰는 앱의 로그인 세션을 공유하지 못하므로, 앱의 Firebase ID 토큰을 백엔드에
  /// 넘겨 같은 uid의 **커스텀 토큰**을 받아 URL 프래그먼트(`?token=`)로 전달한다.
  /// 웹은 이 토큰으로 signInWithCustomToken 해서 같은 계정으로 로그인된다.
  /// 토큰은 프래그먼트(#)에 실어 호스팅 서버 로그에 남지 않게 한다.
  /// 토큰 발급에 실패해도(네트워크 등) 데이터랩은 열어준다(로그인 화면으로 폴백).
  Future<void> _openDataLabWeb() async {
    const origin = 'https://snowlive-web-qa.web.app';
    String url = '$origin/#/season-pass';
    CustomFullScreenDialog.showDialog();
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken != null && idToken.isNotEmpty) {
        final res = await LoginAPI().webviewToken({'id_token': idToken});
        final token = (res.success && res.data is Map)
            ? res.data['custom_token'] as String?
            : null;
        if (token != null && token.isNotEmpty) {
          url = '$origin/#/season-pass?token=${Uri.encodeComponent(token)}';
        }
      }
    } catch (_) {
    } finally {
      CustomFullScreenDialog.cancelDialog();
    }
    Get.to(() => WebPage(url: url));
  }

  Future<bool> _dataLabVisible() async {
    final uid = _userViewModel.user.user_id;
    if (uid is! int) return false;
    try {
      final res = await SeasonPassAPI().fetchVisibility(userId: uid);
      return res.success && res.data is Map && res.data['show_paid'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        toolbarHeight: 44,
        leading: Padding(
          padding: EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg', width: 26, height: 26),
            highlightColor: Colors.transparent,
          ),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // 데이터랩(유료 라이딩 데이터) — 웹과 동일하게 테스트 대상에게만 노출.
                FutureBuilder<bool>(
                  future: _dataLabVisible(),
                  builder: (context, snap) {
                    if (snap.data != true) return const SizedBox.shrink();
                    return ListTile(
                      contentPadding: EdgeInsets.symmetric(horizontal: 16),
                      minVerticalPadding: 20,
                      // 데이터랩은 웹(스라웹 /season-pass)에서 제공한다. 앱은 인앱
                      // 웹뷰로 그대로 띄운다(기존 궤적 리스트 화면은 폐지). QA 호스트를
                      // 쓰는 이유: 데이터랩 개선은 웹 QA에 먼저 배포되므로 테스터가
                      // 최신본을 본다. 해시 라우팅이라 '#/season-pass'.
                      onTap: _openDataLabWeb,
                      title: Text(
                        '데이터랩',
                        style: SDSTextStyle.bold.copyWith(
                            fontSize: 15, color: SDSColor.gray900),
                      ),
                      trailing: Image.asset(
                        'assets/imgs/icons/icon_arrow_g.png',
                        height: 24,
                        width: 24,
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => const NotificationSettingView());
                  },
                  title: Text(
                    '알림 및 라이브 온',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray900),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => WebPage(
                      url:
                      'https://sites.google.com/view/snowlive-termsofservice/%ED%99%88',
                    ));
                  },
                  title: Text(
                    '이용약관',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray900),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => WebPage(
                      url:
                      'https://sites.google.com/view/134creativelabprivacypolicy/%ED%99%88',
                    ));
                  },
                  title: Text(
                    '개인정보처리방침',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray900),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => WebPage(
                      url:
                      'https://sites.google.com/view/134creativelablocationinfo/%ED%99%88',
                    ));
                  },
                  title: Text(
                    '위치 정보 이용약관',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray900),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => LicenseListPage());
                  },
                  title: Text(
                    '오픈소스라이선스',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray900),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
                // (라이브 알림 메뉴 제거: 자동 라이브온 2개 토글은 '알림' 페이지로 이동)
                // (라이딩 궤적·친구 실시간 위치 메뉴 제거: 친구 바텀시트 탭으로 이동)
                // (로그 전송 버튼 제거: 전 유저가 라이브오프 때마다 자동 업로드 — 수동 전송 불필요)
                // [필드테스트] 자동 라이브온/백그라운드 기록 영구 로그 공유·초기화.
                // 테스터(서버 is_test_user)에게만 노출 — 자동 라이브온 노출모드(전체ON 포함)와 무관.
                // FieldLog.enabled=false면 완전 숨김.
                if (FieldLog.enabled && AutoLiveOnService.to.isTester.value) ...[
                  ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                    minVerticalPadding: 20,
                    onTap: () async {
                      final path = await FieldLog.buildCombined();
                      if (path == null) {
                        Get.snackbar('필드로그', '남은 로그가 없습니다.');
                        return;
                      }
                      final box = context.findRenderObject() as RenderBox?;
                      await Share.shareXFiles(
                        [XFile(path)],
                        text: '스노우라이브 자동 라이브온 필드테스트 로그',
                        sharePositionOrigin: box != null
                            ? box.localToGlobal(Offset.zero) & box.size
                            : null,
                      );
                    },
                    title: Text(
                      '필드테스트 로그 공유',
                      style: SDSTextStyle.bold
                          .copyWith(fontSize: 15, color: SDSColor.gray900),
                    ),
                    trailing: Image.asset(
                      'assets/imgs/icons/icon_arrow_g.png',
                      height: 24,
                      width: 24,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                    minVerticalPadding: 20,
                    onTap: () async {
                      await FieldLog.clear();
                      Get.snackbar('필드로그', '초기화 완료 — 새 테스트를 시작하세요.');
                    },
                    title: Text(
                      '필드테스트 로그 초기화',
                      style: SDSTextStyle.bold
                          .copyWith(fontSize: 15, color: SDSColor.gray500),
                    ),
                  ),
                ],
                Divider(height: 50, color: SDSColor.gray100),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    showModalBottomSheet(
                        backgroundColor: SDSColor.snowliveWhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                        ),
                        context: context,
                        builder: (context) {
                          return SafeArea(
                            child: Container(
                              height: 175,
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 20, right: 20, left: 20, top: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 20),
                                      child: Container(
                                        height: 4,
                                        width: 36,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(10),
                                          color: SDSColor.gray200,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '로그아웃하시겠어요?',
                                      style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                    ),
                                    SizedBox(
                                      height: 40,
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: () {
                                              Navigator.pop(context);
                                            },
                                            child: Text(
                                              '취소',
                                              style: TextStyle(
                                                color: Color(0xFFFFFFFF),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              shape: const RoundedRectangleBorder(
                                                borderRadius: BorderRadius.all(Radius.circular(6)),
                                              ),
                                              elevation: 0,
                                              splashFactory: InkRipple.splashFactory,
                                              minimumSize: Size(100, 56),
                                              backgroundColor: Color(0xff7C899D),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 10,
                                        ),
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: () async {
                                              Navigator.pop(context);
                                              await getSecureStorage().delete(key: 'localUid');
                                              await getSecureStorage().delete(key: 'device_id');
                                              await getSecureStorage().delete(key: 'device_token');
                                              await getSecureStorage().delete(key: 'user_id');
                                              await FirebaseAuth.instance.signOut();
                                              Get.offAllNamed(AppRoutes.login);
                                            },
                                            child: Text(
                                              '확인',
                                              style: TextStyle(
                                                color: Color(0xFFFFFFFF),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              shape: const RoundedRectangleBorder(
                                                borderRadius: BorderRadius.all(Radius.circular(6)),
                                              ),
                                              elevation: 0,
                                              splashFactory: InkRipple.splashFactory,
                                              minimumSize: Size(100, 56),
                                              backgroundColor: Color(0xFF3D83ED),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  ],
                                ),
                                ),
                            ),
                          );
                        });
                  },
                  title: Text(
                    '로그아웃',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF111111)),
                  ),
                  trailing: Image.asset(
                    'assets/imgs/icons/icon_arrow_g.png',
                    height: 24,
                    width: 24,
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(left: 5, top: 8),
              child: TextButton(
                style: TextButton.styleFrom(
                  surfaceTintColor: Colors.transparent,
                  overlayColor: Colors.transparent
                ),
                  onPressed: (){
                showModalBottomSheet(
                    backgroundColor: SDSColor.snowliveWhite,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                    ),
                    context: context,
                    builder: (context) {
                      return SafeArea(
                        child: Container(
                          height: 223,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 20, right: 20, left: 20, top: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 20),
                                  child: Container(
                                    height: 4,
                                    width: 36,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color: SDSColor.gray200,
                                    ),
                                  ),
                                ),
                                Text(
                                  '정말 스노우라이브를 탈퇴하시겠어요?',
                                  style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '스노우라이브를 탈퇴하시면 그동안 기록되었던 라이브온 기록과 랭킹 데이터, 게시글 등 모두 삭제됩니다.',
                                  textAlign: TextAlign.center,
                                  style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500),
                                ),
                                SizedBox(
                                  height: 40,
                                ),
                                Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                        },
                                        child: Text(
                                          '취소',
                                          style: TextStyle(
                                            color: Color(0xFFFFFFFF),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.all(Radius.circular(6)),
                                          ),
                                          elevation: 0,
                                          splashFactory: InkRipple.splashFactory,
                                          minimumSize: Size(100, 56),
                                          backgroundColor: Color(0xff7C899D),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 10,
                                    ),
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () async {
                                          Navigator.pop(context);
                                          CustomFullScreenDialog.showDialog();
                                          await _loginViewModel.deleteUser(userId: _userViewModel.user.user_id);
                                        },
                                        child: Text(
                                          '확인',
                                          style: TextStyle(
                                            color: Color(0xFFFFFFFF),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.all(Radius.circular(6)),
                                          ),
                                          elevation: 0,
                                          splashFactory: InkRipple.splashFactory,
                                          minimumSize: Size(100, 56),
                                          backgroundColor: Color(0xFF3D83ED),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              ],
                            ),
                          ),
                        ),
                      );
                    });
              },
                  child: Padding(
                    padding: EdgeInsets.only(right: 30),
                    child: Text('회원탈퇴',
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: 15,
                        color: SDSColor.gray500,
                          decoration: TextDecoration.underline,
                        decorationColor: SDSColor.gray500,
                        decorationThickness: 1,
                      ),
                    ),
                  )
              ),
            )
          ],
        ),
        ),
      ),
    );
  }
}
