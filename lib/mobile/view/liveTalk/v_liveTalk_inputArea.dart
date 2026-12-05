import 'dart:io';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/liveTalk/vm_liveTalk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

/// ✅ InputArea는 "입력 UI만" 담당 (미리보기 제거)
class LiveTalkInputArea extends StatefulWidget {
  const LiveTalkInputArea({Key? key}) : super(key: key);

  @override
  State<LiveTalkInputArea> createState() => _LiveTalkInputAreaState();
}

class _LiveTalkInputAreaState extends State<LiveTalkInputArea> {
  final LiveTalkViewModel _liveTalkViewModel = Get.find<LiveTalkViewModel>();
  final GlobalKey _inputAreaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 텍스트 변경 시 높이 업데이트
    _liveTalkViewModel.textController.addListener(_updateHeight);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateHeight());
  }

  @override
  void dispose() {
    _liveTalkViewModel.textController.removeListener(_updateHeight);
    super.dispose();
  }

  void _updateHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_inputAreaKey.currentContext != null) {
        final RenderBox renderBox =
            _inputAreaKey.currentContext!.findRenderObject() as RenderBox;
        _liveTalkViewModel.inputAreaHeight.value = renderBox.size.height;
      }
    });
  }

  void _showImagePickerOptions(
    BuildContext context,
    LiveTalkViewModel viewModel,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent, // UI 그대로
      builder: (context) => Container(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
          ),
          color: SDSColor.snowliveWhite,
        ),
        child: SafeArea(
          child: Container(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              color: SDSColor.snowliveWhite,
            ),
            padding: const EdgeInsets.only(
              bottom: 20,
              right: 20,
              left: 20,
              top: 12,
            ),
            height: 210,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Container(
                        height: 4,
                        width: 36,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: SDSColor.gray200,
                        ),
                      ),
                    ),
                    Text(
                      '업로드 방법을 선택해주세요.',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.gray900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '업로드할 이미지를 선택해 주세요.\n이미지는 최대 1장까지 업로드할 수 있습니다.',
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: 14,
                        color: SDSColor.gray500,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                const Expanded(child: SizedBox()),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          viewModel.pickImageFromCamera();
                        },
                        style: TextButton.styleFrom(
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                          ),
                          splashFactory: InkRipple.splashFactory,
                          elevation: 0,
                          minimumSize: const Size(100, 48),
                          backgroundColor: SDSColor.sBlue500,
                        ),
                        child: Text(
                          '사진 촬영',
                          style: SDSTextStyle.bold.copyWith(
                            color: SDSColor.snowliveWhite,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          viewModel.pickImageFromGallery();
                        },
                        style: TextButton.styleFrom(
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                          ),
                          splashFactory: InkRipple.splashFactory,
                          elevation: 0,
                          minimumSize: const Size(100, 48),
                          backgroundColor: SDSColor.snowliveBlue,
                        ),
                        child: Text(
                          '앨범에서 선택',
                          style: SDSTextStyle.bold.copyWith(
                            color: SDSColor.snowliveWhite,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 익명 배지 — 입력 필드 **안쪽 왼쪽**에 붙는 알약(목업 31×18, 라운드 40).
  /// 꺼짐 gray400 · 켜짐 검정. 탭하면 토글되고 선택은 기기에 남는다.
  /// 수정 모드에서는 숨긴다 — 이미 올라간 글의 익명 여부를 나중에 바꾸면 안 된다.
  Widget _buildAnonBadge() {
    return Obx(() {
      if (_liveTalkViewModel.isEditMode.value) return const SizedBox.shrink();
      final on = _liveTalkViewModel.postAnonymous.value;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _liveTalkViewModel.togglePostAnonymous(),
        child: Padding(
          padding: const EdgeInsets.only(left: 8, right: 2),
          child: Container(
            width: 31,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? SDSColor.snowliveBlack : SDSColor.gray400,
              borderRadius: BorderRadius.circular(40),
            ),
            child: Text(
              '익명',
              style: SDSTextStyle.bold.copyWith(
                fontSize: 11,
                height: 14 / 11,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: _inputAreaKey,
      // 구분선은 바텀 탭바 상단 라인과 같은 값. 입력 영역이 떠 있는 동안에는
      // 탭바 쪽 라인을 숨기고(v_MainHome) 이 라인 하나만 보이게 한다.
      decoration: const BoxDecoration(
        color: SDSColor.snowliveWhite,
        border: Border(top: BorderSide(color: SDSColor.gray50, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 입력 영역 — 목업 3791:1645(좌우 16 · 상하 12 · 요소 간격 12).
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // 이미지 선택 버튼
                  GestureDetector(
                    onTap: () =>
                        _showImagePickerOptions(context, _liveTalkViewModel),
                    // 입력 박스와 같은 44 높이 — 하단 정렬이라도 아이콘이 한 줄
                    // 상태에서 세로 가운데에 온다(여러 줄로 늘면 아래에 붙는다).
                    child: SizedBox(
                      width: 32,
                      height: 44,
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/imgs/icons/icon_input_camera.svg',
                          width: 24,
                          height: 24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 텍스트 입력 필드 (익명 배지 + 전송 버튼 포함)
                  Expanded(
                    child: Obx(() {
                      final isEnabled =
                          _liveTalkViewModel.isButtonEnabled.value;
                      final isPosting = _liveTalkViewModel.isPosting.value;
                      final isEditMode = _liveTalkViewModel.isEditMode.value;
                      final canTap = isEnabled && !isPosting;

                      return ConstrainedBox(
                        // 한 줄일 때 44 — 상하 13 + 배지 18.
                        constraints: BoxConstraints(
                          minHeight: 44,
                          maxHeight: 120,
                        ),
                        child: TextFormField(
                          controller: _liveTalkViewModel.textController,
                          cursorColor: SDSColor.snowliveBlue,
                          cursorHeight: 16,
                          cursorWidth: 2,
                          maxLines: null,
                          textInputAction: TextInputAction.newline,
                          style: SDSTextStyle.regular.copyWith(
                            fontSize: 13,
                            color: SDSColor.snowliveBlack,
                            height: 1.3,
                          ),
                          decoration: InputDecoration(
                            hintText: '라이브톡을 남겨주세요.',
                            hintStyle: SDSTextStyle.regular.copyWith(
                              fontSize: 13,
                              color: SDSColor.gray400,
                            ),
                            contentPadding: const EdgeInsets.only(
                              top: 13,
                              bottom: 13,
                              left: 8,
                              right: 44,
                            ),
                            prefixIcon: _buildAnonBadge(),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 0,
                              minHeight: 0,
                            ),
                            fillColor: SDSColor.gray50,
                            filled: true,
                            border: OutlineInputBorder(
                              borderSide: const BorderSide(
                                color: SDSColor.gray50,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: const BorderSide(
                                color: SDSColor.snowliveBlue,
                                strokeAlign: BorderSide.strokeAlignInside,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: const BorderSide(
                                color: Colors.transparent,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            isDense: true,
                            suffixIconConstraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 24,
                            ),
                            suffixIcon: GestureDetector(
                              onTap: canTap
                                  ? () async {
                                      FocusScope.of(context).unfocus();
                                      if (isEditMode) {
                                        await _liveTalkViewModel
                                            .updateEditingPost();
                                      } else {
                                        await _liveTalkViewModel.createPost();
                                      }
                                    }
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Image.asset(
                                  canTap
                                      ? 'assets/imgs/icons/icon_livetalk_send.png'
                                      : 'assets/imgs/icons/icon_livetalk_send_g.png',
                                  width: 24,
                                  height: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ✅ (NEW) Preview Layer widget (same file) - 메인뷰 Stack에서 Positioned로 사용
class LiveTalkPreviewLayer extends StatelessWidget {
  const LiveTalkPreviewLayer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final LiveTalkViewModel viewModel = Get.find<LiveTalkViewModel>();

    return Obx(() {
      if (viewModel.selectedImage.value != null) {
        return _buildImagePreview(viewModel);
      }
      if (viewModel.isEditMode.value &&
          viewModel.editingLiveTalk.value?.imageUrl != null &&
          viewModel.editingLiveTalk.value!.imageUrl!.isNotEmpty) {
        return _buildExistingImagePreview(viewModel);
      }

      return const SizedBox.shrink();
    });
  }

  Widget _buildExistingImagePreview(LiveTalkViewModel viewModel) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 40),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF000000).withOpacity(0.75),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                viewModel.editingLiveTalk.value!.imageUrl!,
                height: 120,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: GestureDetector(
              onTap: () => viewModel.removeExistingImage(),
              child: const Icon(Icons.close, color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePreview(LiveTalkViewModel viewModel) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 40),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF000000).withOpacity(0.75),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(viewModel.selectedImage.value!.path),
                height: 120,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Obx(() {
            if (viewModel.isUploadingImage.value) {
              return const SizedBox.shrink();
            }
            return Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => viewModel.removeImage(),
                child: const Icon(Icons.close, color: Colors.white, size: 24),
              ),
            );
          }),
        ],
      ),
    );
  }
}
