import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';

class WebPage extends StatefulWidget {
  const WebPage({super.key, this.url, this.title});
  final String? url;
  // 상단 바 가운데에 표시할 제목(있으면). 외부 URL을 노출하지 않고 이 텍스트만 보인다.
  final String? title;

  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();

    // ✅ WebViewController 초기화 (WebView 대신)
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // 토스페이먼츠 결제 시 카카오페이·토스·삼성페이·카드사 앱은 http(s)가
      // 아닌 intent:// 또는 커스텀 스킴(supertoss://, kakaotalk:// 등)으로 뜬다.
      // 웹뷰는 http(s)만 처리하므로, 그 외 스킴은 가로채 외부 앱으로 띄운다.
      ..setNavigationDelegate(
        NavigationDelegate(
          // 첫 페이지 로드 동안 로딩 스피너를 띄운다(까만 웹뷰 배경이 몇 초 보이는
          // 대신 바로 CustomFullScreenDialog). 완료/에러 시 내린다.
          onPageFinished: (_) => _hideLoading(),
          onWebResourceError: (_) => _hideLoading(),
          onNavigationRequest: (req) {
            final url = req.url;
            if (url.startsWith('http://') || url.startsWith('https://') ||
                url.startsWith('about:') || url.startsWith('data:') ||
                url.startsWith('javascript:') || url.startsWith('blob:')) {
              return NavigationDecision.navigate;
            }
            // 그 외(intent://, 앱 스킴 등)는 외부 앱으로 넘긴다.
            _launchExternal(url);
            return NavigationDecision.prevent;
          },
        ),
      )
      // 웹(데이터랩 경로보기 등)이 '이미지/영상 저장'을 누르면, 웹뷰에선 다운로드가
      // 갤러리에 안 들어가므로(캡쳐화면만 뜸) 바이트를 이 채널로 넘겨 **네이티브가
      // 기기 갤러리에 저장**하고 스낵바로 알린다(라이딩 기록 카드와 동일 경험).
      ..addJavaScriptChannel('SnowliveSave',
          onMessageReceived: (msg) => _saveFromWeb(msg.message))
      ..loadRequest(_withInAppFlag(widget.url ?? 'https://example.com'));

