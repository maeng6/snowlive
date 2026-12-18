import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'web_in_app.dart';

/// 앱 인앱 웹뷰가 주입한 저장 채널(webview_flutter JavaScriptChannel 'SnowliveSave').
/// 없으면(일반 브라우저) undefined → null.
@JS('SnowliveSave')
external JSObject? get _snowliveSaveChannel;

extension type _SaveChannel._(JSObject _) implements JSObject {
  external void postMessage(String message);
}

/// 인앱 웹뷰면 바이트를 네이티브로 넘겨 **기기 갤러리에 저장**시킨다(웹뷰에선
/// 다운로드가 갤러리에 안 들어가고 캡쳐화면만 떠서). 넘겼으면 true.
bool postSaveToAppBridge({
  required Uint8List bytes,
  required String filename,
  required String mime,
}) {
  try {
    final ch = _snowliveSaveChannel;
    if (ch == null) return false;
    (ch as _SaveChannel).postMessage(jsonEncode({
      'filename': filename,
      'mime': mime,
      'b64': base64Encode(bytes),
    }));
    return true;
  } catch (e) {
    debugPrint('[Save] 앱 브릿지 전송 실패: $e');
    return false;
  }
}

/// 나눠 보내기 한 조각 크기(원본 바이트). base64로 ~700KB — 웹뷰 채널이 무리 없이 넘긴다.
const int _kBridgeChunk = 512 * 1024;

/// 인앱 웹뷰로 바이트를 넘긴다. 앱이 나눠 받기를 지원하면([webAppSaveChunked]) 조각으로
/// 나눠 보내고, 아니면(구버전 앱) 예전처럼 한 번에 보낸다. 넘겼으면 true.
///
/// 1배속 영상처럼 큰 파일을 base64 문자열 하나로 보내면 웹뷰 채널·메모리에서 터져
/// 저장이 안 됐다(앱 스낵바조차 안 뜸). 조각 사이마다 양보해 화면도 멈추지 않는다.
Future<bool> _postToAppBridge({
  required Uint8List bytes,
  required String filename,
  required String mime,
}) async {
  if (_snowliveSaveChannel == null) return false;
  if (!webAppSaveChunked() || bytes.length <= _kBridgeChunk) {
    return postSaveToAppBridge(bytes: bytes, filename: filename, mime: mime);
  }
  try {
    final ch = _snowliveSaveChannel! as _SaveChannel;
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    ch.postMessage(jsonEncode({
      'op': 'begin',
      'id': id,
      'filename': filename,
      'mime': mime,
      'size': bytes.length,
    }));
    for (var o = 0; o < bytes.length; o += _kBridgeChunk) {
      final end =
          (o + _kBridgeChunk < bytes.length) ? o + _kBridgeChunk : bytes.length;
      ch.postMessage(jsonEncode({
        'op': 'part',
        'id': id,
        'b64': base64Encode(Uint8List.sublistView(bytes, o, end)),
      }));
      await Future<void>.delayed(Duration.zero);
    }
    ch.postMessage(jsonEncode({'op': 'end', 'id': id}));
    return true;
  } catch (e) {
    debugPrint('[Save] 앱 브릿지(나눠 보내기) 실패: $e');
    return false;
  }
}

/// [saveWebPngToDevice] 결과.
enum WebImageSaveResult {
  /// 공유 시트로 넘겼다(아이폰 — 사용자가 `이미지 저장`을 골라 사진 앱에 들어간다).
  shared,

  /// 브라우저 다운로드로 내려줬다(PC · 안드로이드 — 안드로이드는 갤러리 `Download` 앨범에 보인다).
  downloaded,

  /// 공유 시트를 사용자가 닫았다(실패가 아니다 — 안내하지 않는다).
  cancelled,

  /// 탭 직후가 아니라서 Safari가 공유 시트를 막았다(카드 캡처에 시간이 걸린 경우).
  /// 이미지는 준비됐으니 **한 번 더 탭**하면 열린다 — 화면이 버튼을 띄운다.
  needsUserTap,

  /// 앱 인앱 웹뷰 → 네이티브가 갤러리에 저장(스낵바도 앱이 띄운다). 웹은 추가 안내 안 함.
  savedViaApp,

  failed,
}

/// 아이폰·아이패드(Safari·인앱 브라우저 모두 WebKit)인지.
/// 아이패드 Safari는 데스크탑 UA(Macintosh)를 쓰므로 터치 포인트로 가린다.
bool get isAppleMobileWeb {
  final ua = web.window.navigator.userAgent;
  if (RegExp(r'iPhone|iPad|iPod').hasMatch(ua)) return true;
  return ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1;
}

