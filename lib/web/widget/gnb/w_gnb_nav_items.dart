import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/web_hard_reload_web.dart';
import 'package:com.snowlive/web/view/shop/shop_sections_web.dart' show kShopMenuLabel;
import 'package:com.snowlive/web/viewmodel/alarm/vm_alarmCenter_web.dart';
import 'package:com.snowlive/web/viewmodel/fleamarket/vm_fleamarketPagination_web.dart';
import 'package:com.snowlive/web/viewmodel/home/vm_home_web.dart';
import 'package:com.snowlive/web/viewmodel/liveTalk/vm_liveTalkBadge_web.dart';
import 'package:com.snowlive/web/viewmodel/paid/vm_paidVisibility_web.dart';
import 'package:com.snowlive/web/viewmodel/ranking/vm_snowball_gate_web.dart';
import 'package:com.snowlive/web/widget/gnb/w_gnb_current_route_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';

/// GNB(사이드바/드로어)에 표시되는 항목 하나를 표현.
/// 전용 에셋이 없는 항목은 [materialIcon]을 임시로 사용하고,
/// 실제 아이콘 에셋이 있는 항목([assetIconOn]/[assetIconOff])은 그걸 우선한다.
class GnbNavItemData {
  final String label;
  final String? routePrefix;
  final IconData? materialIcon;
  final String? assetIconOn;
  final String? assetIconOff;

  /// 웹 전용 벡터 아이콘 쌍. 있으면 이걸 먼저 쓴다(배율에 상관없이 선명하다).
  /// 활성은 채워진 `_select`, 비활성은 외곽선 버전이다.
  final String? assetIconSvgOn;
  final String? assetIconSvgOff;

  /// "메뉴명"처럼 아직 정해지지 않은 자리표시자 항목은 true로 두면
  /// 탭 자체가 비활성화된다(다른 항목은 화면이 없어도 "준비 중" 안내는 뜬다).
  final bool isPlaceholder;

  /// 라벨 옆에 안 읽은 알림 빨간 점([GnbAlarmDot])을 붙인다(`알림` 항목).
  final bool showsAlarmDot;

  /// 라벨 옆에 라이브톡 새 글 빨간 점([GnbLiveTalkDot])을 붙인다(`라이브톡` 항목).
  final bool showsLiveTalkDot;

  const GnbNavItemData({
    required this.label,
    this.routePrefix,
    this.materialIcon,
    this.assetIconOn,
    this.assetIconOff,
    this.assetIconSvgOn,
    this.assetIconSvgOff,
    this.isPlaceholder = false,
    this.showsAlarmDot = false,
    this.showsLiveTalkDot = false,
  });
}

/// 1차 그룹: 홈 / 중고거래 / 추천 상품 / 각종소식 / 커뮤니티 / 라이브톡 / 랭킹 /
/// 라이브크루 / 슬로프크래프트 / 라이딩 기록 카드
const List<GnbNavItemData> kGnbPrimaryItems = [
  GnbNavItemData(
    label: '홈',
    routePrefix: WebRoutes.home,
    assetIconSvgOn: 'assets/imgs/icons/icon_web_home_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_home.svg',
  ),
  GnbNavItemData(
    label: '중고거래',
    routePrefix: '/fleamarket',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_fleamarket_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_fleamarket.svg',
  ),
  // 추천 상품(쿠팡 파트너스 제휴). 중고거래 바로 아래 — 둘 다 '사는 것'이라 붙여 둔다.
  GnbNavItemData(
    label: kShopMenuLabel,
    routePrefix: WebRoutes.shop,
    assetIconSvgOn: 'assets/imgs/icons/icon_web_shop_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_shop.svg',
  ),
  GnbNavItemData(
    label: '각종소식',
    routePrefix: '/event',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_news_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_news.svg',
  ),
  GnbNavItemData(
    label: '커뮤니티',
    routePrefix: '/community',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_community_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_community.svg',
  ),
  GnbNavItemData(
    label: '라이브톡',
    routePrefix: '/livetalk',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_livetalk_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_livetalk.svg',
    showsLiveTalkDot: true,
  ),
  GnbNavItemData(
    label: '랭킹',
    routePrefix: '/ranking',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_ranking_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_ranking.svg',
  ),
  GnbNavItemData(
    label: '라이브크루',
    routePrefix: '/livecrew',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_crew_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_crew.svg',
  ),
  GnbNavItemData(
    label: '슬로프크래프트',
    routePrefix: '/slopecraft',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_slopecraft_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_slopecraft.svg',
  ),
  GnbNavItemData(
    label: '라이딩 기록 카드',
    routePrefix: '/riding-cards',
    assetIconSvgOn: 'assets/imgs/icons/icon_web_ridingcard_select.svg',
    assetIconSvgOff: 'assets/imgs/icons/icon_web_ridingcard.svg',
  ),
];

