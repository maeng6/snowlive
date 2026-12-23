import 'dart:io';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/data/imgaUrls/Data_url_image.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/mobile/view/banner/v_banner_resortHome.dart';
import 'package:com.snowlive/mobile/view/ranking/v_entrance_snowballmarket_brandonly_home.dart';
import 'package:com.snowlive/mobile/view/ranking/v_entrance_snowballmarket_home.dart';
import 'package:com.snowlive/mobile/view/resortHome/v_chat_resortHome.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/mobile/view/resortStatus/w_resortStatus_sheet_mobile.dart';
import 'package:com.snowlive/mobile/view/v_webPage.dart';
import 'package:com.snowlive/mobile/view/ranking/v_entrance_themestore_resortHome.dart';
import 'package:com.snowlive/mobile/view/resortHome/v_snowliveBrandVideo.dart';
import 'package:com.snowlive/mobile/view/v_entrance_forestPark.dart';
import 'package:com.snowlive/core/viewmodel/crew/vm_crewDetail.dart';
import 'package:com.snowlive/core/viewmodel/crew/vm_crewMemberList.dart';
import 'package:com.snowlive/mobile/viewmodel/forestPark/vm_forestPark.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendDetail.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendList.dart';
import 'package:com.snowlive/core/viewmodel/ranking/vm_rankingList_recordRoom.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_alarmCenter.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_openChatAlarm.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_liveOnAlarm.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:com.snowlive/core/viewmodel/community/vm_communityAlarm.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_eventAlarm.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_setGenderAndCategory.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/util/datalab_entry.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:com.snowlive/mobile/widget/w_liveOn_animatedGradient.dart';
import 'package:com.snowlive/mobile/widget/w_selectResort.dart';
import 'package:com.snowlive/mobile/widget/w_liveOffSummaryDialog.dart';
import 'package:com.snowlive/core/model/m_liveOffSummary.dart';
import 'package:com.snowlive/core/viewmodel/ranking/vm_ridingCard.dart';
import 'package:com.snowlive/core/model/m_dailyRidingCard.dart';
import 'package:extended_image/extended_image.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:com.snowlive/mobile/view/location/v_liveMapPage.dart'
    show LiveMapPanel;
import 'package:com.snowlive/core/api/api_seasonPass.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:lottie/lottie.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../v_slmkScreen.dart';

class ResortHomeView extends StatefulWidget {
  @override
  State<ResortHomeView> createState() => _ResortHomeViewState();
}

