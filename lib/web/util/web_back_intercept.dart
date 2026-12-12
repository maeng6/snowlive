/// 브라우저 '뒤로가기'(popstate)를 **화면 안 레이어**에 붙이는 파사드.
///
/// 스라 웹은 해시 라우팅 SPA라, 결제 안내처럼 라우트가 아닌 '한 화면 안에서
/// 켜지는 레이어'는 브라우저 뒤로가기로 닫히지 않는다. [pushBackIntercept]로
/// 가짜 히스토리 엔트리 1칸을 쌓고 popstate에서 콜백을 호출해, 브라우저
/// 뒤로가기(그리고 화면 안 ← 버튼=[triggerBack])로 그 레이어를 닫게 한다.
///
/// 실제 구현은 `package:web`을 써서 **웹 타깃에서만** 컴파일되고, 그 외
/// (테스트·모바일)는 no-op 스텁이다.
export 'web_back_intercept_stub.dart'
    if (dart.library.js_interop) 'web_back_intercept_web.dart';
