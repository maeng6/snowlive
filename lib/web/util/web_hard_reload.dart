/// 브라우저 전체 새로고침(상단 로고)의 파사드.
///
/// 실제 구현은 `package:web`을 쓰고 그건 **웹 타깃에서만 컴파일된다** →
/// `web_share_link.dart`와 같이 조건부 export로 갈라 둔다. 이걸 직접 import 하면
/// 라우트 파일을 거치는 **모든 웹 위젯 테스트(VM)가 컴파일에 실패**한다.
export 'web_hard_reload_stub.dart'
    if (dart.library.js_interop) 'web_hard_reload_web.dart';