class _ResortHomeViewState extends State<ResortHomeView>
    with
        AutomaticKeepAliveClientMixin,
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver {
  bool get wantKeepAlive => true;
  int? selectedIndex;
  bool _isShowingRecordCardDialog = false;

  late AnimationController _controller;
  late Animation<Color?> _colorAnimation1;
  late Animation<Color?> _colorAnimation2;
  late Animation<Color?> _colorAnimation3;
  late Animation<Color?> _colorAnimation4;

  // ── 라이딩 기록 설정 · 데이터랩 진입점 ────────────────────────────────
  //
  // 두 칸을 반반으로 나눈다. 데이터랩은 서버 토글(show_paid)로 가려지는데,
  // 그때 왼쪽만 반쪽으로 남으면 옆이 휑하다 → **혼자일 땐 전체폭**으로 편다.

  /// 카드 높이 — 둘이 나란히 서므로 한 값으로 묶는다.
  static const double _kEntryCardH = 160;
  static const double _kEntryGap = 12;

  /// 카드 아래 여백과 버튼 높이 — 그림이 **버튼 윗선**까지만 내려오게
  /// 하려면 둘을 알아야 해서 못 박아 둔다.
  static const double _kEntryPadBottom = 16;
  static const double _kEntryCtaH = 36;

  /// 카드 좌우 여백과, 버튼만 그보다 좁게 쓰는 여백.
  /// 버튼은 면이라 글자와 같은 선에 두면 안쪽으로 들어가 보인다.
  static const double _kEntryPadH = 16;
  static const double _kEntryCtaPadH = 14;

  /// 데이터랩이 꺼져 혼자 나올 때의 전체폭 배너 — 아래 '나의 라이딩 기록
  /// 카드'·'슬로프크래프트'와 같은 줄에 서므로 그쪽 치수를 따른다.
  static const double _kWideEntryCardH = 148;

  /// 그림이 설 수 있는 높이 = 카드 높이 − (아래 여백 + 버튼).
  static const double _kEntryImageBandH =
      _kEntryCardH - _kEntryPadBottom - _kEntryCtaH;

  Widget _rideSetupAndDataLab() => FutureBuilder<bool>(
    future: _dataLabVisible,
    builder: (context, snap) {
      // 판정 전에는 왼쪽만 전체폭으로 — 깜빡이며 반반으로 줄어드는 것보다 낫다.
      if (snap.data != true) return _rideSetupCard(half: false);
      // stretch를 주면 높이가 안 정해진 자리에서 자식에게 무한 높이가 간다.
      // 카드가 이미 _kEntryCardH를 갖고 있어 늘릴 필요도 없다.
      return Row(
        children: [
          Expanded(child: _rideSetupCard(half: true)),
          const SizedBox(width: _kEntryGap),
          Expanded(child: _dataLabCard()),
        ],
      );
    },
  );

  /// 라이딩 기록 설정 가이드 — 항상 보인다.
  /// [half]면 옆에 데이터랩이 붙어 폭이 절반이다.
  Widget _rideSetupCard({required bool half}) => half
      ? _entryCardHalf(
          bg: const Color(0xFFF5F2F7),
          title: '라이딩 기록\n설정 가이드',
          titleColor: SDSColor.gray900,
          // 반쪽 카드용 세로 크롭(사람 제외) — 가로형 원본은 제목을 덮는다.
          image: 'assets/imgs/imgs/img_resortHome_rideSetup_entry.png',
          cta: '설정하러 가기',
          // 자리는 오른쪽 데이터랩 배지와 같게. 트로피는 둘레 투명 여백이
          // 거의 없어 같은 0.88이면 배지보다 커 보인다 → 조금 줄인다.
          imageScale: 0.54,
          imageRight: 10,
          imageBottomGap: 16,
          onTap: () => Get.toNamed(AppRoutes.rankingGuideMain),
        )
      : _rideSetupCardWide();

  /// 데이터랩 — 서버 토글(show_paid)로 켜진 사람에게만. 화면 자체는 웹이라
  /// 인앱 웹뷰로 연다([openDataLabWeb]).
  ///
  /// 배경 이미지·노출은 앞으로 서버에서 갈아끼운다 — 지금은 자리만 잡아 둔다.
  Widget _dataLabCard() => _entryCardHalf(
    bg: const Color(0xFF1D1E1F),
    // 가운데가 살짝 더 밝게 — 단색이면 평평해서, 배지가 떠 보이지 않는다.
    // 차이를 아주 좁게(#242628 ↔ #171819) 둬야 띠가 안 진다.
    bgGradient: const RadialGradient(
      center: Alignment.center,
      radius: 0.95,
      colors: [Color(0xFF242628), Color(0xFF171819)],
    ),
    title: '내 라이딩\n데이터 분석',
    titleColor: SDSColor.snowliveWhite,
    image: 'assets/imgs/datalab/snowlive_pro_badge.webp',
    // 어드민에서 갈아끼운 배지가 있으면 그걸, 없으면 위 번들 에셋을 쓴다.
    imageUrl: _dataLabBadgeUrl,
    cta: '라이브로그 보기',
    dark: true,
    imageScale: 0.88,
    // 둘레 투명 여백이 커서 좁은 화면에선 가장자리로 밀어 잘라낸다.
    // 에셋 둘레 투명 여백이 19.7%(실측)라, 양수면 그만큼 안쪽으로 들어온다.
    imageRightNarrow: 4,
    onTap: openDataLabWeb,
  );

  /// 반쪽 카드 — [제목 / 그림 / 전체폭 버튼]을 세로로 쌓는다.
  ///
  /// 그림을 Stack으로 바닥에 깔면 전체폭 버튼에 가려진다 → 제목과 버튼
  /// 사이 남는 높이를 [Expanded]로 주고 그 안에 맞춰 넣는다. 카드 높이를
  /// 바꿔도 그림이 알아서 줄고 늘어난다.
  Widget _entryCardHalf({
    required Color bg,

    /// 서버가 내려주는 그림. 받는 동안·실패하면 [image](내장 에셋)를 쓴다 —
    /// 어드민에서 갈아끼우더라도 빈 칸이 보이면 안 된다.
    String? imageUrl,

    /// 있으면 [bg] 대신 쓴다 — 단색보다 깊이가 생긴다.
    Gradient? bgGradient,
    required String title,
    required Color titleColor,
    required String image,
    required String cta,
    required VoidCallback onTap,
    bool dark = false,

    /// 그림 높이 = 밴드 높이 × 이 값. 1보다 작으면 그만큼 **위가 비어**
    /// 상단 여백이 된다(그림은 버튼 윗선에 바닥을 맞춘다).
    double imageScale = 1.0,

    /// 그림 오른쪽 여백 — 넓은 화면(390) 기준. 그림마다 자체 여백이 달라
    /// 한 값으로는 안 맞는다.
    double imageRight = 0,

    /// 좁은 화면(360)에서의 우측 여백. 그 사이는 선형으로 섞인다.
    /// **음수면 카드 밖으로 밀려 잘린다** — 둘레 투명 여백이 큰 그림을
    /// 가장자리에 붙이고 싶을 때 쓴다.
    double imageRightNarrow = 0,

    /// 버튼 윗선에서 더 띄울 거리. 배지 webp는 둘레에 투명 여백이 있어
    /// 그냥 둬도 떠 보이지만, 트로피 PNG는 밑변이 이미지 끝에 붙어 있어
    /// 버튼에 닿아 보인다 → 그만큼 띄워 둘을 같은 높이로 맞춘다.
    double imageBottomGap = 0,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: _kEntryCardH,
      // 그림이 카드 밖으로 넘치는 만큼 모서리에서 잘라낸다.
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bgGradient == null ? bg : null,
        gradient: bgGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      // 카드 폭은 **여기서** 받는다. Positioned에 right만 주면 자식이 받는
      // 폭 제약이 무한대라(RenderStack은 left+right가 둘 다 있을 때만 폭을
      // 못 박는다), 그 안에서 LayoutBuilder를 써도 카드 폭을 못 읽는다.
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            // 그림은 **버튼 윗선**을 바닥 삼아 위로 꽉 채운다. 카드 바닥까지
            // 내리면 버튼에 가리고, 남는 높이에만 맞추면 너무 작아진다.
            Positioned(
              bottom: _kEntryPadBottom + _kEntryCtaH + imageBottomGap,
              right: 0,
              child: _entryImage(
                cardW: box.maxWidth,
                asset: image,
                url: imageUrl,
                scale: imageScale,
                rightWide: imageRight,
                rightNarrow: imageRightNarrow,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: _kEntryPadBottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: _kEntryPadH,
                    ),
                    child: Text(
                      title,
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 15,
                        height: 1.35,
                        color: titleColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: _kEntryCtaPadH,
                    ),
                    child: _entryCta(cta, dark: dark, full: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// 데이터랩이 꺼졌을 때의 전체폭 배너 — 예전 '친구들과 즐기는 신나는 랭킹'
  /// 그대로다(그림이 오른쪽에 크게 들어가는 가로형 구성).
  Widget _rideSetupCardWide() => GestureDetector(
    onTap: () => Get.toNamed(AppRoutes.rankingGuideMain),
    child: Container(
      // 폭을 못 박는다 — 안 그러면 카드가 **버튼 폭**에 딸려 줄어든다
      // (Container는 자식에 맞춰 줄어든다).
      width: double.infinity,
      height: _kWideEntryCardH,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F2F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            // 아래 카드들보다 그림이 가로로 길어 130으로는 작아 보인다.
            right: 12,
            child: Center(
              child: Image.asset(
                'assets/imgs/imgs/img_resortHome_ranking_1.png',
                fit: BoxFit.cover,
                width: 152,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 16),
            child: Column(
              // 버튼이 좌우 끝까지 가야 하므로 stretch.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 24, right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '친구들과 즐기는 신나는 랭킹',
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 16,
                          color: SDSColor.gray900,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '친구들의 라이브 상태도 확인하고\n다른 유저들과 경쟁해보세요!',
                          style: SDSTextStyle.regular.copyWith(
                            fontSize: 13,
                            color: SDSColor.gray600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // 글자는 24, 버튼만 22 — 반쪽 카드와 같은 규칙.
                // 폭은 **글자만큼**(아래 슬로프크래프트 카드와 동일) —
                // Align이 없으면 바깥 stretch에 끌려 전체폭이 된다.
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _entryCta('필수 설정하러 가기'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// 그림 왼쪽에 **비워 둬야 하는 폭**(카드 왼쪽 끝 기준).
  ///
  /// 제목은 글자라 화면이 좁아져도 폭이 안 줄어드는데, 그림을 고정 크기로
  /// 두면 카드가 좁아진 만큼 그대로 제목 쪽으로 밀려들어 간다.
  ///
  /// 제목 글상자는 실측 **68.3**(15pt bold, '데이터 분석'·'설정 가이드')이라
  /// 오른쪽 끝이 `16 + 68.3 = 84.3`이다. 넓은 화면에서는 둘레 투명 여백이
  /// 조금 겹치는 걸 가려 주지만, 좁아지면 글자에 닿는다 →
  /// **넓을 땐 [_kEntryReserveWide], 좁을 땐 [_kEntryReserveNarrow]**(제목 끝
  /// 84.3 + 간격 8)로 벌려 아예 안 닿게 한다.
  static const double _kEntryReserveWide = 78;
  /// 좁은 화면 값. 제목 끝(84.3)보다 **작게** 잡는다 — 그림 박스는 둘레에
  /// 투명 여백(배지 19.7% 실측)을 품고 있어서, 박스가 조금 들어와도 실제
  /// 그림은 제목에서 떨어져 있다. 여기서 더 키우면 그림이 과하게 작아진다.
  static const double _kEntryReserveNarrow = 80;

  /// 그림 치수를 재는 기준 카드 폭.
  /// [_kEntryRefCardW]는 화면 390(지금 모습이 확정된 폭),
  /// [_kEntryNarrowCardW]는 화면 375(아이폰 SE). 375 **이하**는 전부 좁은
  /// 쪽 값이 그대로 걸린다 — 360(안드로이드)도 여기 포함된다.
  static const double _kEntryRefCardW = 173;
  static const double _kEntryNarrowCardW = 166;

  /// 좁은 화면에서 그림을 더 줄이는 배율. 제목과의 간격을 벌리는 쪽이
  /// 여백만 만지는 것보다 확실하다.
  static const double _kEntryNarrowScale = 0.96;

  /// 서버 그림이 밴드를 꽉 채웠을 때의 폭 상한(정사각 기준 = 배지와 동일).
  /// 가로로 긴 그림이 들어와도 이 이상은 안 퍼진다.
  static const double _kEntryNetImageMaxW = _kEntryImageBandH * 0.88; // 95

  Widget _entryImage({
    required double cardW,
    required String asset,
    required String? url,
    required double scale,
    required double rightWide,
    required double rightNarrow,
  }) {
    // 좁아지면 **오른쪽 여백부터** 줄인다 — 그림을 깎는 것보다 덜 티 난다.
    // 390에서 rightWide, 375 이하에서 rightNarrow, 그 사이는 선형.
    final t =
        ((cardW - _kEntryNarrowCardW) / (_kEntryRefCardW - _kEntryNarrowCardW))
            .clamp(0.0, 1.0);
    final right = rightNarrow + (rightWide - rightNarrow) * t;
    // 좁을수록 그림 자체도 줄인다(t=0에서 _kEntryNarrowScale배).
    final s = scale * (_kEntryNarrowScale + (1 - _kEntryNarrowScale) * t);
    // 남는 폭에서 제목 자리를 뺀 만큼만 그림에 준다.
    final reserve =
        _kEntryReserveNarrow + (_kEntryReserveWide - _kEntryReserveNarrow) * t;
    final maxW = (cardW - right - reserve).clamp(24.0, 1000.0);

    // Padding은 음수를 못 받는다(단언문). 카드 밖으로 밀어 잘리게 하려면
    // Transform이어야 한다 — 카드가 clipBehavior로 잘라 준다.
    Widget fit(Widget child, double maxH) => Transform.translate(
      offset: Offset(-right, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH, maxWidth: maxW),
        child: child,
      ),
    );

    Widget fallback() =>
        fit(Image.asset(asset, fit: BoxFit.contain), _kEntryImageBandH * s);
    if (url == null || url.isEmpty) return fallback();

    return fit(
      ExtendedImage.network(
        url,
        cache: true,
        fit: BoxFit.contain,
        // 받는 동안·실패해도 비워 두지 않는다 — 다 받으면 조용히 교체된다.
        loadStateChanged: (state) =>
            state.extendedImageLoadState == LoadState.completed
            ? null
            : fallback(),
      ),
      _kEntryImageBandH * s,
    );
  }

  /// 두 카드가 같이 쓰는 알약 버튼.
  /// [dark]면 어두운 카드 위 배색, [full]이면 카드 좌우 여백까지 꽉 채운다.
  Widget _entryCta(String label, {bool dark = false, bool full = false}) =>
      Container(
        height: _kEntryCtaH,
        // alignment를 주면 Container가 폭을 **가능한 만큼 늘린다** — 글자
        // 폭만큼이어야 하는 전체폭 배너의 버튼까지 같이 늘어난다.
        // 꺾쇠는 글리프 왼쪽에 자체 여백이 있어, 좌우를 같이 두면 글자보다
        // 안쪽으로 들어가 보인다 → 오른쪽만 4 줄여 끝까지 민다.
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(
          color: dark ? SDSColor.gray800 : SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: dark ? SDSColor.gray700 : SDSColor.gray200,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
          // 전체폭일 땐 글자는 왼쪽 끝, 화살표는 오른쪽 끝으로 민다.
          mainAxisAlignment: full
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(right: full ? 0 : 6),
              child: Text(
                label,
                style: SDSTextStyle.extraBold.copyWith(
                  color: dark ? SDSColor.snowliveWhite : SDSColor.snowliveBlack,
                  fontSize: 13,
                ),
              ),
            ),
            Image.asset(
              // 네 카드가 같은 꺾쇠를 쓴다.
              'assets/imgs/icons/icon_arrow_g.png',
              fit: BoxFit.cover,
              width: 18,
              height: 18,
            ),
          ],
        ),
      );

  //TODO: Dependency Injection**************************************************
  ResortHomeViewModel _resortHomeViewModel = Get.find<ResortHomeViewModel>();
  UserViewModel _userViewModel = Get.find<UserViewModel>();

  /// 데이터랩(라이브로그) 진입점 노출 여부. 빌드마다 서버에 다시 묻지 않게 한 번만
  /// 만들되, **홈 새로고침** 때 다시 물어 재조회한다(프로모션 코드 적용 직후 바로
  /// 진입점이 뜨게 — is_paid가 서버에서 참이 되면 당겨서 받는다). late(non-final).
  late Future<bool> _dataLabVisible = dataLabVisible(
    _userViewModel.user.user_id,
  );

  /// 홈 새로고침 시 데이터랩 진입점 노출 여부를 서버에 다시 물어 FutureBuilder를
  /// 재실행한다(프로모션 코드 결제 → 새로고침 → 바로 진입점).
  void _refreshDataLabVisible() {
    if (!mounted) return;
    setState(() {
      _dataLabVisible = dataLabVisible(_userViewModel.user.user_id);
    });
  }
  // 실시간위치 탭 노출 여부(어드민 출시 토글 OR 테스트대상). 친구 시트 열 때 갱신.
  bool _showPaidLive = false;

  /// 어드민이 교체·업로드한 데이터랩 배지 URL(Firestore datalab/config.badge_url).
  /// 없으면 번들 에셋([_dataLabCard]의 image)으로 폴백한다. 웹 데이터랩과 같은 출처.
  String? _dataLabBadgeUrl;
  FriendDetailViewModel _friendDetailViewModel =
      Get.find<FriendDetailViewModel>();
  FriendListViewModel _friendListViewModel = Get.find<FriendListViewModel>();
  GenderCategoryViewModel _genderCategoryViewModel =
      Get.find<GenderCategoryViewModel>();
  AlarmCenterViewModel _alarmCenterViewModel = Get.find<AlarmCenterViewModel>();
  CrewMemberListViewModel _crewMemberListViewModel =
      Get.find<CrewMemberListViewModel>();
  CrewDetailViewModel _crewDetailViewModel = Get.find<CrewDetailViewModel>();
  OpenChatAlarmViewModel _openChatAlarmViewModel =
      Get.find<OpenChatAlarmViewModel>();
  LiveOnAlarmViewModel _liveOnAlarmViewModel = Get.find<LiveOnAlarmViewModel>();
  EventAlarmViewModel _eventAlarmViewModel = Get.find<EventAlarmViewModel>();
  CommunityAlarmViewModel _communityAlarmViewModel =
      Get.find<CommunityAlarmViewModel>();
  RidingCardViewModel _ridingCardViewModel = Get.find<RidingCardViewModel>();

  //TODO: Dependency Injection**************************************************

  /// 실시간위치 탭 노출 여부 조회.
  /// ⚠️ 아직 개발 중인 기능이라 '출시 토글(paid_features_live)'과 분리해 **테스트 대상에게만** 노출한다.
  /// (show_live_map = 테스트대상 전용 신호). 비테스트 유저는 기존 '라이브중인 친구' 바텀시트 그대로.
  Future<void> _fetchPaidLiveVisible() async {
    final uid = _userViewModel.user.user_id;
    if (uid is! int) {
      _showPaidLive = false;
      return;
    }
    try {
      final res = await SeasonPassAPI().fetchVisibility(userId: uid);
      _showPaidLive =
          res.success && res.data is Map && res.data['show_live_map'] == true;
    } catch (_) {
      _showPaidLive = false;
    }
  }

  /// 데이터랩 진입점 배지 — 어드민이 Firestore에 올린 URL을 한 번 읽어 쓴다.
  /// 없거나 실패하면 번들 에셋 폴백이라 빈 칸이 생기지 않는다.
  Future<void> _loadDataLabBadge() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('datalab')
          .doc('config')
          .get();
      final u = snap.data()?['badge_url'];
      if (u is String && u.isNotEmpty && mounted) {
        setState(() => _dataLabBadgeUrl = u);
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _loadDataLabBadge();

    print('내 유저아이디 : ${_userViewModel.user.user_id}');

    // 유저 ID가 있을 때만 알람 스트림 구독 시작하기
    final userId = _userViewModel.user.user_id;
    if (userId != null) {
      // 오픈채팅 알람 스트림 구독 시작
      _openChatAlarmViewModel.startListening(userId);

      // 라이브온 알람 스트림 구독 시작 (친구 라이브온 알림)
      _liveOnAlarmViewModel.startListening(userId);

      // 이벤트 알람 스트림 구독 시작
      _eventAlarmViewModel.startListening(userId);

      // 커뮤니티 알람 스트림 구독 시작
      _communityAlarmViewModel.startListening(userId);
    }

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _colorAnimation1 = ColorTween(
      begin: SDSColor.snowliveBlue,
      end: SDSColor.blue100,
    ).animate(_controller);

    _colorAnimation2 = ColorTween(
      begin: Color(0xFF0066FF),
      end: SDSColor.snowliveBlue,
    ).animate(_controller);

    _colorAnimation3 = ColorTween(
      begin: Color(0xFFEA3A2F),
      end: Color(0xFFEA3A2F),
    ).animate(_controller);

    _colorAnimation4 = ColorTween(
      begin: Color(0xFFEA3A2F),
      end: Color(0xFFEA3A2F),
    ).animate(_controller);

    // 성별과 종목 선택 팝업을 뷰모델을 통해 호출
    if (_userViewModel.user.sex == null ||
        _userViewModel.user.skiorboard == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _genderCategoryViewModel.showGenderAndCategoryPopup();
      });
    }

    // ✅ 앱 재시작 시 liveOn 복구 (비정상 종료 후 재시작 대응)
    // 서버에서 within_boundary가 true인데 위치 추적이 비활성화된 경우 복구
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final restoreUserId = _userViewModel.user.user_id;
      if (restoreUserId != null &&
          _userViewModel.user.within_boundary == true &&
          !_resortHomeViewModel.isPositionStreamActive) {
        print('🔄 [initState] liveOn 복구 필요 감지 - wb: true, stream: inactive');
        await _resortHomeViewModel.restoreLiveOn(restoreUserId);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused) {
      // 백그라운드 전환 시 알람 스트림 중지(메모리/네트워크 절감 — 백그라운드 jetsam 완화).
      // 커뮤니티 알람은 community/community 문서의 viewer 배열(읽은 유저가 누적돼 시즌 내내
      // 커짐)을 스냅샷마다 내려받아 들고 있어, 백그라운드에서 특히 메모리를 먹는다. 반드시 끈다.
      _openChatAlarmViewModel.stopListening();
      _eventAlarmViewModel.stopListening();
      _communityAlarmViewModel.stopListening();
      print('⏸️ 백그라운드 전환: 알람 스트림 중지');
    } else if (state == AppLifecycleState.resumed) {
      // 포어그라운드 복귀 시 알람 스트림 재시작(뱃지는 복귀 시 재동기화됨)
      _openChatAlarmViewModel.resumeListening();
      _eventAlarmViewModel.resumeListening();
      _communityAlarmViewModel.resumeListening();
      print('▶️ 포어그라운드 복귀: 알람 스트림 재시작');

      // 🛡️ iOS 이미지 캐시 복구: 백그라운드에서 메모리 해제된 이미지 다시 로드
      if (Platform.isIOS && mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size _size = MediaQuery.of(context).size;
    final double _statusBarSize = MediaQuery.of(context).padding.top;
    super.build(context);

    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    ); // 상단 StatusBar 생성
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.white, // Color for Android
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: (Platform.isAndroid)
            ? Brightness.light
            : Brightness.dark, //ios:dark, android:light
      ),
    );

    return WillPopScope(
      onWillPop: () {
        return Future(() => false);
      },
      child: Obx(
        () => Scaffold(
          floatingActionButton:
              (_friendDetailViewModel.isDateWithinSeason(DateTime.now()) ==
                  true)
              ? SizedBox(
                  width: _size.width - 32,
                  height: 56,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 1, bottom: 3),
                          child: (_userViewModel.user.within_boundary == true)
                              ? (_resortHomeViewModel.resort_info['fullname'] !=
                                        null)
                                    ? AnimatedBuilder(
                                        animation: _controller,
                                        builder: (context, child) {
                                          return CustomPaint(
                                            painter: GradientBorderPainter(
                                              LinearGradient(
                                                colors: [
                                                  _colorAnimation1.value!,
                                                  _colorAnimation2.value!,
                                                ],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                            ),
                                          );
                                        },
                                      )
                                    : AnimatedBuilder(
                                        animation: _controller,
                                        builder: (context, child) {
                                          return CustomPaint(
                                            painter: GradientBorderPainter(
                                              LinearGradient(
                                                colors: [
                                                  _colorAnimation3.value!,
                                                  _colorAnimation4.value!,
                                                ],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                            ),
                                          );
                                        },
                                      )
                              : AnimatedBuilder(
                                  animation: _controller,
                                  builder: (context, child) {
                                    return CustomPaint(
                                      painter: GradientBorderPainter(
                                        LinearGradient(
                                          colors: [
                                            _colorAnimation1.value!,
                                            _colorAnimation2.value!,
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.only(
                          top: 3,
                          bottom: 5,
                          right: 2,
                          left: 2,
                        ),
                        width: _size.width - 32,
                        decoration: BoxDecoration(
                          boxShadow: [
                            (_userViewModel.user.within_boundary == true)
                                ? BoxShadow(
                                    color: SDSColor.snowliveBlack.withOpacity(
                                      0.2,
                                    ),
                                    spreadRadius: 4,
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  )
                                : BoxShadow(
                                    color: SDSColor.snowliveBlack.withOpacity(
                                      0.2,
                                    ),
                                    spreadRadius: 4,
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                          ],
                        ),
                        child: Obx(
                          () => ClipRRect(
                            borderRadius: BorderRadius.circular(50),
                            child: FloatingActionButton.extended(
                              onPressed: () async {
                                if (_userViewModel.user.within_boundary ==
                                        true &&
                                    _resortHomeViewModel
                                            .resort_info['fullname'] !=
                                        null) {
                                  HapticFeedback.lightImpact();
                                  Get.dialog(
                                    WillPopScope(
                                      onWillPop: () async => false,
                                      child: AlertDialog(
                                        backgroundColor: SDSColor.snowliveWhite,
                                        contentPadding: EdgeInsets.only(
                                          bottom: 0,
                                          left: 28,
                                          right: 28,
                                          top: 30,
                                        ),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        buttonPadding: EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 0,
                                        ),
                                        content: Container(
                                          width: 288,
                                          height: 190,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Image.asset(
                                                'assets/imgs/imgs/img_get_point_1.png',
                                                scale: 4,
                                                width: 100,
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 20,
                                                  bottom: 6,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      '오늘 ',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 18,
                                                            height: 1.4,
                                                            color: SDSColor
                                                                .gray900,
                                                          ),
                                                    ),
                                                    Text(
                                                      '${_resortHomeViewModel.resortHomeModel.todayTotalScore.round()}',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 18,
                                                            height: 1.4,
                                                            color: SDSColor
                                                                .snowliveBlue,
                                                          ),
                                                    ),
                                                    Text(
                                                      '점을 획득했어요!',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 18,
                                                            height: 1.4,
                                                            color: SDSColor
                                                                .gray900,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                '라이브를 종료하시려면 하단에 라이브온 종료 버튼을 눌러주세요.',
                                                style: SDSTextStyle.regular
                                                    .copyWith(
                                                      fontSize: 14,
                                                      height: 1.4,
                                                      color: SDSColor.gray600,
                                                    ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ],
                                          ),
                                        ),
                                        actions: [
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 16,
                                            ),
                                            child: Column(
                                              children: [
                                                Container(
                                                  width: _size.width,
                                                  height: 48,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                    color:
                                                        SDSColor.snowliveBlue,
                                                  ),
                                                  child: TextButton(
                                                    onPressed: () {
                                                      Get.back();
                                                    },
                                                    child: Text(
                                                      '계속 타기',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 16,
                                                            color: SDSColor
                                                                .snowliveWhite,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 8.0,
                                                      ),
                                                  child: Container(
                                                    width: _size.width,
                                                    height: 48,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            5,
                                                          ),
                                                      color: SDSColor
                                                          .snowliveWhite,
                                                    ),
                                                    child: TextButton(
                                                      onPressed: () async {
                                                        CustomFullScreenDialog.showDialog();
                                                        await _resortHomeViewModel
                                                            .liveOff(
                                                              {
                                                                "user_id":
                                                                    _userViewModel
                                                                        .user
                                                                        .user_id,
                                                              },
                                                              _userViewModel
                                                                  .user
                                                                  .user_id,
                                                              manualByUser:
                                                                  true,
                                                            );
                                                        CustomFullScreenDialog.cancelDialog();
                                                        Get.back();
                                                        await _userViewModel
                                                            .updateUserModel_api(
                                                              _userViewModel
                                                                  .user
                                                                  .user_id,
                                                            );
                                                        print('라이브 OFF');
                                                      },
                                                      child: Text(
                                                        '라이브온 종료',
                                                        style: SDSTextStyle.bold
                                                            .copyWith(
                                                              fontSize: 16,
                                                              color: SDSColor
                                                                  .gray900,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    barrierDismissible: false,
                                  );
                                } else if (_userViewModel
                                            .user
                                            .within_boundary ==
                                        true &&
                                    _resortHomeViewModel
                                            .resort_info['fullname'] ==
                                        null) {
                                  HapticFeedback.lightImpact();
                                  Get.dialog(
                                    WillPopScope(
                                      onWillPop: () async => false,
                                      child: AlertDialog(
                                        backgroundColor: SDSColor.snowliveWhite,
                                        contentPadding: EdgeInsets.only(
                                          bottom: 0,
                                          left: 28,
                                          right: 28,
                                          top: 30,
                                        ),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        buttonPadding: EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 0,
                                        ),
                                        content: Container(
                                          width: 288,
                                          height: 250,
                                          child: Container(
                                            width: 232,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Padding(
                                                  padding: EdgeInsets.only(
                                                    bottom: 16,
                                                  ),
                                                  child: Image.asset(
                                                    'assets/imgs/imgs/img_error_1.png',
                                                    scale: 4,
                                                    width: 140,
                                                  ),
                                                ),
                                                Text(
                                                  '라이브를 재시작 또는 종료해 주세요',
                                                  style: SDSTextStyle.bold
                                                      .copyWith(
                                                        fontSize: 16,
                                                        color: SDSColor.gray900,
                                                      ),
                                                  textAlign: TextAlign.center,
                                                ),
                                                Padding(
                                                  padding: EdgeInsets.only(
                                                    top: 8,
                                                  ),
                                                  child: Text(
                                                    '라이브가 켜져 있는 상태에서 앱이 강제 종료되어서, 위치 서비스가 멈췄어요! 라이브를 다시 시작하거나 종료해 주세요.',
                                                    style: SDSTextStyle.regular
                                                        .copyWith(
                                                          fontSize: 14,
                                                          color:
                                                              SDSColor.gray500,
                                                        ),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        actions: [
                                          Container(
                                            width: _size.width,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              color: SDSColor.snowliveBlue,
                                            ),
                                            child: TextButton(
                                              onPressed: () async {
                                                // 위치 서비스 권한 확인(안드만 실행되게 함)
                                                if (Platform.isAndroid) {
                                                  // 위치 서비스 권한 확인 (안드로이드에서만 실행)
                                                  final status =
                                                      await Permission
                                                          .locationAlways
                                                          .status;
                                                  if (status !=
                                                      PermissionStatus
                                                          .granted) {
                                                    // 위치 서비스 항상 허용이 아닐 경우 팝업 표시
                                                    await _resortHomeViewModel
                                                        .showSettingsPopup(
                                                          title: '권한 필요',
                                                          message:
                                                              '위치 서비스를 항상 허용으로 설정해야 라이브 기능을 사용할 수 있습니다.',
                                                          action: () =>
                                                              openAppSettings(),
                                                        );
                                                    return; // 이후 코드 실행 중단
                                                  }
                                                }
                                                // 배터리 절약 모드(절전 모드) 확인
                                                final isBatterySaverOn =
                                                    await _resortHomeViewModel
                                                        .isBatterySaverOn();
                                                if (isBatterySaverOn) {
                                                  // 배터리 절약 모드가 켜져 있을 경우 팝업 표시
                                                  await _resortHomeViewModel
                                                      .showSettingsPopup(
                                                        title: '배터리 절약 모드 감지',
                                                        message:
                                                            '배터리 절약 모드를 비활성화해야 라이브 기능을 사용할 수 있습니다.',
                                                        action: () async {
                                                          await _resortHomeViewModel
                                                              .navigateToBatterySettings();
                                                        },
                                                      );
                                                  return; // 이후 코드 실행 중단
                                                }

                                                HapticFeedback.lightImpact();
                                                CustomFullScreenDialog.showDialog();
                                                try {
                                                  await _resortHomeViewModel
                                                      .startLiveLocationService(
                                                        user_id: _userViewModel
                                                            .user
                                                            .user_id,
                                                        isRestart: true,
                                                      );
                                                  await _userViewModel
                                                      .updateUserModel_api(
                                                        _userViewModel
                                                            .user
                                                            .user_id,
                                                      );
                                                } finally {
                                                  CustomFullScreenDialog.cancelDialog();
                                                }
                                                Get.back();

                                                if (_userViewModel
                                                        .user
                                                        .within_boundary ==
                                                    false) {
                                                  Get.snackbar(
                                                    '라이브 불가 지역입니다',
                                                    '스키장 내에서만 라이브가 활성화됩니다.',
                                                    margin: EdgeInsets.only(
                                                      right: 20,
                                                      left: 20,
                                                      bottom: 12,
                                                    ),
                                                    snackPosition:
                                                        SnackPosition.TOP,
                                                    backgroundColor: SDSColor
                                                        .snowliveWhite
                                                        .withOpacity(0.2),
                                                    colorText:
                                                        SDSColor.snowliveBlack,
                                                    duration: Duration(
                                                      milliseconds: 3000,
                                                    ),
                                                  );
                                                }
                                              },
                                              child: Text(
                                                '라이브 재시작하기',
                                                style: SDSTextStyle.bold
                                                    .copyWith(
                                                      fontSize: 15,
                                                      color: Color(0xFFFFFFFF),
                                                    ),
                                              ),
                                            ),
                                          ),
                                          Column(
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 8.0,
                                                ),
                                                child: Container(
                                                  width: _size.width,
                                                  height: 48,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                    color:
                                                        SDSColor.snowliveWhite,
                                                  ),
                                                  child: TextButton(
                                                    onPressed: () async {
                                                      CustomFullScreenDialog.showDialog();
                                                      await _resortHomeViewModel
                                                          .liveOff(
                                                            {
                                                              "user_id":
                                                                  _userViewModel
                                                                      .user
                                                                      .user_id,
                                                            },
                                                            _userViewModel
                                                                .user
                                                                .user_id,
                                                            manualByUser: true,
                                                          );
                                                      CustomFullScreenDialog.cancelDialog();
                                                      Get.back();
                                                      await _userViewModel
                                                          .updateUserModel_api(
                                                            _userViewModel
                                                                .user
                                                                .user_id,
                                                          );
                                                      print('라이브 OFF');
                                                    },
                                                    child: Text(
                                                      '라이브 종료',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 16,
                                                            color: SDSColor
                                                                .gray900,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                    barrierDismissible: false,
                                  );
                                } else if (_userViewModel
                                        .user
                                        .within_boundary ==
                                    false) {
                                  HapticFeedback.lightImpact();

                                  // 위치 서비스 권한 확인(안드만 실행되게 함)
                                  if (Platform.isAndroid) {
                                    // 위치 서비스 권한 확인 (안드로이드에서만 실행)
                                    final status =
                                        await Permission.locationAlways.status;
                                    if (status != PermissionStatus.granted) {
                                      // 위치 서비스 항상 허용이 아닐 경우 팝업 표시
                                      await _resortHomeViewModel.showSettingsPopup(
                                        title: '권한 필요',
                                        message:
                                            '위치 서비스를 항상 허용으로 설정해야 라이브 기능을 사용할 수 있습니다.',
                                        action: () => openAppSettings(),
                                      );
                                      return; // 이후 코드 실행 중단
                                    }
                                  }
                                  // 배터리 절약 모드(절전 모드) 확인
                                  final isBatterySaverOn =
                                      await _resortHomeViewModel
                                          .isBatterySaverOn();
                                  if (isBatterySaverOn) {
                                    // 배터리 절약 모드가 켜져 있을 경우 팝업 표시
                                    await _resortHomeViewModel.showSettingsPopup(
                                      title: '배터리 절약 모드 감지',
                                      message:
                                          '배터리 절약 모드를 비활성화해야 라이브 기능을 사용할 수 있습니다.',
                                      action: () async {
                                        await _resortHomeViewModel
                                            .navigateToBatterySettings();
                                      },
                                    );
                                    return; // 이후 코드 실행 중단
                                  }

                                  CustomFullScreenDialog.showDialog();
                                  try {
                                    await _resortHomeViewModel
                                        .startLiveLocationService(
                                          user_id: _userViewModel.user.user_id,
                                        );
                                    await _userViewModel.updateUserModel_api(
                                      _userViewModel.user.user_id,
                                    );
                                    // 🔍 디버그: within_boundary 상태 확인
                                    print(
                                      '🔍 [라이브 버튼] updateUserModel_api 후 within_boundary: ${_userViewModel.user.within_boundary}',
                                    );
                                  } finally {
                                    CustomFullScreenDialog.cancelDialog();
                                  }

                                  if (_userViewModel.user.within_boundary ==
                                      false) {
                                    Get.snackbar(
                                      '라이브 불가 지역입니다',
                                      '스키장 내에서만 라이브가 활성화됩니다.',
                                      margin: EdgeInsets.only(
                                        right: 20,
                                        left: 20,
                                        bottom: 12,
                                      ),
                                      snackPosition: SnackPosition.TOP,
                                      backgroundColor: SDSColor.snowliveWhite
                                          .withOpacity(0.2),
                                      colorText: SDSColor.snowliveBlack,
                                      duration: Duration(milliseconds: 3000),
                                    );
                                  } else {
                                    // 라이브온 성공(스키장 내) → 자동 라이브온 1회 유도.
                                    // (available·enabled·'이미 물어봄' 게이팅은 서비스 내부에서 처리)
                                    if (Get.isRegistered<AutoLiveOnService>()) {
                                      AutoLiveOnService.to
                                          .promptEnableAfterManualLiveOn();
                                    }
                                  }
                                }
                              },
                              elevation: 0,
                              icon:
                                  (_userViewModel.user.within_boundary == true)
                                  ? (_resortHomeViewModel
                                                .resort_info['fullname'] !=
                                            null)
                                        ? Image.asset(
                                            'assets/imgs/icons/icon_live_off.png',
                                            width: 40,
                                          )
                                        : Container()
                                  : Image.asset(
                                      'assets/imgs/icons/icon_live_on.png',
                                      width: 40,
                                    ),
                              label:
                                  (_userViewModel.user.within_boundary == true)
                                  ? Text(
                                      (_resortHomeViewModel
                                                  .resort_info['fullname'] !=
                                              null)
                                          ? '${_resortHomeViewModel.resortHomeModel.todayTotalScore.round()}점 획득'
                                          : '버튼을 눌러 라이브 종료 후 다시 시작해주세요',
                                      style: SDSTextStyle.extraBold.copyWith(
                                        fontSize: 16,
                                        letterSpacing: -0.1,
                                        color:
                                            (_resortHomeViewModel
                                                    .resort_info['fullname'] !=
                                                null)
                                            ? SDSColor.snowliveWhite
                                            : Color(0xFF4C0000),
                                      ),
                                    )
                                  : Text(
                                      '라이브 시작하기',
                                      style: SDSTextStyle.extraBold.copyWith(
                                        fontSize: 16,
                                        letterSpacing: -0.1,
                                        color: SDSColor.snowliveWhite,
                                      ),
                                    ),
                              backgroundColor:
                                  (_userViewModel.user.within_boundary == true)
                                  ? (_resortHomeViewModel
                                                .resort_info['fullname'] !=
                                            null)
                                        ? SDSColor.snowliveBlue
                                        : Color(0xFFFFAAA5)
                                  : SDSColor.gray800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : SizedBox.shrink(),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          backgroundColor: Colors.white,
          extendBodyBehindAppBar: true,
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(44),
            child: AppBar(
              actions: [
                // 오픈채팅 아이콘 + 빨간점 알림
                Obx(
                  () => Stack(
                    children: [
                      IconButton(
                        highlightColor: Colors.transparent,
                        onPressed: () async {
                          // 오픈채팅 열면 읽음 처리
                          _openChatAlarmViewModel.markAsRead();

                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (context) => DraggableScrollableSheet(
                              expand: false,
                              initialChildSize: 0.88,
                              minChildSize: 0.4,
                              maxChildSize: 0.88,
                              builder:
                                  (
                                    BuildContext context,
                                    ScrollController scrollController,
                                  ) {
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: SDSColor.snowliveWhite,
                                        borderRadius: BorderRadius.only(
                                          topRight: Radius.circular(20),
                                          topLeft: Radius.circular(20),
                                        ),
                                      ),
                                      padding: EdgeInsets.only(top: 16),
                                      child: Column(
                                        children: [
                                          Center(
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 20,
                                              ),
                                              child: Container(
                                                height: 4,
                                                width: 36,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  color: SDSColor.gray200,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Center(
                                            child: Column(
                                              children: [
                                                Text(
                                                  '스키장 오픈채팅',
                                                  style: SDSTextStyle.bold
                                                      .copyWith(
                                                        fontSize: 16,
                                                        color: SDSColor.gray900,
                                                      ),
                                                ),
                                                SizedBox(height: 6),
                                                Text(
                                                  '전국 스키장의 스노우라이브 유저들과',
                                                  style: SDSTextStyle.regular
                                                      .copyWith(
                                                        fontSize: 13,
                                                        color: SDSColor.gray500,
                                                      ),
                                                ),
                                                Text(
                                                  '익명으로 실시간 채팅을 즐겨 보세요',
                                                  style: SDSTextStyle.regular
                                                      .copyWith(
                                                        fontSize: 13,
                                                        color: SDSColor.gray500,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          SizedBox(height: 12),
                                          Expanded(child: ChatScreen()),
                                        ],
                                      ), // ChatScreen을 모달 시트로 띄움
                                    );
                                  },
                            ),
                          );
                        },
                        icon: SvgPicture.asset(
                          'assets/imgs/icons/icon_talk_resortHome.svg',
                          width: 28,
                          height: 28,
                        ),
                      ),
                      // N 뱃지 (새 메시지 있을 때만 표시)
                      if (_openChatAlarmViewModel.hasNewMessage.value)
                        Positioned(
                          right: 5,
                          top: 5,
                          child: GestureDetector(
                            onTap: () async {
                              // 오픈채팅 열면 읽음 처리
                              _openChatAlarmViewModel.markAsRead();

                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(20),
                                  ),
                                ),
                                builder: (context) => DraggableScrollableSheet(
                                  expand: false,
                                  initialChildSize: 0.88,
                                  minChildSize: 0.4,
                                  maxChildSize: 0.88,
                                  builder:
                                      (
                                        BuildContext context,
                                        ScrollController scrollController,
                                      ) {
                                        return Container(
                                          decoration: BoxDecoration(
                                            color: SDSColor.snowliveWhite,
                                            borderRadius: BorderRadius.only(
                                              topRight: Radius.circular(20),
                                              topLeft: Radius.circular(20),
                                            ),
                                          ),
                                          padding: EdgeInsets.only(top: 16),
                                          child: Column(
                                            children: [
                                              Center(
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 20,
                                                      ),
                                                  child: Container(
                                                    height: 4,
                                                    width: 36,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                      color: SDSColor.gray200,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Center(
                                                child: Column(
                                                  children: [
                                                    Text(
                                                      '스키장 오픈채팅',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            fontSize: 16,
                                                            color: SDSColor
                                                                .gray900,
                                                          ),
                                                    ),
                                                    SizedBox(height: 10),
                                                    Text(
                                                      '전국 스키장의 스노우라이브 유저들과',
                                                      style: SDSTextStyle
                                                          .regular
                                                          .copyWith(
                                                            fontSize: 14,
                                                            color: SDSColor
                                                                .gray500,
                                                          ),
                                                    ),
                                                    Text(
                                                      '익명으로 실시간 채팅을 즐겨 보세요',
                                                      style: SDSTextStyle
                                                          .regular
                                                          .copyWith(
                                                            fontSize: 14,
                                                            color: SDSColor
                                                                .gray500,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(height: 20),
                                              Expanded(child: ChatScreen()),
                                            ],
                                          ), // ChatScreen을 모달 시트로 띄움
                                        );
                                      },
                                ),
                              );
                            },
                            child: Container(
                              width: 20,
                              height: 20,
                              padding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Color(0xFFD6382B),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'N',
                                style: SDSTextStyle.extraBold.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFFFFFF),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // 친구 목록 아이콘 + 빨간점 알림 (친구 라이브온)
                Obx(
                  () => Stack(
                    children: [
                      IconButton(
                        highlightColor: Colors.transparent,
                        onPressed: () async {
                          CustomFullScreenDialog.showDialog();
                          await _resortHomeViewModel.fetchBestFriendList(
                            user_id: _userViewModel.user.user_id,
                          );
                          await _fetchPaidLiveVisible(); // 실시간위치 탭 노출 여부(출시 토글 OR 테스트대상)
                          CustomFullScreenDialog.cancelDialog();
                          showModalBottomSheet(
                            context: context,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            isScrollControlled: true,
                            builder: (context) {
                              return Obx(
                                () => DraggableScrollableSheet(
                                  initialChildSize:
                                      (_resortHomeViewModel
                                              .bestFriendList
                                              .length >
                                          8)
                                      ? 0.6
                                      : (_resortHomeViewModel
                                                .bestFriendList
                                                .length >
                                            4)
                                      ? 0.56
                                      : 0.4,
                                  minChildSize: 0.4,
                                  maxChildSize: 0.88,
                                  expand: false,
                                  builder: (context, scrollController) {
                                    // 일반(비테스트) 유저: 탭 추가 전 '원래' 바텀시트를 그대로 사용.
                                    if (!_showPaidLive) {
                                      return Stack(
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(16),
                                                topRight: Radius.circular(16),
                                              ),
                                              color: SDSColor.snowliveWhite,
                                            ),
                                            padding: EdgeInsets.only(
                                              right: 16,
                                              left: 16,
                                              top: 12,
                                            ),
                                            child: Obx(
                                              () => Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Center(
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 20,
                                                          ),
                                                      child: Container(
                                                        height: 4,
                                                        width: 36,
                                                        decoration: BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                          color:
                                                              SDSColor.gray200,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Stack(
                                                    children: [
                                                      Container(
                                                        width: _size.width,
                                                        height: 32,
                                                        child: Center(
                                                          child: Text(
                                                            '라이브중인 친구',
                                                            style: SDSTextStyle
                                                                .bold
                                                                .copyWith(
                                                                  fontSize: 16,
                                                                  color: SDSColor
                                                                      .gray900,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                      Positioned(
                                                        right: 0,
                                                        top: 0,
                                                        bottom: 0,
                                                        child: ElevatedButton(
                                                          onPressed: () async {
                                                            await _resortHomeViewModel
                                                                .fetchBestFriendList(
                                                                  user_id:
                                                                      _userViewModel
                                                                          .user
                                                                          .user_id,
                                                                );
                                                          },
                                                          child: Text(
                                                            '새로고침',
                                                            style: SDSTextStyle
                                                                .bold
                                                                .copyWith(
                                                                  fontSize: 13,
                                                                  color: SDSColor
                                                                      .gray900,
                                                                ),
                                                          ),
                                                          style: ElevatedButton.styleFrom(
                                                            padding:
                                                                EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      14,
                                                                  vertical: 3,
                                                                ),
                                                            minimumSize: Size(
                                                              36,
                                                              32,
                                                            ),
                                                            backgroundColor:
                                                                SDSColor
                                                                    .snowliveWhite,
                                                            side: BorderSide(
                                                              color: SDSColor
                                                                  .gray200,
                                                            ),
                                                            splashFactory: NoSplash
                                                                .splashFactory, // 터치 시 효과 제거
                                                            elevation: 0,
                                                            shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    100,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  SizedBox(height: 20),
                                                  (_resortHomeViewModel
                                                              .isLoading_bestFriend ==
                                                          true)
                                                      ? Container(
                                                          child: Column(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .center,
                                                            children: [
                                                              Center(
                                                                child: Container(
                                                                  width: 24,
                                                                  height: 24,
                                                                  child: CircularProgressIndicator(
                                                                    strokeWidth:
                                                                        4,
                                                                    backgroundColor:
                                                                        SDSColor
                                                                            .gray100,
                                                                    color: SDSColor
                                                                        .gray300
                                                                        .withOpacity(
                                                                          0.6,
                                                                        ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        )
                                                      : Expanded(
                                                          child:
                                                              _resortHomeViewModel
                                                                  .bestFriendList
                                                                  .isEmpty
                                                              ? Center(
                                                                  child: Container(
                                                                    height: 180,
                                                                    child: Text(
                                                                      '친구를 등록해보세요.\n라이브중인 친구를 바로 확인하실 수 있어요.',
                                                                      style: SDSTextStyle.regular.copyWith(
                                                                        fontSize:
                                                                            14,
                                                                        color: SDSColor
                                                                            .gray500,
                                                                        height:
                                                                            1.4,
                                                                      ),
                                                                      textAlign:
                                                                          TextAlign
                                                                              .center,
                                                                    ),
                                                                  ),
                                                                )
                                                              : GridView.builder(
                                                                  controller:
                                                                      scrollController,
                                                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                                                    crossAxisCount:
                                                                        4, // 4개의 열로 표시
                                                                    childAspectRatio:
                                                                        2 /
                                                                        3, // 너비와 높이 비율 조정
                                                                  ),
                                                                  itemCount:
                                                                      _resortHomeViewModel
                                                                          .bestFriendList
                                                                          .length,
                                                                  itemBuilder:
                                                                      (
                                                                        context,
                                                                        index,
                                                                      ) {
                                                                        var BFdoc =
                                                                            _resortHomeViewModel.bestFriendList[index];
                                                                        return GestureDetector(
                                                                          onTap: () async {
                                                                            Get.toNamed(
                                                                              AppRoutes.friendDetail,
                                                                            );
                                                                            await _friendDetailViewModel.fetchFriendDetailInfo(
                                                                              userId: _userViewModel.user.user_id,
                                                                              friendUserId: BFdoc.friendInfo.userId,
                                                                              season: _friendDetailViewModel.seasonDate,
                                                                            );
                                                                          },
                                                                          child: Container(
                                                                            width:
                                                                                (_size.width -
                                                                                    40) /
                                                                                4, // 화면 너비를 4등분
                                                                            child: Column(
                                                                              crossAxisAlignment: CrossAxisAlignment.center,
                                                                              mainAxisAlignment: MainAxisAlignment.start,
                                                                              children: [
                                                                                Stack(
                                                                                  children: [
                                                                                    Container(
                                                                                      width: 68,
                                                                                      height: 68,
                                                                                      decoration: BoxDecoration(
                                                                                        borderRadius: BorderRadius.circular(
                                                                                          100,
                                                                                        ),
                                                                                        border:
                                                                                            (BFdoc.friendInfo.withinBoundary ==
                                                                                                    true &&
                                                                                                BFdoc.friendInfo.revealWb ==
                                                                                                    true)
                                                                                            ? Border.all(
                                                                                                color: SDSColor.snowliveBlue,
                                                                                                width: 2,
                                                                                              )
                                                                                            : Border.all(
                                                                                                color: SDSColor.gray100,
                                                                                                width: 1,
                                                                                              ),
                                                                                      ),
                                                                                      alignment: Alignment.center,
                                                                                      child: BFdoc.friendInfo.profileImageUrlUser.isNotEmpty
                                                                                          ? ExtendedImage.network(
                                                                                              BFdoc.friendInfo.profileImageUrlUser,
                                                                                              enableMemoryCache: true,
                                                                                              cacheHeight: 204, // 메모리 최적화: 68 * 3 (3x 레티나)
                                                                                              shape: BoxShape.circle,
                                                                                              borderRadius: BorderRadius.circular(
                                                                                                100,
                                                                                              ),
                                                                                              width: 68,
                                                                                              height: 68,
                                                                                              fit: BoxFit.cover,
                                                                                              loadStateChanged:
                                                                                                  (
                                                                                                    ExtendedImageState state,
                                                                                                  ) {
                                                                                                    switch (state.extendedImageLoadState) {
                                                                                                      case LoadState.loading:
                                                                                                        // 로딩 중일 때 로딩 인디케이터를 표시
                                                                                                        return Shimmer.fromColors(
                                                                                                          baseColor: SDSColor.gray200!,
                                                                                                          highlightColor: SDSColor.gray50!,
                                                                                                          child: Container(
                                                                                                            width: 32,
                                                                                                            height: 32,
                                                                                                            decoration: BoxDecoration(
                                                                                                              color: Colors.white,
                                                                                                              borderRadius: BorderRadius.circular(
                                                                                                                8,
                                                                                                              ),
                                                                                                            ),
                                                                                                          ),
                                                                                                        );
                                                                                                      case LoadState.completed:
                                                                                                        // 로딩이 완료되었을 때 이미지 반환
                                                                                                        return state.completedWidget;
                                                                                                      case LoadState.failed:
                                                                                                        // 로딩이 실패했을 때 대체 이미지 또는 다른 처리
                                                                                                        return ExtendedImage.network(
                                                                                                          '${profileImgUrlList[0].default_round}', // 대체 이미지 경로
                                                                                                          width: 32,
                                                                                                          height: 32,
                                                                                                          fit: BoxFit.cover,
                                                                                                        );
                                                                                                    }
                                                                                                  },
                                                                                            )
                                                                                          : ClipOval(
                                                                                              child: Image.asset(
                                                                                                'assets/imgs/profile/img_profile_default_circle.png',
                                                                                                width: 68,
                                                                                                height: 68,
                                                                                                fit: BoxFit.cover,
                                                                                              ),
                                                                                            ),
                                                                                    ),
                                                                                    if (BFdoc.friendInfo.withinBoundary ==
                                                                                            true &&
                                                                                        BFdoc.friendInfo.revealWb ==
                                                                                            true)
                                                                                      Positioned(
                                                                                        right: 0,
                                                                                        bottom: 0,
                                                                                        left: 0,
                                                                                        child: Center(
                                                                                          child: Image.asset(
                                                                                            'assets/imgs/icons/icon_badge_live.png',
                                                                                            width: 34,
                                                                                          ),
                                                                                        ),
                                                                                      ),
                                                                                  ],
                                                                                ),
                                                                                SizedBox(
                                                                                  height: 6,
                                                                                ),
                                                                                Container(
                                                                                  width: 72,
                                                                                  child: Text(
                                                                                    BFdoc.friendInfo.displayName,
                                                                                    overflow: TextOverflow.ellipsis,
                                                                                    textAlign: TextAlign.center,
                                                                                    style: TextStyle(
                                                                                      fontSize: 12,
                                                                                      fontWeight: FontWeight.normal,
                                                                                      color: SDSColor.gray900,
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                                Row(
                                                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                                                  children: [
                                                                                    Text(
                                                                                      (BFdoc.lastPassSlope ==
                                                                                              null)
                                                                                          ? ''
                                                                                          : '${BFdoc.lastPassSlope}',
                                                                                      overflow: TextOverflow.ellipsis,
                                                                                      textAlign: TextAlign.center,
                                                                                      style: SDSTextStyle.regular.copyWith(
                                                                                        fontSize: 11,
                                                                                        color: SDSColor.gray500,
                                                                                      ),
                                                                                    ),
                                                                                    Text(
                                                                                      (BFdoc.lastPassTime ==
                                                                                              null)
                                                                                          ? ''
                                                                                          : '·${GetDatetime().getAgoString(BFdoc.lastPassTime!)}',
                                                                                      overflow: TextOverflow.ellipsis,
                                                                                      textAlign: TextAlign.center,
                                                                                      style: SDSTextStyle.regular.copyWith(
                                                                                        fontSize: 11,
                                                                                        color: SDSColor.gray500,
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          ),
                                                                        );
                                                                      },
                                                                ),
                                                        ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: 0,
                                            right: 0,
                                            bottom: 0,
                                            child: Container(
                                              color: SDSColor.snowliveWhite,
                                              child: SafeArea(
                                                top: false,
                                                child: Container(
                                                  padding: EdgeInsets.only(
                                                    left: 16,
                                                    right: 16,
                                                    top: 12,
                                                    bottom: 20,
                                                  ),
                                                  child: ElevatedButton(
                                                    onPressed: () async {
                                                      Navigator.pop(context);
                                                      Get.toNamed(
                                                        AppRoutes.friendList,
                                                      );
                                                      await _friendListViewModel
                                                          .fetchFriendList();
                                                      await _friendListViewModel
                                                          .fetchFriendRequestList(
                                                            _userViewModel
                                                                .user
                                                                .user_id,
                                                          );
                                                    },
                                                    child: Text(
                                                      '친구 관리 바로가기',
                                                      style: SDSTextStyle.bold
                                                          .copyWith(
                                                            color: SDSColor
                                                                .gray700,
                                                            fontSize: 16,
                                                          ),
                                                    ),
                                                    style: TextButton.styleFrom(
                                                      shape: const RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius.all(
                                                              Radius.circular(
                                                                6,
                                                              ),
                                                            ),
                                                      ),
                                                      elevation: 0,
                                                      splashFactory: InkRipple
                                                          .splashFactory,
                                                      minimumSize: Size(
                                                        double.infinity,
                                                        48,
                                                      ),
                                                      backgroundColor:
                                                          SDSColor.gray100,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    }
                                    // 친구목록 콘텐츠(공통). 테스트/일반 두 바텀시트가 이 위젯을 재사용한다.
                                    final liveFriends = Stack(
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.only(
                                              topLeft: Radius.circular(16),
                                              topRight: Radius.circular(16),
                                            ),
                                            color: SDSColor.snowliveWhite,
                                          ),
                                          padding: EdgeInsets.only(
                                            right: 16,
                                            left: 16,
                                            top: 12,
                                          ),
                                          child: Obx(
                                            () => Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Stack(
                                                  children: [
                                                    Container(
                                                      width: _size.width,
                                                      height: 32,
                                                      child: Align(
                                                        alignment: Alignment
                                                            .centerLeft,
                                                        child: Text(
                                                          '라이브중인 친구',
                                                          style: SDSTextStyle
                                                              .bold
                                                              .copyWith(
                                                                fontSize: 15,
                                                                color: SDSColor
                                                                    .gray700,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                    Positioned(
                                                      right: 0,
                                                      top: 0,
                                                      bottom: 0,
                                                      child: ElevatedButton(
                                                        onPressed: () async {
                                                          await _resortHomeViewModel
                                                              .fetchBestFriendList(
                                                                user_id:
                                                                    _userViewModel
                                                                        .user
                                                                        .user_id,
                                                              );
                                                        },
                                                        child: Text(
                                                          '새로고침',
                                                          style: SDSTextStyle
                                                              .bold
                                                              .copyWith(
                                                                fontSize: 13,
                                                                color: SDSColor
                                                                    .gray900,
                                                              ),
                                                        ),
                                                        style: ElevatedButton.styleFrom(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 3,
                                                              ),
                                                          minimumSize: Size(
                                                            36,
                                                            32,
                                                          ),
                                                          backgroundColor:
                                                              SDSColor
                                                                  .snowliveWhite,
                                                          side: BorderSide(
                                                            color: SDSColor
                                                                .gray200,
                                                          ),
                                                          splashFactory: NoSplash
                                                              .splashFactory, // 터치 시 효과 제거
                                                          elevation: 0,
                                                          shape: RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  100,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                SizedBox(height: 20),
                                                (_resortHomeViewModel
                                                            .isLoading_bestFriend ==
                                                        true)
                                                    ? Container(
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                          children: [
                                                            Center(
                                                              child: Container(
                                                                width: 24,
                                                                height: 24,
                                                                child: CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      4,
                                                                  backgroundColor:
                                                                      SDSColor
                                                                          .gray100,
                                                                  color: SDSColor
                                                                      .gray300
                                                                      .withOpacity(
                                                                        0.6,
                                                                      ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      )
                                                    : Expanded(
                                                        child:
                                                            _resortHomeViewModel
                                                                .bestFriendList
                                                                .isEmpty
                                                            ? Center(
                                                                child: Container(
                                                                  height: 180,
                                                                  child: Text(
                                                                    '친구를 등록해보세요.\n라이브중인 친구를 바로 확인하실 수 있어요.',
                                                                    style: SDSTextStyle
                                                                        .regular
                                                                        .copyWith(
                                                                          fontSize:
                                                                              14,
                                                                          color:
                                                                              SDSColor.gray500,
                                                                          height:
                                                                              1.4,
                                                                        ),
                                                                    textAlign:
                                                                        TextAlign
                                                                            .center,
                                                                  ),
                                                                ),
                                                              )
                                                            : GridView.builder(
                                                                controller:
                                                                    scrollController,
                                                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                                                  crossAxisCount:
                                                                      4, // 4개의 열로 표시
                                                                  childAspectRatio:
                                                                      2 /
                                                                      3, // 너비와 높이 비율 조정
                                                                ),
                                                                itemCount:
                                                                    _resortHomeViewModel
                                                                        .bestFriendList
                                                                        .length,
                                                                itemBuilder: (context, index) {
                                                                  var BFdoc =
                                                                      _resortHomeViewModel
                                                                          .bestFriendList[index];
                                                                  return GestureDetector(
                                                                    onTap: () async {
                                                                      Get.toNamed(
                                                                        AppRoutes
                                                                            .friendDetail,
                                                                      );
                                                                      await _friendDetailViewModel.fetchFriendDetailInfo(
                                                                        userId: _userViewModel
                                                                            .user
                                                                            .user_id,
                                                                        friendUserId: BFdoc
                                                                            .friendInfo
                                                                            .userId,
                                                                        season:
                                                                            _friendDetailViewModel.seasonDate,
                                                                      );
                                                                    },
                                                                    child: Container(
                                                                      width:
                                                                          (_size.width -
                                                                              40) /
                                                                          4, // 화면 너비를 4등분
                                                                      child: Column(
                                                                        crossAxisAlignment:
                                                                            CrossAxisAlignment.center,
                                                                        mainAxisAlignment:
                                                                            MainAxisAlignment.start,
                                                                        children: [
                                                                          Stack(
                                                                            children: [
                                                                              Container(
                                                                                width: 68,
                                                                                height: 68,
                                                                                decoration: BoxDecoration(
                                                                                  borderRadius: BorderRadius.circular(
                                                                                    100,
                                                                                  ),
                                                                                  border:
                                                                                      (BFdoc.friendInfo.withinBoundary ==
                                                                                              true &&
                                                                                          BFdoc.friendInfo.revealWb ==
                                                                                              true)
                                                                                      ? Border.all(
                                                                                          color: SDSColor.snowliveBlue,
                                                                                          width: 2,
                                                                                        )
                                                                                      : Border.all(
                                                                                          color: SDSColor.gray100,
                                                                                          width: 1,
                                                                                        ),
                                                                                ),
                                                                                alignment: Alignment.center,
                                                                                child: BFdoc.friendInfo.profileImageUrlUser.isNotEmpty
                                                                                    ? ExtendedImage.network(
                                                                                        BFdoc.friendInfo.profileImageUrlUser,
                                                                                        enableMemoryCache: true,
                                                                                        cacheHeight: 204, // 메모리 최적화: 68 * 3 (3x 레티나)
                                                                                        shape: BoxShape.circle,
                                                                                        borderRadius: BorderRadius.circular(
                                                                                          100,
                                                                                        ),
                                                                                        width: 68,
                                                                                        height: 68,
                                                                                        fit: BoxFit.cover,
                                                                                        loadStateChanged:
                                                                                            (
                                                                                              ExtendedImageState state,
                                                                                            ) {
                                                                                              switch (state.extendedImageLoadState) {
                                                                                                case LoadState.loading:
                                                                                                  // 로딩 중일 때 로딩 인디케이터를 표시
                                                                                                  return Shimmer.fromColors(
                                                                                                    baseColor: SDSColor.gray200!,
                                                                                                    highlightColor: SDSColor.gray50!,
                                                                                                    child: Container(
                                                                                                      width: 32,
                                                                                                      height: 32,
                                                                                                      decoration: BoxDecoration(
                                                                                                        color: Colors.white,
                                                                                                        borderRadius: BorderRadius.circular(
                                                                                                          8,
                                                                                                        ),
                                                                                                      ),
                                                                                                    ),
                                                                                                  );
                                                                                                case LoadState.completed:
                                                                                                  // 로딩이 완료되었을 때 이미지 반환
                                                                                                  return state.completedWidget;
                                                                                                case LoadState.failed:
                                                                                                  // 로딩이 실패했을 때 대체 이미지 또는 다른 처리
                                                                                                  return ExtendedImage.network(
                                                                                                    '${profileImgUrlList[0].default_round}', // 대체 이미지 경로
                                                                                                    width: 32,
                                                                                                    height: 32,
                                                                                                    fit: BoxFit.cover,
                                                                                                  );
                                                                                              }
                                                                                            },
                                                                                      )
                                                                                    : ClipOval(
                                                                                        child: Image.asset(
                                                                                          'assets/imgs/profile/img_profile_default_circle.png',
                                                                                          width: 68,
                                                                                          height: 68,
                                                                                          fit: BoxFit.cover,
                                                                                        ),
                                                                                      ),
                                                                              ),
                                                                              if (BFdoc.friendInfo.withinBoundary ==
                                                                                      true &&
                                                                                  BFdoc.friendInfo.revealWb ==
                                                                                      true)
                                                                                Positioned(
                                                                                  right: 0,
                                                                                  bottom: 0,
                                                                                  left: 0,
                                                                                  child: Center(
                                                                                    child: Image.asset(
                                                                                      'assets/imgs/icons/icon_badge_live.png',
                                                                                      width: 34,
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                            ],
                                                                          ),
                                                                          SizedBox(
                                                                            height:
                                                                                6,
                                                                          ),
                                                                          Container(
                                                                            width:
                                                                                72,
                                                                            child: Text(
                                                                              BFdoc.friendInfo.displayName,
                                                                              overflow: TextOverflow.ellipsis,
                                                                              textAlign: TextAlign.center,
                                                                              style: TextStyle(
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.normal,
                                                                                color: SDSColor.gray900,
                                                                              ),
                                                                            ),
                                                                          ),
                                                                          Row(
                                                                            mainAxisAlignment:
                                                                                MainAxisAlignment.center,
                                                                            children: [
                                                                              Text(
                                                                                (BFdoc.lastPassSlope ==
                                                                                        null)
                                                                                    ? ''
                                                                                    : '${BFdoc.lastPassSlope}',
                                                                                overflow: TextOverflow.ellipsis,
                                                                                textAlign: TextAlign.center,
                                                                                style: SDSTextStyle.regular.copyWith(
                                                                                  fontSize: 11,
                                                                                  color: SDSColor.gray500,
                                                                                ),
                                                                              ),
                                                                              Text(
                                                                                (BFdoc.lastPassTime ==
                                                                                        null)
                                                                                    ? ''
                                                                                    : '·${GetDatetime().getAgoString(BFdoc.lastPassTime!)}',
                                                                                overflow: TextOverflow.ellipsis,
                                                                                textAlign: TextAlign.center,
                                                                                style: SDSTextStyle.regular.copyWith(
                                                                                  fontSize: 11,
                                                                                  color: SDSColor.gray500,
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                  );
                                                                },
                                                              ),
                                                      ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          child: Container(
                                            color: SDSColor.snowliveWhite,
                                            child: SafeArea(
                                              top: false,
                                              child: Container(
                                                padding: EdgeInsets.only(
                                                  left: 16,
                                                  right: 16,
                                                  top: 12,
                                                  bottom: 20,
                                                ),
                                                child: ElevatedButton(
                                                  onPressed: () async {
                                                    Navigator.pop(context);
                                                    Get.toNamed(
                                                      AppRoutes.friendList,
                                                    );
                                                    await _friendListViewModel
                                                        .fetchFriendList();
                                                    await _friendListViewModel
                                                        .fetchFriendRequestList(
                                                          _userViewModel
                                                              .user
                                                              .user_id,
                                                        );
                                                  },
                                                  child: Text(
                                                    '친구 관리 바로가기',
                                                    style: SDSTextStyle.bold
                                                        .copyWith(
                                                          color:
                                                              SDSColor.gray700,
                                                          fontSize: 16,
                                                        ),
                                                  ),
                                                  style: TextButton.styleFrom(
                                                    shape:
                                                        const RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.all(
                                                                Radius.circular(
                                                                  6,
                                                                ),
                                                              ),
                                                        ),
                                                    elevation: 0,
                                                    splashFactory:
                                                        InkRipple.splashFactory,
                                                    minimumSize: Size(
                                                      double.infinity,
                                                      48,
                                                    ),
                                                    backgroundColor:
                                                        SDSColor.gray100,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );

                                    // 상단 드래그 핸들(공통).
                                    final handle = Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(height: 12),
                                        Center(
                                          child: Container(
                                            height: 4,
                                            width: 36,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              color: SDSColor.gray200,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );

                                    // ── 테스트 대상 전용 바텀시트: '라이브중인 친구' + '실시간 위치' 탭 ──
                                    if (_showPaidLive) {
                                      return DefaultTabController(
                                        length: 2,
                                        child: Column(
                                          children: [
                                            handle,
                                            TabBar(
                                              labelColor: SDSColor.gray900,
                                              unselectedLabelColor:
                                                  SDSColor.gray500,
                                              indicatorColor:
                                                  SDSColor.snowliveBlue,
                                              indicatorSize:
                                                  TabBarIndicatorSize.label,
                                              labelStyle: SDSTextStyle.bold
                                                  .copyWith(fontSize: 15),
                                              unselectedLabelStyle: SDSTextStyle
                                                  .bold
                                                  .copyWith(fontSize: 15),
                                              tabs: const [
                                                Tab(text: '라이브중인 친구'),
                                                Tab(text: '실시간 위치'),
                                              ],
                                            ),
                                            Expanded(
                                              child: TabBarView(
                                                children: [
                                                  liveFriends,
                                                  const LiveMapPanel(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }

                                    // ── 일반 유저 바텀시트: 탭 없이 기존 '라이브중인 친구' 그대로 ──
                                    return Column(
                                      children: [
                                        handle,
                                        Expanded(child: liveFriends),
                                      ],
                                    );
                                  },
                                ),
                              );
                            },
                          );
                        },
                        icon: _liveOnAlarmViewModel.hasFriendLiveOn.value
                            ? Container(
                                width: 28,
                                height: 28,
                                child: Lottie.asset(
                                  'assets/json/ic_friend_resortHome_on.json',
                                ),
                              )
                            : Image.asset(
                                'assets/imgs/icons/icon_friend_resortHome.png',
                                width: 28,
                                height: 28,
                              ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('notificationCenter')
                        .where('uid', isEqualTo: _userViewModel.user.user_id)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return IconButton(
                          onPressed: () async {
                            Get.toNamed(AppRoutes.alarmCenter);
                            await _alarmCenterViewModel.fetchAlarmCenterList(
                              userId: _userViewModel.user.user_id,
                            );
                          },
                          icon: Image.asset(
                            'assets/imgs/icons/icon_alarm_resortHome.png',
                            width: 26,
                            height: 26,
                          ),
                        );
                      }

                      var data =
                          snapshot.data!.docs[0].data()
                              as Map<String, dynamic>?;
                      bool isNewNotification =
                          data?['total'] ?? false; // Firestore 문서 필드

                      return Stack(
                        children: [
                          IconButton(
                            highlightColor: Colors.transparent,
                            splashColor: Colors.transparent,
                            onPressed: () async {
                              CustomFullScreenDialog.showDialog();
                              await _alarmCenterViewModel.fetchAlarmCenterList(
                                userId: _userViewModel.user.user_id,
                              );
                              CustomFullScreenDialog.cancelDialog();
                              Get.toNamed(AppRoutes.alarmCenter);
                              await _alarmCenterViewModel.updateNotification(
                                _userViewModel.user.user_id,
                                total: false,
                              );
                            },
                            icon: Image.asset(
                              'assets/imgs/icons/icon_alarm_resortHome.png',
                            ),
                          ),
                          if (isNewNotification)
                            Positioned(
                              top: 5,
                              right: 5,
                              child: GestureDetector(
                                onTap: () async {
                                  CustomFullScreenDialog.showDialog();
                                  await _alarmCenterViewModel
                                      .fetchAlarmCenterList(
                                        userId: _userViewModel.user.user_id,
                                      );
                                  CustomFullScreenDialog.cancelDialog();
                                  Get.toNamed(AppRoutes.alarmCenter);
                                  await _alarmCenterViewModel
                                      .updateNotification(
                                        _userViewModel.user.user_id,
                                        total: false,
                                      );
                                },
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Color(0xFFD6382B),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'N',
                                    style: SDSTextStyle.extraBold.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFFFFFFF),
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
              ],
              systemOverlayStyle: SystemUiOverlayStyle.dark,
              centerTitle: false,
              titleSpacing: 0,
              title: GestureDetector(
                onTap: () {
                  Get.dialog(const IntroVideoDialog());
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: (_userViewModel.user.within_boundary == true)
                      ? (_resortHomeViewModel.resort_info['fullname'] != null)
                            ? Image.asset(
                                'assets/imgs/logos/snowliveLogo_main_new_blue.png',
                                height: 38,
                              )
                            : Image.asset(
                                'assets/imgs/logos/snowliveLogo_main_new.png',
                                height: 38,
                              )
                      : Image.asset(
                          'assets/imgs/logos/snowliveLogo_main_new.png',
                          height: 38,
                        ),
                ),
              ),
              backgroundColor: SDSColor.snowliveWhite,
              foregroundColor: SDSColor.snowliveWhite,
              surfaceTintColor: SDSColor.snowliveWhite,
              elevation: 0.0,
            ),
          ),
          body: RefreshIndicator(
            strokeWidth: 2,
            edgeOffset: 60,
            backgroundColor: SDSColor.snowliveBlue,
            color: SDSColor.snowliveWhite,
            onRefresh: () async {
              _refreshDataLabVisible(); // 프로모션 결제 직후 진입점 즉시 반영
              await _resortHomeViewModel.onRefresh_resortHome();
            },
            child: SingleChildScrollView(
              physics: AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  SizedBox(height: _statusBarSize + 56),
                  Container(
                    color: Colors.white,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Obx(
                          () => Padding(
                            padding: EdgeInsets.only(left: 16, right: 16),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color:
                                    (_resortHomeViewModel.isLoading_weather ==
                                        true)
                                    ? SDSColor.gray400
                                    : _resortHomeViewModel.weatherColors,
                              ),
                              alignment: Alignment.center,
                              width: double.infinity,
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            GestureDetector(
                                              child: Obx(
                                                () => Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.start,
                                                  children: [
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            left: 24,
                                                          ),
                                                      child: Text(
                                                        '${_resortHomeViewModel.resortHomeModel.instantResortName}',
                                                        style: SDSTextStyle.bold
                                                            .copyWith(
                                                              color: _resortHomeViewModel
                                                                  .weatherTextColors,
                                                              fontSize: 16,
                                                            ),
                                                      ),
                                                    ),
                                                    SizedBox(width: 3),
                                                    Image.asset(
                                                      'assets/imgs/icons/icon_dropdown.png',
                                                      width: 18,
                                                      height: 18,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              onTap: () async {
                                                selectedIndex =
                                                    await showModalBottomSheet<
                                                      int
                                                    >(
                                                      constraints:
                                                          BoxConstraints(
                                                            maxHeight:
                                                                _size.height -
                                                                _statusBarSize -
                                                                44,
                                                          ),
                                                      backgroundColor:
                                                          Colors.transparent,
                                                      context: context,
                                                      isScrollControlled: true,
                                                      builder: (context) =>
                                                          SelectResortWidget(),
                                                    );
                                                if (selectedIndex != null)
                                                  await _resortHomeViewModel
                                                      .changeInstantResort({
                                                        "user_id": _userViewModel
                                                            .user
                                                            .user_id, //필수 - 수정할 유저id
                                                        "instant_resort":
                                                            selectedIndex!, //선택 - 프로필 비공개 설정에서만 씀
                                                      }, _userViewModel.user.user_id);
                                              },
                                            ),
                                            SizedBox(height: 2),
                                            SizedBox(
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 24,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.start,
                                                  children: [
                                                    Opacity(
                                                      opacity: 0.5,
                                                      child: Text(
                                                        '${GetDatetime().getDateTime()}',
                                                        style: SDSTextStyle
                                                            .regular
                                                            .copyWith(
                                                              color: _resortHomeViewModel
                                                                  .weatherTextColors,
                                                              fontSize: 13,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        GestureDetector(
                                          onTap: () {
                                            _resortHomeViewModel
                                                .toggleExpandWeatherInfo();
                                          },
                                          child: Padding(
                                            padding: EdgeInsets.only(right: 4),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                (_resortHomeViewModel
                                                            .isLoading_weather ==
                                                        true)
                                                    ? Container()
                                                    : Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              bottom: 2,
                                                            ),
                                                        child: Container(
                                                          width: 32,
                                                          child:
                                                              _resortHomeViewModel
                                                                  .weatherIcons,
                                                        ),
                                                      ),
                                                SizedBox(width: 10),
                                                Obx(
                                                  () =>
                                                      (_resortHomeViewModel
                                                              .isLoading_weather ==
                                                          true)
                                                      ? Padding(
                                                          padding:
                                                              EdgeInsets.only(
                                                                right: 16,
                                                              ),
                                                          child: Container(
                                                            width: 50,
                                                            child: Lottie.asset(
                                                              'assets/json/loadings_wht_final.json',
                                                            ),
                                                          ),
                                                        )
                                                      : Container(
                                                          height: 54,
                                                          child: Center(
                                                            child: Text(
                                                              '${_resortHomeViewModel.weatherInfo['temp'] ?? '-'}', //u00B0
                                                              style: GoogleFonts.bebasNeue(
                                                                fontSize: 44,
                                                                color: _resortHomeViewModel
                                                                    .weatherTextColors,
                                                                height: 1.3,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        right: 6,
                                                      ),
                                                  child: Obx(
                                                    () =>
                                                        (_resortHomeViewModel
                                                                .isLoading_weather ==
                                                            true)
                                                        ? Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  bottom: 4,
                                                                  left: 2,
                                                                ),
                                                            child: Text(
                                                              ' ',
                                                              style:
                                                                  GoogleFonts.bebasNeue(
                                                                    fontSize:
                                                                        36,
                                                                    color: Colors
                                                                        .white,
                                                                  ),
                                                            ),
                                                          )
                                                        : Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  bottom: 4,
                                                                  left: 2,
                                                                ),
                                                            child: Text(
                                                              '\u00B0',
                                                              style: GoogleFonts.bebasNeue(
                                                                fontSize: 36,
                                                                color: _resortHomeViewModel
                                                                    .weatherTextColors,
                                                              ),
                                                            ),
                                                          ),
                                                  ),
                                                ),
                                                Stack(
                                                  children: [
                                                    Container(
                                                      height: 40,
                                                      width: 40,
                                                      color: Colors.transparent,
                                                    ),
                                                    (_resortHomeViewModel
                                                                .isWeatherInfoExpanded ==
                                                            false)
                                                        ? Positioned(
                                                            left: 0,
                                                            top: 10,
                                                            child: Image.asset(
                                                              'assets/imgs/icons/icon_plus_round.png',
                                                              width: 20,
                                                              height: 20,
                                                            ),
                                                          )
                                                        : Positioned(
                                                            left: 0,
                                                            top: 10,
                                                            child: Image.asset(
                                                              'assets/imgs/icons/icon_minus_round.png',
                                                              width: 20,
                                                              height: 20,
                                                            ),
                                                          ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_resortHomeViewModel
                                          .isWeatherInfoExpanded ==
                                      true)
                                    SizedBox(height: 14),
                                  if (_resortHomeViewModel
                                          .isWeatherInfoExpanded ==
                                      true)
                                    (_resortHomeViewModel.isLoading_weather ==
                                            true)
                                        ? Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                            ),
                                            child: Container(
                                              color: SDSColor.gray500
                                                  .withOpacity(0.1),
                                              height: 1,
                                              width: _size.width,
                                            ),
                                          )
                                        : Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 24,
                                            ),
                                            child: Container(
                                              color: SDSColor.snowliveBlack
                                                  .withOpacity(0.08),
                                              height: 1,
                                              width: _size.width,
                                            ),
                                          ),
                                  SizedBox(height: 14),
                                  if (_resortHomeViewModel
                                          .isWeatherInfoExpanded ==
                                      true)
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        Column(
                                          children: [
                                            Opacity(
                                              opacity: 0.5,
                                              child: Text(
                                                '바람',
                                                style: SDSTextStyle.regular
                                                    .copyWith(
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                      fontSize: 12,
                                                    ),
                                              ),
                                            ),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Obx(
                                                  () => Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 2,
                                                        ),
                                                    child: Text(
                                                      '${_resortHomeViewModel.weatherInfo['wind'] ?? '-'}',
                                                      style: GoogleFonts.bebasNeue(
                                                        fontSize: 24,
                                                        color: _resortHomeViewModel
                                                            .weatherTextColors,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 3,
                                                      ),
                                                  child: Text(
                                                    'M/S',
                                                    style: GoogleFonts.bebasNeue(
                                                      fontSize: 16,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Column(
                                          children: [
                                            Opacity(
                                              opacity: 0.5,
                                              child: Text(
                                                '습도',
                                                style: SDSTextStyle.regular
                                                    .copyWith(
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                      fontSize: 12,
                                                    ),
                                              ),
                                            ),

                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Obx(
                                                  () => Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 2,
                                                        ),
                                                    child: Text(
                                                      '${_resortHomeViewModel.weatherInfo['wet'] ?? '-'}',
                                                      style: GoogleFonts.bebasNeue(
                                                        fontSize: 24,
                                                        color: _resortHomeViewModel
                                                            .weatherTextColors,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 3,
                                                      ),
                                                  child: Text(
                                                    '%',
                                                    style: GoogleFonts.bebasNeue(
                                                      fontSize: 16,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Column(
                                          children: [
                                            Opacity(
                                              opacity: 0.5,
                                              child: Text(
                                                '강수',
                                                style: SDSTextStyle.regular
                                                    .copyWith(
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                      fontSize: 12,
                                                    ),
                                              ),
                                            ),

                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Obx(
                                                  () => Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 2,
                                                        ),
                                                    child: Text(
                                                      '${_resortHomeViewModel.weatherInfo['rain'] ?? '-'}',
                                                      style: GoogleFonts.bebasNeue(
                                                        fontSize: 24,
                                                        color: _resortHomeViewModel
                                                            .weatherTextColors,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 3,
                                                      ),
                                                  child: Text(
                                                    'MM',
                                                    style: GoogleFonts.bebasNeue(
                                                      fontSize: 16,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Column(
                                          children: [
                                            Opacity(
                                              opacity: 0.5,
                                              child: Text(
                                                '최저/최고기온',
                                                style: SDSTextStyle.regular
                                                    .copyWith(
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                      fontSize: 12,
                                                    ),
                                              ),
                                            ),

                                            Obx(
                                              () => Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    '${_resortHomeViewModel.weatherInfo['minTemp'] ?? '-'}',
                                                    style: GoogleFonts.bebasNeue(
                                                      fontSize: 24,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 3,
                                                          left: 3,
                                                          right: 2,
                                                        ),
                                                    child: Text(
                                                      '/',
                                                      style: GoogleFonts.bebasNeue(
                                                        fontSize: 16,
                                                        color: _resortHomeViewModel
                                                            .weatherTextColors,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    '${_resortHomeViewModel.weatherInfo['maxTemp'] ?? '-'}',
                                                    style: GoogleFonts.bebasNeue(
                                                      fontSize: 24,
                                                      color: _resortHomeViewModel
                                                          .weatherTextColors,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  if (_resortHomeViewModel
                                          .isWeatherInfoExpanded ==
                                      true)
                                    SizedBox(height: 14),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            //TODO: url 아이콘 영역
                            Container(
                              decoration: BoxDecoration(color: Colors.white),
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  right: 28,
                                  left: 28,
                                  top: 20,
                                  bottom: 30,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    // 아이콘 5개(네이버/웹캠/슬로프현황/대기시간/셔틀) —
                                    // 고정폭 대신 Expanded로 균등 분배(좁은 화면 넘침 방지).
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () async {
                                          await otherShare(
                                            contents:
                                                '${_resortHomeViewModel.resortHomeModel.urlNaver}',
                                          );
                                        },
                                        child: Column(
                                          children: [
                                            Image.asset(
                                              'assets/imgs/icons/icon_home_naver.png',
                                              width: 32,
                                              height: 32,
                                            ),
                                            SizedBox(height: 4),
                                            Text(
                                              '네이버 날씨',
                                              maxLines: 1,
                                              style: SDSTextStyle.regular
                                                  .copyWith(
                                                    fontSize: 12,
                                                    color: SDSColor.gray800,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () async {
                                          final wc = _resortHomeViewModel
                                              .resortHomeModel.urlWebcam;
                                          if (wc.isEmpty) return;
                                          // 오투 자체 웹캠 플레이어는 주소(herokuapp) 노출 없이
                                          // 인앱 웹뷰(제목 '오투리조트')로 연다.
                                          if (wc.contains('/webcam/o2/')) {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => WebPage(
                                                    url: wc, title: '오투리조트'),
                                              ),
                                            );
                                          } else {
                                            await otherShare(contents: wc);
                                          }
                                        },
                                        child: Column(
                                          children: [
                                            (_resortHomeViewModel
                                                        .resortHomeModel
                                                        .urlWebcam !=
                                                    '')
                                                ? Image.asset(
                                                    'assets/imgs/icons/icon_home_livecam.png',
                                                    width: 32,
                                                    height: 32,
                                                  )
                                                : Image.asset(
                                                    'assets/imgs/icons/icon_home_livecam_off.png',
                                                    width: 32,
                                                    height: 32,
                                                  ),
                                            SizedBox(height: 4),
                                            Text(
                                              '실시간 웹캠',
                                              maxLines: 1,
                                              style: SDSTextStyle.regular
                                                  .copyWith(
                                                    fontSize: 12,
                                                    color:
                                                        (_resortHomeViewModel
                                                                .resortHomeModel
                                                                .urlWebcam !=
                                                            '')
                                                        ? SDSColor.gray800
                                                        : SDSColor.gray400,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // 슬로프 현황 — 원래대로 외부 URL 연결(롤백).
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () async {
                                          if (_resortHomeViewModel
                                                  .resortHomeModel
                                                  .urlSlope !=
                                              '') {
                                            await otherShare(
                                              contents:
                                                  '${_resortHomeViewModel.resortHomeModel.urlSlope}',
                                            );
                                          }
                                        },
                                        child: Column(
                                          children: [
                                            Image.asset(
                                              'assets/imgs/icons/icon_home_slope.png',
                                              width: 32,
                                              height: 32,
                                            ),
                                            SizedBox(height: 4),
                                            Text(
                                              '슬로프 현황',
                                              maxLines: 1,
                                              style: SDSTextStyle.regular
                                                  .copyWith(
                                                    fontSize: 12,
                                                    color:
                                                        (_resortHomeViewModel
                                                                .resortHomeModel
                                                                .urlSlope !=
                                                            '')
                                                        ? SDSColor.gray800
                                                        : SDSColor.gray400,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // 대기시간 — 탭하면 리프트 대기시간 시트.
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          final r = resortStatusResolveByName(
                                              _resortHomeViewModel
                                                  .resortHomeModel
                                                  .instantResortName);
                                          showResortStatusSheet(context,
                                              initialResort: r);
                                        },
                                        child: Column(
                                          children: [
                                            Builder(builder: (_) {
                                              final rr =
                                                  resortStatusResolveByName(
                                                      _resortHomeViewModel
                                                          .resortHomeModel
                                                          .instantResortName);
                                              final rid = (rr.index ?? 0) + 1;
                                              // 대기시간 데이터 있으면 아이콘 우상단 빨간 깜빡이 점.
                                              return Stack(
                                                clipBehavior: Clip.none,
                                                children: [
                                                  Image.asset(
                                                    'assets/imgs/icons/icon_home_liftwait.png',
                                                    width: 32,
                                                    height: 32,
                                                  ),
                                                  Positioned(
                                                    // 곤돌라 줄 끝에 얹히는 자리.
                                                    top: -1,
                                                    right: 0,
                                                    child: ResortStatusWaitDot(
                                                      key: ValueKey(rid),
                                                      resortId: rid,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            }),
                                            SizedBox(height: 4),
                                            Text(
                                              '대기시간',
                                              maxLines: 1,
                                              style: SDSTextStyle.regular
                                                  .copyWith(
                                                    fontSize: 12,
                                                    color: SDSColor.gray800,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () async {
                                          if (_resortHomeViewModel
                                                  .resortHomeModel
                                                  .urlBus !=
                                              '') {
                                            await otherShare(
                                              contents:
                                                  '${_resortHomeViewModel.resortHomeModel.urlBus}',
                                            );
                                          }
                                        },
                                        child: Column(
                                          children: [
                                            (_resortHomeViewModel
                                                        .resortHomeModel
                                                        .urlBus !=
                                                    '')
                                                ? Image.asset(
                                                    'assets/imgs/icons/icon_home_bus.png',
                                                    width: 32,
                                                    height: 32,
                                                  )
                                                : Image.asset(
                                                    'assets/imgs/icons/icon_home_bus_off.png',
                                                    width: 32,
                                                    height: 32,
                                                  ),
                                            SizedBox(height: 4),
                                            Text(
                                              '셔틀버스',
                                              maxLines: 1,
                                              style: SDSTextStyle.regular
                                                  .copyWith(
                                                    fontSize: 12,
                                                    color:
                                                        (_resortHomeViewModel
                                                                .resortHomeModel
                                                                .urlBus !=
                                                            '')
                                                        ? SDSColor.gray800
                                                        : SDSColor.gray400,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            //TODO: 배너
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              // 바로 아래 진입점이 붙으므로 기본 20 대신 12.
                              child: Banner_resortHome(bottomGap: 12),
                            ),
                            //TODO: 라이딩 기록 설정 · 데이터랩 진입점
                            Padding(
                              padding: EdgeInsets.only(
                                left: 16,
                                right: 16,
                                bottom: 12,
                              ),
                              child: _rideSetupAndDataLab(),
                            ),
                            // TODO: 구분선
                            // if((_resortHomeViewModel.resortHomeModel.dailyTotalCount != 0 || _userViewModel.user.within_boundary == true))
                            //   Padding(
                            //     padding: const EdgeInsets.only(top: 20, bottom: 24),
                            //     child: Container(
                            //       width: _size.width,
                            //       height: 10,
                            //       color: SDSColor.gray50,
                            //     ),
                            //   ),
                            //TODO: 포레스트파크 진입점
                            // Padding(
                            //   padding: EdgeInsets.only(left: 16, right: 16),
                            //   child: Entrance_forestPark(),
                            // ),
                            //TODO: 눈송이 상점 진입점
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Entrance_snowballMarket_Home(),
                            ),
                            //TODO: 브랜드 눈송이 상점 진입점
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Entrance_snowballMarket_brandonly_Home(),
                            ),
                            //TODO: 기획전 진입점
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Entrance_Themestore_Home(),
                            ),
                            //TODO: 라이딩기록카드 진입점
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Container(
                                height: 148,
                                decoration: BoxDecoration(
                                  color: Color(0xFFC6D4E6),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Stack(
                                  children: [
                                    // 그림은 **세로 가운데**. 바닥 기준으로 두면
                                    // 카드 높이가 바뀔 때마다 위로 쏠려 보인다.
                                    Positioned(
                                      top: 0,
                                      bottom: 0,
                                      right: 16,
                                      child: Center(
                                        child: Image.asset(
                                          'assets/imgs/imgs/img_summury_banner.png',
                                          fit: BoxFit.cover,
                                          width: 130,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 22,
                                            top: 18,
                                            right: 24,
                                            bottom: 16,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            children: [
                                              // 글자는 24, 버튼만 22 — 면인 버튼을
                                              // 글자와 같은 선에 두면 안쪽으로 들어가 보인다.
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 2,
                                                ),
                                                child: Text(
                                                  '나의 라이딩 기록 카드',
                                                  style: SDSTextStyle.bold
                                                      .copyWith(
                                                        fontSize: 16,
                                                        color: SDSColor.gray900,
                                                      ),
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 4,
                                                  left: 2,
                                                ),
                                                child: Text(
                                                  '나의 라이딩 기록 카드를 확인하고,\n다른 친구들과 공유해보세요!',
                                                  style: SDSTextStyle.regular
                                                      .copyWith(
                                                        fontSize: 13,
                                                        color: SDSColor.gray600,
                                                      ),
                                                ),
                                              ),
                                              Padding(
                                                padding: EdgeInsets.only(
                                                  top: 12,
                                                ),
                                                child: GestureDetector(
                                                  onTap: () {
                                                    Get.toNamed(
                                                      AppRoutes.ridingCardList,
                                                    );
                                                  },
                                                  child: Container(
                                                    padding: EdgeInsets.only(
                                                      left: 12,
                                                      right: 8,
                                                      top: 8,
                                                      bottom: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: SDSColor
                                                          .snowliveWhite,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                right: 6,
                                                              ),
                                                          child: Text(
                                                            '라이딩 기록 카드 보기',
                                                            style: SDSTextStyle
                                                                .extraBold
                                                                .copyWith(
                                                                  color: SDSColor
                                                                      .snowliveBlack,
                                                                  fontSize: 13,
                                                                ),
                                                          ),
                                                        ),
                                                        Image.asset(
                                                          'assets/imgs/icons/icon_arrow_g.png',
                                                          fit: BoxFit.cover,
                                                          width: 18,
                                                          height: 18,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 12),
                            //TODO: 점령전 진입점
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Container(
                                height: 148,
                                decoration: BoxDecoration(
                                  color: Color(0xFFF1E9FF),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Stack(
                                  children: [
                                    Positioned(
                                      top: 0,
                                      bottom: 0,
                                      right: 26,
                                      child: Center(
                                        child: Image.asset(
                                          'assets/imgs/imgs/img_resorthome_slopecraft_banner.png',
                                          fit: BoxFit.cover,
                                          width: 130,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 22,
                                            top: 18,
                                            right: 24,
                                            bottom: 16,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            children: [
                                              // 글자는 24, 버튼만 22 — 면인 버튼을
                                              // 글자와 같은 선에 두면 안쪽으로 들어가 보인다.
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 2,
                                                ),
                                                child: Text(
                                                  '슬로프크래프트',
                                                  style: SDSTextStyle.bold
                                                      .copyWith(
                                                        fontSize: 16,
                                                        color: SDSColor.gray900,
                                                      ),
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 4,
                                                  left: 2,
                                                ),
                                                child: Text(
                                                  '크루와 함께 슬로프를 점령해 보세요.\n슬로프의 주인공은 바로 우리!',
                                                  style: SDSTextStyle.regular
                                                      .copyWith(
                                                        fontSize: 13,
                                                        color: SDSColor.gray600,
                                                      ),
                                                ),
                                              ),
                                              Padding(
                                                padding: EdgeInsets.only(
                                                  top: 12,
                                                ),
                                                child: GestureDetector(
                                                  onTap: () {
                                                    Get.toNamed(
                                                      AppRoutes.slopeRushHome,
                                                    );
                                                  },
                                                  child: Container(
                                                    padding: EdgeInsets.only(
                                                      left: 12,
                                                      right: 8,
                                                      top: 8,
                                                      bottom: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: SDSColor
                                                          .snowliveWhite,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                      border: Border.all(
                                                        color: SDSColor.gray200,
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                right: 6,
                                                              ),
                                                          child: Text(
                                                            '더 알아보기',
                                                            style: SDSTextStyle
                                                                .extraBold
                                                                .copyWith(
                                                                  color: SDSColor
                                                                      .snowliveBlack,
                                                                  fontSize: 13,
                                                                ),
                                                          ),
                                                        ),
                                                        Image.asset(
                                                          'assets/imgs/icons/icon_arrow_g.png',
                                                          fit: BoxFit.cover,
                                                          width: 18,
                                                          height: 18,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 12),
                            //TODO: 오늘의 기록
                            Padding(
                              padding: EdgeInsets.only(left: 16, right: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  //TODO: 오늘의 기록
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      right: 4,
                                      left: 4,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if ((_resortHomeViewModel
                                                    .resortHomeModel
                                                    .dailyTotalCount !=
                                                0 ||
                                            _userViewModel
                                                    .user
                                                    .within_boundary ==
                                                true))
                                          Padding(
                                            padding: EdgeInsets.only(
                                              top: 24,
                                              bottom: 12,
                                            ),
                                            child: Text(
                                              '오늘의 기록',
                                              style: SDSTextStyle.extraBold
                                                  .copyWith(
                                                    fontSize: 15,
                                                    color: SDSColor.gray900,
                                                  ),
                                            ),
                                          ),
                                        if (_userViewModel
                                                .user
                                                .within_boundary ==
                                            true)
                                          Flexible(
                                            child: Padding(
                                              padding: EdgeInsets.only(
                                                top: 24,
                                                bottom: 12,
                                              ),
                                              child: Row(
                                                children: [
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 2,
                                                        ),
                                                    child:
                                                        (_resortHomeViewModel
                                                                .resort_info['fullname'] !=
                                                            null)
                                                        ? Image.asset(
                                                            'assets/imgs/icons/icon_pin.png',
                                                            width: 18,
                                                            height: 18,
                                                          )
                                                        : Image.asset(
                                                            'assets/imgs/icons/icon_pin_inactive.png',
                                                            width: 18,
                                                            height: 18,
                                                          ),
                                                  ),
                                                  (_resortHomeViewModel
                                                              .resort_info['fullname'] !=
                                                          null)
                                                      ? Expanded(
                                                          child: Row(
                                                            children: [
                                                              Text(
                                                                '지금 ',
                                                                style: SDSTextStyle
                                                                    .regular
                                                                    .copyWith(
                                                                      fontSize:
                                                                          13,
                                                                      color: SDSColor
                                                                          .gray500,
                                                                    ),
                                                              ),
                                                              Flexible(
                                                                child: Text(
                                                                  '${_resortHomeViewModel.resort_info['fullname']}',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: SDSTextStyle
                                                                      .regular
                                                                      .copyWith(
                                                                        fontSize:
                                                                            13,
                                                                        color: SDSColor
                                                                            .snowliveBlue,
                                                                      ),
                                                                ),
                                                              ),
                                                              Text(
                                                                '에서 라이브온 중이에요',
                                                                style: SDSTextStyle
                                                                    .regular
                                                                    .copyWith(
                                                                      fontSize:
                                                                          13,
                                                                      color: SDSColor
                                                                          .gray500,
                                                                    ),
                                                              ),
                                                            ],
                                                          ),
                                                        )
                                                      : Text(
                                                          '라이브 지역을 확인할 수 없어요',
                                                          style: SDSTextStyle
                                                              .regular
                                                              .copyWith(
                                                                fontSize: 13,
                                                                color: SDSColor
                                                                    .gray500,
                                                              ),
                                                        ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if ((_resortHomeViewModel
                                              .resortHomeModel
                                              .dailyTotalCount !=
                                          0 ||
                                      _userViewModel.user.within_boundary ==
                                          true))
                                    Column(
                                      children: [
                                        Column(
                                          children: [
                                            Container(
                                              padding: EdgeInsets.only(
                                                top: 24,
                                                right: 20,
                                                left: 20,
                                                bottom: 30,
                                              ),
                                              width: _size.width,
                                              decoration: BoxDecoration(
                                                color: SDSColor.gray50,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '오늘 총 라이딩 횟수',
                                                    style: SDSTextStyle.regular
                                                        .copyWith(
                                                          color:
                                                              SDSColor.gray900,
                                                          fontSize: 13,
                                                        ),
                                                  ),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 6,
                                                        ),
                                                    child: Text(
                                                      '${_resortHomeViewModel.resortHomeModel.dailyTotalCount}',
                                                      style: SDSTextStyle
                                                          .extraBold
                                                          .copyWith(
                                                            color: SDSColor
                                                                .gray900,
                                                            fontSize: 30,
                                                          ),
                                                    ),
                                                  ),
                                                  if (_resortHomeViewModel
                                                          .resortHomeModel
                                                          .slopeCountInfoToday
                                                          .length !=
                                                      0)
                                                    Column(
                                                      children: [
                                                        Container(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.map<Widget>((
                                                              data,
                                                            ) {
                                                              String slopeName =
                                                                  data.slope;
                                                              int passCount =
                                                                  data.count;
                                                              double
                                                              barWidthRatio =
                                                                  data.ratio;
                                                              return Padding(
                                                                padding:
                                                                    (data !=
                                                                        _resortHomeViewModel
                                                                            .resortHomeModel
                                                                            .slopeCountInfoToday
                                                                            .last)
                                                                    ? EdgeInsets.only(
                                                                        bottom:
                                                                            2,
                                                                        top: 4,
                                                                      )
                                                                    : EdgeInsets.only(
                                                                        bottom:
                                                                            0,
                                                                        top: 4,
                                                                      ),
                                                                child: Row(
                                                                  children: [
                                                                    Container(
                                                                      width: 44,
                                                                      child: Text(
                                                                        slopeName,
                                                                        style: SDSTextStyle.regular.copyWith(
                                                                          fontSize:
                                                                              11,
                                                                          color:
                                                                              SDSColor.gray600,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    Container(
                                                                      height:
                                                                          14,
                                                                      width:
                                                                          (_size.width -
                                                                              166) *
                                                                          barWidthRatio,
                                                                      decoration: BoxDecoration(
                                                                        color:
                                                                            (data ==
                                                                                _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.first)
                                                                            ? SDSColor.snowliveBlue
                                                                            : SDSColor.gray200,
                                                                        borderRadius: BorderRadius.only(
                                                                          topRight:
                                                                              Radius.circular(
                                                                                4,
                                                                              ),
                                                                          bottomRight:
                                                                              Radius.circular(
                                                                                4,
                                                                              ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    Padding(
                                                                      padding:
                                                                          (data ==
                                                                              _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.first)
                                                                          ? EdgeInsets.only(
                                                                              left: 6,
                                                                            )
                                                                          : EdgeInsets.only(
                                                                              left: 2,
                                                                            ),
                                                                      child: Container(
                                                                        child: Column(
                                                                          crossAxisAlignment:
                                                                              CrossAxisAlignment.start,
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.center,
                                                                          children: [
                                                                            Container(
                                                                              decoration: BoxDecoration(
                                                                                borderRadius: BorderRadius.circular(
                                                                                  20,
                                                                                ),
                                                                                color:
                                                                                    (data ==
                                                                                        _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.first)
                                                                                    ? SDSColor.gray900
                                                                                    : Colors.transparent,
                                                                              ),
                                                                              padding: EdgeInsets.symmetric(
                                                                                horizontal: 6,
                                                                                vertical: 1,
                                                                              ),
                                                                              child: Text(
                                                                                '$passCount',
                                                                                style: SDSTextStyle.bold.copyWith(
                                                                                  fontSize: 12,
                                                                                  fontWeight:
                                                                                      (data ==
                                                                                          _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.first)
                                                                                      ? FontWeight.bold
                                                                                      : FontWeight.bold,
                                                                                  color:
                                                                                      (data ==
                                                                                          _resortHomeViewModel.resortHomeModel.slopeCountInfoToday.first)
                                                                                      ? SDSColor.snowliveWhite
                                                                                      : SDSColor.gray900,
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              );
                                                            }).toList(),
                                                          ),
                                                        ),
                                                        Padding(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                vertical: 24,
                                                              ),
                                                          child: Container(
                                                            height: 1,
                                                            width:
                                                                _size.width -
                                                                80,
                                                            color: SDSColor
                                                                .snowliveBlack
                                                                .withOpacity(
                                                                  0.05,
                                                                ),
                                                          ),
                                                        ),
                                                        if (_resortHomeViewModel
                                                                .resortHomeModel
                                                                .dailyTotalCount !=
                                                            0)
                                                          Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                '시간대별 기록',
                                                                style: SDSTextStyle
                                                                    .regular
                                                                    .copyWith(
                                                                      color: SDSColor
                                                                          .gray900,
                                                                      fontSize:
                                                                          13,
                                                                    ),
                                                              ),
                                                              if (_resortHomeViewModel
                                                                      .resortHomeModel
                                                                      .dailyTotalCount !=
                                                                  0)
                                                                Padding(
                                                                  padding:
                                                                      EdgeInsets.only(
                                                                        top: 10,
                                                                      ),
                                                                  child: Container(
                                                                    child: Row(
                                                                      mainAxisAlignment:
                                                                          MainAxisAlignment
                                                                              .spaceBetween,
                                                                      crossAxisAlignment:
                                                                          CrossAxisAlignment
                                                                              .end,
                                                                      children: _resortHomeViewModel.resortHomeModel.timeCountInfoToday.entries.map<Widget>((
                                                                        entry,
                                                                      ) {
                                                                        String
                                                                        slotName =
                                                                            entry.key;
                                                                        int
                                                                        passCount =
                                                                            entry.value;
                                                                        int
                                                                        maxCount = _resortHomeViewModel
                                                                            .resortHomeModel
                                                                            .timeInfo_maxCount;
                                                                        double
                                                                        barHeightRatio =
                                                                            passCount /
                                                                            maxCount;
                                                                        return Container(
                                                                          width:
                                                                              30,
                                                                          child: Column(
                                                                            mainAxisAlignment:
                                                                                MainAxisAlignment.end,
                                                                            children: [
                                                                              AutoSizeText(
                                                                                passCount !=
                                                                                        0
                                                                                    ? '$passCount'
                                                                                    : '',
                                                                                style: SDSTextStyle.bold.copyWith(
                                                                                  fontSize: 12,
                                                                                  color: SDSColor.gray900,
                                                                                ),
                                                                                minFontSize: 6,
                                                                                maxLines: 1,
                                                                                overflow: TextOverflow.visible,
                                                                              ),
                                                                              Padding(
                                                                                padding: EdgeInsets.only(
                                                                                  top: 4,
                                                                                ),
                                                                                child: Container(
                                                                                  width: 16,
                                                                                  height:
                                                                                      100 *
                                                                                      barHeightRatio,
                                                                                  decoration: BoxDecoration(
                                                                                    color: SDSColor.gray200,
                                                                                    borderRadius: BorderRadius.only(
                                                                                      topRight: Radius.circular(
                                                                                        4,
                                                                                      ),
                                                                                      topLeft: Radius.circular(
                                                                                        4,
                                                                                      ),
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                              Padding(
                                                                                padding: const EdgeInsets.only(
                                                                                  top: 8,
                                                                                ),
                                                                                child: Container(
                                                                                  width: 20,
                                                                                  child: Text(
                                                                                    slotName,
                                                                                    style: SDSTextStyle.regular.copyWith(
                                                                                      fontSize: 11,
                                                                                      color: SDSColor.gray600,
                                                                                      height: 1.2,
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        );
                                                                      }).toList(),
                                                                    ),
                                                                  ),
                                                                ),
                                                              if (_resortHomeViewModel
                                                                      .resortHomeModel
                                                                      .dailyTotalCount ==
                                                                  0)
                                                                Center(
                                                                  child: Padding(
                                                                    padding:
                                                                        const EdgeInsets.only(
                                                                          bottom:
                                                                              30,
                                                                        ),
                                                                    child: Column(
                                                                      children: [
                                                                        Image.asset(
                                                                          'assets/imgs/icons/icon_nodata.png',
                                                                          fit: BoxFit
                                                                              .cover,
                                                                          width:
                                                                              72,
                                                                          height:
                                                                              72,
                                                                        ),
                                                                        Text(
                                                                          '라이딩 기록이 없어요',
                                                                          style: SDSTextStyle.regular.copyWith(
                                                                            fontSize:
                                                                                14,
                                                                            color:
                                                                                SDSColor.gray600,
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                      ],
                                                    ),

                                                  if (_resortHomeViewModel
                                                          .resortHomeModel
                                                          .slopeCountInfoToday
                                                          .length ==
                                                      0)
                                                    Center(
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              bottom: 30,
                                                            ),
                                                        child: Column(
                                                          children: [
                                                            Image.asset(
                                                              'assets/imgs/icons/icon_nodata.png',
                                                              fit: BoxFit.cover,
                                                              width: 72,
                                                              height: 72,
                                                            ),
                                                            Text(
                                                              '라이딩 기록이 없어요',
                                                              style: SDSTextStyle
                                                                  .regular
                                                                  .copyWith(
                                                                    fontSize:
                                                                        14,
                                                                    color: SDSColor
                                                                        .gray600,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                            // 구분선
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 30,
                                bottom: 30,
                              ),
                              child: Container(
                                width: _size.width,
                                height: 10,
                                color: SDSColor.gray50,
                              ),
                            ),
                            // 둘러보기
                            Padding(
                              padding: EdgeInsets.only(right: 20, left: 20),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    '이런 서비스는 어때요?',
                                    style: SDSTextStyle.extraBold.copyWith(
                                      fontSize: 15,
                                      color: SDSColor.gray900,
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.only(
                                      left: 2,
                                      bottom: 2,
                                    ),
                                    child: Text(
                                      '\u{1F600}',
                                      style: SDSTextStyle.extraBold.copyWith(
                                        fontSize: 19,
                                        color: SDSColor.gray900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.only(
                                right: 16,
                                left: 16,
                                top: 12,
                                bottom: 20,
                              ),
                              child: Column(
                                children: [
                                  // GestureDetector(
                                  //   onTap: () async {
                                  //     Get.toNamed(AppRoutes.eventPage);
                                  //     if (_eventAlarmViewModel.hasNewEventTab.value) {
                                  //       await _eventAlarmViewModel.markEventTabAsRead();
                                  //     }
                                  //   },
                                  //   child: Padding(
                                  //     padding: EdgeInsets.only(bottom : 10),
                                  //     child: Container(
                                  //       width: _size.width - 32,
                                  //       decoration: BoxDecoration(
                                  //         color: SDSColor.snowliveWhite,
                                  //         borderRadius: BorderRadius.circular(16),
                                  //         border: Border.all(width: 1, color: SDSColor.gray100),
                                  //       ),
                                  //       child: Padding(
                                  //         padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  //         child: Column(
                                  //           children: [
                                  //             Row(
                                  //               crossAxisAlignment: CrossAxisAlignment.center,
                                  //               children: [
                                  //                 ExtendedImage.asset(
                                  //                   'assets/imgs/imgs/img_slmk_home_banner_5.png',
                                  //                   width: 56,
                                  //                 ),
                                  //                 SizedBox(width: 12),
                                  //                 Expanded(
                                  //                   child: Column(
                                  //                     crossAxisAlignment: CrossAxisAlignment.start,
                                  //                     children: [
                                  //                       Row(
                                  //                         children: [
                                  //                           Text(
                                  //                             '스키장 관련 이벤트와 소식을 한눈에!',
                                  //                             style: SDSTextStyle.bold.copyWith(
                                  //                               fontSize: 14,
                                  //                               color: SDSColor.gray900,
                                  //                             ),
                                  //                           ),
                                  //                           if (_eventAlarmViewModel.hasNewEventTab.value)
                                  //                             Padding(
                                  //                               padding: EdgeInsets.only(left: 6),
                                  //                               child: Container(
                                  //                                 width: 6,
                                  //                                 height: 6,
                                  //                                 decoration: BoxDecoration(
                                  //                                   color: Color(0xFFD6382B),
                                  //                                   borderRadius: BorderRadius.circular(6),
                                  //                                 ),
                                  //                               ),
                                  //                             ),
                                  //                         ],
                                  //                       ),
                                  //                       Text(
                                  //                         '이벤트·소식 둘러보기',
                                  //                         style: SDSTextStyle.regular.copyWith(
                                  //                           fontSize: 13,
                                  //                           color: SDSColor.gray500,
                                  //                         ),
                                  //                       ),
                                  //                     ],
                                  //                   ),
                                  //                 ),
                                  //               ],
                                  //             ),
                                  //           ],
                                  //         ),
                                  //       ),
                                  //     ),
                                  //   ),
                                  // ),
                                  GestureDetector(
                                    onTap: () async {
                                      await otherShare(
                                        contents:
                                            'https://www.instagram.com/snowlive_official/#',
                                      );
                                    },
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 10),
                                      child: Container(
                                        width: _size.width - 32,
                                        decoration: BoxDecoration(
                                          color: SDSColor.snowliveWhite,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            width: 1,
                                            color: SDSColor.gray100,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  ExtendedImage.asset(
                                                    'assets/imgs/imgs/img_slmk_home_banner_4.png',
                                                    width: 56,
                                                  ),
                                                  SizedBox(width: 12),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '스노우라이브 소식은 인스타그램에서!',
                                                        style: SDSTextStyle.bold
                                                            .copyWith(
                                                              fontSize: 14,
                                                              color: SDSColor
                                                                  .gray900,
                                                            ),
                                                      ),
                                                      Text(
                                                        '스노우라이브 인스타 프로필 방문하기',
                                                        style: SDSTextStyle
                                                            .regular
                                                            .copyWith(
                                                              fontSize: 13,
                                                              color: SDSColor
                                                                  .gray500,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // GestureDetector(
                                  //   onTap: (){
                                  //     // 스라마켓 탭 클릭 시 별도 처리
                                  //     FirebaseAnalytics.instance.logEvent(
                                  //       name: 'visit_slmk',
                                  //       parameters: {
                                  //         'user_id': _userViewModel.user.user_id,
                                  //         'user_name': _userViewModel.user.display_name,
                                  //       },
                                  //     );
                                  //
                                  //     Get.to(() => SlmkScreen());
                                  //
                                  //     return; // 🔥 슬마켓은 PageView 이동 방지
                                  //   },
                                  //   child: Padding(
                                  //     padding: EdgeInsets.only(bottom : 10),
                                  //     child: Container(
                                  //       width: _size.width - 32,
                                  //       decoration: BoxDecoration(
                                  //         color: SDSColor.snowliveWhite,
                                  //         borderRadius: BorderRadius.circular(16),
                                  //         border: Border.all(width: 1, color: SDSColor.gray100),
                                  //       ),
                                  //       child: Padding(
                                  //         padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  //         child: Column(
                                  //           children: [
                                  //             Row(
                                  //               crossAxisAlignment: CrossAxisAlignment.center,
                                  //                 children: [
                                  //                   ExtendedImage.asset(
                                  //                     'assets/imgs/imgs/img_slmk_home_banner_1.png',
                                  //                     width: 56,
                                  //                   ),
                                  //                   SizedBox(width: 12),
                                  //                   Column(
                                  //                     crossAxisAlignment: CrossAxisAlignment.start,
                                  //                     children: [
                                  //                       Text(
                                  //                         '2526 신상 의류와 장비를 둘러보세요',
                                  //                         style: SDSTextStyle.bold.copyWith(
                                  //                           fontSize: 14,
                                  //                           color: SDSColor.gray900,
                                  //                         ),
                                  //                       ),
                                  //                       Text(
                                  //                         '스노우라이브 마켓 둘러보기',
                                  //                         style: SDSTextStyle.regular.copyWith(
                                  //                           fontSize: 13,
                                  //                           color: SDSColor.gray500,
                                  //                         ),
                                  //                       ),
                                  //                     ],
                                  //                   ),
                                  //                 ],
                                  //             ),
                                  //           ],
                                  //         ),
                                  //       ),
                                  //     ),
                                  //   ),
                                  // ),
                                  GestureDetector(
                                    onTap: () async {
                                      if (_userViewModel.user.crew_id == null) {
                                        CustomFullScreenDialog.showDialog();
                                        await _userViewModel
                                            .updateUserModel_api(
                                              _userViewModel.user.user_id,
                                            );
                                        CustomFullScreenDialog.cancelDialog();
                                        if (_userViewModel.user.crew_id !=
                                            null) {
                                          Get.toNamed(AppRoutes.crewMain);
                                          // 병렬 호출로 로딩 시간 단축
                                          await Future.wait([
                                            _crewMemberListViewModel
                                                .fetchCrewMembers(
                                                  crewId: _userViewModel
                                                      .user
                                                      .crew_id,
                                                ),
                                            _crewDetailViewModel
                                                .fetchCrewDetail(
                                                  _userViewModel.user.crew_id,
                                                  _friendDetailViewModel
                                                      .seasonDate,
                                                ),
                                          ]);
                                        } else if (_userViewModel
                                                .user
                                                .crew_id ==
                                            null) {
                                          Get.toNamed(
                                            AppRoutes.onBoardingCrewMain,
                                          );
                                        }
                                      } else {
                                        Get.toNamed(AppRoutes.crewMain);
                                        // 병렬 호출로 로딩 시간 단축
                                        await Future.wait([
                                          _crewMemberListViewModel
                                              .fetchCrewMembers(
                                                crewId:
                                                    _userViewModel.user.crew_id,
                                              ),
                                          _crewDetailViewModel.fetchCrewDetail(
                                            _userViewModel.user.crew_id,
                                            _friendDetailViewModel.seasonDate,
                                          ),
                                        ]);
                                        print(
                                          RankingFilter_season
                                              .values
                                              .first
                                              .dbSeason,
                                        );
                                      }
                                    },
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 10),
                                      child: Container(
                                        width: _size.width - 32,
                                        decoration: BoxDecoration(
                                          color: SDSColor.snowliveWhite,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            width: 1,
                                            color: SDSColor.gray100,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  ExtendedImage.asset(
                                                    'assets/imgs/imgs/img_slmk_home_banner_3.png',
                                                    width: 56,
                                                  ),
                                                  SizedBox(width: 12),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '친구들과 크루를 만들어 크루 랭킹 도전하자!',
                                                        style: SDSTextStyle.bold
                                                            .copyWith(
                                                              fontSize: 14,
                                                              color: SDSColor
                                                                  .gray900,
                                                            ),
                                                      ),
                                                      Text(
                                                        '라이브크루 둘러보기',
                                                        style: SDSTextStyle
                                                            .regular
                                                            .copyWith(
                                                              fontSize: 13,
                                                              color: SDSColor
                                                                  .gray500,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 90),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 오늘의 라이딩 기록 카드 다이얼로그 표시
  Future<void> _showTodayRidingCard() async {
    try {
      CustomFullScreenDialog.showDialog();

      // 오늘 날짜 구하기 (yyyy-MM-dd 형식)
      final now = DateTime.now();
      final today =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      // 데일리 카드 리스트 가져오기
      final dailyCards = await _ridingCardViewModel
          .fetchDailyRidingCardListByUserId(_userViewModel.user.user_id);

      CustomFullScreenDialog.cancelDialog();

      // 오늘 날짜의 카드 찾기
      final todayCard = dailyCards.firstWhereOrNull(
        (card) => card.date == today,
      );

      if (todayCard != null) {
        // DailyRidingCard를 LiveOffSummaryModel로 변환
        final summary = LiveOffSummaryModel(
          userId: todayCard.userId ?? _userViewModel.user.user_id,
          withinBoundary: false,
          revealWb: true,
          date: todayCard.date ?? today,
          weekday: todayCard.weekday ?? '',
          displayName: _userViewModel.user.display_name ?? '',
          profileImageUrlUser: _userViewModel.user.profile_image_url_user ?? '',
          totalSlopeCount: todayCard.totalSlopeCount ?? 0,
          slopeCountsByName: todayCard.slopeCountsByName ?? {},
          mostRiddenSlope: todayCard.mostRiddenSlope ?? '',
          mostRiddenCount: todayCard.mostRiddenCount ?? 0,
          topSpeed: todayCard.topSpeed ?? 0,
          avgSpeed: todayCard.avgSpeed ?? 0,
          totalDistance: todayCard.totalDistance ?? 0,
          avgSlope: todayCard.avgSlope ?? 0,
          riderTitle: todayCard.riderTitle ?? '',
        );

        // 라이브오프 요약 다이얼로그 표시
        await showLiveOffSummaryDialog(summary);
      } else {
        Get.snackbar(
          '알림',
          '오늘의 기록 카드가 없습니다.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: SDSColor.gray900.withOpacity(0.9),
          colorText: Colors.white,
          duration: Duration(seconds: 2),
        );
      }
    } catch (e) {
      CustomFullScreenDialog.cancelDialog();
      print('❌ 오늘의 기록 카드 조회 오류: $e');
    }
  }
}
