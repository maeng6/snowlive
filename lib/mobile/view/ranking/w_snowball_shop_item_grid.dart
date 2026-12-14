import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_snowball.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/mobile/viewmodel/ranking/vm_snowball.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

/// 눈송이 상점 아이템 3열 그리드. 눈송이 상점 홈에서 '참여 방법' 아래에 바로 보여준다.
/// 아이템 목록·로딩 상태는 [SnowballShopViewModel.shopItems] 를 구독한다.
///
/// 카드·구매 바텀시트는 일반 상점 화면(v_snowballmarket_shop_public)과 같은 동작이다.
class SnowballShopItemGrid extends StatelessWidget {
  const SnowballShopItemGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = Get.find<SnowballShopViewModel>();
    return Obx(() {
      if (vm.isLoading.value && vm.shopItems.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 4,
                backgroundColor: SDSColor.gray100,
                color: SDSColor.gray300.withOpacity(0.6),
              ),
            ),
          ),
        );
      }
      if (vm.shopItems.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text(
              '준비 중인 경품이 없어요',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: const Color(0xFFFFFFFF).withOpacity(0.6),
              ),
            ),
          ),
        );
      }
      return Column(
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 16,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72, // 이미지(정사각) + 상품명 2줄 기준
            ),
            itemCount: vm.shopItems.length,
            itemBuilder: (context, index) {
              final item = vm.shopItems[index];
              return GestureDetector(
                onTap: () {
                  if (item.itemCount == 0) return;
                  // 목록이 갱신됐을 수 있으니 최신 수량으로 다시 확인한다.
                  final updated = vm.shopItems.firstWhere(
                    (u) => u.snowballItemId == item.snowballItemId,
                    orElse: () => SnowballShopItem(itemCount: 0),
                  );
                  if (updated.itemCount == 0) return;
                  vm.selectItem(item);
                  showSnowballShopItemSheet(context, item);
                },
                child: snowballShopItemCard(item),
              );
            },
          ),
          // 다음 페이지 로딩 인디케이터
          if (vm.isMoreLoading.value)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    backgroundColor: SDSColor.gray100,
                    color: SDSColor.gray300.withOpacity(0.6),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// 그리드 한 칸: 정사각 이미지 + 이름 + 가격(하얀/황금) + 잔여 수량/품절.
Widget snowballShopItemCard(SnowballShopItem item) {
  return
    Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                color: Colors.white,
                child: Stack(
                  children: [
                    Center(
                      child: Container(
                        color: SDSColor.snowliveWhite,
                        child: ExtendedImage.network(
                          item.imageUrl ?? '',
                          enableMemoryCache: true,
                          fit: BoxFit.cover,
                          loadStateChanged: (ExtendedImageState state) {
                            switch (state.extendedImageLoadState) {
                              case LoadState.loading:
                                return Shimmer.fromColors(
                                  baseColor: Colors.grey[200]!,
                                  highlightColor: Colors.grey[50]!,
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                    ),
                                  ),
                                );
                              case LoadState.completed:
                                return state.completedWidget;
                              case LoadState.failed:
                                return Image.asset(
                                  'assets/imgs/imgs/img_flea_default.png',
                                  fit: BoxFit.cover,
                                );
                            }
                          },
                        ),
                      ),
                    ),
                    if (item.itemCount == 0)
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 0,
                        left: 0,
                        child: Container(
                          color: SDSColor.sBlue900.withOpacity(0.8),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 셀 높이가 기기별로 상품명 2줄과 2px 안팎으로 빠듯해 bottom overflow가 나던 자리.
          // 남는 세로 공간에 맞춰 줄이도록 Flexible로 감싼다(필요 시 말줄임).
          Flexible(
            child: Text(
              item.name ?? '상품 이름',
              style: SDSTextStyle.bold.copyWith(
                fontSize: 12,
                color: SDSColor.snowliveWhite,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // 눈송이 가격·잔여 수량·품절 표시는 숨김 (이미지 + 상품명만 노출)
          // const SizedBox(width: 1),
          // Row(
          //   children: [
          //     Row(
          //       children: [
          //         snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
          //           height: 12,
          //         ),
          //         const SizedBox(width: 4),
          //         Text(
          //           '${item.price![0].snowballCount ?? 0}',
          //           style: SDSTextStyle.regular.copyWith(
          //             fontSize: 12,
          //             color: SDSColor.snowliveWhite.withOpacity(0.7),
          //           ),
          //         ),
          //       ],
          //     ),
          //     const SizedBox(width: 8),
          //     Row(
          //       children: [
          //         snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
          //           height: 12,
          //         ),
          //         const SizedBox(width: 4),
          //         Text(
          //           '${item.price![1].snowballCount ?? 0}',
          //           style: SDSTextStyle.regular.copyWith(
          //             fontSize: 12,
          //             color: SDSColor.snowliveWhite.withOpacity(0.7),
          //           ),
          //         ),
          //       ],
          //     ),
          //   ],
          // ),
          // const SizedBox(height: 2),
          // if (item.itemCount != 0)
          //   Text(
          //     '잔여 수량 ${item.itemCount}개',
          //     style: SDSTextStyle.regular.copyWith(
          //       fontSize: 12,
          //       color: const Color(0xFFFFFFFF),
          //     ),
          //   ),
          // if (item.itemCount == 0)
          //   Text(
          //     '품절',
          //     style: SDSTextStyle.regular.copyWith(
          //       fontSize: 12,
          //       color: const Color(0xFFD70015),
          //     ),
          //   ),
        ],
      ),
    );
}

/// 경품 상세 바텀시트(이미지·이름·설명 + 상세 정보 보기). 교환은 현장 상점에서만 하므로 교환하기 버튼은 없다.
/// 호출 전에 [SnowballShopViewModel.selectItem] 으로 선택 아이템을 넣어 둬야 한다.
void showSnowballShopItemSheet(BuildContext context, SnowballShopItem item) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF3D83ED),
    builder: (BuildContext context) {
      return GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: SafeArea(
          child: Container(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              color: Color(0xFF3D83ED),
            ),
            padding: const EdgeInsets.only(
              bottom: 16,
              right: 16,
              left: 16,
              top: 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 상단 닫기 바
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(
                      height: 4,
                    ),
                    // 이미지
                    SizedBox(
                      width: 113,
                      height: 113,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: ExtendedImage.network(
                          item.imageUrl ?? '',
                          width: 120,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 상품명
                    Text(
                      item.name ?? '상품 이름',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.snowliveWhite,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // 설명
                    Text(
                      item.description ?? '',
                      textAlign: TextAlign.center,
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(height: 40),
                    // 버튼들
                    // 경품 교환은 현장 눈송이 상점에서만 해요(앱 교환하기 버튼 없음).
                    if (item.isFieldGame == false && (item.landingUrl ?? '').isNotEmpty)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          (item.landingUrl != null && item.landingUrl != '')
                              ? Expanded(
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      await otherShare(contents: '${item.landingUrl}');
                                    },
                                    style: TextButton.styleFrom(
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
                                      splashFactory: InkRipple.splashFactory,
                                      elevation: 0,
                                      minimumSize: const Size(100, 48),
                                      backgroundColor: const Color(0xFF1C3F70),
                                    ),
                                    child: Text(
                                      '상세 정보 보기',
                                      style: SDSTextStyle.bold.copyWith(
                                        color: SDSColor.snowliveWhite,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                )
                              : Container(),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
