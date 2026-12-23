import 'dart:js_interop';
import 'package:web/web.dart' as web;

import 'social_oauth_popup_types.dart';
export 'social_oauth_popup_types.dart';

/// 소셜 로그인 시작 — 전체 페이지를 백엔드 start로 이동시킨다.
/// 백엔드가 provider 인증 후 결과를 `{origin}/#/login?sl_token=...`로 되돌려준다.
/// (팝업/opener/postMessage 미사용 → COOP·모바일에서도 안정적)
void startSocialLoginRedirect(String startUrl) {
  final origin = web.window.location.origin;
  web.window.location.href = '$startUrl?origin=${Uri.encodeComponent(origin)}';
}

// ─── 부팅 시점 캡처 ───
// 카카오/네이버는 전체 페이지 리다이렉트라 돌아오면 앱이 **새로 부팅**된다. 그런데
// GetMaterialApp의 initialRoute가 '/home'으로 고정돼 있어 `#/login?sl_token=..`으로
// 돌아와도 초기 라우팅 과정에서 URL이 `#/home`으로 재작성되며 토큰이 날아갈 수 있다
// → 로그인 화면이 안 뜨고 토큰도 소비되지 못해 "메인으로 돌아가 무응답". 이를 막기
// 위해 runApp **이전**에 해시의 결과를 읽어 보관하고, initialRoute를 /login으로 잡는다.
String? _bootToken;
String? _bootError;
String? _bootEmail;
String? _bootNick;
bool _bootCaptured = false;

/// 앱 부팅 시 1회(runApp 전) 호출 — 소셜 리다이렉트 결과를 미리 읽어 보관한다.
/// 결과(토큰 또는 에러)가 있으면 true. 이때 호출부는 initialRoute를 /login으로 잡는다.
/// URL은 아직 지우지 않는다(readSocialRedirectResult가 소비 시점에 정리).
bool captureSocialRedirectAtBootstrap() {
  final p = _hashParams();
  _bootToken = p['sl_token'];
  _bootError = p['sl_error'];
  _bootEmail = p['sl_email'];
  _bootNick = p['sl_nick'];
  _bootCaptured = true;
  return (_bootToken != null && _bootToken!.isNotEmpty) ||
      (_bootError != null && _bootError!.isNotEmpty);
}

/// 리다이렉트로 돌아온 결과를 읽고, 읽은 뒤 URL을 정리한다. 결과가 없으면 null.
/// 부팅 시점에 보관해 둔 값이 있으면 그걸 우선 쓴다(GetX 라우팅이 쿼리를 날려도 안전).
SocialLoginResult? readSocialRedirectResult() {
  String? token;
  String? err;
  String? email;
  String? nick;

  final hasBoot = _bootCaptured &&
      (((_bootToken?.isNotEmpty) ?? false) || ((_bootError?.isNotEmpty) ?? false));
  if (hasBoot) {
    token = _bootToken;
    err = _bootError;
    email = _bootEmail;
    nick = _bootNick;
    // 1회만 소비.
    _bootToken = _bootError = _bootEmail = _bootNick = null;
  } else {
    final p = _hashParams();
    token = p['sl_token'];
    err = p['sl_error'];
    email = p['sl_email'];
    nick = p['sl_nick'];
  }

  if ((token == null || token.isEmpty) && (err == null || err.isEmpty))
    return null;

  _clearParams(); // 새로고침 시 재처리 방지

  if (token != null && token.isNotEmpty) {
    return SocialLoginResult(
      customToken: token,
      email: email,
      nickname: nick,
    );
  }
  return SocialLoginResult(error: err);
}

Map<String, String> _hashParams() {
  final hash = web.window.location.hash; // 예: '#/login?sl_token=...'
  final qi = hash.indexOf('?');
  if (qi < 0) return const {};
  return Uri.splitQueryString(hash.substring(qi + 1));
}

void _clearParams() {
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}#/login');
}

// ─── 로그인 후 복귀 경로 보관 ───
// 카카오·네이버는 전체 페이지를 떠났다가 `{origin}/#/login?sl_token=...`으로
// 돌아온다. 그 사이 앱이 새로 뜨면서 Dart 상태(Get.previousRoute 포함)가 전부
// 날아가므로, 떠나기 전에 세션 스토리지에 남겨 둬야 "보던 화면으로 복귀"가 된다.
// 탭 단위(sessionStorage)라 다른 탭·다음 방문에 새지 않는다.
const String _kReturnRouteKey = 'sl_return_route';

void saveReturnRoute(String? route) {
  if (route == null || route.isEmpty) return;
  web.window.sessionStorage.setItem(_kReturnRouteKey, route);
}

/// 저장된 복귀 경로를 꺼내고 **지운다**. 남겨 두면 다음 로그인이 엉뚱한 곳으로 간다.
String? takeReturnRoute() {
  final v = web.window.sessionStorage.getItem(_kReturnRouteKey);
  web.window.sessionStorage.removeItem(_kReturnRouteKey);
  return (v == null || v.isEmpty) ? null : v;
}

/// 로그인 뒤 이어서 할 동작 표시(예: 라이브로그 결제 화면으로 복귀). 복귀 경로와 같은
/// 이유(소셜 리다이렉트로 Dart 상태가 날아감)로 세션 스토리지에 둔다.
void markAfterLogin(String key) {
  web.window.sessionStorage.setItem('sl_after_login_$key', '1');
}

/// [markAfterLogin]으로 남긴 표시가 있었는지 돌려주고 **지운다**.
bool takeAfterLogin(String key) {
  final k = 'sl_after_login_$key';
  final v = web.window.sessionStorage.getItem(k);
  web.window.sessionStorage.removeItem(k);
  return v == '1';
}

// ─── 온보딩 미완료 이탈 시 Firebase 소셜 유저 정리(beforeunload/pagehide 비콘) ───
web.EventListener? _unloadDiscard;

/// 탭 닫기·새로고침 등 페이지 언로드 시 백엔드로 삭제 비콘을 보낸다.
/// (백엔드는 미가입 소셜 uid만 삭제하므로, 가입 완료 후 남아 발사돼도 안전)
void registerUnloadDiscard(String discardUrl, String uid) {
  clearUnloadDiscard();
  final body = 'uid=${Uri.encodeComponent(uid)}';
  _unloadDiscard = ((web.Event e) {
    try {
      web.window.navigator.sendBeacon(discardUrl, body.toJS);
    } catch (_) {}
  }).toJS;
  web.window.addEventListener('beforeunload', _unloadDiscard);
  web.window.addEventListener('pagehide', _unloadDiscard); // iOS Safari
}

void clearUnloadDiscard() {
  final l = _unloadDiscard;
  if (l == null) return;
  web.window.removeEventListener('beforeunload', l);
  web.window.removeEventListener('pagehide', l);
  _unloadDiscard = null;
}