/// 2차 그룹: 친구 / 알림 / 설정(목업 순서). 사이드바·드로어가 같은 목록을 쓴다.
/// 목업대로 **아이콘 없이 텍스트만** 쓴다(1차 그룹만 아이콘을 갖는다).
const List<GnbNavItemData> kGnbSecondaryItems = [
  GnbNavItemData(label: '눈송이 상점', routePrefix: WebRoutes.snowballMarket),
  GnbNavItemData(label: '시즌어워즈', routePrefix: WebRoutes.phoenixAwards),
  GnbNavItemData(label: '데이터랩', routePrefix: WebRoutes.seasonPass),
  GnbNavItemData(label: '친구', routePrefix: WebRoutes.friend),
  GnbNavItemData(
    label: '알림',
    routePrefix: WebRoutes.alarm,
    showsAlarmDot: true,
  ),
  GnbNavItemData(label: '설정', routePrefix: WebRoutes.settings),
];

/// 2차(텍스트) 그룹 항목의 노출 여부. Rx를 읽으므로 **반드시 Obx 안에서** 호출한다.
/// - 데이터랩(seasonPass): 유료기능 출시 전엔 테스트 대상에게만.
/// - 눈송이 상점(snowballMarket): 상점 공개 게이트(open+전체/크루/유저)를 통과한
///   계정에만. 어드민이 "테스트계정만"으로 켜두면 테스트계정에만 메뉴가 뜬다.
bool gnbSecondaryVisible(GnbNavItemData item) {
  if (item.routePrefix == WebRoutes.seasonPass) {
    return PaidVisibilityControllerWeb.isVisible;
  }
  if (item.routePrefix == WebRoutes.snowballMarket) {
    return Get.isRegistered<SnowballGateWeb>() &&
        Get.find<SnowballGateWeb>().canEnterShop;
  }
  // 시즌어워즈: 어드민 '전체 공개'이거나 테스트 대상일 때만(서버가 phoenixpark_awards로 판정).
  if (item.routePrefix == WebRoutes.phoenixAwards) {
    return PaidVisibilityControllerWeb.phoenixAwardsVisible;
  }
  return true;
}

bool gnbItemIsActive(GnbNavItemData item, String currentRoute) {
  if (item.routePrefix == null) return false;
  return currentRoute.startsWith(item.routePrefix!);
}

/// 이미 들어와 있는 섹션의 메뉴를 다시 눌렀을 때 메인 목록을 새로고침한다.
///
/// 커뮤니티·각종소식 목록 화면은 StatefulWidget이라 라우트를 새로 만들면(교체)
/// initState에서 알아서 재조회한다. 반면 중고거래 목록은
/// StatelessWidget이고 최초 로드가 뷰모델 onInit에서만 일어나므로, 재진입해도
/// 자동 갱신되지 않는다 → 여기서 뷰모델을 직접 다시 로드해준다.
void _reloadSectionList(String prefix) {
  if (prefix == WebRoutes.fleamarketList &&
      Get.isRegistered<FleamarketPaginationViewModelWeb>()) {
    Get.find<FleamarketPaginationViewModelWeb>().loadFirstPage(
      userId: Get.find<UserViewModel>().user.user_id,
    );
  }
}

/// GNB에서 섹션으로 갈 때의 공통 동작 — 사이드바·드로어 메뉴와 상단바 로고가 같이 쓴다.
///
/// 이미 그 섹션 안(목록/상세 등)에 있으면 **메인 화면으로 되돌리며 새로고침**한다
/// (라우트를 새로 만들어 스크롤도 맨 위로). ⚠️ 같은 라우트로 `Get.toNamed`하면 GetX가
/// 중복 이동을 막아서 **아무 반응이 없다** — 홈에서 로고를 눌러도 안 움직이던 원인.
void openGnbSection(String prefix) {
  // 홈은 하위 화면이 없어서 라우트를 다시 만들 이유가 없다 — 다시 만들면 홈 뷰모델이
  // 지워졌다 두 번 새로 생겨 데이터를 **두 번** 받는다(실측). 맨 위로 올리고 한 번만 다시 받는다.
  if (prefix == WebRoutes.home &&
      Get.currentRoute.startsWith(WebRoutes.home) &&
      Get.isRegistered<HomeViewModelWeb>()) {
    Get.find<HomeViewModelWeb>().refreshFromGnb();
    return;
  }
  if (Get.currentRoute.startsWith(prefix)) {
    // ⚠️ `offAllNamed`로 **스택 전체를 날리지 않는다** — 그러면 그때까지의 탭 이동
    // 히스토리가 통째로 사라져 브라우저 뒤로가기가 먹통이 된다(사용자 지적).
    // 지금 라우트만 교체하면 섹션 메인으로 되돌리며 새로 그리고(스크롤도 맨 위),
    // 아래 스택은 그대로 남아 뒤로가기가 직전 탭으로 간다.
    Get.offNamed(prefix, preventDuplicates: false);
    _reloadSectionList(prefix);
  } else {
    Get.toNamed(prefix);
  }
}

