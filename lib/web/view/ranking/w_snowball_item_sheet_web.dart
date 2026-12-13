import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_snowball.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/web/view/ranking/w_snowball_web_common.dart';
import 'package:com.snowlive/web/viewmodel/ranking/vm_snowball_web.dart';
import 'package:com.snowlive/web/widget/w_network_image_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 경품 상세·교환 바텀시트(상세 정보 보기 · 교환하기) + 부족/완료/실패 팝업.
/// 눈송이 상점 홈의 경품 그리드와 일반/프리미엄 상점 화면이 함께 쓴다
/// (앱 `showSnowballShopItemSheet`와 같은 동작).
///
/// [isPremium]이면 골드 미만 유저에게 교환 버튼 대신 등급 안내를 띄운다.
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
                const SizedBox(width: 10),
              ],
              if (!premiumLocked)
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _tryPurchase(context, sheetCtx, item),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(100, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                    ),
                    child: Text('교환하기',
                        style:
                            SDSTextStyle.bold.copyWith(color: SDSColor.snowliveBlack, fontSize: 16)),
                  ),
                ),
            ]),
          ]),
        ),
      );
    },
  );
}

Future<void> _tryPurchase(
    BuildContext context, BuildContext sheetCtx, SnowballShopItem item) async {
  final vm = Get.find<SnowballShopViewModelWeb>();
  final needWhite = item.price?[0].snowballCount ?? 0;
  final needGold = item.price?[1].snowballCount ?? 0;
  final whiteShort = vm.whiteRemaining < needWhite ? needWhite - vm.whiteRemaining : 0;
  final goldShort = vm.goldRemaining < needGold ? needGold - vm.goldRemaining : 0;

  if (whiteShort > 0 || goldShort > 0) {
    final details = [
      if (whiteShort > 0) '하얀 눈송이 $whiteShort개 부족',
      if (goldShort > 0) '황금 눈송이 $goldShort개 부족',
    ].join('\n');
    await showSnowballInfoDialog(context,
        title: '눈송이가 부족해요', message: '교환에 필요한 눈송이가 부족해요.\n$details');
    return;
  }

  Navigator.of(sheetCtx).pop();
  final ok = await vm.purchaseItem(item.snowballItemId!);
  if (!context.mounted) return;
  if (ok) {
    await showSnowballInfoDialog(context,
        title: '교환 완료!',
        message: '경품 교환이 성공적으로 완료되었습니다.\n경품 수령처에서 경품을 수령해 주세요.');
  } else {
    await showSnowballInfoDialog(context, title: '교환 실패', message: '이미 품절된 상품입니다.');
  }
}
