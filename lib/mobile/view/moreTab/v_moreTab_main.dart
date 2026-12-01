import 'package:com.snowlive/core/data/imgaUrls/Data_url_image.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/core/api/api_seasonPass.dart';
import 'package:com.snowlive/mobile/view/banner/v_banner_moreTab.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_noticeListPage.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_resortTab.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_snowliveDetailPage.dart';
import 'package:com.snowlive/core/viewmodel/crew/vm_crewDetail.dart';
import 'package:com.snowlive/core/viewmodel/crew/vm_crewMemberList.dart';
import 'package:com.snowlive/core/viewmodel/crew/vm_crewRecordRoom.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendDetail.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendList.dart';
import 'package:com.snowlive/core/viewmodel/ranking/vm_rankingList_recordRoom.dart';
import 'package:com.snowlive/mobile/viewmodel/resortHome/vm_resortHome.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_eventAlarm.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/mobile/view/moreTab/v_setting_moreTab.dart';
import 'package:shimmer/shimmer.dart';

class MoreTabMainView extends StatelessWidget {
  MoreTabMainView({Key? key}) : super(key: key);

  final UserViewModel _userViewModel = Get.find<UserViewModel>();
  final FriendListViewModel _friendListViewModel = Get.find<FriendListViewModel>();
  final FriendDetailViewModel _friendDetailViewModel = Get.find<FriendDetailViewModel>();
  final CrewDetailViewModel _crewDetailViewModel = Get.find<CrewDetailViewModel>();
  final CrewMemberListViewModel _crewMemberListViewModel = Get.find<CrewMemberListViewModel>();
  final EventAlarmViewModel _eventAlarmViewModel = Get.find<EventAlarmViewModel>();
  final ResortHomeViewModel _resortHomeViewModel = Get.find<ResortHomeViewModel>();

