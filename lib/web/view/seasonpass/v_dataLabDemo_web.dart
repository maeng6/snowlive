import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_dataLabDashboard_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 라이브로그 둘러보기(체험) 페이지 — `/season-pass-demo`.
///
/// 실제 대시보드와 **화면은 같고 데이터만 목업**([DataLabDemo])이다. 로그인·이용권 없이 볼 수 있고,
/// 결제 화면의 '라이브로그 둘러보기' 버튼이나 공유·광고 링크로 들어온다.
/// 하단 '이용하기'는 결제 화면(`/season-pass`)으로 — 결제 화면에서 왔으면 뒤로, 링크로 바로
/// 왔으면 결제 화면으로 이동한다.
class DataLabDemoViewWeb extends StatelessWidget {
  const DataLabDemoViewWeb({super.key});

  @override
  Widget build(BuildContext context) => DataLabDashboardView(
    demo: true,
    onUse: () {
      if (Get.previousRoute == WebRoutes.seasonPass) {
        Get.back();
      } else {
        Get.offNamed(WebRoutes.seasonPass);
      }
    },
  );
}
