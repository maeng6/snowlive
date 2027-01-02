/// 데이터랩 '경로 이미지 저장(지도 배경)' — 화면의 live 카카오 지도 위에 궤적을 얹어
/// PNG로 뽑는다. index.html 의 window.snowliveCaptureRouteMap(apiBase) 를 호출한다.
///
/// 플랫폼 뷰(카카오맵) 타일은 교차출처라 Flutter RepaintBoundary·html2canvas로는 못 담고
/// (canvas taint), toImage도 안 된다. 그래서 지도 타일을 **서버 프록시(동일출처+CORS)**
/// 로 받아 캔버스에 직접 깔고(index.html), 궤적은 카카오 projection으로 정확히 겹쳐 그린다.
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:web/web.dart' as web;

/// 백엔드 오리진(정적지도 프록시 호출용). RideDetailAPI.baseUrl 과 동일 호스트.
const String _kApiOrigin = 'https://snowlive-api-c617725e2b78.herokuapp.com';

@JS('snowliveCaptureRouteMap')
external JSPromise<JSString> _captureRouteMap(String apiBase);

@JS('snowliveCaptureRouteMap')
external JSPromise<JSArray<JSString>> _captureRouteMapFrames(
    String apiBase, int frames);

@JS('snowliveCaptureRouteMapVideo')
external JSPromise<_VideoResult> _captureRouteMapVideo(
    String apiBase, double speed);

/// 영상 녹화 진행률(0~100). JS가 프레임마다 갱신한다.
@JS('_snowCapProgress')
external JSNumber? get _snowCapProgressJs;

/// 영상 저장 취소 플래그. Dart가 '취소' 버튼에서 true로 세팅하면 JS가 중단한다.
@JS('_snowCapCancel')
external set _snowCapCancelJs(JSBoolean v);

/// 현재 영상 녹화 진행률(0~100). 녹화 전/후엔 0/100.
int captureVideoProgress() {
  final n = _snowCapProgressJs;
  return n == null ? 0 : n.toDartInt;
}

/// 영상 저장 취소 요청(진행 중인 녹화를 중단시킨다).
void setCaptureVideoCancel(bool v) => _snowCapCancelJs = v.toJS;

/// 저장본에 함께 찍을 '켜둔 지표' [[라벨,값],...] — index.html paintOverlays가 왼쪽 위에 그린다.
@JS('_snSaveMetrics')
external set _snSaveMetricsJs(JSAny? v);

void setCaptureSaveMetrics(List<List<String>> lines) {
  try {
    _snSaveMetricsJs = lines.jsify();
  } catch (_) {}
}

/// 저장본 지표 위에 찍을 '스키장 · 슬로프' 제목. 빈 문자열이면 숨김.
@JS('_snSaveTitle')
external set _snSaveTitleJs(JSAny? v);

void setCaptureSaveTitle(String title) {
  try {
    _snSaveTitleJs = title.isEmpty ? null : title.toJS;
  } catch (_) {}
}

@JS('snowlivePrepareSaveProfile')
external JSPromise<JSAny?> _prepareSaveProfile(String name, String url);

/// 저장본 왼쪽 위에 찍을 내 프로필(사진·닉네임)을 미리 받아 둔다. 로그인 정보가 없으면 비운다.
/// 화면을 열 때 한 번, 저장 직전에 한 번 부른다(같은 프로필이면 받아 둔 것을 그대로 쓴다).
Future<void> prepareCaptureSaveProfile() async {
  try {
    final user = Get.find<UserViewModel>().user;
    final name = '${user.display_name ?? ''}'.trim();
    final thumb = '${user.profile_image_url_user_thumb ?? ''}';
    final url = thumb.isNotEmpty ? thumb : '${user.profile_image_url_user ?? ''}';
    await _prepareSaveProfile(name, url).toDart;
  } catch (_) {}
}

/// JS가 돌려주는 {url(blob URL), mime}. (base64 dataURL 변환을 피해 메인스레드 멈춤 방지)
extension type _VideoResult._(JSObject _) implements JSObject {
  external String get url;
  external String get mime;
}

/// 지도 배경 영상 저장 결과(바이트 + MIME + 확장자).
class RouteMapVideo {
  final Uint8List bytes;
  final String mime;
  RouteMapVideo(this.bytes, this.mime);

  /// MIME에서 확장자 추론(mp4/webm).
  String get ext => mime.contains('mp4') ? 'mp4' : 'webm';
}

Uint8List _dataUrlBytes(String dataUrl) {
  final comma = dataUrl.indexOf(',');
  return base64Decode(comma >= 0 ? dataUrl.substring(comma + 1) : dataUrl);
}

/// 현재 화면의 경로 지도(단일/멀티 공통)를 지도 배경 포함 PNG 바이트로 캡쳐.
/// 지도가 아직 안 떴거나 캡쳐 실패 시 예외를 던진다(호출측에서 페인터로 폴백).
Future<Uint8List> captureRouteMapPng() async {
  final dataUrl = (await _captureRouteMap(_kApiOrigin).toDart).toDart;
  return _dataUrlBytes(dataUrl);
}

/// 현재 화면의 경로 지도를 **지도 배경 포함 애니메이션 GIF**로 캡쳐(영상 저장).
/// JS가 지도 배경 위에 궤적+재생 마커를 진행시킨 프레임들을 PNG로 주면, 여기서 GIF로 인코딩.
Future<Uint8List> captureRouteMapGif() async {
  const frameCount = 42;
  final arr =
      (await _captureRouteMapFrames(_kApiOrigin, frameCount).toDart).toDart;
  img.Image? gif;
  for (var i = 0; i < arr.length; i++) {
    final frame = img.decodePng(_dataUrlBytes(arr[i].toDart));
    if (frame == null) continue;
    // 프레임 간격 45ms(≈22fps)로 부드럽게, 마지막(완성)은 길게 머문다.
    frame.frameDuration = (i == arr.length - 1) ? 1200 : 45;
    if (gif == null) {
      gif = frame;
    } else {
      gif.addFrame(frame);
    }
  }
  if (gif == null) throw Exception('no frames');
  return img.encodeGif(gif, repeat: 0);
}

/// 현재 화면의 경로 지도를 **지도 배경 포함 실제 동영상(WebM/MP4)**으로 캡쳐.
/// MediaRecorder로 녹화해 화면 재생처럼 부드럽고 풀컬러. 미지원/타일없음 시 예외
/// → 호출측에서 GIF로 폴백한다. [speed]는 재생 배속(기본 8).
Future<RouteMapVideo> captureRouteMapVideo({double speed = 8}) async {
  final r = await _captureRouteMapVideo(_kApiOrigin, speed).toDart;
  // blob URL을 fetch로 바이트만 받아 온다(거대 base64 문자열 디코드 없이 — 저장이 즉시 끝난다).
  final url = r.url;
  try {
    final resp = await web.window.fetch(url.toJS).toDart;
    final buf = (await resp.arrayBuffer().toDart) as JSArrayBuffer;
    return RouteMapVideo(buf.toDart.asUint8List(), r.mime);
  } finally {
    try {
      web.URL.revokeObjectURL(url);
    } catch (_) {}
  }
}
