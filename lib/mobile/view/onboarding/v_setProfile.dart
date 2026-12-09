import 'dart:io';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_setProfile.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_notificationController.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/widget/w_favoriteResort.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:com.snowlive/mobile/widget/w_sex.dart';
import 'package:com.snowlive/mobile/widget/w_skiorboard.dart';
import 'package:extended_image/extended_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_udid/flutter_udid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SetProfileView extends StatelessWidget {


  FocusNode textFocus = FocusNode();


  @override
  Widget build(BuildContext context) {

    final SetProfileViewModel _setProfileViewModel = Get.find<SetProfileViewModel>();
    final UserViewModel _userViewModel = Get.find<UserViewModel>();
    final NotificationController _notificationController = Get.find<NotificationController>();
    final double _statusBarSize = MediaQuery.of(context).padding.top;
    int? selectedIndex;
    String? selectedSkiOrBoard;
    String? selectedSex;
    Size _size = MediaQuery.of(context).size;

    return GestureDetector(
      onTap: (){
        textFocus.unfocus();
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(44),
          child: AppBar(
            leading: Padding(
          padding: EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg', width: 26, height: 26),
            highlightColor: Colors.transparent,
          ),
        ),
            backgroundColor: Colors.white,
            foregroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0.0,
            centerTitle: false,
            titleSpacing: 0,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.only(top: 10, left: 16, right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: (){
                          textFocus.unfocus();
                          showModalBottomSheet(
                            backgroundColor: Colors.transparent,
                            context: context,
                            builder: (context) => Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                                color: SDSColor.snowliveWhite,
                              ),
                              child: SafeArea(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                                    color: SDSColor.snowliveWhite,
                                  ),
                                  padding: EdgeInsets.only(bottom: 20, right: 20, left: 20, top: 12),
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
                                            style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                            textAlign: TextAlign.center,
                                          ),
                                          SizedBox(height: 8),
                                          Text(
                                            '프로필 이미지를 나중에 설정 하시려면,\n기본 이미지로 설정해주세요.',
                                            style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500, height: 1.4),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                      Expanded(child: Container()),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                        children: [
                                          Expanded(
                                            child: ElevatedButton(
                                              onPressed:
                                                  () => _setProfileViewModel.uploadImage(ImageSource.camera),
                                              child: Text(
                                                '사진 촬영',
                                                style: SDSTextStyle.bold.copyWith(
                                                    color: SDSColor.snowliveWhite,
                                                    fontSize: 16),
                                              ),
                                              style: TextButton.styleFrom(
                                                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
                                                  splashFactory: InkRipple.splashFactory,
                                                  elevation: 0,
                                                  minimumSize: Size(100, 48),
                                                  backgroundColor: SDSColor.sBlue500
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 10,
                                          ),
                                          Expanded(
                                            child: ElevatedButton(
                                              onPressed: () {
                                                Navigator.pop(context);
                                                _setProfileViewModel.uploadImage(ImageSource.gallery);
                                              },
                                              child: Text(
                                                '앨범에서 선택',
                                                style: SDSTextStyle.bold.copyWith(
                                                    color: SDSColor.snowliveWhite,
                                                    fontSize: 16),
                                              ),
                                              style: TextButton.styleFrom(
                                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
                                                splashFactory: InkRipple.splashFactory,
                                                elevation: 0,
                                                minimumSize: Size(100, 48),
                                                backgroundColor: SDSColor.snowliveBlue,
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
                        },
                        child: Obx(()=>Stack(
                          children: [
                            if (_setProfileViewModel.profileImage && _setProfileViewModel.croppedFile != null)
                              Container(
                                width: 120,
                                height: 120,
                                child: CircleAvatar(
                                  backgroundColor: SDSColor.gray50,
                                  backgroundImage:
                                  FileImage(File(_setProfileViewModel.croppedFile!.path)),
                                ),
                              ),
                            if (!_setProfileViewModel.profileImage )
                              Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                ),
                                child: Image.asset(
                                  'assets/imgs/profile/img_profile_default_circle.png',
                                  width: 120,
                                  height: 120,
                                ),
                              ),
                            Positioned(
                                bottom: 4,
                                right: 4,
                                child: GestureDetector(
                                  child: Image.asset(
                                      _setProfileViewModel.profileImage
                                          ? 'assets/imgs/icons/icon_profile_delete.png'
                                          : 'assets/imgs/icons/icon_profile_add.png',
                                      scale: 4),
                                  onTap: () {
                                    if (_setProfileViewModel.profileImage) {
                                      _setProfileViewModel.cancelSelectedImage();
                                    }
                                  },
                                )),
                          ],
                        ) ),
                      ),
                      SizedBox(height: 30,),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('닉네임', style: SDSTextStyle.regular.copyWith(
                                fontSize: 12,
                                color: SDSColor.gray900
                            ),),
                            Padding(
                              padding: const EdgeInsets.only(left: 2, top: 2),
                              child: Container(
                                width: 4,
                                height: 4,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: SDSColor.red,
                                ),
                              ),
                            )
                          ],
                        ),
                      ),
                      SizedBox(height: 8),
                      Form(
                        key: _setProfileViewModel.formKey,
                        child: Container(
                          child: Center(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Obx(() => Stack(
                                  children: [
                                    TextFormField(
                                      textAlignVertical: TextAlignVertical.center,
                                      cursorColor: SDSColor.snowliveBlue,
                                      cursorHeight: 16,
                                      cursorWidth: 2,
                                      autovalidateMode: AutovalidateMode.onUserInteraction,
                                      controller: _setProfileViewModel.textEditingController,
                                      focusNode: textFocus,
                                      style: SDSTextStyle.regular.copyWith(fontSize: 15),
                                      strutStyle: StrutStyle(fontSize: 14, leading: 0),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.deny(RegExp(r'\s')), // 띄어쓰기 입력 차단
                                        LengthLimitingTextInputFormatter(10), // 최대 10글자 제한
                                      ],
                                      decoration: InputDecoration(
                                        floatingLabelBehavior: FloatingLabelBehavior.never,
                                        errorMaxLines: 2,
                                        errorStyle: SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.red),
                                        labelStyle: SDSTextStyle.regular.copyWith(color: SDSColor.gray400, fontSize: 14),
                                        hintStyle: SDSTextStyle.regular.copyWith(color: SDSColor.gray400, fontSize: 14),
                                        hintText: '닉네임을 입력해 주세요.(최대 10자)',
                                        labelText: '닉네임을 입력해 주세요.(최대 10자)',
                                        contentPadding: EdgeInsets.only(top: 10, bottom: 10, left: 12, right: 50),
                                        fillColor: SDSColor.gray50,
                                        hoverColor: SDSColor.snowliveBlue,
                                        filled: true,
                                        focusColor: SDSColor.snowliveBlue,
                                        border: OutlineInputBorder(
                                          borderSide: BorderSide(color: SDSColor.gray50),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderSide: BorderSide(color: SDSColor.red, strokeAlign: BorderSide.strokeAlignInside, width: 1.5),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: BorderSide(color: SDSColor.snowliveBlue, strokeAlign: BorderSide.strokeAlignInside, width: 1.5),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: BorderSide(color: Colors.transparent),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                      validator: (val) {
                                        WidgetsBinding.instance.addPostFrameCallback((_) {
                                          if (val!.length <= 10 && val.length >= 1) {
                                            _setProfileViewModel.toggleCheckDisplayname(true);
                                          } else {
                                            _setProfileViewModel.toggleCheckDisplayname(false);
                                          }
                                        });
                                        if (val!.length <= 10 && val.length >= 1) {
                                          return null;
                                        } else if (val.length == 0) {
                                          return '닉네임을 입력해주세요.';
                                        } else {
                                          return '최대 입력 가능한 글자 수를 초과했습니다.';
                                        }
                                      },
                                    ),
                                    Positioned(
                                      right: 0,
                                      top: 0,
                                      bottom: 0,
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                            surfaceTintColor: Colors.transparent,
                                            overlayColor: Colors.transparent
                                        ),
                                        onPressed: (_setProfileViewModel.activeCheckDisplaynameButton == true && !_setProfileViewModel.isCheckedDisplayName)
                                            ? () async {
                                          CustomFullScreenDialog.showDialog();
                                          // 체크 요청이 지연/실패해도 로딩을 반드시 닫는다(무한로딩 방지).
                                          try {
                                            await _setProfileViewModel.checkDisplayName({
                                              "display_name": _setProfileViewModel.textEditingController.text,
                                            });
                                          } finally {
                                            CustomFullScreenDialog.cancelDialog();
                                          }
                                          FocusScope.of(context).unfocus();
                                          textFocus.unfocus();
                                          if (!_setProfileViewModel.isCheckedDisplayName)
                                            Get.dialog(
                                                AlertDialog(
                                                  actionsPadding: EdgeInsets.only(bottom: 24, left: 24, right: 24, top: 30),
                                                  contentPadding: EdgeInsets.only(left: 28, right: 28, top: 30),
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                  buttonPadding: EdgeInsets.symmetric(horizontal: 24, vertical: 0),
                                                  content: Container(
                                                    width: 232,
                                                    child: Column(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Text('이미 존재하는 닉네임이에요',
                                                          style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                          textAlign: TextAlign.center,
                                                        ),
                                                        Padding(
                                                          padding: EdgeInsets.only(top: 8),
                                                          child: Text(
                                                            '다른 사용자의 닉네임과 중복되지 않는\n다른 닉네임을 사용해주세요.',
                                                            style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500),
                                                            textAlign: TextAlign.center,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  actions: [
                                                    Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        Container(
                                                          width: 240,
                                                          child: TextButton(
                                                            onPressed: () {
                                                              Navigator.pop(context);
                                                            },
                                                            child: Text(
                                                              '확인',
                                                              style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ));
                                        }
                                            : (){},
                                        child: _setProfileViewModel.isCheckedDisplayName
                                            ? Text('검사완료', style: SDSTextStyle.bold.copyWith(
                                            color: SDSColor.gray500
                                        ),
                                        )
                                            : Text('중복검사',style: SDSTextStyle.bold.copyWith(
                                            color: _setProfileViewModel.activeCheckDisplaynameButton == true
                                                ? SDSColor.snowliveBlue
                                                : SDSColor.gray600
                                        ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )),
                                SizedBox(height: 24),
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('자주가는 스키장', style: SDSTextStyle.regular.copyWith(
                                          fontSize: 12,
                                          color: SDSColor.gray900
                                      ),),
                                      Padding(
                                        padding: const EdgeInsets.only(left: 2, top: 2),
                                        child: Container(
                                          width: 4,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(10),
                                            color: SDSColor.red,
                                          ),
                                        ),
                                      )
                                    ],
                                  ),
                                ),
                                SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () async {
                                    textFocus.unfocus();
                                    selectedIndex = await showModalBottomSheet<int>(
                                      constraints: BoxConstraints(
                                        maxHeight: _size.height - _statusBarSize - 44,
                                      ),
                                      backgroundColor: Colors.white,
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (context) => SafeArea(child: FavoriteResortWidget()),
                                    );
                                    if(selectedIndex != null)
                                      _setProfileViewModel.selectResortInfo(selectedIndex!);
                                  },
                                  child: Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: SDSColor.gray50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    padding: EdgeInsets.symmetric(horizontal: 12),
                                    child: Obx(()=>Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _setProfileViewModel.selectedResortName == ''
                                              ? '자주가는 스키장 선택'
                                              : _setProfileViewModel.selectedResortName,
                                          style: SDSTextStyle.regular.copyWith(
                                            color: _setProfileViewModel.selectedResortName == '' ? SDSColor.gray400 : SDSColor.gray900,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Image.asset(
                                          'assets/imgs/icons/icon_dropdown.png',
                                          fit: BoxFit.cover,
                                          width: 20,
                                        ),
                                      ],
                                    )),
                                  ),
                                ),
                                SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Text('자주가는 스키장과 관련된 다양한 서비스를 즐길 수 있습니다',
                                    style: SDSTextStyle.regular.copyWith(
                                        color: SDSColor.gray500,
                                        fontSize: 12
                                    ),
                                  ),
                                ),
                                SizedBox(height: 24),
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('종목', style: SDSTextStyle.regular.copyWith(
                                          fontSize: 12,
                                          color: SDSColor.gray900
                                      ),),
                                      Padding(
                                        padding: const EdgeInsets.only(left: 2, top: 2),
                                        child: Container(
                                          width: 4,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(10),
                                            color: SDSColor.red,
                                          ),
                                        ),
                                      )
                                    ],
                                  ),

                                ),
                                SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () async {
                                    textFocus.unfocus();
                                    selectedSkiOrBoard = await showModalBottomSheet<String>(
                                      constraints: BoxConstraints(
                                        maxHeight: 340,
                                      ),
                                      backgroundColor: Colors.white,
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (context) => SafeArea(child: SkiorboardWidget()),
                                    );
                                    if(selectedSkiOrBoard != null)
                                      _setProfileViewModel.selectSkiOrBoard(selectedSkiOrBoard!);
                                  },
                                  child: Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: SDSColor.gray50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    padding: EdgeInsets.symmetric(horizontal: 12),
                                    child: Obx(()=> Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _setProfileViewModel.selectedSkiOrBoard == ''
                                              ? '스키 또는 스노보드 선택'
                                              : _setProfileViewModel.selectedSkiOrBoard,
                                          style: SDSTextStyle.regular.copyWith(
                                            color: _setProfileViewModel.selectedSkiOrBoard == '' ? SDSColor.gray400 : SDSColor.gray900,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Image.asset(
                                          'assets/imgs/icons/icon_dropdown.png',
                                          fit: BoxFit.cover,
                                          width: 20,
                                        ),
                                      ],
                                    )),
                                  ),
                                ),
                                SizedBox(height: 24),
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('성별', style: SDSTextStyle.regular.copyWith(
                                          fontSize: 12,
                                          color: SDSColor.gray900
                                      ),),
                                      Padding(
                                        padding: const EdgeInsets.only(left: 2, top: 2),
                                        child: Container(
                                          width: 4,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(10),
                                            color: SDSColor.red,
                                          ),
                                        ),
                                      )
                                    ],
                                  ),
                                ),
                                SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () async {
                                    textFocus.unfocus();
                                    selectedSex = await showModalBottomSheet<String>(
                                      constraints: BoxConstraints(
                                        maxHeight: 340,
                                      ),
                                      backgroundColor: Colors.white,
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (context) => SafeArea(child: SexWidget()),
                                    );
                                    if(selectedSex != null)
                                      _setProfileViewModel.selectSex(selectedSex!);
                                  },
                                  child: Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: SDSColor.gray50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    padding: EdgeInsets.symmetric(horizontal: 12),
                                    child: Obx(()=> Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _setProfileViewModel.selectedSex == ''
                                              ? '성별 선택'
                                              : _setProfileViewModel.selectedSex,
                                          style: SDSTextStyle.regular.copyWith(
                                            color: _setProfileViewModel.selectedSex == '' ? SDSColor.gray400 : SDSColor.gray900,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Image.asset(
                                          'assets/imgs/icons/icon_dropdown.png',
                                          fit: BoxFit.cover,
                                          width: 20,
                                        ),
                                      ],
                                    )),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 50,),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Text('입력해주신 정보는 이후에도 변경이 가능합니다.',
                    style: SDSTextStyle.regular.copyWith(
                        fontSize: 13,
                        color: SDSColor.gray400
                    ),),
                  Obx(() =>
                  (_setProfileViewModel.selectedResortIndex != 99
                      && _setProfileViewModel.displayName != ''
                      && _setProfileViewModel.selectedSkiOrBoard != ''
                      && _setProfileViewModel.selectedSex != ''
                  )
                      ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: ElevatedButton(
                      onPressed: () async {
                        // Firebase 세션이 끊겼으면(uid null) 강제 언래핑 크래시로 로딩이
                        // 영영 안 닫혔다 → 먼저 가드하고 로그인부터 다시 하게 안내한다.
                        final _uid = FirebaseAuth.instance.currentUser?.uid;
                        if (_uid == null) {
                          Get.snackbar('로그인 필요', '로그인이 만료됐어요. 다시 로그인해주세요.');
                          return;
                        }
                        CustomFullScreenDialog.showDialog();
                        // 어느 단계에서 예외가 나도 로딩을 반드시 닫는다(무한로딩 방지).
                        try {
                          await _setProfileViewModel.getImageUrl();
                          // 가입 시 실제 기기 UDID를 device_id로 저장(교차기기 중복방지 가드 기준값).
                          // 조회 실패/시뮬레이터면 '1' 폴백 — 다음 앱 시작 때 authcheck가 실제값으로 치유.
                          String _signupDeviceId = '1';
                          try {
                            final _udid = await FlutterUdid.udid;
                            if (_udid != null &&
                                _udid.isNotEmpty &&
                                !_udid.toLowerCase().contains('simulator')) {
                              _signupDeviceId = _udid;
                            }
                          } catch (_) {}
                          bool isSuccess = await _setProfileViewModel.startSnowlive({
                            "uid": _uid,
                            "email": "$_uid@1.com",
                            "favorite_resort": _setProfileViewModel.selectedResortIndex + 1,
                            "device_id": _signupDeviceId,
                            "device_token": '1',
                            "profile_image_url_user": _setProfileViewModel.profileImageUrl,
                            "display_name": _setProfileViewModel.displayName,
                            "skiorboard": _setProfileViewModel.selectedSkiOrBoard,
                            "sex": _setProfileViewModel.selectedSex,
                          });
                          if (isSuccess) {
                            _userViewModel.updateUserModel_data(_setProfileViewModel.startSnowliveReturn);
                            await getSecureStorage().write(key: 'localUid', value: _uid);
                            await getSecureStorage().write(key: 'device_id', value: _signupDeviceId);
                            await getSecureStorage().write(key: 'device_token', value: '1');
                            await getSecureStorage().write(key: 'user_id', value: _userViewModel.user.user_id.toString());
                            Get.offAllNamed(AppRoutes.mainHome); // 성공 시 메인 홈 이동
                          } else {
                            // 실패 시 startSnowlive가 스낵바로 안내함(홈 이동 안 함).
                            print('회원가입 실패: 서버 등록 문제');
                          }
                        } catch (e) {
                          print('회원가입 처리 중 예외: $e');
                          Get.snackbar('회원가입 실패', '잠시 후 다시 시도해주세요.');
                        } finally {
                          CustomFullScreenDialog.cancelDialog();
                        }
                      },
                      style: TextButton.styleFrom(
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(6)),
                        ),
                        elevation: 0,
                        splashFactory: InkRipple.splashFactory,
                        minimumSize: Size(double.infinity, 48),
                        backgroundColor: SDSColor.snowliveBlue,
                      ),
                      child: Text('시작하기',
                        style: SDSTextStyle.bold
                            .copyWith(color: SDSColor.snowliveWhite, fontSize: 16),
                      ),
                    ),
                  )
                      : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: ElevatedButton(
                      onPressed: () {},
                      child: Text('시작하기',
                        style: SDSTextStyle.bold
                            .copyWith(color: SDSColor.snowliveWhite, fontSize: 16),
                      ),
                      style: TextButton.styleFrom(
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                          ),
                          elevation: 0,
                          splashFactory: InkRipple.splashFactory,
                          minimumSize: Size(double.infinity, 48),
                          backgroundColor:  SDSColor.gray200
                      ),
                    ),
                  ),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
