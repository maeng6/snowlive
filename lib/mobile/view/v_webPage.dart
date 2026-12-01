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
    final double _statusBarSize = MediaQuery.of(context).padding.top;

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

    return Scaffold(
      backgroundColor: Colors.white,
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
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
          surfaceTintColor: Colors.transparent,
          elevation: 0.0,
          centerTitle: false,
          titleSpacing: 0,
        ),
      ),
      body: SafeArea(
        child: WebViewWidget(controller: _controller), // ✅ 핵심 변경!
      ),
    );
  }
}
