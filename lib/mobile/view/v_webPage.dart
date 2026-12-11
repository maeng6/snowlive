import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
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
      ..loadRequest(_withInAppFlag(widget.url ?? 'https://example.com'));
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
