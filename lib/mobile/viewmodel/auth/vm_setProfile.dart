import 'package:com.snowlive/core/api/ApiResponse.dart';
import 'package:com.snowlive/core/api/api_login.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get/get_rx/get_rx.dart';
import 'package:get/get_rx/src/rx_types/rx_types.dart';
import 'package:image_picker/image_picker.dart';
import 'package:com.snowlive/mobile/viewmodel/util/vm_imageController.dart';

class SetProfileViewModel extends GetxController {
  final TextEditingController textEditingController = TextEditingController();
  final TextEditingController textEditingControllerYYYY = TextEditingController();
  final TextEditingController textEditingControllerMM = TextEditingController();
  final TextEditingController textEditingControllerDD = TextEditingController();
  final formKey = GlobalKey<FormState>();
  RxString _displayName=''.obs;
  RxBool _isCheckedDisplayName= false.obs;
  RxBool _profileImage = false.obs;
  RxBool _activeCheckDisplaynameButton = false.obs;
  Rx<XFile?> _imageFile = Rx<XFile?>(null);
  Rx<XFile?> _croppedFile = Rx<XFile?>(null);
  RxString _profileImageUrl=''.obs;
  RxString _selectedResortName=''.obs;
  RxInt _selectedResortIndex=99.obs;
  RxString _selectedSkiOrBoard=''.obs;
  RxString _selectedSex=''.obs;
  var _startSnowliveReturn;

  String get displayName => _displayName.value;
  bool get isCheckedDisplayName => _isCheckedDisplayName.value;
  bool get profileImage => _profileImage.value;
  bool get activeCheckDisplaynameButton => _activeCheckDisplaynameButton.value;
  XFile? get imageFile => _imageFile.value;
  XFile? get croppedFile => _croppedFile.value;
  String get profileImageUrl => _profileImageUrl.value;
  String get selectedResortName => _selectedResortName.value;
  String get selectedSkiOrBoard => _selectedSkiOrBoard.value;
  String get selectedSex => _selectedSex.value;
  int get selectedResortIndex => _selectedResortIndex.value;
  dynamic get startSnowliveReturn => _startSnowliveReturn;

  // Dependency Injection

  final ImageController imageController = Get.put(ImageController());

  SetProfileViewModel() {
    textEditingController.addListener(() {
      _isCheckedDisplayName.value = false;
    });
  }

  Future<void> uploadImage(ImageSource source) async {
    try {
      _imageFile.value = await imageController.getSingleImage(source);
      if(_imageFile.value != null)
        _croppedFile.value = await imageController.cropImage(_imageFile.value);
      if(_croppedFile.value != null)
        _profileImage.value = true;

    } catch (e) {
      // 에러 처리
      print('Image upload error: $e');
    }
  }

  Future<void> getImageUrl() async {
    if (_croppedFile.value != null) {
      try {
        _profileImageUrl.value = await imageController.setNewImage(
          _croppedFile.value!,
          onError: (String requestType, String error) {
            // 온보딩 시점에는 user_id가 없으므로 로그만 출력
            print('[OnboardingProfileError] $requestType: $error');
          },
        );
      } catch (e) {
        print('Profile image upload error: $e');
      }
    }
  }


  Future<bool> startSnowlive(Map<String, dynamic> body) async {
    // 폼 검증 실패면 조용히 false(호출부가 로딩 닫음). currentState null-safe.
    if (!(formKey.currentState?.validate() ?? false)) return false;
    try {
      ApiResponse response = await LoginAPI().registerUser(body);
      if (response.success) {
        _startSnowliveReturn = response.data;
        return true; // 성공 시 true 반환
      }
      Get.snackbar('회원가입 실패', '잠시 후 다시 시도해주세요.');
      return false; // 실패 시 false — 호출부 finally가 로딩을 닫는다.
    } catch (e) {
      // registerUser는 이제 실패를 error로 돌려주지만, 혹시 모를 예외도 무한로딩 방지.
      print('startSnowlive error: $e');
      Get.snackbar('회원가입 실패', '잠시 후 다시 시도해주세요.');
      return false;
    }
  }


  void cancelSelectedImage(){
    _profileImage.value = false;
    _croppedFile.value = null;
  }

  void toggleCheckDisplayname(bool active){
    _activeCheckDisplaynameButton.value = active;
  }

  void selectResortInfo(int selectedIndex){
    _selectedResortIndex.value = selectedIndex;
    _selectedResortName.value = resortNameList[selectedIndex]!;
  }

  void selectSkiOrBoard(String selected){
    _selectedSkiOrBoard.value = selected;
  }

  void selectSex(String selected){
    _selectedSex.value = selected;
  }


  Future<void> checkDisplayName(body) async{
    ApiResponse response = await LoginAPI().checkDisplayName(body);
    if(response.success){
      print(response.data['message']);
      _isCheckedDisplayName.value = true;
      _displayName.value = textEditingController.text;
    } else{
      _isCheckedDisplayName.value = false;

    }
  }



}