  /// 카카오 채팅 문의 메뉴 노출 여부 — 어드민 메뉴설정의 kakao_chat 토글.
  /// season/visibility 응답의 kakao_chat(기본 true). 실패 시 숨김.
  Future<bool> _kakaoChatVisible() async {
    try {
      final uid = _userViewModel.user.user_id;
      final res = await SeasonPassAPI()
          .fetchVisibility(userId: uid is int ? uid : null);
      if (!res.success || res.data == null) return false;
      return (res.data['kakao_chat'] != false);
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {


    Size _size = MediaQuery.of(context).size;

    return Scaffold(
        backgroundColor: Colors.white,
        extendBodyBehindAppBar: true,
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(0),
          child: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0.0,
            systemOverlayStyle: SystemUiOverlayStyle.dark,
            centerTitle: false,
            titleSpacing: 0,
            title: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(
                '',
                style: SDSTextStyle.extraBold.copyWith(
                    color: SDSColor.gray900,
                    fontSize: 18),
              ),
            ),
          ),
        ),
        body: Obx(() {
          // 배너 visible 여부 확인
          // 데이터가 null이면 아직 로딩 중이므로 배너 영역 유지 (getBanner 호출 필요)
          // 데이터가 있고 visible이 모두 false일 때만 숨김
          final bannerData = _resortHomeViewModel.bannerData_moreTab.value;
          bool hasBanner = true; // 기본값 true (로딩 중일 때 영역 유지)
          if (bannerData != null) {
            List<dynamic> visibleList = bannerData['visible'] ?? [];
            hasBanner = visibleList.any((v) => v == true);
          }

          return Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: hasBanner ? 60 : 0),
              child: Container(
                color: Colors.white,
                child: ListView(
                  children: [
                    SizedBox(
                      height: 24,
                    ),
                    Obx(() => GestureDetector(
                      onTap: () async{
                        Get.toNamed(AppRoutes.friendDetail);
                        await _friendDetailViewModel.fetchFriendDetailInfo(
                          userId: _userViewModel.user.user_id,
                          friendUserId: _userViewModel.user.user_id,
                          season: _friendDetailViewModel.seasonDate,
                        );
                      },
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: SDSColor.gray50,
                          ),
                          width: _size.width - 32,
                          child: Padding(
                            padding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    (((_userViewModel.user.profile_image_url_user_thumb != null && _userViewModel.user.profile_image_url_user_thumb != '')
                                            ? _userViewModel.user.profile_image_url_user_thumb
                                            : _userViewModel.user.profile_image_url_user) ?? '') != ''
                                        ? Container(
                                      width: 56,
                                      child: ExtendedImage.network(
                                        ((_userViewModel.user.profile_image_url_user_thumb != null && _userViewModel.user.profile_image_url_user_thumb != '')
                                            ? _userViewModel.user.profile_image_url_user_thumb
                                            : _userViewModel.user.profile_image_url_user) ?? '',
                                        shape: BoxShape.circle,
                                        width: 56,
                                        height: 56,
                                        fit: BoxFit.cover,
                                        loadStateChanged: (ExtendedImageState state) {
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
                                                    borderRadius: BorderRadius.circular(8),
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
                                      ),
                                    )
                                        : Container(
                                      width: 56,
                                      child: ClipOval(
                                        child: Image.asset(
                                          'assets/imgs/profile/img_profile_default_circle_wht.png',
                                          width: 56,
                                          height: 56,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 10),
                                      child: Container(
                                        width: _size.width - 160,
                                        child: Column(
                                          mainAxisAlignment:  (_userViewModel.user.state_msg != null && _userViewModel.user.state_msg != '')
                                              ? MainAxisAlignment.center
                                              : MainAxisAlignment.start,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _userViewModel.user.display_name ?? '',
                                              style: SDSTextStyle.bold.copyWith(
                                                color: SDSColor.gray900,
                                                fontSize: 16,
                                              ),
                                            ),
                                            if (_userViewModel.user.state_msg != null && _userViewModel.user.state_msg != '')
                                              Text(
                                                _userViewModel.user.state_msg ?? '',
                                                style: SDSTextStyle.regular.copyWith(
                                                  color: SDSColor.gray500,
                                                  fontSize: 13,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(
                                  width: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ),
                    SizedBox(height: 30),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '소셜',
                            style: SDSTextStyle.bold.copyWith(
                                fontSize: 13,
                                color: SDSColor.gray900),
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          height: 52,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            onTap: () async {
                              Get.toNamed(AppRoutes.friendList);
                              await _friendListViewModel.fetchFriendList();
                              await _friendListViewModel.fetchFriendRequestList(_userViewModel.user.user_id);
                              await _friendListViewModel.fetchBlockUserList();
                            },
                            leading: Image.asset('assets/imgs/icons/icon_moretab_friends.png', width: 30,),
                            title: Transform.translate(
                              offset: Offset(-8, 0),
                              child: Text(
                                '친구',
                                style: SDSTextStyle.regular.copyWith(
                                    fontSize: 15,
                                    color: SDSColor.gray900),
                              ),
                            ),
                            trailing: Image.asset(
                              'assets/imgs/icons/icon_arrow_g.png',
                              height: 24,
                              width: 24,
                            ),
                          ),
                        ),
                        Container(
                          height: 52,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            onTap: () async {
                              if(_userViewModel.user.crew_id == null){
                                CustomFullScreenDialog.showDialog();
                                await _userViewModel.updateUserModel_api(_userViewModel.user.user_id);
                                CustomFullScreenDialog.cancelDialog();
                                if(_userViewModel.user.crew_id != null){
                                  Get.toNamed(AppRoutes.crewMain);
                                  // 병렬 호출로 로딩 시간 단축
                                  await Future.wait([
                                    _crewMemberListViewModel.fetchCrewMembers(crewId: _userViewModel.user.crew_id),
                                    _crewDetailViewModel.fetchCrewDetail(
                                        _userViewModel.user.crew_id,
                                        _friendDetailViewModel.seasonDate
                                    ),
                                  ]);

                                } else if(_userViewModel.user.crew_id == null){
                                  Get.toNamed(AppRoutes.onBoardingCrewMain);
                                }
                              }
                              else{
                                Get.toNamed(AppRoutes.crewMain);
                                // 병렬 호출로 로딩 시간 단축
                                await Future.wait([
                                  _crewMemberListViewModel.fetchCrewMembers(crewId: _userViewModel.user.crew_id),
                                  _crewDetailViewModel.fetchCrewDetail(
                                      _userViewModel.user.crew_id,
                                      _friendDetailViewModel.seasonDate
                                  ),
                                ]);
                                print(RankingFilter_season.values.first.dbSeason);


                              }
                            },
                            leading: Image.asset('assets/imgs/icons/icon_moretab_team.png', width: 30),
                            title: Transform.translate(
                              offset: Offset(-8, 0),
                              child: Text(
                                '라이브크루',
                                style: SDSTextStyle.regular.copyWith(
                                    fontSize: 15,
                                    color: SDSColor.gray900),
                              ),
                            ),
                            trailing: Image.asset(
                              'assets/imgs/icons/icon_arrow_g.png',
                              height: 24,
                              width: 24,
                            ),
                          ),
                        ),
                        SizedBox(height: 30),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '스키장',
                            style: SDSTextStyle.bold.copyWith(
                                fontSize: 13,
                                color: SDSColor.gray900),
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          height: 52,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            onTap: () {
                              Get.to(ResortTab());
                            },
                            leading: Image.asset('assets/imgs/icons/icon_moretab_resort.png', width: 30,),
                            title: Transform.translate(
                              offset: Offset(-8, 0),
                              child: Text(
                                '스키장 모아보기',
                                style: SDSTextStyle.regular.copyWith(
                                    fontSize: 15,
                                    color: SDSColor.gray900),
                              ),
                            ),
                            trailing: Image.asset(
                              'assets/imgs/icons/icon_arrow_g.png',
                              height: 24,
                              width: 24,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          height: 52,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            onTap: () {
                              Get.toNamed(AppRoutes.rankingGuideMain);
                            },
                            leading: Image.asset('assets/imgs/icons/icon_moretab_doc.png', width: 30,),
                            title: Transform.translate(
                              offset: Offset(-8, 0),
                              child: Text(
                                '랭킹 가이드',
                                style: SDSTextStyle.regular.copyWith(
                                    fontSize: 15,
                                    color: SDSColor.gray900),
                              ),
                            ),
                            trailing: Image.asset(
                              'assets/imgs/icons/icon_arrow_g.png',
                              height: 24,
                              width: 24,
                            ),
                          ),
                        ),
                        SizedBox(height: 30),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '기타',
                            style: SDSTextStyle.bold.copyWith(
                                fontSize: 13,
                                color: SDSColor.gray900),
                          ),
                        ),
                        SizedBox(height: 8),
                        // Container(
                        //   height: 52,
                        //   child: ListTile(
                        //     contentPadding: EdgeInsets.symmetric(horizontal: 16),
                        //     onTap: () {
                        //       otherShare(contents: 'http://pf.kakao.com/_LxnDdG/chat');
                        //     },
                        //     leading: Image.asset('assets/imgs/icons/icon_moretab_help.png', width: 30),
                        //     title: Transform.translate(
                        //       offset: Offset(-8, 0),
                        //       child: Text(
                        //         '1:1 고객 문의',
                        //         style: SDSTextStyle.regular.copyWith(
                        //             fontSize: 15,
                        //             color: SDSColor.gray900),
                        //       ),
                        //     ),
                        //     trailing: Image.asset(
                        //       'assets/imgs/icons/icon_arrow_g.png',
                        //       height: 24,
                        //       width: 24,
                        //     ),
                        //   ),
                        // ),
                        // Container(
                        //   height: 52,
                        //   child: ListTile(
                        //     contentPadding: EdgeInsets.symmetric(horizontal: 16),
                        //     onTap: () {
                        //       Get.to(() => SnowliveDetailPage());
                        //     },
                        //     leading: Image.asset('assets/imgs/icons/icon_moretab_snowlive.png', width: 30,),
                        //     title: Transform.translate(
                        //       offset: Offset(-8, 0),
                        //       child: Text(
                        //         '스노우라이브',
                        //         style: SDSTextStyle.regular.copyWith(
                        //             fontSize: 15,
                        //             color: SDSColor.gray900),
                        //       ),
                        //     ),
                        //     trailing: Image.asset(
                        //       'assets/imgs/icons/icon_arrow_g.png',
                        //       height: 24,
                        //       width: 24,
                        //     ),
                        //   ),
                        // ),
                        // 카카오 채팅 문의 — 어드민 메뉴설정 토글(kakao_chat)로 노출 제어. 설정 메뉴 위.
                        FutureBuilder<bool>(
                          future: _kakaoChatVisible(),
                          // 다른 메뉴처럼 즉시 노출(기본 true) — 응답 대기 동안 '한 박자 늦게' 뜨던
                          // 현상 제거. 어드민 토글이 꺼진(false) 경우에만 응답 후 숨긴다.
                          initialData: true,
                          builder: (context, snap) {
                            if (snap.data != true) return const SizedBox.shrink();
                            return Container(
                              height: 52,
                              child: ListTile(
                                contentPadding: EdgeInsets.symmetric(horizontal: 16),
                                onTap: () {
                                  otherShare(contents: 'http://pf.kakao.com/_LxnDdG/chat');
                                },
                                // 다른 메뉴 아이콘(30px) 슬롯은 유지하되 카카오 로고만 26px로 축소(여백 중앙).
                                leading: SizedBox(
                                  width: 30,
                                  child: Center(
                                    child: Image.asset(
                                        'assets/imgs/logos/kakao_logo.png',
                                        width: 26),
                                  ),
                                ),
                                title: Transform.translate(
                                  offset: Offset(-8, 0),
                                  child: Text(
                                    '카카오 채팅 문의',
                                    style: SDSTextStyle.regular.copyWith(
                                        fontSize: 15, color: SDSColor.gray900),
                                  ),
                                ),
                                trailing: Image.asset(
                                  'assets/imgs/icons/icon_arrow_g.png',
                                  height: 24,
                                  width: 24,
                                ),
                              ),
                            );
                          },
                        ),
                        Container(
                          height: 52,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            onTap: () {
                              Get.toNamed(AppRoutes.setting_moreTab);
                            },
                            leading: Image.asset('assets/imgs/icons/icon_moretab_setting.png', width: 30),
                            title: Transform.translate(
                              offset: Offset(-8, 0),
                              child: Text(
                                '설정',
                                style: SDSTextStyle.regular.copyWith(
                                    fontSize: 15,
                                    color: SDSColor.gray900),
                              ),
                            ),
                            trailing: Image.asset(
                              'assets/imgs/icons/icon_arrow_g.png',
                              height: 24,
                              width: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 40,
                    ),
                  ],
                ),
              ),
            ),
            if (hasBanner)
              Positioned(
                  right: 0,
                  left: 0,
                  bottom: 0,
                  child: Banner_moreTab()),
          ],
        );
        }));
  }
}
