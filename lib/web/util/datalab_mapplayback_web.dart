/// 맵 스타일(카카오) 영상 재생 외부 제어 — PC 재생바용.
/// index.html의 window.snowRideFrac/snowRidePaused/snowRideSeek 를 부른다.
library;

import 'dart:js_interop';

@JS('snowRideFrac')
external double _frac();

@JS('snowRidePaused')
external void _paused(bool p);

@JS('snowRideSeek')
external void _seek(double fr);

@JS('snowRideResetView')
external void _resetView();

@JS('snowRideMapDraggable')
external void _mapDraggable(bool on);

/// 현재 재생 진행률(0~1).
double mapPlaybackFrac() {
  try {
    return _frac();
  } catch (_) {
    return 0;
  }
}

/// 정지(true)/재생(false).
void mapPlaybackSetPaused(bool paused) {
  try {
    _paused(paused);
  } catch (_) {}
}

/// 특정 위치(0~1)로 이동.
void mapPlaybackSeek(double frac) {
  try {
    _seek(frac);
  } catch (_) {}
}

/// '처음 시점' — 지도 보기를 궤적 전체 경계로 재맞춤.
void mapPlaybackResetView() {
  try {
    _resetView();
  } catch (_) {}
}

/// 재생바 스크럽 중 지도 드래그 on/off(스크럽 때 끄면 지도가 안 따라 움직인다).
void mapPlaybackSetDraggable(bool on) {
  try {
    _mapDraggable(on);
  } catch (_) {}
}
