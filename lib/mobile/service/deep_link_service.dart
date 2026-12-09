import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/mobile/util/secure_storage_helper.dart';
import 'package:com.snowlive/mobile/view/ride/v_rideDetailPage.dart';
import 'package:com.snowlive/mobile/view/ride/v_rideListPage.dart';

class DeepLinkService extends GetxService {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;

  /// 콜드 스타트 시 보류된 딥링크
  Uri? _pendingUri;

  /// iOS warm start 중복 방지용
  DateTime? _lastHandledAt;
  String? _lastHandledUrl;

  static const _nativeChannel = MethodChannel('deep_link_native');

  @override
  void onInit() {
    super.onInit();
    _appLinks = AppLinks();
    _listenDeepLinks();
    _listenNativeChannel();
    _handleInitialLink();
  }

  /// iOS AppDelegate에서 직접 전달하는 URL 수신 (warm start 보완)
  void _listenNativeChannel() {
    _nativeChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final url = call.arguments as String?;
        if (url != null) {
          _onUriWithDedup(Uri.parse(url));
        }
      }
    });
  }

  /// 중복 호출 방지 (app_links + native channel 동시 수신 대비)
  void _onUriWithDedup(Uri uri) {
    final now = DateTime.now();
    final url = uri.toString();
    if (_lastHandledUrl == url &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!).inSeconds < 3) {
      return; // 3초 이내 같은 URL은 무시
    }
    _lastHandledUrl = url;
    _lastHandledAt = now;
    _onUri(uri);
  }

  Future<void> _handleInitialLink() async {
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null) {
        // 앱 UI가 아직 준비 안 됐을 수 있으므로 보류
        _pendingUri = uri;
      }
    } catch (_) {}
  }

  /// 앱 UI 준비 완료 후 호출 (예: 스플래시 → 홈/로그인 전환 시)
  void processPendingDeepLink() {
    if (_pendingUri != null) {
      final uri = _pendingUri!;
      _pendingUri = null;
      _onUri(uri);
    }
  }

  void _listenDeepLinks() {
    _sub = _appLinks.uriLinkStream.listen(_onUriWithDedup);
  }

  void _onUri(Uri uri) {
    if (uri.scheme == 'snowlive' && uri.host == 'paceface-link') {
      _handlePacefaceLink();
      return;
    }
    // 데이터랩 라이딩 경로 열기 — 유니버설 링크(https://app.snowlive.kr/datalab/...)와
    // 커스텀 스킴(snowlive://datalab/...) 둘 다 받는다. 웹 PC의 '앱 열기'가 이 링크를 연다.
    if (_isDataLabLink(uri)) {
      _handleDataLabLink(uri);
      return;
    }
  }

  bool _isDataLabLink(Uri uri) {
    // https://app.snowlive.kr/open/datalab/... (유니버설 링크) 또는
    // snowlive://datalab/... (커스텀 스킴).
    if (uri.host == 'app.snowlive.kr') return uri.pathSegments.contains('datalab');
    return uri.scheme == 'snowlive' && uri.host == 'datalab';
  }

  /// `.../datalab/ride?track=<id>` → 궤적 상세, `.../datalab/routes?ids=...` → 라이딩 목록.
  void _handleDataLabLink(Uri uri) {
    final segs = uri.pathSegments;
    String? kind;
    if (uri.host == 'datalab') {
      kind = segs.isNotEmpty ? segs.first : null; // snowlive://datalab/ride
    } else {
      // https://app.snowlive.kr/open/datalab/<kind> — 'datalab' 다음 세그먼트.
      final i = segs.indexOf('datalab');
      if (i >= 0 && i + 1 < segs.length) kind = segs[i + 1];
    }
    final track = int.tryParse(uri.queryParameters['track'] ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kind == 'ride' && track != null) {
        Get.to(() => RideDetailPage(trackId: track));
      } else {
        // routes(멀티)나 track 누락 시 라이딩 목록으로.
        Get.to(() => const RideListPage());
      }
    });
  }

  Future<void> _handlePacefaceLink() async {
    final userIdStr = await getSecureStorage().read(key: 'user_id');
    if (userIdStr == null || userIdStr.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.dialog(
          AlertDialog(
            title: Text(
              'PaceFace 연동',
              style: SDSTextStyle.bold.copyWith(
                fontSize: 16,
                color: SDSColor.gray900,
              ),
            ),
            content: Text(
              '스노우라이브에 로그인 후\nPACEFACE 연동을 진행해 주세요.',
              style: SDSTextStyle.regular.copyWith(
                fontSize: 14,
                color: SDSColor.gray500,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(),
                child: Text(
                  '확인',
                  style: SDSTextStyle.bold.copyWith(
                    color: SDSColor.snowliveBlue,
                  ),
                ),
              ),
            ],
          ),
        );
      });
      return;
    }

    final callbackUri = Uri.parse(
      'paceface://snowlive-callback?snowlive_user_id=$userIdStr',
    );
    await launchUrl(callbackUri, mode: LaunchMode.externalApplication);
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }
}