/// 상단 로고 탭 = **웹사이트를 통째로 다시 로드하며 홈으로**(사용자 지시).
///
/// 앱 안에서 라우팅만 하면(`openGnbSection`) 그때까지 만들어진 뷰모델·구독이 그대로
/// 남는다. 로고는 "처음부터 다시"라는 뜻으로 쓰이므로 문서를 새로 로드한다.
/// 주소창이 `/share/...`로 바뀌어 있는 경우까지 [hardReloadToRouteWeb]가 처리한다.
void reloadToHomeWeb() {
  hardReloadToRouteWeb(WebRoutes.home);
}

/// 사이드바/드로어가 공유하는 항목 1개 행. 라우트가 있으면 이동하고,
/// 아직 화면이 없는 항목은 "준비 중" 스낵바만 띄운다. placeholder는 완전히 비활성.
class GnbNavRow extends StatelessWidget {
  final GnbNavItemData item;
  final VoidCallback? onNavigate;

  /// LNB가 접힌 상태면 라벨 없이 아이콘만 가운데 정렬로 그린다.
  final bool collapsed;

  const GnbNavRow({
    super.key,
    required this.item,
    this.onNavigate,
    this.collapsed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bool active = gnbItemIsActive(item, currentRouteWeb.value);
      final Color fg = item.isPlaceholder
          ? SDSColor.gray300
          : (active ? SDSColor.gray900 : SDSColor.gray700);
      final Widget? icon = _buildIcon(item, active: active, fg: fg);

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: item.isPlaceholder
              ? null
              : () {
                  final prefix = item.routePrefix;
                  if (prefix == null) {
                    showWebToast(context, '${item.label} 화면은 아직 준비 중이에요.', title: '준비 중입니다');
                    onNavigate?.call();
                    return;
                  }
                  openGnbSection(prefix);
                  // 라이브톡 진입 시 즉시 읽음 처리(빨간 점 끄기).
                  if (item.showsLiveTalkDot &&
                      Get.isRegistered<LiveTalkBadgeWeb>()) {
                    LiveTalkBadgeWeb.to.markSeen();
                  }
                  onNavigate?.call();
                },
          borderRadius: BorderRadius.circular(6),
          hoverColor: SDSColor.gray50,
          // 클릭 시 스플래시/하이라이트 효과 제거.
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Container(
            // 아이콘 유무와 무관하게 모든 항목의 높이를 동일하게 고정한다.
            // 접힘 상태에서는 폭 10+24+10=44가 되어 정사각형이 된다.
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: active ? SDSColor.snowliveBlue.withOpacity(0.08) : null,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                // 아이콘이 없는 항목(친구·설정)은 자리도 비우지 않고 글자만 둔다.
                // 아이콘은 접힘/펼침과 무관하게 항상 같은 x 위치에 고정된다
                if (icon != null) SizedBox(width: 24, height: 24, child: icon),
                // 라벨(과 아이콘-라벨 간격)은 트리에서 제거하지 않고 페이드+클리핑으로
                // 자연스럽게 사라진다. 간격을 이 안에 넣어야 접힘 폭이 정확히 44가 된다
                Flexible(
                  child: ClipRect(
                    child: AnimatedOpacity(
                      opacity: collapsed ? 0 : 1,
                      duration: const Duration(milliseconds: 150),
                      child: Padding(
                        padding: EdgeInsets.only(left: icon != null ? 6 : 0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          // 점을 라벨 **우상단 대각선**에 올리기 위한 위 정렬.
                          // 라벨이 가장 높은 자식이라 라벨 위치는 그대로다.
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style:
                                    (active
                                            ? SDSTextStyle.bold
                                            : SDSTextStyle.bold)
                                        .copyWith(fontSize: 14, color: fg),
                              ),
                            ),
                            if (item.showsAlarmDot) const GnbAlarmDot(),
                            if (item.showsLiveTalkDot) const GnbLiveTalkDot(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// 아이콘 우선순위: 웹 벡터 쌍 → PNG on/off 쌍 → 머티리얼 아이콘.
  ///
  /// 벡터는 색을 덧칠하지 않는다 — 활성/비활성이 **채움 vs 외곽선**으로 이미
  /// 구분되고, 슬로프크래프트·라이브톡처럼 안쪽에 흰 채움이 있는 그림은 단색으로
  /// 덧칠하면 그 겹침이 사라진다.
  /// 아이콘이 지정되지 않은 항목은 null을 돌려준다(2차 그룹은 텍스트만).
  Widget? _buildIcon(
    GnbNavItemData item, {
    required bool active,
    required Color fg,
  }) {
    final svgOff = item.assetIconSvgOff;
    if (svgOff != null) {
      final svg = active ? (item.assetIconSvgOn ?? svgOff) : svgOff;
      final icon = SvgPicture.asset(
        svg,
        width: 24,
        height: 24,
        fit: BoxFit.contain,
      );
      return item.isPlaceholder ? Opacity(opacity: 0.35, child: icon) : icon;
    }
    if (item.assetIconOn != null) {
      return Image.asset(
        active ? item.assetIconOn! : item.assetIconOff!,
        width: 24,
        height: 24,
        fit: BoxFit.contain,
      );
    }
    final materialIcon = item.materialIcon;
    if (materialIcon == null) return null;
    return Icon(materialIcon, size: 20, color: fg);
  }
}

/// 라벨 ↔ 빨간 점 가로 간격. 점은 라벨 **우상단 대각선**에 올라가므로(위 정렬)
/// 가로는 2만 띄워도 충분히 떨어져 보인다(사용자 확정).
const double kGnbDotGap = 2;

/// 빨간 점 지름(사용자 확정). 알림·라이브톡 점과 햄버거 모서리 배지가 같이 쓴다.
const double kGnbDotSize = 4;

/// `알림` 라벨 옆 빨간 점 — 안 읽은 알림이 있을 때만(Firestore `notificationCenter.total`).
///
/// 로그인 전에는 그리지 않는다. 내 user_id가 바뀌면(로그인·로그아웃) 구독을 다시 건다.
class GnbAlarmDot extends StatefulWidget {
  const GnbAlarmDot({super.key});

  @override
  State<GnbAlarmDot> createState() => _GnbAlarmDotState();
}

class _GnbAlarmDotState extends State<GnbAlarmDot> {
  int? _uid;
  Stream<bool>? _stream;

  Stream<bool>? _streamFor(int? uid) {
    if (uid != _uid) {
      _uid = uid;
      _stream = uid == null ? null : AlarmBadgeWeb.unreadStream(uid);
    }
    return _stream;
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<UserViewModel>()) return const SizedBox.shrink();
    return Obx(() {
      final stream = _streamFor(Get.find<UserViewModel>().user.user_id as int?);
      if (stream == null) return const SizedBox.shrink();
      return StreamBuilder<bool>(
        stream: stream,
        builder: (context, snap) {
          if (snap.data != true) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(left: kGnbDotGap),
            child: Container(
              key: const ValueKey('gnb-alarm-dot'),
              width: kGnbDotSize,
              height: kGnbDotSize,
              decoration: const BoxDecoration(
                color: SDSColor.red,
                shape: BoxShape.circle,
              ),
            ),
          );
        },
      );
    });
  }
}

/// `라이브톡` 라벨 옆 빨간 점 — 마지막으로 본 뒤로 새 글이 올라왔을 때만.
///
/// 라이브톡은 REST라 실시간 푸시가 없으므로 [LiveTalkBadgeWeb]가 최신 글 id를
/// 주기적으로 폴링해 점을 켜고/끈다. 사이드바가 처음 그려질 때 한 번 등록한다.
class GnbLiveTalkDot extends StatelessWidget {
  /// 라벨 옆에 붙일 땐 [kGnbDotGap]만큼 띄우고, 아이콘 모서리 배지로 쓸 땐 붙인다.
  final bool padLeft;

  const GnbLiveTalkDot({super.key, this.padLeft = true});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<LiveTalkBadgeWeb>()) {
      Get.put(LiveTalkBadgeWeb(), permanent: true);
    }
    final vm = LiveTalkBadgeWeb.to;
    return Obx(() {
      vm.seenRev.value; // markSeen 후 재계산 트리거
      // 로그인/로그아웃으로 유저가 바뀌면 다시 계산되도록 user_id를 관찰.
      final uid = Get.isRegistered<UserViewModel>()
          ? Get.find<UserViewModel>().user.user_id as int?
          : null;
      if (!vm.hasUnreadFor(uid)) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(left: padLeft ? kGnbDotGap : 0),
        child: Container(
          key: const ValueKey('gnb-livetalk-dot'),
          width: kGnbDotSize,
          height: kGnbDotSize,
          decoration: const BoxDecoration(
            color: SDSColor.red,
            shape: BoxShape.circle,
          ),
        ),
      );
    });
  }
}
