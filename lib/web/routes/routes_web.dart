import 'package:com.snowlive/web/routes/bindings_web.dart';
import 'package:com.snowlive/web/view/alarm/v_alarmCenter_web.dart';
import 'package:com.snowlive/web/view/community/v_communityDetail_web.dart';
import 'package:com.snowlive/web/view/community/v_communityHome_web.dart';
import 'package:com.snowlive/web/view/community/v_communityUpload_web.dart';
import 'package:com.snowlive/web/view/event/v_eventHome_web.dart';
import 'package:com.snowlive/web/view/fleamarket/v_fleamarketAlert_web.dart';
import 'package:com.snowlive/web/view/friend/v_friendBlockList_web.dart';
import 'package:com.snowlive/web/view/friend/v_friendsHub_web.dart';
import 'package:com.snowlive/web/view/friend/v_friendLocationShare_web.dart';
import 'package:com.snowlive/web/view/friend/v_friendRequests_web.dart';
import 'package:com.snowlive/web/view/friend/v_friendSettings_web.dart';
import 'package:com.snowlive/web/view/fleamarket/v_fleamarketDetail_web.dart';
import 'package:com.snowlive/web/view/fleamarket/v_fleamarketHome_web.dart';
import 'package:com.snowlive/web/view/home/v_home_web.dart';
import 'package:com.snowlive/web/view/settings/v_settings_web.dart';
import 'package:com.snowlive/web/view/fleamarket/v_fleamarketUpdate_web.dart';
import 'package:com.snowlive/web/view/fleamarket/v_fleamarketUpload_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewCreate_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewDailyRecord_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewRecordRoom_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewSeasonRanking_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewHome_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewApplications_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewJoin_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewMyApplications_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewMemberAdmin_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewPermissions_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewSettingDesc_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewSettingImage_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewSettingNotice_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewSetting_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewMembers_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_crewTalks_web.dart';
import 'package:com.snowlive/web/view/liveCrew/v_liveCrewHome_web.dart';
import 'package:com.snowlive/web/view/profile/v_profileDetail_web.dart';
import 'package:com.snowlive/web/view/profile/v_profileEdit_web.dart';
import 'package:com.snowlive/web/view/ranking/v_ridingCards_web.dart';
import 'package:com.snowlive/web/view/ranking/v_slopeCraft_web.dart';
import 'package:com.snowlive/web/view/shop/v_shop_web.dart';
import 'package:com.snowlive/web/view/liveTalk/v_liveTalkDetail_web.dart';
import 'package:com.snowlive/web/view/liveTalk/v_liveTalkHome_web.dart';
import 'package:com.snowlive/web/view/login/v_login_web.dart';
import 'package:com.snowlive/web/view/onboarding/v_onboarding_web.dart';
import 'package:com.snowlive/web/view/ranking/v_rankingArchive_web.dart';
import 'package:com.snowlive/web/view/ranking/v_rankingHome_web.dart';
import 'package:com.snowlive/web/view/ranking/v_snowballmarket_web.dart';
import 'package:com.snowlive/web/view/ranking/v_snowballmarket_shop_web.dart';
import 'package:com.snowlive/web/view/ranking/v_snowballmarket_brand_web.dart';
import 'package:com.snowlive/web/view/ranking/v_snowballmarket_buyRecord_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_seasonPassHome_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_seasonPassResult_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_dataLabMultiRouteFull_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_dataLabRouteFull_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_dataLabDemo_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_rideDetail_web.dart';
import 'package:com.snowlive/web/view/seasonpass/v_rideListWeb.dart';
import 'package:com.snowlive/web/view/location/v_liveMap_web.dart';
import 'package:com.snowlive/web/view/campaign/v_phoenixLanding_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/v_phoenixAwards_web.dart';
import 'package:com.snowlive/web/view/campaign/v_phoenixClaim_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class WebRoutes {
  /// 홈(랜딩). 배너·날씨·오늘의 랭킹·우리 크루는요·중고거래·푸터.
  static const home = '/home';
  static const fleamarketList = '/fleamarket';
  static const fleamarketSearch = '/fleamarket/search';
  // 커뮤니티 상세와 같은 이유로 최상위 경로다(중첩 '/fleamarket/detail'로 두면 GetX가
  // 부모 '/fleamarket'로 매칭해 새로고침 시 목록이 뜬다). 상품 id는 쿼리로 싣는다:
  // '/fleamarket-detail?id=1365' → 새로고침·링크 공유로 직접 들어와도 그 id로 조회한다.
  static const fleamarketDetail = '/fleamarket-detail';
  static const fleamarketUpload = '/fleamarket/upload';
  static const fleamarketUpdate = '/fleamarket/update';
  static const fleamarketAlert = '/fleamarket/alert';
  static const login = '/login';
  static const onboarding = '/onboarding';
  // 각종소식(크롤링 이벤트). 커뮤니티에서 분리된 독립 목록 화면.
  static const event = '/event';
  static const community = '/community';
  // '/community/detail'로 두면 아래 rankingArchive와 같은 사고가 난다
  // (GetX가 부모 '/community'로 매칭) → 최상위 경로로 분리한다.
  // 게시글 id는 쿼리로 싣는다: '/community-detail?id=621'
  static const communityDetail = '/community-detail';
  // 상세와 같은 이유로 '/community/upload'가 아니라 최상위 경로다.
  static const communityUpload = '/community-upload';
  // 수정도 같은 이유로 최상위 경로 + 쿼리 id: '/community-update?id=621'.
  static const communityUpdate = '/community-update';
  static const liveTalk = '/livetalk';
  // 상세/작성과 같은 이유로 하위 경로가 아니라 최상위다(GetX 부모 매칭 사고 방지).
  static const liveTalkDetail = '/livetalk-detail';

  /// 예전 경로(댓글 전용 화면이던 시절). 공유·북마크된 링크가 깨지지 않게 남겨
  /// 두고 같은 페이지를 띄운다.
  static const liveTalkComments = '/livetalk-comments';
  static const ranking = '/ranking';
  // '/ranking/archive'처럼 기존 라우트의 하위 경로로 두면 GetX가 부모('/ranking')로
  // 매칭해버려서 기록실 대신 랭킹 화면이 떴다. 별도 최상위 경로로 분리한다.
  static const rankingArchive = '/ranking-archive';
  // 슬로프크래프트(슬로프 점령도). 랭킹 하위 경로로 두면 GetX가 부모로 매칭하므로
  // 형제 최상위 경로로 둔다.
  static const slopeCraft = '/slopecraft';

  /// 라이딩 기록 카드(시즌 카드 + 데일리 카드 목록).
  static const ridingCards = '/riding-cards';

  /// 추천 상품(쿠팡 파트너스 제휴 링크 모음). 상세 없이 목록만.
  static const shop = '/shop';

  // 친구는 하위 경로(`/friend/settings`)로 두면 GetX가 부모 `/friend`로 매칭해버려
  // 새로고침 시 목록이 뜬다 → 커뮤니티·랭킹처럼 형제 최상위 경로로 나눈다.
  // 라이브크루. 크루별 상세(크루홈)는 다음 작업이며, 그때도 하위 경로가 아니라
  // '/livecrew-detail?id=N' 형태의 형제 최상위 경로로 붙인다.
  static const liveCrew = '/livecrew';
  // 크루홈(크루별 상세)과 그 하위 화면들. 하위 경로(`/livecrew/detail`)로 두면 GetX가
  // 부모 `/livecrew`로 매칭해버려 새로고침 시 목록이 뜬다 → 형제 최상위 경로 + 쿼리 id.
  static const crewHome = '/livecrew-detail';
  static const crewMembers = '/livecrew-members';
  static const crewTalks = '/livecrew-talks';
  static const crewCreate = '/livecrew-create';
  static const crewJoin = '/livecrew-join';
  static const crewMyApplications = '/livecrew-my-applications';
  // 크루 설정 묶음. 하위 경로로 두면 GetX가 부모로 매칭하므로 형제 최상위 + 쿼리 id.
  static const crewSetting = '/livecrew-setting';
  static const crewSettingDesc = '/livecrew-desc';
  static const crewSettingNotice = '/livecrew-notice';
  static const crewSettingImage = '/livecrew-image';
  static const crewApplications = '/livecrew-applications';
  static const crewMemberAdmin = '/livecrew-member-admin';
  static const crewPermissions = '/livecrew-permissions';
  // 크루 기록 화면들. 시즌 축(기록실·크루원 랭킹)과 연도 축(일별 현황).
  static const crewRecordRoom = '/livecrew-record';
  static const crewDailyRecord = '/livecrew-daily';
  static const crewSeasonRanking = '/livecrew-season-ranking';

  /// 개인 프로필 상세(라이딩 통계·방명록·시즌 기록실). `?id={userId}`
  static const userProfile = '/profile';

  /// 내 프로필 편집. `/profile/edit`로 두면 GetX가 부모 `/profile`로 매칭한다 → 형제 최상위.
  static const profileEdit = '/profile-edit';

  /// 프로필을 방명록 탭으로 바로 여는 `&tab=` 값(알림센터의 방명록 알림).
  static const userProfileTabGuestbook = 'guestbook';

  /// 설정(친구·중고거래 알림·약관·계정).
  static const settings = '/settings';

  /// 알림센터(친구 요청·방명록·크루 가입 신청·댓글·답글 알림).
  static const alarm = '/alarm';
  static const friend = '/friend';
  static const friendSettings = '/friend-settings';
  static const friendRequests = '/friend-requests';
  static const friendBlockList = '/friend-blocklist';
  static const friendLocationShare = '/friend-location-share';
  // 시즌권(유료화). 결제 리다이렉트 복귀 경로는 토스 successUrl/failUrl과 일치해야 한다
  // (toss_payment_web.dart에서 '$origin/#/season-pass-success' 사용).
  static const seasonPass = '/season-pass';
  static const seasonPassSuccess = '/season-pass-success';
  static const seasonPassFail = '/season-pass-fail';
  // 라이브로그 둘러보기(체험) — 미결제·비로그인도 볼 수 있는 목업 데이터 대시보드.
  // 결제 화면의 '라이브로그 둘러보기'로 들어오고, 공유·광고 링크로도 쓴다.
  static const seasonPassDemo = '/season-pass-demo';
  // 시즌어워즈(휘닉스파크). GNB '데이터랩' 위 진입점. 공개 범위는 어드민 토글로 제어.
  static const phoenixAwards = '/phoenixpark-awards';
  // 내 라이딩 궤적 목록.
  static const rideList = '/ride-list';
  // 유료 궤적 상세. id는 쿼리로: '/ride-detail?id=123'.
  static const rideDetail = '/ride-detail';
  // 데이터랩 라이딩 궤적 전체화면(모바일). '/ride-route?id=123&slope=핑크'.
  // PC·타블렛은 같은 내용을 팝업으로 띄운다.
  static const rideRoute = '/ride-route';
  // 데이터랩 여러 경로 한 번에 보기 전체화면(모바일).
  // 대시보드가 보고 있던 **필터 조건만** 싣는다: '/ride-multi?from=…&to=…&resort=…&slope=…'.
  static const rideMulti = '/ride-multi';
  // 친구 실시간 위치 지도(유료).
  static const liveMap = '/live-map';

  // 개장빵 이벤트(전국 스키장 개장빵). URL은 season-open-event.
  static const seasonOpenEvent = '/season-open-event';
  static const phoenixClaim = '/phoenix-claim';

  // 눈송이 상점. 진입점은 메뉴바 배너영역에 추가한 배너 클릭으로 홈(snowballMarket)으로 이동.
  // 상점/브랜드/구매기록은 형제 최상위 경로(하위 경로면 GetX가 부모로 매칭).
  static const snowballMarket = '/snowball-market';
  static const snowballMarketPublic = '/snowball-market-public';
  static const snowballMarketPremium = '/snowball-market-premium';
  static const snowballMarketBrand = '/snowball-market-brand';
  static const snowballMarketBuyRecord = '/snowball-market-buy-record';

  static final pages = [
    GetPage(name: seasonOpenEvent, page: () => const PhoenixLandingWeb()),
    // 끝 슬래시로 들어와도 같은 페이지(공유 링크 호환).
    GetPage(name: '$seasonOpenEvent/', page: () => const PhoenixLandingWeb()),
    // 구 경로(/phoenix) 하위호환 — 기존에 공유된 링크도 그대로 열린다.
    GetPage(name: '/phoenix', page: () => const PhoenixLandingWeb()),
    GetPage(name: '/phoenix/', page: () => const PhoenixLandingWeb()),
    GetPage(name: phoenixClaim, page: () => const PhoenixClaimWeb()),
    // OG·히어로 배너 캡처 전용(앱 네비/카드 없이 히어로 아트만).
    GetPage(name: '/phoenix-banner', page: () => const PhoenixBannerWeb()),
    // 앱 홈 배너(가로 띠) 캡처 전용.
    GetPage(name: '/phoenix-strip', page: () => const PhoenixStripWeb()),
    GetPage(
      name: settings,
      page: () => const SettingsViewWeb(),
      binding: WebSettingsBinding(),
    ),
    GetPage(
      name: alarm,
      page: () => const AlarmCenterViewWeb(),
      binding: WebAlarmBinding(),
    ),
    GetPage(
      name: home,
      page: () => const HomeViewWeb(),
      binding: WebHomeBinding(),
    ),
    GetPage(
      name: fleamarketList,
      page: () => const FleamarketHomeView(),
      binding: WebFleamarketListBinding(),
    ),
    GetPage(
      name: login,
      page: () => const LoginViewWeb(),
      binding: WebLoginBinding(),
    ),
    GetPage(
      name: onboarding,
      page: () => const OnboardingViewWeb(),
      binding: WebOnboardingBinding(),
    ),
    GetPage(
      name: fleamarketSearch,
      page: () => const _PlaceholderPage(title: '중고거래 검색'),
      binding: WebFleamarketSearchBinding(),
    ),
    GetPage(
      name: fleamarketDetail,
      page: () => const FleamarketDetailView(),
      binding: WebFleamarketDetailBinding(),
      // 상세→추천상세(같은 라우트) 꼬리물기가 있어 id가 달라도 push/replace가
      // 막히지 않게 한다(기본 true면 "같은 라우트"로 보고 차단됨). 공용
      // pushWebRoute가 상세→상세는 교체(스택 1개 유지)로 처리한다.
      preventDuplicates: false,
    ),
    GetPage(
      name: fleamarketUpload,
      page: () => const FleamarketUploadViewWeb(),
      binding: WebFleamarketUploadBinding(),
    ),
    GetPage(
      name: fleamarketUpdate,
      page: () => const FleamarketUpdateViewWeb(),
      binding: WebFleamarketUpdateBinding(),
    ),
    GetPage(
      name: fleamarketAlert,
      page: () => const FleamarketAlertViewWeb(),
      binding: WebFleamarketAlertBinding(),
    ),
    GetPage(
      name: friend,
      page: () => const FriendsHubViewWeb(),
      binding: WebFriendBinding(),
    ),
    GetPage(
      name: friendSettings,
      page: () => const FriendSettingsViewWeb(),
      binding: WebFriendBinding(),
    ),
    GetPage(
      name: friendRequests,
      page: () => const FriendRequestsViewWeb(),
      binding: WebFriendBinding(),
    ),
    GetPage(
      name: friendBlockList,
      page: () => const FriendBlockListViewWeb(),
      binding: WebFriendBinding(),
    ),
    GetPage(
      name: friendLocationShare,
      page: () => const FriendLocationShareViewWeb(),
      binding: WebFriendBinding(),
    ),
    GetPage(
      name: seasonPass,
      page: () => const SeasonPassHomeViewWeb(),
      binding: WebSeasonPassBinding(),
    ),
    GetPage(
      name: phoenixAwards,
      page: () => const PhoenixAwardsViewWeb(),
      binding: WebSeasonAwardsBinding(),
    ),
    GetPage(
      name: seasonPassDemo,
      page: () => const DataLabDemoViewWeb(),
      binding: WebSeasonPassBinding(),
    ),
    GetPage(
      name: seasonPassSuccess,
      page: () => const SeasonPassSuccessViewWeb(),
      binding: WebSeasonPassBinding(),
    ),
    GetPage(
      name: seasonPassFail,
      page: () => const SeasonPassFailViewWeb(),
      binding: WebSeasonPassBinding(),
    ),
    GetPage(name: rideList, page: () => const RideListViewWeb()),
    GetPage(name: rideDetail, page: () => const RideDetailViewWeb()),
    GetPage(name: rideRoute, page: () => const DataLabRouteFullViewWeb()),
    GetPage(name: rideMulti, page: () => const DataLabMultiRouteFullViewWeb()),
    GetPage(
      name: liveMap,
      page: () => const LiveMapViewWeb(),
      binding: WebLiveMapBinding(),
    ),
    GetPage(
      name: event,
      page: () => const EventHomeViewWeb(),
      binding: WebEventBinding(),
    ),
    GetPage(
      name: community,
      page: () => const CommunityHomeViewWeb(),
      binding: WebCommunityListBinding(),
    ),
    GetPage(
      name: liveTalk,
      page: () => const LiveTalkHomeViewWeb(),
      binding: WebLiveTalkBinding(),
    ),
    GetPage(
      name: liveTalkDetail,
      page: () => const LiveTalkDetailViewWeb(),
      binding: WebLiveTalkBinding(),
    ),
    // 예전 경로로 저장된 링크도 같은 화면을 띄운다.
    GetPage(
      name: liveTalkComments,
      page: () => const LiveTalkDetailViewWeb(),
      binding: WebLiveTalkBinding(),
    ),
    GetPage(
      name: communityUpload,
      page: () => const CommunityUploadViewWeb(),
      binding: WebCommunityUploadBinding(),
    ),
    GetPage(
      name: communityUpdate,
      page: () => const CommunityUploadViewWeb(isEdit: true),
      binding: WebCommunityUploadBinding(),
    ),
    GetPage(
      name: communityDetail,
      page: () => const CommunityDetailViewWeb(),
      binding: WebCommunityDetailBinding(),
    ),
    GetPage(
      name: ranking,
      page: () => const RankingHomeViewWeb(),
      binding: WebRankingListBinding(),
    ),
    GetPage(
      name: rankingArchive,
      page: () => const RankingArchiveViewWeb(),
      binding: WebRankingArchiveBinding(),
    ),
    GetPage(
      name: liveCrew,
      page: () => const LiveCrewHomeViewWeb(),
      binding: WebLiveCrewBinding(),
    ),
    GetPage(
      name: crewHome,
      page: () => const CrewHomeViewWeb(),
      binding: WebCrewHomeBinding(),
    ),
    GetPage(
      name: crewMembers,
      page: () => const CrewMembersViewWeb(),
      binding: WebCrewHomeBinding(),
    ),
    GetPage(
      name: crewTalks,
      page: () => const CrewTalksViewWeb(),
      binding: WebCrewHomeBinding(),
    ),
    GetPage(
      name: crewCreate,
      page: () => const CrewCreateViewWeb(),
      binding: WebCrewCreateBinding(),
    ),
    GetPage(
      name: crewJoin,
      page: () => const CrewJoinViewWeb(),
      binding: WebCrewJoinBinding(),
    ),
    GetPage(
      name: crewMyApplications,
      page: () => const CrewMyApplicationsViewWeb(),
      // 가입하기 VM(CrewJoinViewModelWeb)에 내 신청 목록·취소가 들어 있어 그대로 쓴다.
      binding: WebCrewJoinBinding(),
    ),
    GetPage(
      name: crewSetting,
      page: () => const CrewSettingViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: crewSettingDesc,
      page: () => const CrewSettingDescViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: crewSettingNotice,
      page: () => const CrewSettingNoticeViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: crewSettingImage,
      page: () => const CrewSettingImageViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: ridingCards,
      page: () => const RidingCardsViewWeb(),
      binding: WebRidingCardsBinding(),
    ),
    GetPage(
      name: slopeCraft,
      page: () => const SlopeCraftViewWeb(),
      binding: WebSlopeCraftBinding(),
    ),
    GetPage(
      name: shop,
      page: () => const ShopViewWeb(),
      binding: WebShopBinding(),
    ),
    GetPage(
      name: userProfile,
      page: () => const ProfileDetailViewWeb(),
      binding: WebProfileBinding(),
      // 프로필은 전부 같은 `/profile` 라우트(유저는 `?id=`만 다름)라, 기본
      // preventDuplicates(true)면 프로필→다른 프로필 이동이 "같은 라우트"로 막혀
      // 스택이 안 쌓이고 화면도 안 바뀐다. false로 둬야 타인→타인 프로필도 push돼
      // 스택이 쌓이고 뒤로가기로 직전 화면까지 되돌아갈 수 있다.
      preventDuplicates: false,
    ),
    GetPage(
      name: profileEdit,
      page: () => const ProfileEditViewWeb(),
      binding: WebProfileEditBinding(),
    ),
    GetPage(
      name: crewRecordRoom,
      page: () => const CrewRecordRoomViewWeb(),
      binding: WebCrewRecordBinding(),
    ),
    GetPage(
      name: crewDailyRecord,
      page: () => const CrewDailyRecordViewWeb(),
      binding: WebCrewRecordBinding(),
    ),
    GetPage(
      name: crewSeasonRanking,
      page: () => const CrewSeasonRankingViewWeb(),
      binding: WebCrewRecordBinding(),
    ),
    GetPage(
      name: crewApplications,
      page: () => const CrewApplicationsViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: crewMemberAdmin,
      page: () => const CrewMemberAdminViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    GetPage(
      name: crewPermissions,
      page: () => const CrewPermissionsViewWeb(),
      binding: WebCrewSettingBinding(),
    ),
    // 눈송이 상점(웹). 홈·일반상점·프리미엄상점·브랜드미션·경품교환목록.
    GetPage(
      name: snowballMarket,
      page: () => const SnowballMarketHomeViewWeb(),
      binding: WebSnowballBinding(),
    ),
    GetPage(
      name: snowballMarketPublic,
      page: () => const SnowballMarketShopViewWeb(isPremium: false),
      binding: WebSnowballBinding(),
    ),
    GetPage(
      name: snowballMarketPremium,
      page: () => const SnowballMarketShopViewWeb(isPremium: true),
      binding: WebSnowballBinding(),
    ),
    GetPage(
      name: snowballMarketBrand,
      page: () => const SnowballMarketBrandViewWeb(),
      binding: WebSnowballBinding(),
    ),
    GetPage(
      name: snowballMarketBuyRecord,
      page: () => SnowballMarketBuyRecordViewWeb(),
      binding: WebSnowballBinding(),
    ),
  ];
}

class _PlaceholderPage extends StatelessWidget {
  final String title;
  const _PlaceholderPage({required this.title});

  @override
  Widget build(BuildContext context) {
    // 이 화면은 WebAppShell(GNB 상단바/사이드바) 안에 렌더링되므로 자체 Scaffold+AppBar를
    // 두면 헤더가 2단으로 쌓인다. 셸이 이미 배경/구조를 잡아주니 콘텐츠만 그린다.
    return Center(
      child: Text(
        '$title\n(웹 뷰 구현 예정)',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18),
      ),
    );
  }
}
