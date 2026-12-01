import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

/// 더보기 > 설정 > 라이브 알림.
/// 두 기능을 각각 독립 토글로 제공한다(어드민이 열어준 유저만 진입):
///  - 자동 라이브온: 스키장에서 앱을 켰을 때 '경계 폴리곤' 안이면 바로 라이브온.
///  - 도착 라이브 알림: 스키장 반경에 도착하면 로컬 알림 → 탭하면 포그라운드로 라이브온.
class LiveNotiSettingView extends StatelessWidget {
  const LiveNotiSettingView({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = AutoLiveOnService.to;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        toolbarHeight: 44,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg',
                width: 26, height: 26),
            highlightColor: Colors.transparent,
          ),
        ),
        title: Text('라이브 알림',
            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900)),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          children: [
            Obx(() => _toggleRow(
                  title: '스키장에서 앱 켜면 자동 라이브온',
                  desc: '스키장 경계 안에서 앱을 켜면 라이브가 자동으로 시작돼요.',
                  value: svc.enabled.value,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await Get.find<ResortHomeViewModel>()
                          .ensureAutoLiveOnPrereqs();
                      if (!ok) return; // 권한 미충족 → 안내 후 원복(Obx)
                      await svc.setFgAuto(true);
                    } else {
                      await svc.setFgAuto(false);
                    }
                  },
                )),
            Obx(() => _toggleRow(
                  title: '스키장에 도착하면 라이브 알림 받기',
                  desc: '스키장에 도착하면 알림을 보내드려요.',
                  value: svc.arrivalNotify.value,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await Get.find<ResortHomeViewModel>()
                          .ensureAutoLiveOnPrereqs();
                      if (!ok) return;
                      await svc.setArrivalNotify(true);
                    } else {
                      await svc.setArrivalNotify(false);
                    }
                  },
                )),
          ],
        ),
      ),
    );
  }

  Widget _toggleRow({
    required String title,
    required String desc,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: SDSTextStyle.bold
                        .copyWith(fontSize: 15, color: SDSColor.gray900)),
                const SizedBox(height: 4),
                Text(desc,
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 12, color: SDSColor.gray500)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: value,
            onChanged: onChanged,
            thumbColor: MaterialStateProperty.all(SDSColor.snowliveWhite),
            trackColor: MaterialStateProperty.resolveWith<Color?>(
              (states) => states.contains(MaterialState.selected)
                  ? SDSColor.snowliveBlue
                  : SDSColor.gray300,
            ),
            trackOutlineColor: MaterialStateProperty.all(Colors.transparent),
            trackOutlineWidth: MaterialStateProperty.all(0),
          ),
        ],
      ),
    );
  }
}
