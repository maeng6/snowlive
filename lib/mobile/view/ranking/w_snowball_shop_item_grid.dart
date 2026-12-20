import 'package:com.snowlive/core/util/snowball_images.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_snowball.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/mobile/viewmodel/ranking/vm_snowball.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

/// 눈송이 상점 홈의 한 구역(타이틀 줄 + 3열 그리드).
/// [games]가 true면 현장 게임(`is_field_game`)만, false면 나머지 경품만 보여준다.
/// [hideWhenEmpty]면 로딩이 끝났는데 항목이 없을 때 구역 전체를 숨긴다.
class SnowballShopItemSection extends StatelessWidget {
  const SnowballShopItemSection({
    super.key,
    required this.title,
    required this.games,
    this.trailing,
    this.hideWhenEmpty = false,
    this.bottomGap = 0,
  });

  final String title;
  final bool games;
  final Widget? trailing;
  final bool hideWhenEmpty;
  /// 구역 아래 여백(숨겨질 때 같이 사라지도록 구역 안에 둔다).
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    final vm = Get.find<SnowballShopViewModel>();
    return Obx(() {
      final empty = !vm.shopItems.any((e) => e.isGame == games);
      if (hideWhenEmpty && empty && !vm.isLoading.value) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomGap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(title,
                  style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 16),
            SnowballShopItemGrid(games: games),
          ],
        ),
      );
    });
  }
}

/// 눈송이 상점 아이템 3열 그리드. [games]로 현장 게임/경품을 나눠 보여준다.
/// 아이템 목록·로딩 상태는 [SnowballShopViewModel.shopItems] 를 구독한다.
///
/// 카드·구매 바텀시트는 일반 상점 화면(v_snowballmarket_shop_public)과 같은 동작이다.
class SnowballShopItemGrid extends StatelessWidget {
  const SnowballShopItemGrid({super.key, this.games = false});

  final bool games;

  @override
  Widget build(BuildContext context) {
    final vm = Get.find<SnowballShopViewModel>();
    return Obx(() {
      final items = vm.shopItems.where((e) => e.isGame == games).toList();
      if (vm.isLoading.value && items.isEmpty) {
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
      if (items.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text(
              games ? '준비 중인 게임이 없어요' : '준비 중인 경품이 없어요',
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
          // 고정 비율 그리드 대신 줄마다 내용 높이에 맞춘다(상품명 1줄·가격 없음일 때 빈 여백 방지).
          snowballItemRows(
            items: items,
            columns: 3,
            spacing: 10,
            runSpacing: 16,
            builder: (item) => GestureDetector(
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
            ),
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

/// 그리드 한 칸: 정사각 이미지 + 이름 + 가격(하얀/황금, 둘 다 0이면 숨김). 품절이면 어둡게 덮는다.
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
          // 줄 높이가 내용에 맞춰지므로 고정 높이 overflow 걱정 없음(최대 2줄 말줄임).
          Text(
            item.name ?? '상품 이름',
            style: SDSTextStyle.bold.copyWith(
              fontSize: 12,
              color: SDSColor.snowliveWhite,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          // 눈송이 가격(하얀·황금). 둘 다 0개면 숨긴다. 잔여 수량·품절 문구는 계속 숨김.
          if (item.hasPrice) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                if (item.whitePrice > 0) ...[
                  snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                    height: 12,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${item.whitePrice}',
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 12,
                      color: SDSColor.snowliveWhite.withOpacity(0.7),
                    ),
                  ),
                ],
                if (item.whitePrice > 0 && item.goldPrice > 0)
                  const SizedBox(width: 8),
                if (item.goldPrice > 0) ...[
                  snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                    height: 12,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${item.goldPrice}',
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 12,
                      color: SDSColor.snowliveWhite.withOpacity(0.7),
                    ),
                  ),
                ],
              ],
            ),
          ],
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

/// [columns]열로 나눠 줄마다 내용 높이에 맞춰 쌓는다. 마지막 줄 빈칸은 비워 둔다.
Widget snowballItemRows({
  required List<SnowballShopItem> items,
  required int columns,
  required double spacing,
  required double runSpacing,
  required Widget Function(SnowballShopItem) builder,
}) {
  final rows = <Widget>[];
  for (var i = 0; i < items.length; i += columns) {
    if (i > 0) rows.add(SizedBox(height: runSpacing));
    rows.add(Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < columns; c++) ...[
          if (c > 0) SizedBox(width: spacing),
          Expanded(
            child: i + c < items.length ? builder(items[i + c]) : const SizedBox.shrink(),
          ),
        ],
      ],
    ));
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}
