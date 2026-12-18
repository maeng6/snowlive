/// 앱 인앱 웹뷰 여부 — 앱이 URL에 붙인 `inapp=1`로 판정한다.
///
/// 해시 라우팅이라 쿼리가 fragment(`#/...?inapp=1`)에 실릴 수 있어 양쪽 모두
/// 확인한다. 한 번 인앱으로 확인되면 **이 페이지가 살아 있는 동안 계속 true**다
/// — 웹 안에서 다른 화면(`#/ride-route?id=…`)으로 넘어가면 주소에서 `inapp=1`이
/// 빠지는데, 그래도 여전히 앱 웹뷰 안이기 때문이다.
///
/// 인앱이면: 웹 자체 상단바·사이드바를 숨기고(앱이 네이티브 뒤로가기 바를 준다),
/// 화면 안 뒤로가기(←)도 숨기며, 스토어 정책상 결제 UI를 노출하지 않는다.
bool webIsInApp() {
  if (_inApp) return true;
  try {
    final b = Uri.base;
    if (b.queryParameters['inapp'] == '1') return _inApp = true;
    final frag = b.fragment;
    final qi = frag.indexOf('?');
    if (qi >= 0 &&
        Uri.splitQueryString(frag.substring(qi + 1))['inapp'] == '1') {
      return _inApp = true;
    }
  } catch (_) {}
  return false;
}

bool _inApp = false;

/// 앱이 **나눠 받기 저장**(큰 영상을 조각으로 받아 파일에 이어 쓰기)을 지원하는지.
/// 앱이 URL에 `sv=2`를 붙여 알린다(구버전 앱은 없음 → 한 번에 보내기).
/// [webIsInApp]처럼 한 번 확인되면 페이지가 살아 있는 동안 유지한다.
bool webAppSaveChunked() {
  if (_saveV2) return true;
  try {
    final b = Uri.base;
    if (b.queryParameters['sv'] == '2') return _saveV2 = true;
    final frag = b.fragment;
    final qi = frag.indexOf('?');
    if (qi >= 0 &&
        Uri.splitQueryString(frag.substring(qi + 1))['sv'] == '2') {
      return _saveV2 = true;
    }
  } catch (_) {}
  return false;
}

bool _saveV2 = false;
