import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/widget/gnb/w_gnb_lnb_banners.dart';
import 'package:com.snowlive/web/widget/gnb/w_gnb_nav_items.dart';
import 'package:com.snowlive/web/viewmodel/paid/vm_paidVisibility_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

const double kGnbSidebarWidth = 200;
// 접힘 시 항목 배경이 정확히 44x44 정사각형이 되도록:
// 좌우 여백 24 + 행 폭 44(패딩 10+아이콘 24+패딩 10) + 우측 보더 1 = 69.
const double kGnbSidebarCollapsedWidth = 69;

/// LNB 접힘 상태. 접히면 아이콘만 남고, 친구/설정(텍스트 전용)은 숨긴다.
final RxBool gnbSidebarCollapsed = false.obs;

// 사이드바 세로 고정값(상단 패딩 14, 하단 패딩 20, 토글 버튼 36).
const double _kSidebarTopPad = 14;
const double _kSidebarBottomPad = 20;
const double _kToggleSize = 36;
const double _kMenuToToggleGap = 12;
const double _kBannerToToggleGap = 16;

// 창이 낮아도 메뉴는 최소 4줄(44x4)은 보이게 두고, 모자라면 배너를 뒤쪽부터 숨긴다.
const double _kMenuMinHeight = 176;

/// 데스크탑(>=1024px) 전용 좌측 고정 사이드바.
/// 로고/로그인/회원가입은 상단 [WebGnbDesktopTopBar]가 전체 폭으로 담당하고,
/// 이 사이드바는 네비게이션 항목만 그린다.
class WebGnbSidebar extends StatelessWidget {
  const WebGnbSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bool collapsed = gnbSidebarCollapsed.value;
      // LayoutBuilder 콜백은 Obx 추적 밖에서 돌므로 목록을 여기서 미리 읽어둔다.
      final List<LnbBanner> allBanners = lnbBanners.toList();
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: collapsed ? kGnbSidebarCollapsedWidth : kGnbSidebarWidth,
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          border: Border(right: BorderSide(color: SDSColor.gray100)),
        ),
        // 폭이 줄어드는 동안 라벨이 삐져나오며 overflow 경고가 뜨지 않게 잘라낸다.
        clipBehavior: Clip.hardEdge,
        child: Padding(
          padding: const EdgeInsets.only(
            top: _kSidebarTopPad,
            bottom: _kSidebarBottomPad,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final List<LnbBanner> banners = collapsed
                  ? const []
                  : _fitBanners(allBanners, constraints.maxHeight);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 메뉴가 창 높이보다 길어지면(창이 낮거나 메뉴가 늘면) 세로로 삐져나와
                  // overflow 줄무늬가 떴다 → 항목 영역만 스크롤하고 배너·토글 버튼은 바닥에 고정.
                  Expanded(
                    child: _FadingMenuScroll(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 각 메뉴는 어드민 '메뉴 설정' 토글로 끄면 숨김(테스트 대상은 노출).
                          Obx(
                            () => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final item in kGnbPrimaryItems)
                                  if (PaidVisibilityControllerWeb.menuVisible(
                                    item.routePrefix,
                                  ))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: GnbNavRow(
                                        item: item,
                                        collapsed: collapsed,
                                      ),
                                    ),
                              ],
                            ),
                          ),
                          if (!collapsed) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Divider(
                                color: SDSColor.gray100,
                                height: 1,
                              ),
                            ),
                            // 유료기능 출시 전에는 '시즌권' 메뉴를 테스트 대상에게만 노출.
                            Obx(
                              () => Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final item in kGnbSecondaryItems)
                                    if (gnbSecondaryVisible(item))
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: GnbNavRow(item: item),
                                      ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (banners.isNotEmpty) ...[
                    const SizedBox(height: _kMenuToToggleGap),
                    // 접고 펼 때 폭이 애니메이션되는 동안 배너가 찌그러지지 않게 원래 폭으로 그리고 잘라낸다.
                    SizedBox(
                      height: lnbBannersHeight(banners.length),
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: kGnbSidebarWidth,
                          maxWidth: kGnbSidebarWidth,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: LnbBannerStack(banners: banners),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: _kBannerToToggleGap),
                  ] else
                    const SizedBox(height: _kMenuToToggleGap),
                  // 접기/펼치기 토글 버튼(원형, 1px 보더).
                  // 좌측 오프셋 16(=12+4)에 고정하면 접힘 폭(69)에서 정확히 가운데가 되어.
                  // 접고 펼 때 버튼이 움직이지 않는다.
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Material(
                        color: Colors.transparent,
                        shape: CircleBorder(
                          side: BorderSide(color: SDSColor.gray100),
                        ),
                        child: InkWell(
                          onTap: () => gnbSidebarCollapsed.toggle(),
                          customBorder: const CircleBorder(),
                          hoverColor: SDSColor.gray50,
                          // 클릭 시 스플래시/하이라이트 효과 제거
                          splashFactory: NoSplash.splashFactory,
                          highlightColor: Colors.transparent,
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              collapsed
                                  ? Icons.chevron_right
                                  : Icons.chevron_left,
                              size: 20,
                              color: SDSColor.gray700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    });
  }

  /// 사이드바 높이 [height]에 들어가는 만큼만 배너를 남긴다(최대 [kLnbBannerMax]장).
  static List<LnbBanner> _fitBanners(List<LnbBanner> all, double height) {
    final double room =
        height -
        _kMenuMinHeight -
        _kMenuToToggleGap -
        _kBannerToToggleGap -
        _kToggleSize;
    int n = all.length < kLnbBannerMax ? all.length : kLnbBannerMax;
    while (n > 0 && lnbBannersHeight(n) > room) {
      n--;
    }
    return all.take(n).toList();
  }
}

/// 메뉴 스크롤 영역. 아래로 더 내릴 내용이 있으면 바닥 경계에 흰색 그라데이션을 깔아
/// 배너·토글 버튼과의 경계가 툭 잘려 보이지 않게 한다.
class _FadingMenuScroll extends StatefulWidget {
  final Widget child;

  const _FadingMenuScroll({required this.child});

  @override
  State<_FadingMenuScroll> createState() => _FadingMenuScrollState();
}

class _FadingMenuScrollState extends State<_FadingMenuScroll> {
  static const double _fadeHeight = 40;
  final ScrollController _controller = ScrollController();
  bool _moreBelow = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_update);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update() {
    if (!_controller.hasClients) return;
    final bool more = _controller.position.extentAfter > 0.5;
    if (more != _moreBelow) setState(() => _moreBelow = more);
  }

  @override
  Widget build(BuildContext context) {
    // 창 크기·메뉴 개수가 바뀌어 스크롤 범위가 달라질 때도 다시 잰다.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _update();
        });
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 사이드바 폭(200)에 스크롤바까지 보이면 지저분해서 숨긴다.
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              controller: _controller,
              child: widget.child,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _fadeHeight,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: _moreBelow ? 1 : 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        SDSColor.snowliveWhite.withValues(alpha: 0),
                        SDSColor.snowliveWhite,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
