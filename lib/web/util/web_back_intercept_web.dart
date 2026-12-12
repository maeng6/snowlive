import 'dart:js_interop';

import 'package:web/web.dart' as web;

// 한 번에 하나의 레이어만 가로챈다(결제 안내 화면 등). 전역 상태로 충분하다.
void Function()? _onBack;
web.EventListener? _listener;
bool _active = false;

/// 가짜 히스토리 엔트리 1칸을 쌓고, popstate(브라우저 뒤로가기) 시 [onBack]을
/// **한 번** 호출한다. 이미 걸려 있으면 콜백만 교체한다.
void pushBackIntercept(void Function() onBack) {
  _onBack = onBack;
  _active = true;
  web.window.history.pushState(null.jsify(), '', web.window.location.href);
  _listener ??= ((web.Event _) {
    if (!_active) return;
    _active = false;
    final cb = _onBack;
    _onBack = null;
    if (cb != null) cb();
  }).toJS;
  web.window.addEventListener('popstate', _listener);
}

/// 화면 안 ← 버튼용 — 히스토리를 한 칸 되돌린다(→popstate→onBack 발화).
void triggerBack() {
  if (_active) web.window.history.back();
}

/// 레이어가 코드로 닫힌 경우(결제 성공 등) 우리가 쌓은 엔트리를 조용히 소비한다.
void clearBackIntercept() {
  if (!_active) return;
  _active = false;
  _onBack = null;
  web.window.history.back();
}
