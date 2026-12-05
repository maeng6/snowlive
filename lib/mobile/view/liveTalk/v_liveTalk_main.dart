import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_liveTalk.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_liveTalk_feedItem.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_liveTalk_inputArea.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_realtime_camera.dart';
import 'package:com.snowlive/core/viewmodel/liveTalk/vm_liveTalk.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

// 떠 있는 요소들의 좌표 — 카메라 FAB / 필터 칩 / 안내 툴팁이 서로 맞물린다.
const double _kInfoTooltipGap = 6; // 안내 버튼 ↔ 툴팁 간격

/// 스키장 필터 라벨. 이 필터는 **슬로프현황만** 걸러낸다(일반 라이브톡 글에는
/// 스키장이 없다) — 그래서 이름 뒤에 '현황'을 붙여 무엇을 거르는지 드러낸다.
String resortFilterLabel(String? name) =>
    (name == null || name.isEmpty) ? '전체 스키장 현황' : '$name 현황';
const double _kFilterRowH = 60; // 게시판 카테고리 칩 줄과 같은 높이(상하 12 + 칩 36)
const double _kFabRight = 16;
const double _kFabSize = 56;

/// 라벨을 펼친 카메라 FAB 폭 — extended 기본 패딩(16+20) + 아이콘 26 +
/// 간격 8 + '슬로프 현황'(Bold 15, letterSpacing 0.5 실측 71.3) ≈ 141 → 144.
const double _kFabLabelWidth = 144;
const double _kFabBottomGap = 16; // 입력 영역과 FAB 사이
const double _kTooltipW = 420; // 두 줄 유지용 상한(실제 폭은 화면에 맞춤)
const double _kTailW = 12;
const double _kTailH = 8;

