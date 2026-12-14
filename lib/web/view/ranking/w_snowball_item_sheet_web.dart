import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_snowball.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/web/view/ranking/w_snowball_web_common.dart';
import 'package:com.snowlive/web/viewmodel/ranking/vm_snowball_web.dart';
import 'package:com.snowlive/web/widget/w_network_image_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 경품 상세 바텀시트(이미지·이름·설명 + 상세 정보 보기).
/// 눈송이 상점 홈의 경품 그리드와 일반/프리미엄 상점 화면이 함께 쓴다
/// (앱 `showSnowballShopItemSheet`와 같은 동작). 교환은 현장 상점에서만 하므로 교환하기 버튼은 없다.
///
/// [isPremium]이면 골드 미만 유저에게 등급 안내를 띄운다.
void showSnowballItemSheetWeb(
  BuildContext context,
  SnowballShopItem item, {
  bool isPremium = false,
}) {
  final vm = Get.find<SnowballShopViewModelWeb>();
  const bg = Color(0xFF1D242E);
  const accent = Color(0xFF3D83ED);
  final premiumLocked =
      isPremium && vm.isPremiumUser.value == false && item.isFieldGame == false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    constraints: const BoxConstraints(maxWidth: kSnowballPhoneWidth),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration:
                  BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 20),
            WebNetworkImage(
                url: item.imageUrl, width: 120, height: 120, fit: BoxFit.cover, borderRadius: 4),
            const SizedBox(height: 16),
            Text(item.name ?? '',
                style: SDSTextStyle.bold.copyWith(fontSize: 16, color: Colors.white)),
            const SizedBox(height: 6),
            Text(item.description ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.5))),
            const SizedBox(height: 32),
            if (premiumLocked) ...[
              Text('랭킹 등급 골드 이상만 구매 가능합니다.',
                  style: SDSTextStyle.bold.copyWith(fontSize: 14, color: Colors.white)),
              const SizedBox(height: 16),
            ],
            Row(children: [
              if ((item.landingUrl ?? '').isNotEmpty) ...[
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => otherShare(contents: item.landingUrl!),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPremium ? const Color(0xFF1C3F70) : accent,
                      elevation: 0,
                      minimumSize: const Size(100, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    child: Text('상세 정보 보기',
                        style: SDSTextStyle.bold.copyWith(
                            fontSize: 16,
                            color: isPremium ? Colors.white : SDSColor.snowliveBlack)),
                  ),
                ),
              ],
            ]),
          ]),
        ),
      );
    },
  );
}