/// 라이딩 기록 카드 `이미지 저장` — **기기 갤러리에 들어가게** 저장한다.
///
/// 웹은 사진 앱에 직접 쓸 수 없다. `<a download>`는 아이폰에서 **파일 앱**으로만 가서
/// 사진 앱(갤러리)에 안 보였다(2026-10-12 QA). 아이폰에서 사진 앱으로 가는 유일한 길은
/// 공유 시트(`navigator.share`)의 `이미지 저장`이라 아이폰은 공유 시트를 띄운다.
/// 안드로이드 크롬은 다운로드가 갤러리 `Download` 앨범에 보이므로(공유 시트에는 저장
/// 항목이 없는 기기가 많다) 다운로드를 유지하고, PC도 다운로드다.
Future<WebImageSaveResult> saveWebPngToDevice({
  required Uint8List bytes,
  required String filename,
}) async {
  // 앱 인앱 웹뷰면 네이티브 갤러리 저장으로(캡쳐화면 노출·다운로드 실패 방지).
  if (await _postToAppBridge(
      bytes: bytes, filename: filename, mime: 'image/png')) {
    return WebImageSaveResult.savedViaApp;
  }
  if (isAppleMobileWeb) {
    final result = await _share(bytes: bytes, filename: filename);
    if (result != WebImageSaveResult.failed) return result;
    // 공유를 아예 못 하는 구형 브라우저면 다운로드라도 한다.
  }
  return saveWebPng(bytes: bytes, filename: filename)
      ? WebImageSaveResult.downloaded
      : WebImageSaveResult.failed;
}

/// 준비된 PNG로 공유 시트를 바로 연다 — [WebImageSaveResult.needsUserTap] 뒤 **사용자 탭
/// 핸들러 안에서** 부른다(그래야 Safari가 막지 않는다).
Future<WebImageSaveResult> shareWebPngNow({
  required Uint8List bytes,
  required String filename,
}) =>
    _share(bytes: bytes, filename: filename);

/// 준비된 임의 바이트(PNG·GIF 등)로 공유 시트를 바로 연다 — [WebImageSaveResult.needsUserTap]
/// 뒤 **사용자 탭 핸들러 안에서** 부른다(그래야 Safari가 막지 않는다).
Future<WebImageSaveResult> shareWebBytesNow({
  required Uint8List bytes,
  required String filename,
  required String mime,
}) =>
    _shareBytes(bytes: bytes, filename: filename, mime: mime);

Future<WebImageSaveResult> _share({required Uint8List bytes, required String filename}) async {
  try {
    final file = web.File(
      [bytes.toJS].toJS,
      filename,
      web.FilePropertyBag(type: 'image/png'),
    );
    final data = web.ShareData(files: [file].toJS);
    if (!web.window.navigator.canShare(data)) return WebImageSaveResult.failed;
    await web.window.navigator.share(data).toDart;
    return WebImageSaveResult.shared;
  } catch (e) {
    // DOMException 이름으로 가린다 — AbortError=사용자가 닫음, NotAllowedError=탭 직후가 아님.
    final name = e is web.DOMException ? e.name : '';
    if (name == 'AbortError') return WebImageSaveResult.cancelled;
    if (name == 'NotAllowedError') return WebImageSaveResult.needsUserTap;
    debugPrint('[RidingCard] 공유 시트 실패: $e');
    return WebImageSaveResult.failed;
  }
}

/// 앱 딥링크(`snowlive://...`)로 이동시킨다 — PC '이미지 저장' 다이얼로그의 `앱 열기`.
/// 앱이 설치돼 있으면 OS가 앱을 띄운다. 현재 location을 바꿔 커스텀 스킴을 연다.
void openAppDeepLink(String url) {
  try {
    web.window.location.href = url;
  } catch (e) {
    debugPrint('[RouteSave] 딥링크 열기 실패: $e');
  }
}

