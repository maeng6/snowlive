import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/util/vm_loadingController.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';

class CustomFullScreenDialog {

  // 로딩 다이얼로그가 떠 있어야 하는지(열기 의도) 추적.
  // cancelDialog()가 무조건 Get.back()을 호출하면, 다이얼로그가 아직 push 중이거나
  // 스택이 어긋났을 때 스피너가 안 닫히거나(계속 돌거나) 엉뚱한 페이지를 pop할 수 있다.
  static bool _wantOpen = false;

  static void showDialog() {
    // 중첩 show 방지: 이미 떠 있으면 또 push하지 않는다. (라이브 복구처럼 show/cancel 소유자가
    // 여러 겹으로 섞이면 스피너가 2개 쌓여 cancel 한 번으로 안 닫히는 '스피너 안 내려감' 발생)
    if (_wantOpen && (Get.isDialogOpen ?? false)) return;
    _wantOpen = true;
    Get.dialog(
      WillPopScope(
        child: Center(
            child: Container(
                width: 90,
                height: 90,
                padding: EdgeInsets.all(24),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                  color: SDSColor.snowliveBlack.withOpacity(0.8),
                ),
                child: Lottie.asset('assets/json/loadings_wht_final.json',
                )
            )
        ),
        onWillPop: () => Future.value(false),
      ),
      barrierDismissible: false,
      barrierColor: Colors.white.withOpacity(.5),
      useSafeArea: true,
    );
  }

  static void showDialog_progress() {
    _wantOpen = true;
    Get.dialog(
      WillPopScope(
        child: Stack(
          children: [
            Container(
              width: 100,
              height: 100,
              color: SDSColor.snowliveBlack.withOpacity(0.7),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Lottie.asset('assets/json/loadings_wht_final.json'),
                SizedBox(height: 10),
                Obx(() {
                  final progress = Get.find<LoadingController>().progress.value;
                  return DefaultTextStyle(
                    style: TextStyle(
                      fontSize: 10.0,
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                    child: Column(
                      children: [
                        Text('$progress%',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold
                        ),
                        )
                      ],
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
        onWillPop: () => Future.value(false),
      ),
      barrierDismissible: false,
      barrierColor: Colors.white.withOpacity(.7),
      useSafeArea: true,
    );
  }

  static void cancelDialog() {
    _wantOpen = false;
    // 지금 다이얼로그가 열려 있으면 닫는다.
    if (Get.isDialogOpen ?? false) {
      Get.back();
      return;
    }
    // 아직 push가 끝나지 않았을 수 있다(showDialog 직후 바로 cancel된 경쟁상태, 또는 라우트
    // 전환 애니메이션 중). 다음 프레임 + 짧은 지연으로 몇 번 더 확인해 닫는다.
    // 그 사이 다시 showDialog가 호출됐으면(_wantOpen) 건드리지 않는다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_wantOpen && (Get.isDialogOpen ?? false)) Get.back();
    });
    for (final ms in const [120, 400, 900]) {
      Future.delayed(Duration(milliseconds: ms), () {
        if (!_wantOpen && (Get.isDialogOpen ?? false)) Get.back();
      });
    }
  }
}
