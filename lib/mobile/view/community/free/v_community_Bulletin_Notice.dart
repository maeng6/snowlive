import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/core/viewmodel/community/vm_communityBulletinList.dart';
import 'package:com.snowlive/core/viewmodel/community/vm_communityDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 공지(게시판/공지) 전용 목록. 관리자 글이라 소량이므로 페이지네이션 없이 단순 리스트로 표시.
/// 작성자는 '스노우라이브'로 고정 표기(웹/상세와 동일).
class CommunityBulletinNoticeListView extends StatelessWidget {
  CommunityBulletinNoticeListView({Key? key}) : super(key: key);

  final CommunityBulletinListViewModel _vm = Get.find<CommunityBulletinListViewModel>();
  final CommunityDetailViewModel _detailVM = Get.find<CommunityDetailViewModel>();
  final UserViewModel _userVM = Get.find<UserViewModel>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_vm.isLoadingList_notice && _vm.communityList_notice.isEmpty) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      }
      return RefreshIndicator(
        color: SDSColor.snowliveBlue,
        onRefresh: _vm.onRefresh_bulletin_notice,
        child: _vm.communityList_notice.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                  Center(
                    child: Text('등록된 공지가 없어요.',
                        style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500)),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: _vm.communityList_notice.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: SDSColor.gray100),
                itemBuilder: (context, index) {
                  final data = _vm.communityList_notice[index];
                  final String date = (data.uploadTime != null)
                      ? GetDatetime().yyyymmddFormatFromString(data.uploadTime!)
                      : '';
                  return InkWell(
                    onTap: () async {
                      _detailVM.fetchCommunityDetailFromList(community: data);
                      Get.toNamed(AppRoutes.bulletinDetail);
                      await _detailVM.addViewerCommunity(
                        _detailVM.communityDetail.communityId!,
                        {"user_id": _userVM.user.user_id.toString()},
                      );
                    },
                    child: Container(
                      color: SDSColor.snowliveWhite,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: SDSColor.snowliveBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text('공지',
                                    style: SDSTextStyle.bold.copyWith(fontSize: 11, color: SDSColor.snowliveBlue)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(data.title ?? '',
                              style: SDSTextStyle.bold.copyWith(fontSize: 15, color: SDSColor.gray900)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text('스노우라이브',
                                  style: SDSTextStyle.bold.copyWith(fontSize: 12, color: SDSColor.snowliveBlue)),
                              const SizedBox(width: 8),
                              Text(date,
                                  style: SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.gray500)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      );
    });
  }
}