/// 라이브톡 + 실시간현황 피드.
/// 상단 스키장 필터는 플로팅, 하단은 입력 영역 + 카메라 FAB.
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

  // 안내 버튼 중심에 툴팁 꼬리를 맞추기 위한 실측값(버블 우측 끝 기준).
  final GlobalKey _infoKey = GlobalKey();
  final GlobalKey _feedStackKey = GlobalKey();
  double _infoTailRight = 48;
  // 안내 버튼 아래 6px에 툴팁을 붙인다. 피드 Stack 기준이라 음수가 된다.
  double _infoTooltipTop = -16;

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
  /// 정방형 커스텀 카메라를 연다(그 안에서 셔터 탭=사진 / 꾹=최대 5초 영상).
  void _onCameraTap() {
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
    Get.to(() => const RealtimeCameraView());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SDSColor.snowliveWhite,
      // ⌨️ 입력폼·키보드 바깥 빈 영역을 탭하면 키보드를 내린다.
      //    translucent라 피드 아이템 탭/스크롤은 그대로 동작하고, 아무것도 없는
      //    여백을 탭했을 때만 포커스가 해제된다.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(
        children: [
          _buildFilterRow(),
          Expanded(
            child: Stack(
              key: _feedStackKey,
              // 안내 툴팁이 필터 줄 쪽으로 넘어와 붙는다.
              clipBehavior: Clip.none,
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
                      padding: const EdgeInsets.only(bottom: 100),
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
                          isFirst: index == 0,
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
                      bottom:
                          _liveTalkViewModel.inputAreaHeight.value +
                          16 +
                          56 +
                          10,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: SDSColor.snowliveWhite,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: SDSColor.gray200,
                              width: 1,
                            ),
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

                // 카메라 FAB — 정방형 커스텀 카메라 진입(셔터 탭=사진 / 꾹=최대 5초 영상)
                // 하단 입력 영역이 있어 그 높이만큼 띄운다.
                // 맨 위에서는 '슬로프 현황' 라벨을 펼치고, 스크롤하면 아이콘만
                // 남는다(중고거래 글쓰기 FAB와 같은 동작).
                Obx(() {
                  final expanded = _liveTalkViewModel.showCameraLabel.value;
                  return Positioned(
                    right: 16,
                    bottom: _liveTalkViewModel.inputAreaHeight.value + 16,
                    // 폭만 애니메이션하고 라벨은 즉시 넣고 뺀다(중고거래 글쓰기
                    // FAB와 같은 구성). FloatingActionButton.extended는 폭이
                    // 줄어드는 동안에도 내부에서 오버플로를 흡수해서, 직접 만든
                    // Container로는 펼쳐질 때 RenderFlex 오버플로가 났다.
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      width: expanded ? _kFabLabelWidth : _kFabSize,
                      height: _kFabSize,
                      child: FloatingActionButton.extended(
                        elevation: 4,
                        heroTag: 'liveTalkRealtimeFab',
                        onPressed: _onCameraTap,
                        backgroundColor: SDSColor.snowliveBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(_kFabSize / 2),
                        ),
                        // 접었을 때는 패딩·아이콘 간격을 0으로 — 기본값(16/20,
                        // 간격 8)이 남아 있으면 아이콘이 정원 가운데서 왼쪽으로
                        // 밀린다.
                        extendedPadding: expanded
                            ? const EdgeInsets.only(left: 16, right: 20)
                            : EdgeInsets.zero,
                        extendedIconLabelSpacing: expanded ? 8 : 0,
                        icon: const Icon(
                          Icons.photo_camera,
                          color: SDSColor.snowliveWhite,
                          size: 26,
                        ),
                        label: expanded
                            ? Text(
                                '슬로프 현황',
                                maxLines: 1,
                                style: SDSTextStyle.bold.copyWith(
                                  fontSize: 15,
                                  letterSpacing: 0.5,
                                  color: SDSColor.snowliveWhite,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  );
                }),

                // 맨 위로 버튼 (FAB 위)
                Obx(() {
                  if (_liveTalkViewModel.showScrollToTopButton.value) {
                    return Positioned(
                      right: 16,
                      bottom:
                          _liveTalkViewModel.inputAreaHeight.value +
                          16 +
                          56 +
                          10,
                      // 게시판 '맨 위로' 버튼과 같은 규격
                      // (52 정원 · 흰 바탕 · gray200 테두리 · icon_top_page 16).
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(50),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              spreadRadius: 2,
                              blurRadius: 8,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: FloatingActionButton(
                          heroTag: 'liveTalkScrollTop',
                          mini: true,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                            side: const BorderSide(color: SDSColor.gray200),
                          ),
                          backgroundColor: SDSColor.snowliveWhite,
                          foregroundColor: SDSColor.snowliveWhite,
                          onPressed: _liveTalkViewModel.scrollToTop,
                          child: SvgPicture.asset(
                            'assets/imgs/icons/icon_top_page.svg',
                            fit: BoxFit.cover,
                            width: 16,
                            height: 16,
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),

                // 하단 입력 영역(라이브톡 글 쓰기) — 실시간현황 카메라 FAB와 공존한다.
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LiveTalkInputArea(),
                ),

                // 첨부 미리보기 — 입력 영역 바로 위에 뜬다.
                Obx(
                  () => Positioned(
                    left: 0,
                    right: 0,
                    bottom: _liveTalkViewModel.inputAreaHeight.value + 8,
                    child: const LiveTalkPreviewLayer(),
                  ),
                ),

                // 첫 진입 안내 툴팁 — 화면 어디든 한 번 탭하면 닫히고 다시 안 뜬다.
                // 탭을 삼키는 레이어를 깔아서 "닫기"가 다른 동작과 겹치지 않게 한다.
                Obx(() {
                  if (!_liveTalkViewModel.showUploadTooltip.value) {
                    return const SizedBox.shrink();
                  }
                  return Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _liveTalkViewModel.dismissUploadTooltip,
                      child: const SizedBox.expand(),
                    ),
                  );
                }),
                Obx(() {
                  if (!_liveTalkViewModel.showUploadTooltip.value) {
                    return const SizedBox.shrink();
                  }
                  // 아이콘으로 연 것은 `슬로프 현황` 바로 아래(꼬리 위),
                  // 첫 진입 툴팁은 카메라 FAB 위(꼬리 아래).
                  if (_liveTalkViewModel.uploadTooltipFromInfo.value) {
                    return Positioned(
                      right: _kFabRight,
                      top: _infoTooltipTop,
                      child: IgnorePointer(
                        child: _buildUploadTooltip(
                          tailUp: true,
                          tailRight: _infoTailRight,
                        ),
                      ),
                    );
                  }
                  return Positioned(
                    right: _kFabRight,
                    bottom:
                        _liveTalkViewModel.inputAreaHeight.value +
                        _kFabBottomGap +
                        _kFabSize +
                        8,
                    child: IgnorePointer(
                      child: _buildUploadTooltip(
                        tailUp: false,
                        // FAB 중심은 화면 우측에서 16+28, 버블 우측도 16이라 28.
                        tailRight: _kFabSize / 2,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// 업로드 안내 툴팁 — 라운드 8, 검정 85%.
  /// 꼬리는 아래를 향하고 카메라 FAB 중심(오른쪽에서 44)에 맞춘다.
  /// 버블은 텍스트 폭만큼만 차지한다. 여기선 접히지 않게 할 상한만 준다.
  double _tooltipWidth(BuildContext context) {
    final w = MediaQuery.of(context).size.width - _kFabRight * 2;
    return w > _kTooltipW ? _kTooltipW : w;
  }

  /// [tailUp]이면 꼬리가 위(버블이 아래에 붙음), 아니면 아래.
  /// [tailRight]는 버블 오른쪽 끝에서 꼬리 중심까지의 거리.
  Widget _buildUploadTooltip({
    required bool tailUp,
    required double tailRight,
  }) {
    final color = SDSColor.snowliveBlack.withOpacity(0.85);
    final tail = Padding(
      padding: EdgeInsets.only(right: tailRight - _kTailW / 2),
      child: CustomPaint(
        size: const Size(_kTailW, _kTailH),
        painter: _TooltipTailPainter(color: color, pointUp: tailUp),
      ),
    );
    final bubble = Container(
      // 두 줄 텍스트 폭에 맞춰 줄어들고, 화면을 넘지 않는 선에서만 늘어난다.
      constraints: BoxConstraints(maxWidth: _tooltipWidth(context)),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '스키장 현장의 모습을 사진/영상으로 공유해주세요.\n라이브온 중에만 업로드하실 수 있어요',
        style: SDSTextStyle.regular.copyWith(
          fontSize: 13,
          height: 20 / 13,
          color: SDSColor.snowliveWhite,
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: tailUp ? [tail, bubble] : [bubble, tail],
    );
  }

  /// 필터 줄 — 게시판 카테고리 칩과 같은 규격(전체 60 = 상하 12 + 칩 36)과
  /// 같은 접힘 애니메이션(200ms easeInOut, 위로 말려 들어감).
  Widget _buildFilterRow() {
    return Obx(
      () => TweenAnimationBuilder<double>(
        tween: Tween(end: _liveTalkViewModel.showFilterRow.value ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        builder: (context, value, child) {
          return ClipRect(
            child: Align(
              alignment: Alignment.topLeft,
              heightFactor: value,
              child: Transform.translate(
                offset: Offset(0, -_kFilterRowH * (1 - value)),
                child: child,
              ),
            ),
          );
        },
        child: SizedBox(
          height: _kFilterRowH,
          child: Padding(
            padding: const EdgeInsets.only(
              top: 12,
              bottom: 12,
              left: 16,
              right: 16,
            ),
            child: Row(
              children: [
                _buildResortFilter(),
                const Spacer(),
                _buildTooltipOpener(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 안내 버튼 탭 — 버튼 폭을 재서 꼬리를 버튼 가운데에 맞춘 뒤 툴팁을 연다.
  /// 버튼과 버블 모두 우측 여백이 16이라, 버블 우측 끝에서 버튼 중심까지는 폭의 절반.
  void _onInfoTap() {
    final box = _infoKey.currentContext?.findRenderObject() as RenderBox?;
    final stack =
        _feedStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && stack != null) {
      final tailRight = box.size.width / 2;
      final bottom = box.localToGlobal(Offset(0, box.size.height));
      final top = stack.globalToLocal(bottom).dy + _kInfoTooltipGap;
      if (tailRight != _infoTailRight || top != _infoTooltipTop) {
        setState(() {
          _infoTailRight = tailRight;
          _infoTooltipTop = top;
        });
      }
    }
    _liveTalkViewModel.toggleUploadTooltip();
  }

  /// 필터 줄 우측 끝 안내 버튼 — 첫 진입 툴팁을 다시 띄운다.
  Widget _buildTooltipOpener() {
    return GestureDetector(
      key: _infoKey,
      behavior: HitTestBehavior.opaque,
      onTap: _onInfoTap,
      // 회색 라인 알약 — 필터 칩과 짝이 맞게 둥글게.
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(color: SDSColor.gray100, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/imgs/icons/icon_header_info.png',
              width: 16,
              height: 16,
              color: SDSColor.gray500,
            ),
            const SizedBox(width: 2),
            Text(
              '슬로프 현황',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 13,
                color: SDSColor.gray500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 스키장 필터 — 랭킹·중고거래 목록과 **같은 공통 필터 버튼**.
  /// 라운드 50 알약, 선택 시 gray900 채움 + 흰 체크, 미선택은 흰 바탕 +
  /// gray100 테두리 + 검은 체크.
  Widget _buildResortFilter() {
    return Obx(() {
      final options = _liveTalkViewModel.resortFilterOptions;
      final selectedId = _liveTalkViewModel.selectedResortId.value;
      final selected = selectedId != null;
      String? name;
      if (selected) {
        final found = options.firstWhereOrNull((e) => e['id'] == selectedId);
        name = found?['name'] as String?;
      }
      final label = resortFilterLabel(name);

      // 게시판 카테고리 칩·랭킹 필터와 같은 36.
      return SizedBox(
        height: 36,
        child: Stack(
          children: [
            ElevatedButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                _showResortFilterSheet();
              },
              style: ElevatedButton.styleFrom(
                shadowColor: Colors.transparent,
                overlayColor: Colors.transparent,
                padding: const EdgeInsets.only(
                  right: 32,
                  left: 12,
                  top: 3,
                  bottom: 2,
                ),
                side: BorderSide(
                  width: 1,
                  color: selected ? SDSColor.gray900 : SDSColor.gray100,
                ),
                backgroundColor: selected
                    ? SDSColor.gray900
                    : SDSColor.snowliveWhite,
                elevation: 0,
                // 기본값(padded)은 위젯을 48 높이로 부풀려 그림자까지 뜬다.
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(64, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 13,
                    color: selected
                        ? const Color(0xFFFFFFFF)
                        : const Color(0xFF111111),
                  ),
                ),
              ),
            ),
            // 원본은 top: 10 고정이라 높이가 바뀌면 어긋난다. 세로 가운데로 건다.
            Positioned(
              top: 0,
              bottom: 0,
              right: 10,
              child: IgnorePointer(
                child: Center(
                  widthFactor: 1,
                  child: Image.asset(
                    selected
                        ? 'assets/imgs/icons/icon_check_round.png'
                        : 'assets/imgs/icons/icon_check_round_black.png',
                    fit: BoxFit.cover,
                    width: 16,
                    height: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  /// 스키장 선택 — 중고거래 목록·라이브톡 더보기와 같은 공통 시트 모양.
  void _showResortFilterSheet() {
    final options = _liveTalkViewModel.resortFilterOptions;
    final selectedId = _liveTalkViewModel.selectedResortId.value;

    Widget row(String name, int? id) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Center(
        child: Text(
          name,
          style: SDSTextStyle.bold.copyWith(
            fontSize: 15,
            color: selectedId == id ? SDSColor.snowliveBlue : SDSColor.gray900,
          ),
        ),
      ),
      onTap: () {
        Navigator.pop(context);
        _liveTalkViewModel.setResortFilter(id);
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

    showModalBottomSheet(
      context: context,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Container(
              margin: const EdgeInsets.only(left: 16, right: 16, top: 16),
              padding: const EdgeInsets.all(16),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                child: Wrap(
                  children: [
                    row(resortFilterLabel(null), null),
                    ...options.map(
                      (e) => row(
                        resortFilterLabel(e['name'] as String?),
                        e['id'] as int?,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 빈 목록 — 웹 공용 빈 상태(`WebEmptyState`)와 같은 에셋·스타일.
  /// 아이콘 64 + 간격 10 + Regular 14 / 줄높이 20 / gray600.
  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.25),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/imgs/icons/icon_nodata.png',
              width: 64,
              height: 64,
            ),
            const SizedBox(height: 10),
            Text(
              // 스키장을 고르면 슬로프현황만 남는다 — 비었을 때 문구도 그에 맞춘다.
              _liveTalkViewModel.selectedResortId.value == null
                  ? '아직 올라온 라이브톡이 없어요'
                  : '아직 올라온 슬로프 현황이 없어요',
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                height: 20 / 14,
                color: SDSColor.gray600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _goToCommentScreen(LiveTalk liveTalk) {
    Get.toNamed(AppRoutes.liveTalkComment, arguments: {'liveTalk': liveTalk});
  }

  void _showMoreBottomSheet(LiveTalk liveTalk, int index) {
    final isMyPost = liveTalk.userId == _userViewModel.user.user_id;
    // 실시간현황(스키장이 붙은 사진·영상)은 **삭제만** 둔다 — 본체가 미디어라
    // 고칠 게 없고, 촬영 시점·장소가 바뀌면 안 된다. 글만 수정할 수 있다.
    final isRealtime =
        liveTalk.resortName != null && liveTalk.resortName!.isNotEmpty;

    showModalBottomSheet(
      context: context,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Container(
              margin: const EdgeInsets.only(left: 16, right: 16, top: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                children: [
                  if (isMyPost && !isRealtime)
                    GestureDetector(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Center(
                          child: Text(
                            '수정하기',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 16,
                              color: SDSColor.gray900,
                            ),
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _liveTalkViewModel.startEditMode(liveTalk);
                        },
                      ),
                    ),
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
    _showConfirmDialog(
      message: '이 게시물을 삭제하시겠어요?',
      confirmLabel: '삭제하기',
      onConfirm: () async {
        final success = await _liveTalkViewModel.deleteLiveTalk(liveTalkId);
        if (success) {
          Get.snackbar(
            '삭제 완료',
            '게시물이 삭제되었습니다.',
            snackPosition: SnackPosition.TOP,
            backgroundColor: SDSColor.snowliveWhite,
          );
        }
      },
    );
  }

  void _showReportConfirmDialog(int liveTalkId) {
    _showConfirmDialog(
      message: '이 게시물을 신고하시겠어요?',
      confirmLabel: '신고하기',
      onConfirm: () async {
        final success = await _liveTalkViewModel.reportLiveTalk(liveTalkId);
        if (success) {
          Get.snackbar(
            '신고 완료',
            '신고가 접수되었습니다.',
            snackPosition: SnackPosition.TOP,
            backgroundColor: SDSColor.snowliveWhite,
          );
        }
      },
    );
  }

  /// 앱 공통 확인 팝업 — 커뮤니티·중고거래·크루 등 26개 화면이 쓰는 그 모양이다
  /// (타이틀 없이 가운데 Bold 16 문구 + 폭을 반씩 나눈 취소/실행 버튼).
  void _showConfirmDialog({
    required String message,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: SDSColor.snowliveWhite,
          contentPadding: const EdgeInsets.only(
            bottom: 0,
            left: 28,
            right: 28,
            top: 36,
          ),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          buttonPadding: const EdgeInsets.symmetric(horizontal: 20),
          content: SizedBox(
            height: 40,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: SDSColor.gray900,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                      ),
                      child: Text(
                        '취소',
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 17,
                          color: SDSColor.gray500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await onConfirm();
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                      ),
                      child: Text(
                        confirmLabel,
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 17,
                          color: SDSColor.red,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 툴팁 꼬리 — 아래를 향하는 삼각형.
class _TooltipTailPainter extends CustomPainter {
  const _TooltipTailPainter({required this.color, this.pointUp = false});

  final Color color;
  final bool pointUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointUp) {
      path
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TooltipTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointUp != pointUp;
}