    // 화면 진입 즉시 로딩 다이얼로그 — 첫 프레임 직후 띄운다(라우트 push 직후
    // Get.dialog가 안전하게 붙게). 페이지 완료(onPageFinished)에 내린다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) CustomFullScreenDialog.showDialog();
    });
  }

  bool _loadingShown = true;

  /// 로딩 스피너 내리기 — 중복 호출(완료/에러 동시) 되어도 한 번만 닫는다.
  void _hideLoading() {
    if (!_loadingShown) return;
    _loadingShown = false;
    CustomFullScreenDialog.cancelDialog();
  }

  @override
  void dispose() {
    // 로딩 중에 뒤로가기 등으로 화면을 벗어나도 스피너가 남지 않게.
    _hideLoading();
    super.dispose();
  }

  /// 스낵바를 async 콜백에서 띄우기 위한 메신저 키(웹뷰 저장 결과 안내).
  final GlobalKey<ScaffoldMessengerState> _msgKey =
      GlobalKey<ScaffoldMessengerState>();

  void _toast(String message) {
    _msgKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
  }

  /// 웹(SnowliveSave 채널)이 보낸 `{filename, mime, b64}`를 받아 **기기 갤러리에 저장**.
  /// 이미지(png/gif)는 바이트로, 영상(mp4/webm)은 임시파일로 떨궈 Gal에 넘긴다.
  Future<void> _saveFromWeb(String message) async {
    try {
      final map = jsonDecode(message) as Map<String, dynamic>;
      final String mime = (map['mime'] as String?) ?? 'image/png';
      final String filename = (map['filename'] as String?) ?? 'snowlive';
      final bytes = base64Decode(map['b64'] as String);
      final bool isVideo = mime.startsWith('video');
      if (isVideo) {
        final dir = await getTemporaryDirectory();
        final path = '${dir.path}/$filename';
        await File(path).writeAsBytes(bytes, flush: true);
        await Gal.putVideo(path, album: 'Snowlive');
      } else {
        await Gal.putImageBytes(bytes, name: filename, album: 'Snowlive');
      }
      _toast(isVideo ? '영상을 저장했어요.' : '이미지를 저장했어요.');
    } catch (e) {
      _toast('저장에 실패했어요.');
      debugPrint('[WebPage] 웹뷰 저장 실패: $e');
    }
  }

  /// 뒤로가기 — 웹뷰 히스토리가 있으면 그 안에서 한 칸 뒤로(경로보기 등 현재 화면만
  /// 닫힘), 없으면(웹 루트) 이 웹뷰 페이지를 닫아 앱 홈으로 돌아간다.
  Future<void> _handleBack() async {
    if (await _controller.canGoBack()) {
      _controller.goBack();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  /// 결제·인증 앱을 외부로 띄운다. 안드로이드 intent:// 는 실제 스킴/폴백/
  /// 마켓으로 변환해서 실행한다. iOS·그 외 커스텀 스킴은 그대로 외부 실행.
  Future<void> _launchExternal(String url) async {
    try {
      if (url.startsWith('intent://')) {
        await _launchAndroidIntent(url);
        return;
      }
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 설치 안 됨 등으로 실패하면 조용히 무시(사용자가 다른 결제수단 선택).
    }
  }

  /// Android `intent://host/path#Intent;scheme=S;package=P;S.browser_fallback_url=U;end`
  /// 를 파싱해 ①앱 스킴으로 실행 → 실패 시 ②fallback URL → ③마켓(앱 설치) 순으로 시도.
  Future<void> _launchAndroidIntent(String url) async {
    String? scheme;
    String? package;
    String? fallback;
    final hashIdx = url.indexOf('#Intent;');
    final head = hashIdx >= 0 ? url.substring('intent://'.length, hashIdx) : '';
    if (hashIdx >= 0) {
      final frag = url.substring(hashIdx + '#Intent;'.length);
      for (final part in frag.split(';')) {
        if (part.startsWith('scheme=')) scheme = part.substring(7);
        else if (part.startsWith('package=')) package = part.substring(8);
        else if (part.startsWith('S.browser_fallback_url=')) {
          fallback = Uri.decodeFull(part.substring('S.browser_fallback_url='.length));
        }
      }
    }
    // ① 실제 앱 스킴으로 실행 (scheme://host/path)
    if (scheme != null && scheme.isNotEmpty && head.isNotEmpty) {
      try {
        if (await launchUrl(Uri.parse('$scheme://$head'),
            mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {}
    }
    // ② 브라우저 폴백 URL
    if (fallback != null && fallback.isNotEmpty) {
      try {
        if (await launchUrl(Uri.parse(fallback),
            mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {}
    }
    // ③ 플레이스토어로 앱 설치 유도
    if (package != null && package.isNotEmpty) {
      try {
        await launchUrl(Uri.parse('market://details?id=$package'),
            mode: LaunchMode.externalApplication);
      } catch (_) {
        await launchUrl(
            Uri.parse('https://play.google.com/store/apps/details?id=$package'),
            mode: LaunchMode.externalApplication);
      }
    }
  }

  /// 스라웹(snowlive.kr / *.web.app)을 인앱 웹뷰로 열 때 inapp=1을 붙여
  /// 웹의 '앱으로 보기' 유도 바텀시트를 띄우지 않게 한다.
  Uri _withInAppFlag(String raw) {
    Uri u = Uri.parse(raw);
    try {
      final h = u.host.toLowerCase();
      final isSlWeb = h.contains('snowlive.kr') || h.endsWith('.web.app');
      if (isSlWeb) {
        // sab — 하단 safe area 높이(논리 px). 웹뷰가 화면 맨 아래까지 깔리므로
        // 웹이 이 값을 safe area로 받아 버튼만 그 위로 계산한다(없는 기기는 0).
        // initState라 MediaQuery 대신 플랫폼 뷰에서 직접 읽는다.
        final view = WidgetsBinding.instance.platformDispatcher.views.first;
        final sab = (view.viewPadding.bottom / view.devicePixelRatio).round();
        u = u.replace(queryParameters: {
          ...u.queryParameters,
          'inapp': '1',
          'sab': '$sab',
        });
      }
    } catch (_) {}
    return u;
  }

  @override
  Widget build(BuildContext context) {
    // ✅ StatusBar 스타일 설정
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness:
            Platform.isAndroid ? Brightness.light : Brightness.dark,
      ),
    );

    final double statusBarH = MediaQuery.of(context).padding.top;
    // AppBar(+PreferredSize)+SafeArea 조합이 안드로이드에서 뒤로가기 바 아래
    // 흰 띠(세이프영역 같은 여백)를 만들어, 이를 걷어내고 직접 쌓는다.
    //   상태바 스페이서(흰색) → 뒤로가기 바(44, 흰색) → 웹뷰(남은 전부)
    // 웹뷰가 바 바로 아래부터 화면 끝까지 틈 없이 채운다. 하단 safe area(홈
    // 인디케이터·내비 바)도 웹뷰가 덮고, 스노우라이브 웹은 URL의 `sab`로 버튼
    // 위치를 계산한다([_withInAppFlag]).
    // Android 시스템 뒤로가기도 웹뷰 히스토리백으로 — canPop:false로 가로채
    // _handleBack(웹뷰 goBack→없으면 페이지 pop)을 돌린다.
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        _handleBack();
      },
      child: ScaffoldMessenger(
        key: _msgKey,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: statusBarH, color: Colors.white),
              Container(
                height: 44,
                color: Colors.white,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // 제목(있으면) — 외부 URL 대신 이 텍스트만 가운데 노출.
                    if ((widget.title ?? '').isNotEmpty)
                      Text(
                        widget.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF17181C),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: IconButton(
                          onPressed: _handleBack,
                          icon: SvgPicture.asset(
                            'assets/imgs/icons/icon_snowLive_back.svg',
                            width: 26,
                            height: 26,
                          ),
                          highlightColor: Colors.transparent,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: WebViewWidget(controller: _controller)),
            ],
          ),
        ),
      ),
    );
  }
}
