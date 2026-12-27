import 'package:com.snowlive/web/widget/w_network_image_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// PC 좌측 LNB 메뉴 아래 광고 배너 한 장.
class LnbBanner {
  final String imageUrl;
  final String linkUrl;

  /// 메뉴 패널용 이미지. 모바일은 [mobileImageUrl](343x90), 태블릿은 [tabletImageUrl](760x64)을
  /// 쓰고, 해당 이미지가 없으면 다른 쪽 → PC 이미지 순으로 대신 잘라 쓴다.
  final String? mobileImageUrl;
  final String? tabletImageUrl;

  /// true면 새 탭(`_blank`), false면 현재 탭(`_self`).
  final bool newTab;

  const LnbBanner({
    required this.imageUrl,
    required this.linkUrl,
    this.mobileImageUrl,
    this.tabletImageUrl,
    this.newTab = true,
  });
}

/// LNB에 노출할 배너 목록. 앞쪽이 위에 놓이고, 최대 [kLnbBannerMax]장까지 보인다.
/// 데이터는 어드민 연동 쪽에서 채운다.
final RxList<LnbBanner> lnbBanners = <LnbBanner>[].obs;

const double kLnbBannerWidth = 168;
const double kLnbBannerHeight = 70;
const double kLnbBannerGap = 8;
const int kLnbBannerMax = 3;

/// 배너 [count]장이 차지하는 높이(배너 사이 간격 포함).
double lnbBannersHeight(int count) =>
    count <= 0 ? 0 : count * kLnbBannerHeight + (count - 1) * kLnbBannerGap;

/// 위에서부터 [kLnbBannerGap] 간격씩 쌓이는 배너 묶음.
class LnbBannerStack extends StatelessWidget {
  final List<LnbBanner> banners;

  const LnbBannerStack({super.key, required this.banners});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < banners.length; i++) ...[
          if (i > 0) const SizedBox(height: kLnbBannerGap),
          _LnbBannerTile(banner: banners[i], pc: true),
        ],
      ],
    );
  }
}

/// 태블릿·모바일 메뉴 패널 하단 배너 묶음(간격 8).
///  - 모바일: 패널 폭 가득(피그마 343) · 343:90 · 모바일용 이미지
///  - 태블릿: 패널 폭 가득 · 가로로 긴 760:64 · 태블릿용 이미지
/// 모바일에서 태블릿 비율 그대로 쓰면 이미지 속 글자가 너무 커서 따로 둔다.
class LnbBannerPanelStack extends StatelessWidget {
  final List<LnbBanner> banners;
  final bool isMobile;

  const LnbBannerPanelStack({
    super.key,
    required this.banners,
    required this.isMobile,
  });

  static const double mobileAspectRatio = 343 / 90;
  static const double tabletAspectRatio = 760 / 64;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < banners.length; i++) ...[
          if (i > 0) const SizedBox(height: kLnbBannerGap),
          AspectRatio(
            aspectRatio: isMobile ? mobileAspectRatio : tabletAspectRatio,
            child: _LnbBannerTile(
              banner: banners[i],
              panelUrl: isMobile
                  ? (banners[i].mobileImageUrl ?? banners[i].tabletImageUrl)
                  : (banners[i].tabletImageUrl ?? banners[i].mobileImageUrl),
              panelRadius: isMobile ? 8 : 10,
            ),
          ),
        ],
      ],
    );
  }
}

class _LnbBannerTile extends StatelessWidget {
  final LnbBanner banner;

  /// true면 PC LNB용(168x70 고정), false면 태블릿·모바일 패널용(부모 크기에 맞춤).
  final bool pc;

  /// 패널에서 쓸 이미지. 없으면 PC 이미지를 잘라 쓴다.
  final String? panelUrl;

  /// 패널 배너 모서리(모바일 8, 태블릿 10).
  final double panelRadius;

  const _LnbBannerTile({
    required this.banner,
    this.pc = false,
    this.panelUrl,
    this.panelRadius = 8,
  });

  // 웹 팝업 차단에 걸리지 않게 클릭 콜백 안에서 동기로 연다.
  void _open() {
    // '/#/season-pass'처럼 사이트 내부 경로도 받을 수 있게 현재 주소 기준으로 푼다.
    final parsed = Uri.tryParse(banner.linkUrl);
    if (banner.linkUrl.isEmpty || parsed == null) return;
    final uri = Uri.base.resolveUri(parsed);
    launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: banner.newTab ? '_blank' : '_self',
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasLink = banner.linkUrl.isNotEmpty;
    return MouseRegion(
      cursor: hasLink ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        onTap: hasLink ? _open : null,
        child: !pc
            ? WebNetworkImage(
                url: panelUrl ?? banner.imageUrl,
                fit: BoxFit.cover,
                borderRadius: panelRadius,
              )
            : WebNetworkImage(
                url: banner.imageUrl,
                width: kLnbBannerWidth,
                height: kLnbBannerHeight,
                fit: BoxFit.cover,
                borderRadius: 4.67,
              ),
      ),
    );
  }
}
