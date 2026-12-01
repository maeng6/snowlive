import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:get/get.dart';

/// GNB(사이드바/드로어)가 '눈송이 상점' 메뉴를 보여줄지 판정하기 위한 전역 게이트.
///
/// 라우트 스코프인 [SnowballShopViewModelWeb]과 달리 이건 항상 떠 있는 GNB가
/// 구독할 수 있도록 `main_web`에서 permanent로 등록한다. 상점 공개 규칙
/// (open + 전체공개/허용크루/허용유저)은 상점 뷰모델과 **완전히 동일**하다.
/// 어드민이 "테스트계정만"으로 켜두면 user_list에 담긴 테스트계정에만 열린다.
class SnowballGateWeb extends GetxService {
  final UserViewModel _userViewModel = Get.find<UserViewModel>();

  final Rxn<Map<String, dynamic>> market = Rxn<Map<String, dynamic>>();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  int? get _myUserId => _userViewModel.user.user_id as int?;

  bool get _shopOpen => (market.value?['open'] as bool?) ?? false;
  bool get _toEveryone => (market.value?['to_everyone'] as bool?) ?? false;
  String get _visibility => (market.value?['visibility'] as String?) ?? 'all';

  int? _asInt(dynamic v) => v is int ? v : int.tryParse('$v');

  bool get _inCrewList {
    final cid = _userViewModel.user.crew_id;
    if (cid == null) return false;
    final list = (market.value?['crew_list'] as List?) ?? const [];
    return list.map(_asInt).contains(cid);
  }

  bool get _inUserList {
    final id = _myUserId;
    if (id == null) return false;
    final list = (market.value?['user_list'] as List?) ?? const [];
    return list.map(_asInt).contains(id);
  }

  /// 메뉴 노출 여부: 숨김 아님 + open + (전체공개 or 허용 크루 or 허용 유저).
  bool get canEnterShop =>
      _visibility != 'off' &&
      _shopOpen &&
      (_toEveryone || _inCrewList || _inUserList);

  @override
  void onInit() {
    super.onInit();
    _sub = FirebaseFirestore.instance
        .collection('snowball_market')
        .doc('snowball_market')
        .snapshots()
        .listen((snap) => market.value = snap.data());
  }

  @override
  void onClose() {
    _sub?.cancel();
    _sub = null;
    super.onClose();
  }
}
