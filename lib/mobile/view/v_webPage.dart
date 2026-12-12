import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_svg/flutter_svg.dart';

class WebPage extends StatefulWidget {
  const WebPage({super.key, this.url});
  final String? url;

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
      ..loadRequest(_withInAppFlag(widget.url ?? 'https://example.com'));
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
      if (isSlWeb && u.queryParameters['inapp'] != '1') {
        u = u.replace(queryParameters: {...u.queryParameters, 'inapp': '1'});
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
    // 웹뷰가 바 바로 아래부터 화면 끝까지 틈 없이 채운다.
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: statusBarH, color: Colors.white),
          Container(
            height: 44,
            color: Colors.white,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 8),
            child: IconButton(
              onPressed: () => Navigator.pop(context),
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
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
