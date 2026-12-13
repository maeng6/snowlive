// iframe(HtmlElementView) 위에 겹친 Flutter 위젯이 클릭을 받게 하는 투명 판.
// 웹이 아닌 곳(VM 테스트 등)은 child 그대로.
export 'web_pointer_shield_stub.dart'
    if (dart.library.js_interop) 'web_pointer_shield_web.dart';
