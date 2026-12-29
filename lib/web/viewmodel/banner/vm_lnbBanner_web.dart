import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/web/viewmodel/paid/vm_paidVisibility_web.dart';
import 'package:com.snowlive/web/widget/gnb/w_gnb_lnb_banners.dart';
import 'package:get/get.dart';

/// 웹 LNB(좌측 네비) 배너를 어드민(배너관리 · target=lnbWeb)과 연동한다.
/// 어드민 → Postgres Banner → Firestore `banner/lnbWeb`(slides 배열) → 이 서비스가
/// 구독·필터해서 전역 [lnbBanners]에 주입한다. GNB가 항상 떠 있으므로 permanent 등록.
///
/// slide 필터(홈 히어로와 동일 계열):
///   - visible != true        → 숨김(= 어드민 '노출 ON' OFF)
///   - qaOnly  && 프로덕션호스트 → 숨김(= 'QA에서만 노출')
///   - testerOnly && 비테스터  → 숨김(= '테스터에게만 공개')
class LnbBannerControllerWeb extends GetxController {
  static const String _collection = 'banner';
  static const String _doc = 'lnbWeb';

  StreamSubscription? _sub;
  List<Map<String, dynamic>> _slides = const [];

  bool get _isProdHost => Uri.base.host.endsWith('snowlive.kr');

  @override
  void onInit() {
    super.onInit();
    _sub = FirebaseFirestore.instance
        .collection(_collection)
        .doc(_doc)
        .snapshots()
        .listen((snap) {
      final data = snap.data();
      final slides = data == null ? null : data['slides'];
      _slides = (slides is List)
          ? slides.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
          : const [];
      _apply();
    }, onError: (_) {
      _slides = const [];
      _apply();
    });
    // 테스터 판정(visibility API)은 비동기로 늦게 올 수 있으니, 그 값이 바뀌면 재필터.
    if (Get.isRegistered<PaidVisibilityControllerWeb>()) {
      final pv = Get.find<PaidVisibilityControllerWeb>();
      ever<bool>(pv.isTesterRx, (_) => _apply());
      ever<bool>(pv.ready, (_) => _apply());
    }
  }

  String? _str(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }

  void _apply() {
    final isTester = PaidVisibilityControllerWeb.isTester;
    final out = <LnbBanner>[];
    for (final s in _slides) {
      if (s['visible'] != true) continue;
      if (s['qaOnly'] == true && _isProdHost) continue;
      if (s['testerOnly'] == true && !isTester) continue;
      final image = _str(s, 'imageUrl');
      if (image == null) continue;
      out.add(LnbBanner(
        imageUrl: image,
        linkUrl: _str(s, 'landingUrl') ?? '',
        mobileImageUrl: _str(s, 'imageUrlMobile'),
        tabletImageUrl: _str(s, 'imageUrlTablet'),
        newTab: s['landingNewTab'] != false,
      ));
    }
    lnbBanners.assignAll(out);
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }
}
