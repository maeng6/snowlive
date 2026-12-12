/// `dart:js_interop`이 없는 타깃(VM 테스트·모바일)용 스텁 — 브라우저가 없으니 no-op.
void pushBackIntercept(void Function() onBack) {}

void triggerBack() {}

void clearBackIntercept() {}