/// 임의 바이트(PNG·GIF 등)를 **기기에 저장**한다 — [saveWebPngToDevice]의 일반화.
/// [mime]만 바꿔 PNG(`image/png`)·GIF(`image/gif`)를 함께 처리한다.
Future<WebImageSaveResult> saveWebBytesToDevice({
  required Uint8List bytes,
  required String filename,
  required String mime,
  // 기본은 네이티브 갤러리 저장(이미지·mp4). 갤러리가 못 받는 포맷(예: 투명 webm 오버레이)은
  // false로 — 갤러리 브리지를 건너뛰고 공유시트/다운로드로 '파일'을 내려준다(편집 앱에 넘기는 용도).
  bool viaGallery = true,
}) async {
  // 앱 인앱 웹뷰면 네이티브 갤러리 저장으로(이미지·영상 공통).
  if (viaGallery &&
      await _postToAppBridge(bytes: bytes, filename: filename, mime: mime)) {
    return WebImageSaveResult.savedViaApp;
  }
  // 파일로 넘기는 경로: 공유시트 우선(모든 플랫폼) → 안 되면 다운로드.
  final shared = await _shareBytes(bytes: bytes, filename: filename, mime: mime);
  if (shared != WebImageSaveResult.failed) return shared;
  return saveWebBytes(bytes: bytes, filename: filename, mime: mime)
      ? WebImageSaveResult.downloaded
      : WebImageSaveResult.failed;
}

Future<WebImageSaveResult> _shareBytes({
  required Uint8List bytes,
  required String filename,
  required String mime,
}) async {
  try {
    final file = web.File(
      [bytes.toJS].toJS,
      filename,
      web.FilePropertyBag(type: mime),
    );
    final data = web.ShareData(files: [file].toJS);
    if (!web.window.navigator.canShare(data)) return WebImageSaveResult.failed;
    await web.window.navigator.share(data).toDart;
    return WebImageSaveResult.shared;
  } catch (e) {
    final name = e is web.DOMException ? e.name : '';
    if (name == 'AbortError') return WebImageSaveResult.cancelled;
    if (name == 'NotAllowedError') return WebImageSaveResult.needsUserTap;
    debugPrint('[RouteSave] 공유 시트 실패: $e');
    return WebImageSaveResult.failed;
  }
}

/// 임의 바이트를 `<a download>`로 내려준다([saveWebPng]의 일반화).
bool saveWebBytes({
  required Uint8List bytes,
  required String filename,
  required String mime,
}) {
  try {
    final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    // ⚠️ 즉시 revoke하면 브라우저가 blob을 가져오기(다운로드 시작) 전에 URL이
    // 해제돼 ERR_FILE_NOT_FOUND가 난다(큰 이미지·WebView에서 특히). 다운로드가
    // 충분히 시작되도록 지연 후 해제한다.
    Future.delayed(const Duration(seconds: 30), () {
      try {
        web.URL.revokeObjectURL(url);
      } catch (_) {}
    });
    return true;
  } catch (e) {
    debugPrint('[RouteSave] 저장 실패: $e');
    return false;
  }
}

/// PNG 바이트를 브라우저 다운로드로 내려준다(라이딩 기록 카드 `이미지 저장`).
///
/// 앱은 갤러리에 저장하지만(`Gal.putImage`) 웹에는 갤러리가 없다 → Blob URL을 만들어
/// `<a download>`을 눌러주는 방식이 표준이다. URL은 바로 해제해야 메모리에 남지 않는다.
bool saveWebPng({required Uint8List bytes, required String filename}) {
  try {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    // 즉시 revoke하면 다운로드 시작 전에 blob이 해제돼 ERR_FILE_NOT_FOUND가 난다 → 지연 해제.
    Future.delayed(const Duration(seconds: 30), () {
      try {
        web.URL.revokeObjectURL(url);
      } catch (_) {}
    });
    return true;
  } catch (e) {
    debugPrint('[RidingCard] 이미지 저장 실패: $e');
    return false;
  }
}

/// PNG를 브라우저 공유 시트로 넘긴다(모바일 브라우저의 `navigator.share`).
///
/// 파일 공유는 지원 범위가 좁다(데스크탑 크롬은 대체로 불가) → 못 하면 false를 돌려주고
/// 화면이 `이미지 저장`을 안내한다.
Future<bool> shareWebPng({required Uint8List bytes, required String filename}) async {
  try {
    final file = web.File(
      [bytes.toJS].toJS,
      filename,
      web.FilePropertyBag(type: 'image/png'),
    );
    final data = web.ShareData(files: [file].toJS);
    if (!web.window.navigator.canShare(data)) return false;
    await web.window.navigator.share(data).toDart;
    return true;
  } catch (e) {
    debugPrint('[RidingCard] 공유 실패: $e');
    return false;
  }
}
