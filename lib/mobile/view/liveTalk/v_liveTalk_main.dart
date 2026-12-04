import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_liveTalk.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_liveTalk_feedItem.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_realtime_capture.dart';
import 'package:com.snowlive/core/viewmodel/liveTalk/vm_liveTalk.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

/// 실시간현황(구 라이브톡) — 사진 전용 피드.
/// 상단 헤더(안내문구 + 스키장 필터) · 사진 피드 · 카메라 FAB.
class LiveTalkMainView extends StatefulWidget {
  const LiveTalkMainView({Key? key}) : super(key: key);

  @override
  State<LiveTalkMainView> createState() => _LiveTalkMainViewState();
}

class _LiveTalkMainViewState extends State<LiveTalkMainView> {
  final LiveTalkViewModel _liveTalkViewModel = Get.find<LiveTalkViewModel>();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();

  // pull-to-refresh 중인지 여부
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    // 스키장 필터 옵션 로드(활성 스키장)
    _liveTalkViewModel.fetchResortFilterOptions();
    // 초기 데이터가 아직 로드되지 않은 경우에만 로드
    if (!_liveTalkViewModel.isInitialLoaded.value) {
      _liveTalkViewModel.fetchLiveTalkList(refresh: true);
    }
  }

  @override
  void dispose() {
    _liveTalkViewModel.clearImageSizeCache();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    _isRefreshing = true;
    await _liveTalkViewModel.onRefresh();
    _isRefreshing = false;
  }

  /// 카메라 FAB — 라이브온 상태에서만 촬영 가능.
  /// [isVideo]=true 면 최대 5초 영상 녹화 모드로 진입(꾹 누르기).
  void _onCameraTap({bool isVideo = false}) {
    final isLiveOn = _userViewModel.user.within_boundary == true;
    if (!isLiveOn) {
      if (Get.isSnackbarOpen) Get.closeAllSnackbars();
      Get.snackbar(
        '알림',
        '라이브를 먼저 시작하세요.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: SDSColor.gray900.withOpacity(0.9),
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    Get.to(() => RealtimeCaptureView(isVideo: isVideo));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SDSColor.snowliveWhite,
      body: Column(
        children: [
          _buildTopHeader(),
          Expanded(
            child: Stack(
              children: [
                // 피드 목록
                Obx(() {
                  if (_liveTalkViewModel.isLoading.value &&
                      _liveTalkViewModel.liveTalkList.isEmpty &&
                      !_isRefreshing &&
                      !_liveTalkViewModel.isPosting.value) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: SDSColor.snowliveBlue,
                      ),
                    );
                  }

                  if (_liveTalkViewModel.liveTalkList.isEmpty) {
                    return _buildEmptyState();
                  }

                  return RefreshIndicator(
                    onRefresh: _onRefresh,
                    strokeWidth: 2,
                    displacement: 40,
                    backgroundColor: SDSColor.snowliveBlue,
                    color: SDSColor.snowliveWhite,
                    child: ListView.builder(
                      controller: _liveTalkViewModel.scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      cacheExtent: 1000,
                      padding: const EdgeInsets.only(top: 0, bottom: 100),
                      itemCount: _liveTalkViewModel.liveTalkList.length + 1,
                      itemBuilder: (context, index) {
                        if (index == _liveTalkViewModel.liveTalkList.length) {
                          return Obx(() {
                            if (_liveTalkViewModel.isLoadingNextPage.value) {
                              return Padding(
                                padding: const EdgeInsets.all(16),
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
                            return const SizedBox.shrink();
                          });
                        }

                        final liveTalk = _liveTalkViewModel.liveTalkList[index];
                        final isLast =
                            index == _liveTalkViewModel.liveTalkList.length - 1;
                        return LiveTalkFeedItem(
                          key: ValueKey(liveTalk.livetalkId),
                          liveTalk: liveTalk,
                          onLike: () =>
                              _liveTalkViewModel.toggleLikeByIndex(index),
                          onComment: () => _goToCommentScreen(liveTalk),
                          onMore: () => _showMoreBottomSheet(liveTalk, index),
                          isLast: isLast,
                        );
                      },
                    ),
                  );
                }),

                // 업로드 중 표시
                Obx(() {
                  if (_liveTalkViewModel.isPosting.value) {
                    return Positioned(
                      left: 0,
                      right: 0,
                      bottom: 16 + 56 + 10,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: SDSColor.snowliveWhite,
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: SDSColor.gray200, width: 1),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LoadingAnimationWidget.waveDots(
                                color: SDSColor.gray500,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '사진 업로드 중',
                                style: SDSTextStyle.bold.copyWith(
                                  fontSize: 13,
                                  color: SDSColor.snowliveBlack,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),

                // 카메라 FAB — 탭=사진, 꾹=최대 5초 영상
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Tooltip(
                    message: '꾹 눌러서 영상을 최대 5초간 촬영해보세요',
                    triggerMode: TooltipTriggerMode.longPress,
                    child: GestureDetector(
                      onTap: () => _onCameraTap(),
                      onLongPress: () => _onCameraTap(isVideo: true),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: SDSColor.snowliveBlue,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.16),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.photo_camera,
                            color: SDSColor.snowliveWhite,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 맨 위로 버튼 (FAB 위)
                Obx(() {
                  if (_liveTalkViewModel.showScrollToTopButton.value) {
                    return Positioned(
                      right: 16,
                      bottom: 16 + 56 + 10,
                      child: GestureDetector(
                        onTap: _liveTalkViewModel.scrollToTop,
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: SDSColor.snowliveWhite,
                            shape: BoxShape.circle,
                            border: Border.all(color: SDSColor.gray200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.keyboard_arrow_up,
                              color: SDSColor.gray500,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 상단 헤더: 안내문구(좌) + 스키장 필터(우)
  Widget _buildTopHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: const BoxDecoration(
        color: SDSColor.snowliveWhite,
        border: Border(
          bottom: BorderSide(color: SDSColor.gray50, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '스키장 현장의 모습을 사진으로 공유해주세요',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 13,
                color: SDSColor.gray500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildResortFilter(),
        ],
      ),
    );
  }

  Widget _buildResortFilter() {
    return Obx(() {
      final options = _liveTalkViewModel.resortFilterOptions;
      final selectedId = _liveTalkViewModel.selectedResortId.value;
      String label = '전체';
      if (selectedId != null) {
        final found = options.firstWhereOrNull((e) => e['id'] == selectedId);
        if (found != null) label = (found['name'] as String?) ?? '전체';
      }

      return PopupMenuButton<int?>(
        offset: const Offset(0, 36),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        color: SDSColor.snowliveWhite,
        onSelected: (value) => _liveTalkViewModel.setResortFilter(value),
        itemBuilder: (context) {
          return <PopupMenuEntry<int?>>[
            PopupMenuItem<int?>(
              value: null,
              child: Text(
                '전체',
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 14,
                  color: selectedId == null
                      ? SDSColor.snowliveBlue
                      : SDSColor.gray900,
                ),
              ),
            ),
            ...options.map((e) {
              final id = e['id'] as int?;
              final name = (e['name'] as String?) ?? '';
              return PopupMenuItem<int?>(
                value: id,
                child: Text(
                  name,
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 14,
                    color: selectedId == id
                        ? SDSColor.snowliveBlue
                        : SDSColor.gray900,
                  ),
                ),
              );
            }),
          ];
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: SDSColor.snowliveWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: SDSColor.gray200, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 13,
                    color: SDSColor.snowliveBlack,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 18,
                color: SDSColor.gray500,
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.25),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.photo_camera_outlined,
              size: 64,
              color: SDSColor.gray300,
            ),
            const SizedBox(height: 16),
            Text(
              '아직 공유된 사진이 없습니다',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 16,
                color: SDSColor.gray500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '첫 번째 현장 사진을 올려보세요!',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: SDSColor.gray400,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _goToCommentScreen(LiveTalk liveTalk) {
    Get.toNamed(
      AppRoutes.liveTalkComment,
      arguments: {'liveTalk': liveTalk},
    );
  }

  void _showMoreBottomSheet(LiveTalk liveTalk, int index) {
    final isMyPost = liveTalk.userId == _userViewModel.user.user_id;

    showModalBottomSheet(
      context: context,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 20),
            child: Container(
              margin: const EdgeInsets.only(left: 16, right: 16, top: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                children: [
                  if (isMyPost) ...[
                    GestureDetector(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Center(
                          child: Text(
                            '삭제하기',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 16,
                              color: SDSColor.red,
                            ),
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showDeleteConfirmDialog(liveTalk.livetalkId!, index);
                        },
                      ),
                    ),
                  ] else ...[
                    GestureDetector(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Center(
                          child: Text(
                            '신고하기',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 16,
                              color: SDSColor.gray900,
                            ),
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showReportConfirmDialog(liveTalk.livetalkId!);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDeleteConfirmDialog(int liveTalkId, int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: SDSColor.snowliveWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            '게시물 삭제',
            style: SDSTextStyle.bold.copyWith(fontSize: 18),
          ),
          content: Text(
            '이 게시물을 삭제하시겠습니까?',
            style: SDSTextStyle.regular.copyWith(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '취소',
                style: SDSTextStyle.regular.copyWith(
                  color: SDSColor.gray600,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final success =
                    await _liveTalkViewModel.deleteLiveTalk(liveTalkId);
                if (success) {
                  Get.snackbar(
                    '삭제 완료',
                    '게시물이 삭제되었습니다.',
                    snackPosition: SnackPosition.TOP,
                    backgroundColor: SDSColor.snowliveWhite,
                  );
                }
              },
              child: Text(
                '삭제',
                style: SDSTextStyle.bold.copyWith(
                  color: SDSColor.red,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showReportConfirmDialog(int liveTalkId) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: SDSColor.snowliveWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            '게시물 신고',
            style: SDSTextStyle.bold.copyWith(fontSize: 18),
          ),
          content: Text(
            '이 게시물을 신고하시겠습니까?',
            style: SDSTextStyle.regular.copyWith(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '취소',
                style: SDSTextStyle.regular.copyWith(
                  color: SDSColor.gray600,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final success =
                    await _liveTalkViewModel.reportLiveTalk(liveTalkId);
                if (success) {
                  Get.snackbar(
                    '신고 완료',
                    '신고가 접수되었습니다.',
                    snackPosition: SnackPosition.TOP,
                    backgroundColor: SDSColor.snowliveWhite,
                  );
                }
              },
              child: Text(
                '신고',
                style: SDSTextStyle.bold.copyWith(
                  color: SDSColor.red,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
