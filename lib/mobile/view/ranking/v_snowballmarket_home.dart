import 'dart:async';
import 'package:com.snowlive/core/util/snowball_images.dart';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendDetail.dart';
import 'package:com.snowlive/mobile/view/ranking/w_snowball_shop_item_grid.dart';
import 'package:com.snowlive/mobile/viewmodel/ranking/vm_snowball.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SnowballMarketHomeView extends StatefulWidget {
  @override
  State<SnowballMarketHomeView> createState() => _SnowballMarketHomeViewState();
}

class _SnowballMarketHomeViewState extends State<SnowballMarketHomeView> {
  SnowballShopViewModel _snowballShopViewModel = Get.find<SnowballShopViewModel>();
  FriendDetailViewModel _friendDetailViewModel = Get.find<FriendDetailViewModel>();
  UserViewModel _userViewModel = Get.find<UserViewModel>();

  bool _isRefreshing = false;
  Timer? _timer;
  String _days = '00';
  String _hours = '00';
  String _minutes = '00';
  DateTime? _currentEndTime;

  String generateRandomString(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final rand = Random.secure();
    return List.generate(length, (_) => chars[rand.nextInt(chars.length)]).join();
  }


  /// '눈송이 상점 참여 방법' 탭 → 눈송이 모으기 / 상점 이용하기 안내 바텀시트
  void _openGuideBottomSheet(BuildContext context) {
    final Size _size = MediaQuery.of(context).size;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,       // 아래로 밀어서 닫기
      isDismissible: true,    // 바깥 탭으로도 닫기
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          width: double.infinity, // 바텀싯은 화면 양옆 꽉 차게
          constraints: BoxConstraints(maxHeight: _size.height * 0.85),
          decoration: const BoxDecoration(
            color: Color(0xFF0F1A2B),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 핸들·제목은 스크롤 밖에 둬서 아래로 밀면 바텀시트가 닫히게 한다
                // (스크롤뷰 안에 있으면 드래그가 스크롤에 먹혀 닫히지 않음).
                const SizedBox(height: 12),
                Container(
                  height: 4,
                  width: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                Text('눈송이 상점 참여 방법',
                  style: SDSTextStyle.bold.copyWith(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 20),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                  Container(
                      width: _size.width - 48, // 박스는 좌우 24씩 여백
                      decoration: BoxDecoration(
                        color: Color(0xFF18273E),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 30, horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                  height: 60,
                                ),
                                SizedBox(width: 6,),
                                snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                  height: 60,
                                ),
                              ],
                          ),
                          Padding(
                            padding: EdgeInsets.only(bottom: 8, top: 16),
                            child: Text('눈송이 모으기',
                              style: SDSTextStyle.bold.copyWith(
                                  color: Color(0xFFFFFFFF),
                                  fontSize: 16,
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text('라이브를 켜고 휘닉스 파크에서 라이딩 시 일정 확률로\n하얀 눈송이 혹은 황금 눈송이를 획득할 수 있어요!',
                              style: SDSTextStyle.regular.copyWith(
                                  color: Color(0xFFFFFFFF).withOpacity(0.6),
                                  fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text('단, 황금 눈송이는 1시간에 한 번 랜덤으로 등장해요.\n황금 눈송이가 내리는 위치는 매시 정각마다\n눈송이 상점에서 알려드릴게요.',
                              style: SDSTextStyle.regular.copyWith(
                                color: Color(0xFFBDD7FF),
                                fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    )
                  ),
                  SizedBox(height: 16),
                  Container(
                      width: _size.width - 48,
                      decoration: BoxDecoration(
                        color: Color(0xFF18273E),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 30, horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_store_banner.png',
                              height: 100,
                            ),
                            Padding(
                              padding: EdgeInsets.only(bottom: 8, top: 16),
                              child: Text('눈송이 상점 이용하기',
                                style: SDSTextStyle.bold.copyWith(
                                  color: Color(0xFFFFFFFF),
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text('1. 앱에서 모은 눈송이 확인\n2. 호크 리프트 옆 눈송이 상점 부스 방문\n3. 눈송이로 확률 게임 참여 → 경품 현장 수령!',
                                style: SDSTextStyle.regular.copyWith(
                                  color: Color(0xFFFFFFFF).withOpacity(0.6),
                                  fontSize: 13,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text('*경품 목록은 스노우라이브 앱에서 지금 바로 확인해보세요!',
                                style: SDSTextStyle.regular.copyWith(
                                  color: Color(0xFFBDD7FF),
                                  fontSize: 13,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      )
                  ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }


  //TODO: Select Store**************************************************




  @override
  void initState() {
    super.initState();
    // 경품 그리드(일반 상점 목록) 첫 페이지
    _snowballShopViewModel.fetchSnowballShop(isTierOnly: false, isForMission: false);
  }

  /// 스크롤 끝에 가까워지면 경품 다음 페이지를 이어 받는다.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
      final nextUrl = _snowballShopViewModel.nextPageUrlShop;
      if (nextUrl.isNotEmpty && !_snowballShopViewModel.isMoreLoading.value) {
        _snowballShopViewModel.fetchSnowballShop(
          isTierOnly: false,
          isForMission: false,
          url: nextUrl,
        );
      }
    }
    return false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(DateTime endTime) {
    _timer?.cancel();
    _currentEndTime = endTime;

    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        _updateRemainingTime(endTime);
      });
    });
  }

  void _updateRemainingTime(DateTime endTime) {
    final currentTime = DateTime.now();
    final difference = endTime.difference(currentTime);

    if (difference.isNegative) {
      _days = '00';
      _hours = '00';
      _minutes = '00';
      _timer?.cancel();
    } else {
      _days = _twoDigits(difference.inDays);
      _hours = _twoDigits(difference.inHours.remainder(24));
      _minutes = _twoDigits(difference.inMinutes.remainder(60));
    }
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {

    Size _size = MediaQuery.of(context).size;

    return Obx(() => Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1D242E), // 위쪽
            Color(0xFF030C19), // 아래쪽
          ],
        ),
      ),
      child: SafeArea(
        child: Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.transparent, // Scaffold 기본 배경 투명 처리
            appBar: PreferredSize(
              preferredSize: Size.fromHeight(44),
              child: AppBar(
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                backgroundColor: Colors.transparent,
                leading: Padding(
          padding: EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Get.back(),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg', width: 26, height: 26, colorFilter: ColorFilter.mode(SDSColor.snowliveWhite, BlendMode.srcIn)),
            highlightColor: Colors.transparent,
          ),
        ),
              ),
            ),
            body:
            _snowballShopViewModel.loadingEntrance == true

                ? Center(
              child: Container(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 4,
                  backgroundColor: SDSColor.gray100,
                  color: SDSColor.gray300.withOpacity(0.6),
                ),
              ),
            )
                : Stack(
              children: [
                Positioned.fill(
                  child: RefreshIndicator(
                    strokeWidth: 2,
                    edgeOffset: -40,
                    displacement: 40,
                    backgroundColor: SDSColor.snowliveBlue,
                    color: SDSColor.snowliveWhite,
                    onRefresh: () async{
                      _snowballShopViewModel.loadingEntrance = true;
                      await _snowballShopViewModel.fetchSnowballHomeData();
                      await _snowballShopViewModel.getInfo_snowballMarket();
                      _snowballShopViewModel.loadingEntrance = false;
                      await _snowballShopViewModel.fetchSnowballShop(isTierOnly: false, isForMission: false);
                      await _snowballShopViewModel.getInfo_snowballMarket_notice_gold();
                      await _snowballShopViewModel.fetchUserSnowballRecords();

                    },
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                    child: ListView(
                      padding: EdgeInsets.only(top: 16, bottom: 16),
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              child: Column(
                                children: [
                                  snowImage('assets/imgs/imgs/snowballShop/img_snowballshop_store.png',
                                      width: _size.width
                                  ),
                                ],
                              ),
                            ),
                            //상단 일러 이미지 영역
                            Positioned(
                              top: 16, // 이미지 상단에서 얼마나 띄울지 (필요시 조정)
                              left: 0,
                              right: 0,
                              child: Center(
                                child: snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_store_title.png',
                                  height: 95, // 크기 조정
                                ),
                              ),
                            ),
                            Positioned(
                              top: 118,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Text('휘닉스 파크에서 눈송이를 찾아라!',
                                  style: SDSTextStyle.bold.copyWith(
                                    fontSize: 15,
                                    color: Colors.white
                                  ),

                                ),
                              ),
                            ),
                            //상단 눈송이 보유 현황
                            Positioned(
                              top: 154,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // ✅ 하얀 눈송이 박스
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.5),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(width: 1, color: SDSColor.snowliveWhite.withOpacity(0.2),),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                            height: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '하얀 눈송이',
                                            style: SDSTextStyle.regular.copyWith(
                                              color: Colors.white.withOpacity(0.7), // ✅ 투명도 70%
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${_snowballShopViewModel.summary[0].remaining}',
                                            style: SDSTextStyle.regular.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(width: 5), // 두 박스 사이 간격

                                    // ✅ 황금 눈송이 박스
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.5),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(width: 1, color: SDSColor.snowliveWhite.withOpacity(0.2),),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                            height: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '황금 눈송이',
                                            style: SDSTextStyle.regular.copyWith(
                                              color: Colors.white.withOpacity(0.7), // ✅ 투명도 70%
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${_snowballShopViewModel.summary[1].remaining}',
                                            style: SDSTextStyle.regular.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            //상단 황금 눈송이 출몰 공지
                            Positioned(
                              bottom: -10,
                              left: 0,
                              right: 0,
                              child: Obx(() {
                                final data = _snowballShopViewModel.infoData_snowballShop_notice_gold.value;
                                if (data == null || data.isEmpty) {
                                  return Center(
                                    child: Text(
                                      '황금 눈송이 소식이 아직 없네요..',
                                      style: SDSTextStyle.regular.copyWith(color: Colors.white, fontSize: 13),
                                    ),
                                  );
                                }

                                final ment = data['ment'] ?? '';
                                final displayText = ment.isEmpty
                                    ? '황금 눈송이 소식이 아직 없네요..'
                                    : '$ment';

                                return Center(
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.only(left: 50),
                                        child: snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_bubble.png',
                                            width: 17
                                        ),
                                      ),
                                      IntrinsicWidth(
                                        child: Container(
                                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                                          decoration: BoxDecoration(
                                            color: SDSColor.snowliveWhite,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            displayText,
                                            style: SDSTextStyle.bold.copyWith(color: SDSColor.snowliveBlack, fontSize: 13),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                        SizedBox(height: 20,),
                        Column(
                          children: [
                            //브랜드 미션 이미지 (어드민 'brand_mission_visible'=false면 숨김)
                            if ((_snowballShopViewModel.infoData_snowballShop.value?['brand_mission_visible'] ?? true) != false)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 30),
                              child: Column(
                                children: [
                                  SizedBox(height: 60,),
                                  Text('브랜드 미션',
                                  style: TextStyle(
                                    color: Color(0xFFFFFFFF),
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold
                                  ),
                                  ),
                                  Text('주어진 미션을 빠르게 완수하고,',
                                    style: TextStyle(
                                        color: Color(0xFFFFFFFF).withOpacity(0.6),
                                        fontSize: 13
                                    ),
                                  ),
                                  Text('25/26 신상 의류의 주인이 될 기회를 잡아라!',
                                    style: TextStyle(
                                        color: Color(0xFFFFFFFF).withOpacity(0.6),
                                        fontSize: 13
                                    ),
                                  ),
                                  SizedBox(height: 10,),
                                  GestureDetector(
                                    onTap: () async{
                                      CustomFullScreenDialog.showDialog();
                                      await _snowballShopViewModel.fetchSnowballHomeData();
                                      await _snowballShopViewModel.fetchMissionStatus();
                                      CustomFullScreenDialog.cancelDialog();
                                      Get.toNamed(AppRoutes.snowballMarketBrandShop);
                                    },
                                    child: snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_store_brand.png',
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 20, right: 40, left: 40),
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        CustomFullScreenDialog.showDialog();
                                        await _snowballShopViewModel.fetchSnowballHomeData();
                                        await _snowballShopViewModel.fetchMissionStatus();
                                        CustomFullScreenDialog.cancelDialog();
                                        Get.toNamed(AppRoutes.snowballMarketBrandShop);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.only(top: 10, bottom: 10, left: 16, right: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '브랜드 미션 보러가기',
                                            style: SDSTextStyle.extraBold.copyWith(
                                              color: Colors.black,
                                              fontSize: 13,
                                            ),
                                          ),
                                          SizedBox(width: 10,),
                                          snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_arrow_b.png',
                                            width: 16,
                                            height: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            //눈송이 획득 실시간 현황
                            Column(
                              children: [
                                SizedBox(height: 48),
                                // 내가 획득한 눈송이_내용+바텀시트
                                Text('내가 획득한 눈송이',
                                  style: TextStyle(
                                      color: Color(0xFFFFFFFF),
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold
                                  ),
                                ),
                                SizedBox(height: 16),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Column(
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          showModalBottomSheet(
                                            isDismissible: true,
                                            context: context,
                                            isScrollControlled: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (BuildContext context) {
                                              return GestureDetector(
                                                behavior: HitTestBehavior.opaque, // 화면 바깥 클릭 감지
                                                onTap: () {
                                                  Navigator.of(context).pop(); // 바텀시트 닫기
                                                },
                                                child: Stack(
                                                  children: [
                                                    GestureDetector(
                                                      onTap: () {}, // 내부 터치는 닫히지 않게 처리
                                                      child: DraggableScrollableSheet(
                                                        initialChildSize: 0.66, // 화면 높이의 2/3
                                                        maxChildSize: 0.9,
                                                        minChildSize: 0.4,
                                                        builder: (_, controller) {
                                                          return Container(
                                                            decoration: BoxDecoration(
                                                                color: SDSColor.snowliveWhite,
                                                                borderRadius: BorderRadius.only(topRight: Radius.circular(20), topLeft: Radius.circular(20))
                                                            ),
                                                            padding: EdgeInsets.only(top: 16),
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              children: [
                                                                Padding(
                                                                  padding: const EdgeInsets.only(bottom: 20),
                                                                  child: Center(
                                                                    child: Container(
                                                                      height: 4,
                                                                      width: 36,
                                                                      decoration: BoxDecoration(
                                                                        borderRadius: BorderRadius.circular(10),
                                                                        color: SDSColor.gray200,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                                Center(
                                                                  child: Column(
                                                                    children: [
                                                                      Text(
                                                                        '내가 획득한 눈송이',
                                                                        style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                SizedBox(height: 20,),
                                                                Expanded(
                                                                  child: ListView.builder(
                                                                    controller: controller,
                                                                    itemCount: _snowballShopViewModel.userSnowballRecords.length,
                                                                    itemBuilder: (context, index) {
                                                                      final item = _snowballShopViewModel.userSnowballRecords[index];
                                                                      final String passTimeString = item.passTime ?? DateTime.now().toIso8601String();
                                                                      final DateTime datetime = DateTime.parse(passTimeString);

                                                                      final formattedDatetime =
                                                                          "${datetime.year.toString().padLeft(4, '0')}-${datetime.month.toString().padLeft(2, '0')}-${datetime.day.toString().padLeft(2, '0')} "
                                                                          "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}:${datetime.second.toString().padLeft(2, '0')}";

                                                                      final color = item.color;
                                                                      final slope = item.slopeName;

                                                                      return Padding(
                                                                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                                                                        child: Row(
                                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                                          children: [
                                                                            // 텍스트 정보
                                                                            Expanded(
                                                                              child: Column(
                                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                                children: [
                                                                                  Row(
                                                                                    children: [
                                                                                      (item.color == '하얀')
                                                                                          ? snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                                                                        height: 20,
                                                                                      )
                                                                                          : snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                                                        height: 20,
                                                                                      ),
                                                                                      SizedBox(
                                                                                        width: 4,
                                                                                      ),
                                                                                      Text(
                                                                                        '$slope에서 $color 눈송이 1개를 획득했습니다.',
                                                                                        style: SDSTextStyle.regular.copyWith(
                                                                                          color: SDSColor.gray900,
                                                                                          fontSize: 14,
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                  Text(
                                                                                    formattedDatetime,
                                                                                    style: SDSTextStyle.regular.copyWith(
                                                                                      color: SDSColor.gray500,
                                                                                      fontSize: 13,
                                                                                    ),
                                                                                  ),
                                                                                ],
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      );
                                                                    },
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          );
                                        },
                                        child: Container(
                                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(8),
                                            image: DecorationImage(
                                              image: snowImageProvider('assets/imgs/imgs/snowballShop/icon_snowballshop_store_box_1.png'),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              if (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                Padding(
                                                  padding: const EdgeInsets.only(right: 6),
                                                  child: snowImage(
                                                    _snowballShopViewModel.userSnowballRecords[0].color == '하얀'
                                                        ? 'assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png'
                                                        : 'assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                    height: 20,
                                                  ),
                                                ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _snowballShopViewModel.userSnowballRecords.isNotEmpty
                                                          ? '${_snowballShopViewModel.userSnowballRecords[0].slopeName}에서 ${_snowballShopViewModel.userSnowballRecords[0].color} 눈송이 1개 획득'
                                                          : '아직 획득한 눈송이가 없어요!',
                                                      style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack, fontSize: 14),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                  ? Text(
                                                    () {
                                                  if (_snowballShopViewModel.userSnowballRecords.isNotEmpty) {
                                                    final passTimeString = _snowballShopViewModel.userSnowballRecords[0].passTime ?? DateTime.now().toIso8601String();
                                                    final datetime = DateTime.parse(passTimeString);
                                                    final formattedDatetime =
                                                        "${datetime.month.toString().padLeft(2, '0')}.${datetime.day.toString().padLeft(2, '0')} "
                                                        "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}";
                                                    return formattedDatetime;
                                                  } else {
                                                    return '';
                                                  }
                                                }(),
                                                style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack.withOpacity(0.4), fontSize: 12),
                                              )
                                                  : Container(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if(_snowballShopViewModel.userSnowballRecords.length >1)
                                      Column(
                                        children: [
                                          SizedBox(height: 8,),
                                          GestureDetector(
                                            onTap: () {
                                              showModalBottomSheet(
                                                isDismissible: true,
                                                context: context,
                                                isScrollControlled: true,
                                                backgroundColor: Colors.transparent,
                                                builder: (BuildContext context) {
                                                  return GestureDetector(
                                                    behavior: HitTestBehavior.opaque, // 화면 바깥 클릭 감지
                                                    onTap: () {
                                                      Navigator.of(context).pop(); // 바텀시트 닫기
                                                    },
                                                    child: Stack(
                                                      children: [
                                                        GestureDetector(
                                                          onTap: () {}, // 내부 터치는 닫히지 않게 처리
                                                          child: DraggableScrollableSheet(
                                                            initialChildSize: 0.66, // 화면 높이의 2/3
                                                            maxChildSize: 0.9,
                                                            minChildSize: 0.4,
                                                            builder: (_, controller) {
                                                              return Container(
                                                                decoration: BoxDecoration(
                                                                    color: SDSColor.snowliveWhite,
                                                                    borderRadius: BorderRadius.only(topRight: Radius.circular(20), topLeft: Radius.circular(20))
                                                                ),
                                                                padding: EdgeInsets.only(top: 16),
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Padding(
                                                                      padding: const EdgeInsets.only(bottom: 20),
                                                                      child: Center(
                                                                        child: Container(
                                                                          height: 4,
                                                                          width: 36,
                                                                          decoration: BoxDecoration(
                                                                            borderRadius: BorderRadius.circular(10),
                                                                            color: SDSColor.gray200,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    Center(
                                                                      child: Column(
                                                                        children: [
                                                                          Text(
                                                                            '내가 획득한 눈송이',
                                                                            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                    SizedBox(height: 20,),
                                                                    Expanded(
                                                                      child: ListView.builder(
                                                                        controller: controller,
                                                                        itemCount: _snowballShopViewModel.userSnowballRecords.length,
                                                                        itemBuilder: (context, index) {
                                                                          final item = _snowballShopViewModel.userSnowballRecords[index];
                                                                          final String passTimeString = item.passTime ?? DateTime.now().toIso8601String();
                                                                          final DateTime datetime = DateTime.parse(passTimeString);

                                                                          final formattedDatetime =
                                                                              "${datetime.year.toString().padLeft(4, '0')}-${datetime.month.toString().padLeft(2, '0')}-${datetime.day.toString().padLeft(2, '0')} "
                                                                              "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}:${datetime.second.toString().padLeft(2, '0')}";

                                                                          final color = item.color;
                                                                          final slope = item.slopeName;

                                                                          return Padding(
                                                                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                                                                            child: Row(
                                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                                              children: [
                                                                                // 텍스트 정보
                                                                                Expanded(
                                                                                  child: Column(
                                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                                    children: [
                                                                                      Row(
                                                                                        children: [
                                                                                          (item.color == '하얀')
                                                                                              ? snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                                                                            height: 20,
                                                                                          )
                                                                                              : snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                                                            height: 20,
                                                                                          ),
                                                                                          SizedBox(
                                                                                            width: 4,
                                                                                          ),
                                                                                          Text(
                                                                                            '$slope에서 $color 눈송이 1개를 획득했습니다.',
                                                                                            style: SDSTextStyle.regular.copyWith(
                                                                                              color: SDSColor.gray900,
                                                                                              fontSize: 14,
                                                                                            ),
                                                                                          ),
                                                                                        ],
                                                                                      ),
                                                                                      Text(
                                                                                        formattedDatetime,
                                                                                        style: SDSTextStyle.regular.copyWith(
                                                                                          color: SDSColor.gray500,
                                                                                          fontSize: 13,
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          );
                                                                        },
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                            child: Container(
                                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8),
                                                image: DecorationImage(
                                                  image: snowImageProvider('assets/imgs/imgs/snowballShop/icon_snowballshop_store_box_1.png'),
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  if (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                    Padding(
                                                      padding: const EdgeInsets.only(right: 6),
                                                      child: snowImage(
                                                        _snowballShopViewModel.userSnowballRecords[1].color == '하얀'
                                                            ? 'assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png'
                                                            : 'assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                        height: 20,
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          _snowballShopViewModel.userSnowballRecords.isNotEmpty
                                                              ? '${_snowballShopViewModel.userSnowballRecords[1].slopeName}에서 ${_snowballShopViewModel.userSnowballRecords[1].color} 눈송이 1개 획득'
                                                              : '아직 획득한 눈송이가 없어요!',
                                                          style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack, fontSize: 14),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                      ? Text(
                                                        () {
                                                      if (_snowballShopViewModel.userSnowballRecords.isNotEmpty) {
                                                        final passTimeString = _snowballShopViewModel.userSnowballRecords[1].passTime ?? DateTime.now().toIso8601String();
                                                        final datetime = DateTime.parse(passTimeString);
                                                        final formattedDatetime =
                                                            "${datetime.month.toString().padLeft(2, '0')}.${datetime.day.toString().padLeft(2, '0')} "
                                                            "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}";
                                                        return formattedDatetime;
                                                      } else {
                                                        return '';
                                                      }
                                                    }(),
                                                    style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack.withOpacity(0.4), fontSize: 12),
                                                  )
                                                      : Container(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if(_snowballShopViewModel.userSnowballRecords.length >2)
                                      Column(
                                        children: [
                                          SizedBox(height: 8,),
                                          GestureDetector(
                                            onTap: () {
                                              showModalBottomSheet(
                                                isDismissible: true,
                                                context: context,
                                                isScrollControlled: true,
                                                backgroundColor: Colors.transparent,
                                                builder: (BuildContext context) {
                                                  return GestureDetector(
                                                    behavior: HitTestBehavior.opaque, // 화면 바깥 클릭 감지
                                                    onTap: () {
                                                      Navigator.of(context).pop(); // 바텀시트 닫기
                                                    },
                                                    child: Stack(
                                                      children: [
                                                        GestureDetector(
                                                          onTap: () {}, // 내부 터치는 닫히지 않게 처리
                                                          child: DraggableScrollableSheet(
                                                            initialChildSize: 0.66, // 화면 높이의 2/3
                                                            maxChildSize: 0.9,
                                                            minChildSize: 0.4,
                                                            builder: (_, controller) {
                                                              return Container(
                                                                decoration: BoxDecoration(
                                                                    color: SDSColor.snowliveWhite,
                                                                    borderRadius: BorderRadius.only(topRight: Radius.circular(20), topLeft: Radius.circular(20))
                                                                ),
                                                                padding: EdgeInsets.only(top: 16),
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Padding(
                                                                      padding: const EdgeInsets.only(bottom: 20),
                                                                      child: Center(
                                                                        child: Container(
                                                                          height: 4,
                                                                          width: 36,
                                                                          decoration: BoxDecoration(
                                                                            borderRadius: BorderRadius.circular(10),
                                                                            color: SDSColor.gray200,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    Center(
                                                                      child: Column(
                                                                        children: [
                                                                          Text(
                                                                            '내가 획득한 눈송이',
                                                                            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                    SizedBox(height: 20,),
                                                                    Expanded(
                                                                      child: ListView.builder(
                                                                        controller: controller,
                                                                        itemCount: _snowballShopViewModel.userSnowballRecords.length,
                                                                        itemBuilder: (context, index) {
                                                                          final item = _snowballShopViewModel.userSnowballRecords[index];
                                                                          final String passTimeString = item.passTime ?? DateTime.now().toIso8601String();
                                                                          final DateTime datetime = DateTime.parse(passTimeString);

                                                                          final formattedDatetime =
                                                                              "${datetime.year.toString().padLeft(4, '0')}-${datetime.month.toString().padLeft(2, '0')}-${datetime.day.toString().padLeft(2, '0')} "
                                                                              "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}:${datetime.second.toString().padLeft(2, '0')}";

                                                                          final color = item.color;
                                                                          final slope = item.slopeName;

                                                                          return Padding(
                                                                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                                                                            child: Row(
                                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                                              children: [
                                                                                // 텍스트 정보
                                                                                Expanded(
                                                                                  child: Column(
                                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                                    children: [
                                                                                      Row(
                                                                                        children: [
                                                                                          (item.color == '하얀')
                                                                                              ? snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                                                                            height: 20,
                                                                                          )
                                                                                              : snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                                                            height: 20,
                                                                                          ),
                                                                                          SizedBox(
                                                                                            width: 4,
                                                                                          ),
                                                                                          Text(
                                                                                            '$slope에서 $color 눈송이 1개를 획득했습니다.',
                                                                                            style: SDSTextStyle.regular.copyWith(
                                                                                              color: SDSColor.gray900,
                                                                                              fontSize: 14,
                                                                                            ),
                                                                                          ),
                                                                                        ],
                                                                                      ),
                                                                                      Text(
                                                                                        formattedDatetime,
                                                                                        style: SDSTextStyle.regular.copyWith(
                                                                                          color: SDSColor.gray500,
                                                                                          fontSize: 13,
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          );
                                                                        },
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                            child: Container(
                                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8),
                                                image: DecorationImage(
                                                  image: snowImageProvider('assets/imgs/imgs/snowballShop/icon_snowballshop_store_box_1.png'),
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  if (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                    Padding(
                                                      padding: const EdgeInsets.only(right: 6),
                                                      child: snowImage(
                                                        _snowballShopViewModel.userSnowballRecords[2].color == '하얀'
                                                            ? 'assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png'
                                                            : 'assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                        height: 20,
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          _snowballShopViewModel.userSnowballRecords.isNotEmpty
                                                              ? '${_snowballShopViewModel.userSnowballRecords[2].slopeName}에서 ${_snowballShopViewModel.userSnowballRecords[2].color} 눈송이 1개 획득'
                                                              : '아직 획득한 눈송이가 없어요!',
                                                          style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack, fontSize: 14),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  (_snowballShopViewModel.userSnowballRecords.isNotEmpty)
                                                      ? Text(
                                                        () {
                                                      if (_snowballShopViewModel.userSnowballRecords.isNotEmpty) {
                                                        final passTimeString = _snowballShopViewModel.userSnowballRecords[2].passTime ?? DateTime.now().toIso8601String();
                                                        final datetime = DateTime.parse(passTimeString);
                                                        final formattedDatetime =
                                                            "${datetime.month.toString().padLeft(2, '0')}.${datetime.day.toString().padLeft(2, '0')} "
                                                            "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}";
                                                        return formattedDatetime;
                                                      } else {
                                                        return '';
                                                      }
                                                    }(),
                                                    style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack.withOpacity(0.4), fontSize: 12),
                                                  )
                                                      : Container(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 20,),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          // 새로고침 버튼
                                          ElevatedButton(
                                            onPressed: () async {
                                              if (_isRefreshing) return; // 이미 로딩 중이면 무시 (onPressed null 아님)
                                              setState(() => _isRefreshing = true);
                                              try {
                                                await _snowballShopViewModel.fetchUserSnowballRecords();
                                              } finally {
                                                setState(() => _isRefreshing = false);
                                              }
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF7C899D), // ✅ 색상 고정
                                              elevation: 0,
                                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                            ),
                                            child: SizedBox(
                                              width: 64, // ✅ 고정 크기 (텍스트 기준)
                                              height: 18,
                                              child: Center(
                                                child: AnimatedSwitcher(
                                                  duration: const Duration(milliseconds: 150),
                                                  transitionBuilder: (child, anim) =>
                                                      FadeTransition(opacity: anim, child: child),
                                                  child: _isRefreshing
                                                      ? SizedBox(
                                                    key: ValueKey('loading'),
                                                    width: 14,
                                                    height: 14,
                                                    child: Center(
                                                      child: LoadingAnimationWidget.waveDots(
                                                        color: SDSColor.snowliveWhite,
                                                        size: 15,
                                                      ),
                                                    ),
                                                  )
                                                      : Text(
                                                    '새로고침',
                                                    key: const ValueKey('text'),
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.white,
                                                      fontSize: 13,
                                                    ),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          // 자세히 보기 버튼
                                          ElevatedButton(
                                            onPressed: () {
                                              showModalBottomSheet(
                                                isDismissible: true,
                                                context: context,
                                                isScrollControlled: true,
                                                backgroundColor: Colors.transparent,
                                                builder: (BuildContext context) {
                                                  return GestureDetector(
                                                    behavior: HitTestBehavior.opaque, // 화면 바깥 클릭 감지
                                                    onTap: () {
                                                      Navigator.of(context).pop(); // 바텀시트 닫기
                                                    },
                                                    child: Stack(
                                                      children: [
                                                        GestureDetector(
                                                          onTap: () {}, // 내부 터치는 닫히지 않게 처리
                                                          child: DraggableScrollableSheet(
                                                            initialChildSize: 0.66, // 화면 높이의 2/3
                                                            maxChildSize: 0.9,
                                                            minChildSize: 0.4,
                                                            builder: (_, controller) {
                                                              return Container(
                                                                decoration: BoxDecoration(
                                                                    color: SDSColor.snowliveWhite,
                                                                    borderRadius: BorderRadius.only(topRight: Radius.circular(20), topLeft: Radius.circular(20))
                                                                ),
                                                                padding: EdgeInsets.only(top: 16),
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Padding(
                                                                      padding: const EdgeInsets.only(bottom: 20),
                                                                      child: Center(
                                                                        child: Container(
                                                                          height: 4,
                                                                          width: 36,
                                                                          decoration: BoxDecoration(
                                                                            borderRadius: BorderRadius.circular(10),
                                                                            color: SDSColor.gray200,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    Center(
                                                                      child: Column(
                                                                        children: [
                                                                          Text(
                                                                            '내가 획득한 눈송이',
                                                                            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                    SizedBox(height: 20,),
                                                                    (_snowballShopViewModel.userSnowballRecords.length > 0)
                                                                    ? Expanded(
                                                                      child: ListView.builder(
                                                                        controller: controller,
                                                                        itemCount: _snowballShopViewModel.userSnowballRecords.length,
                                                                        itemBuilder: (context, index) {
                                                                          final item = _snowballShopViewModel.userSnowballRecords[index];
                                                                          final String passTimeString = item.passTime ?? DateTime.now().toIso8601String();
                                                                          final DateTime datetime = DateTime.parse(passTimeString);

                                                                          final formattedDatetime =
                                                                              "${datetime.year.toString().padLeft(4, '0')}-${datetime.month.toString().padLeft(2, '0')}-${datetime.day.toString().padLeft(2, '0')} "
                                                                              "${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}:${datetime.second.toString().padLeft(2, '0')}";

                                                                          final color = item.color;
                                                                          final slope = item.slopeName;

                                                                          return Padding(
                                                                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                                                                            child: Row(
                                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                                              children: [
                                                                                // 텍스트 정보
                                                                                Expanded(
                                                                                  child: Column(
                                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                                    children: [
                                                                                      Row(
                                                                                        children: [
                                                                                          (item.color == '하얀')
                                                                                              ? snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_whiteball.png',
                                                                                            height: 20,
                                                                                          )
                                                                                              : snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_goldball.png',
                                                                                            height: 20,
                                                                                          ),
                                                                                          SizedBox(
                                                                                            width: 4,
                                                                                          ),
                                                                                          Text(
                                                                                            '$slope에서 $color 눈송이 1개를 획득했습니다.',
                                                                                            style: SDSTextStyle.regular.copyWith(
                                                                                              color: SDSColor.gray900,
                                                                                              fontSize: 14,
                                                                                            ),
                                                                                          ),
                                                                                        ],
                                                                                      ),
                                                                                      Text(
                                                                                        formattedDatetime,
                                                                                        style: SDSTextStyle.regular.copyWith(
                                                                                          color: SDSColor.gray500,
                                                                                          fontSize: 13,
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          );
                                                                        },
                                                                      ),
                                                                    )
                                                                    : Expanded(
                                                                      child: Center(
                                                                        child: Padding(
                                                                          padding: EdgeInsets.only(bottom: 100),
                                                                          child: Column(
                                                                            mainAxisAlignment: MainAxisAlignment.center,
                                                                            crossAxisAlignment: CrossAxisAlignment.center,
                                                                            children: [
                                                                              snowImage('assets/imgs/imgs/snowballShop/icon_snb_nodata.png',
                                                                                width: 80,
                                                                                height: 80,
                                                                              ),
                                                                              SizedBox(
                                                                                height: 6,
                                                                              ),
                                                                              Text('아직 획득한 눈송이가 없어요',
                                                                                style: SDSTextStyle.regular.copyWith(
                                                                                    fontSize: 14,
                                                                                    color: SDSColor.gray600
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              elevation: 0,
                                              padding: const EdgeInsets.only(top: 10, bottom: 10, left: 16, right: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '자세히 보기',
                                                  style: SDSTextStyle.bold.copyWith(
                                                    color: Colors.black,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                SizedBox(width: 10,),
                                                snowImage('assets/imgs/imgs/snowballShop/icon_snowballshop_arrow_b.png',
                                                  width: 16,
                                                  height: 16,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      )

                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // 경품 그리드: 타이틀 줄 오른쪽에 '참여 방법' 링크(랭킹 화면의 '랭킹 기록실' 패턴)
                            SizedBox(height: 48),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Text('교환 가능한 경품',
                                        style: TextStyle(
                                            color: Color(0xFFFFFFFF),
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold
                                        ),
                                      ),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _openGuideBottomSheet(context),
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(vertical: 6),
                                          child: Row(
                                            children: [
                                              Text('참여 방법',
                                                style: SDSTextStyle.bold.copyWith(
                                                  fontSize: 13,
                                                  color: Color(0xFFFFFFFF).withOpacity(0.7),
                                                ),
                                              ),
                                              SizedBox(width: 4),
                                              Icon(Icons.arrow_forward_ios_rounded,
                                                size: 12,
                                                color: Color(0xFFFFFFFF).withOpacity(0.7),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 16),
                                  SnowballShopItemGrid(),
                                ],
                              ),
                            ),
                            // 함께 하는 브랜드 섹션
                            SizedBox(height: 96),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // 타이틀
                                  Center(
                                    child: Text(
                                      '함께 하는 브랜드',
                                      style: SDSTextStyle.bold.copyWith(
                                        fontSize: 20,
                                        color: SDSColor.snowliveWhite,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20), // ✅ 기존 8 → 4로 축소

                                  // 브랜드 리스트
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero, // ✅ GridView 자체의 기본 padding 제거
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 10,
                                      childAspectRatio: 1 / 0.9,
                                    ),
                                    itemCount: _snowballShopViewModel.sponsors.length,
                                    itemBuilder: (context, index) {
                                      final sponsor = _snowballShopViewModel.sponsors[index];

                                      return GestureDetector(
                                        onTap: () async {
                                          if (sponsor.landingUrl != null && sponsor.landingUrl!.isNotEmpty) {
                                            await otherShare(contents: sponsor.landingUrl!);
                                          }
                                        },
                                        child: Column(
                                          children: [
                                            // 고정 120 + 텍스트가 셀 높이(0.9*너비)와 2px 안팎으로
                                            // 빠듯해 bottom overflow가 나던 자리 → 이미지를 Expanded로
                                            // 남는 공간에 맞춘다(셀 높이에 정확히 들어맞음).
                                            Expanded(
                                              child: Container(
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: Color(0xFF141F30),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(4),
                                                child: ExtendedImage.network(
                                                  sponsor.logoUrl ?? '',
                                                  enableMemoryCache: true,
                                                  fit: BoxFit.cover,
                                                  cacheHeight: 800,
                                                  loadStateChanged: (state) {
                                                    switch (state.extendedImageLoadState) {
                                                      case LoadState.loading:
                                                        return Shimmer.fromColors(
                                                          baseColor: SDSColor.gray200!,
                                                          highlightColor: SDSColor.gray50!,
                                                          child: Container(color: Colors.white),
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
                                            ),
                                            const SizedBox(height: 6),
                                            Flexible(
                                              child: Text(
                                                sponsor.name ?? '브랜드 이름',
                                                textAlign: TextAlign.center,
                                                style: SDSTextStyle.regular.copyWith(
                                                  fontSize: 14,
                                                  color: SDSColor.snowliveWhite,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 16),
                                ],
                              ),
                            ),
                            //안내사항
                            SizedBox(height: 60,),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Container(
                                width: double.infinity, // ✅ 화면 전체 가로 차지
                                // width: 340,           // 또는 특정 픽셀값으로 고정 가능
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '안내사항',
                                      style: TextStyle(
                                        color: Color(0xFFFFFFFF),
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(height: 10,),
                                    Text(
                                      '· 당일 획득한 눈송이는 반드시 당일에 모두 사용해야 합니다.\n사용하지 않은 눈송이는 다음 날 자동으로 소멸되니 꼭 모두 사용해 주세요.',
                                      style: TextStyle(
                                        color: Color(0xFFFFFFFF).withOpacity(0.6),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 130),
                          ],
                        ),
                      ],
                    ),
                    ),
                  ),
                ),
                // 하단 버튼
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Column(
                    children: [
                      Container(
                          width: _size.width,
                        height: 30,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,      // 위쪽(0%)
                            end: Alignment.bottomCenter,     // 아래쪽(100%)
                            colors: [
                              Color(0x00050E1B),             // #030C19, opacity 0
                              Color(0xFF050E1B),             // #030C19, opacity 100
                            ],
                            stops: [0.0, 1.0],
                          ),
                        ),
                      ),
                      Container(
                        color: Color(0xFF050E1B),
                          padding: EdgeInsets.only(left: 16,right: 16,top: 10, bottom: 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () async {
                                    try {
                                      // 🔹 Firestore에서 event_date 불러오기
                                      final doc = await FirebaseFirestore.instance
                                          .collection('snowball_market')
                                          .doc('snowball_market')
                                          .get();

                                      final eventDate = doc.data()?['event_date'] ?? 1;

                                      final randomString = generateRandomString(12);

                                      final qrData = "$randomString#${_userViewModel.user.user_id}#$eventDate";


                                      // 🔹 QR 표시 바텀시트
                                      showModalBottomSheet(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: const Color(0xFF3D83ED),
                                        builder: (context) {
                                          return GestureDetector(
                                            behavior: HitTestBehavior.opaque,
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
                                                    bottom: 16, right: 16, left: 16, top: 12),
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    // 핸들바
                                                    Center(
                                                      child: Padding(
                                                        padding: const EdgeInsets.only(bottom: 20),
                                                        child: Container(
                                                          height: 4,
                                                          width: 36,
                                                          decoration: BoxDecoration(
                                                            borderRadius: BorderRadius.circular(10),
                                                            color: SDSColor.snowliveWhite,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 32),
                                                    // QR 이미지
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        border: Border.all(
                                                          color: const Color(0xFF073819),
                                                          width: 6,
                                                        ),
                                                      ),
                                                      child: QrImageView(
                                                        data: qrData, // ✅ event_date 포함된 데이터
                                                        version: QrVersions.auto,
                                                        size: _size.width - 140,
                                                        backgroundColor: Colors.white,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    Text(
                                                      '눈송이 Pay QR 결제',
                                                      style: SDSTextStyle.bold.copyWith(
                                                        fontSize: 16,
                                                        color: Colors.white,
                                                      ),
                                                      textAlign: TextAlign.center,
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      '경품 수령처에서 QR 코드를 스캔하고\n현장 이벤트에 참여해 보세요!',
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.normal,
                                                        color: SDSColor.snowliveWhite.withOpacity(0.6),
                                                      ),
                                                      textAlign: TextAlign.center,
                                                    ),
                                                    const SizedBox(height: 30),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    } catch (e) {
                                      print('❌ Firestore event_date 불러오기 실패: $e');
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF3D83ED),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  child: const Text(
                                    '눈송이 pay',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                            ],
                          )
        ),
      ),
    ));
  }
}
