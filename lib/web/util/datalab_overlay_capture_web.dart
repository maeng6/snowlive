/// 라이딩 오버레이 영상(릴스 편집용) 인코딩 — index.html의 snowOverlay* (검은 배경 합성 +
/// WebCodecs H.264 MP4, 프레임정확)로 프레임(rawRGBA, 투명)을 넘겨 mp4를 만든다.
///
/// Flutter 쪽(2.5D 궤적 뷰)을 RepaintBoundary로 프레임마다 toImage → rawRGBA 바이트를
/// [overlayPushFrame]으로 밀어 넣고, [overlayEndRecording]으로 종료해 mp4 바이트를 받는다.
/// 배경은 검정(갤러리 저장용 mp4) — 편집기 '스크린' 블렌드로 올리면 검정이 빠지고 궤적/HUD만 남는다.
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

@JS('snowOverlayBegin')
external JSPromise<JSBoolean> _begin(int w, int h, int fps);

@JS('snowOverlayFrame')
external JSPromise<JSAny?> _frame(JSUint8Array bytes, int w, int h);

@JS('snowOverlayEnd')
external JSPromise<JSString> _end();

@JS('snowOverlayExt')
external String _ext();

@JS('snowOverlayDiag')
external String _diag();

/// 결과 파일 확장자('mp4' 또는 'webm'). Begin 이후에 정해진다.
String overlayExt() => _ext();

/// 인코딩 진단 문자열(어떤 인코더/코덱/결과였는지) — 실패 원인 파악용.
String overlayDiag() => _diag();

/// 인코딩 시작. WebCodecs·MediaRecorder 모두 미지원이면 false.
Future<bool> overlayBeginRecording(
        {required int width, required int height, int fps = 30}) async =>
    (await _begin(width, height, fps).toDart).toDart;

/// rawRGBA(straight alpha) 한 프레임 전송(검은 배경에 합성돼 인코딩).
Future<void> overlayPushFrame(Uint8List rgba, int width, int height) async {
  await _frame(rgba.toJS, width, height).toDart;
}

/// 종료 → mp4 바이트(blob을 fetch). 실패 시 예외.
Future<Uint8List> overlayEndRecording() async {
  final url = (await _end().toDart).toDart;
  if (url.isEmpty) throw Exception('인코딩 실패 [${_diag()}]');
  try {
    final resp = await web.window.fetch(url.toJS).toDart;
    final buf = (await resp.arrayBuffer().toDart) as JSArrayBuffer;
    return buf.toDart.asUint8List();
  } finally {
    try {
      web.URL.revokeObjectURL(url);
    } catch (_) {}
  }
}
