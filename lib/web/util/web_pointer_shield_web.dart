import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// iframe(HtmlElementView — 지형 3D 뷰어 등) 위에 겹친 Flutter 위젯이 클릭을
/// 받게 한다. iframe은 별도 문서라 그 위를 누르면 이벤트가 iframe으로 가고
/// Flutter는 받지 못한다(같은 문서의 div인 카카오 지도는 괜찮다). child 아래에
/// 투명 div를 깔아 두면 그 영역의 이벤트가 Flutter 쪽 문서로 와서 평소처럼
/// 처리된다(pointer_interceptor 패키지와 같은 방식).
class WebPointerShield extends StatelessWidget {
  final Widget child;
  const WebPointerShield({super.key, required this.child});

  static const String _viewType = 'snow-pointer-shield';
  static bool _registered = false;

  static void _register() {
    if (_registered) return;
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final d = web.document.createElement('div') as web.HTMLDivElement;
      d.style
        ..width = '100%'
        ..height = '100%';
      return d;
    });
  }

  @override
  Widget build(BuildContext context) {
    _register();
    return Stack(
      children: [
        const Positioned.fill(child: HtmlElementView(viewType: _viewType)),
        child,
      ],
    );
  }
}
