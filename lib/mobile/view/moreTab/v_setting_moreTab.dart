
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_licenseListPage.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_notificationSetting_moreTab.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_promotionCode_moreTab.dart';
import 'package:com.snowlive/mobile/view/v_webPage.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_authcheck.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_login.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:com.snowlive/mobile/service/ride_native_probe.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:com.snowlive/core/api/api_ranking.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;

class Setting_moreTabView extends StatelessWidget {

  final AuthCheckViewModel _authCheckViewModel = Get.find<AuthCheckViewModel>();
  final LoginViewModel _loginViewModel = Get.find<LoginViewModel>();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();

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
            // ListTile ink/배경은 가장 가까운 Material에 그려진다. 페이지 전환 중
            // 상위에 들어오는 ColoredBox가 이를 가려 경고가 뜨므로, 리스트를 투명
            // Material로 감싸 ListTile 바로 위에 Material 조상을 보장한다.
            Material(
              type: MaterialType.transparency,
              child: ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // [HL-4a] 네이티브 백그라운드 위치 '생존 프로브' 로그 보기 — 테스트계정 전용.
                //  프로브는 라이브온 시 자동 시작/라이브오프 시 자동 중지된다. 여기선 쌓인 로그를
                //  확인·어드민 전송·지우기만 한다. 커밋/랭킹과 무관(파일 로깅만). 일반계정엔 숨김.
                Obx(() {
                  final show = Get.isRegistered<AutoLiveOnService>() &&
                      AutoLiveOnService.to.isTester.value == true;
                  if (!show) return const SizedBox.shrink();
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    minVerticalPadding: 20,
                    onTap: () => _showNativeProbeDialog(context),
                    title: Text(
                      '프로브 로그 보기',
                      style: SDSTextStyle.bold.copyWith(fontSize: 15, color: SDSColor.gray900),
                    ),
                    trailing: Image.asset('assets/imgs/icons/icon_arrow_g.png', height: 24, width: 24),
                  );
                }),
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
                // 프로모션 코드 입력 — 코드로 혜택(유료기능) 해금. 전 유저 노출.
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  minVerticalPadding: 20,
                  onTap: () {
                    Get.to(() => const PromotionCodeView());
                  },
                  title: Text(
                    '프로모션 코드 입력',
                    style: SDSTextStyle.bold.copyWith(
                        fontSize: 15, color: SDSColor.gray900),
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
                // (필드테스트 로그 공유·초기화 메뉴 제거)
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

/// [HL-4a] 네이티브 생존 프로브 '로그 보기' 다이얼로그 — 로그 확인/어드민 전송/지우기.
/// 프로브는 라이브온 시(테스트계정) 자동 시작/라이브오프 시 자동 중지되므로 여기엔 시작·중지 버튼이 없다.
/// 네이티브(RideNativeProbe)가 디스크에 쌓은 FIX 로그를 그대로 읽어 보여준다(커밋·랭킹 무관).
void _showNativeProbeDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) {
      String log = '';
      bool running = false;
      bool sending = false;
      String? note;
      return StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> refresh() async {
            final r = await RideNativeProbe.running();
            final l = await RideNativeProbe.read();
            setState(() { running = r; log = l; });
          }
          // 프로브 로그를 기존 디버그로그 엔드포인트로 전송 → 어드민 '업로드 로그'에 노출.
          Future<void> sendToAdmin() async {
            if (sending) return;
            final text = log.isEmpty ? await RideNativeProbe.read() : log;
            if (text.trim().isEmpty) {
              setState(() => note = '보낼 로그가 없습니다. 라이브온 후 이동하며 쌓아주세요.');
              return;
            }
            setState(() { sending = true; note = '전송 중…'; });
            int uid = 0;
            try { uid = Get.find<UserViewModel>().user.user_id; } catch (_) {}
            bool ok = false;
            try {
              final resp = await http.post(
                Uri.parse('${RankingAPI.baseUrl}/debug/ride-log/'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'user_id': uid,
                  'display_name': '',
                  'started_at': null,
                  'app_info': '${Platform.operatingSystem} ${Platform.operatingSystemVersion} [native_probe]',
                  'log': text,
                }),
              ).timeout(const Duration(seconds: 60));
              ok = resp.statusCode == 200 || resp.statusCode == 201;
            } catch (_) {}
            setState(() { sending = false; note = ok ? '✅ 어드민으로 전송 완료' : '❌ 전송 실패 (네트워크 확인)'; });
          }
          return AlertDialog(
            title: Text('네이티브 프로브 로그 ${running ? "● 작동중" : "○ 정지"}'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 8, children: [
                    OutlinedButton(onPressed: refresh, child: const Text('로그 새로고침')),
                    ElevatedButton(onPressed: sending ? null : sendToAdmin, child: const Text('어드민 전송')),
                    OutlinedButton(onPressed: () async { await RideNativeProbe.clear(); await refresh(); }, child: const Text('지우기')),
                    // [HL-4b] 판별 JS 코어가 네이티브(JSCore/QuickJS)에서 실제로 도는지 기기 self-test.
                    ElevatedButton(
                      onPressed: sending ? null : () async {
                        setState(() { sending = true; note = '코어 셀프테스트 중…'; });
                        int uid = 0;
                        try { uid = Get.find<UserViewModel>().user.user_id; } catch (_) {}
                        final r = await RideNativeProbe.rideCoreSelfTest(uid);
                        // 결과는 네이티브가 프로브 로그에 남겼으니 새로고침 → '어드민 전송'에 포함.
                        await refresh();
                        setState(() { sending = false; note = r; });
                      },
                      child: const Text('코어 셀프테스트'),
                    ),
                    // [HL-4c] 네이티브 공유상태 계약 + 오프라인 커밋 큐 가시성 점검(결과는 프로브 로그 → 어드민 전송).
                    ElevatedButton(
                      onPressed: sending ? null : () async {
                        setState(() { sending = true; note = '커밋 상태 점검 중…'; });
                        final s = await RideNativeProbe.commitStateSelfTest();
                        await refresh();
                        setState(() { sending = false; note = s ?? '(네이티브 미응답)'; });
                      },
                      child: const Text('커밋 상태 점검'),
                    ),
                  ]),
                  if (note != null) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(note!, style: const TextStyle(fontSize: 12, color: Color(0xFF3D83ED))),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 320,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(8)),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        log.isEmpty ? '(로그 없음 — 테스트계정으로 라이브온 후 이동하며 쌓입니다)' : log,
                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('닫기'))],
          );
        },
      );
    },
  );
}
