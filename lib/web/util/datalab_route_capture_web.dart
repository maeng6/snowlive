/// 데이터랩 '경로 보기'·'여러 경로 보기' 궤적을 **오프스크린으로 그려** PNG(이미지)·
/// 애니메이션 GIF(영상)로 뽑는다.
///
/// 화면의 2D 궤적은 전부 Flutter 페인터(`RideTrackPainter`·`RideMultiTrackPainter`)라
/// 플랫폼 뷰(카카오맵·three.js) 없이 `PictureRecorder`로 그대로 재현할 수 있다 —
/// 그래서 RepaintBoundary 캡처(플랫폼 뷰 못 담음)와 달리 PC·모바일 웹에서 똑같이 된다.
/// 두 페인터 모두 배경(#0B1220)을 스스로 칠하므로 여기서 따로 깔지 않는다.
library;

import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_track_painter.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// 이미지 저장 한 변(px). 정사각으로 뽑는다.
const int _kImgSize = 1080;

/// GIF 한 변(px)·프레임 수·프레임 간격(ms). 인코딩 시간을 아끼려 이미지보다 작게.
const int _kGifSize = 540;
const int _kGifFrames = 40;
const int _kGifFrameMs = 60;

/// 페인터를 [size]×[size]로 오프스크린 래스터화.
Future<ui.Image> _rasterize(CustomPainter painter, int size) {
  final recorder = ui.PictureRecorder();
  final sz = size.toDouble();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, sz, sz));
  painter.paint(canvas, Size(sz, sz));
  return recorder.endRecording().toImage(size, size);
}

Future<Uint8List> _png(ui.Image im) async {
  final bd = await im.toByteData(format: ui.ImageByteFormat.png);
  return bd!.buffer.asUint8List();
}

/// ui.Image 여러 장을 반복 재생 GIF로 인코딩. 마지막 완성 프레임은 잠깐 머문다.
Future<Uint8List> _gif(List<ui.Image> frames) async {
  img.Image? gif;
  for (var i = 0; i < frames.length; i++) {
    final bd = await frames[i].toByteData(format: ui.ImageByteFormat.rawRgba);
    final f = img.Image.fromBytes(
      width: frames[i].width,
      height: frames[i].height,
      bytes: bd!.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    // 마지막(완성) 프레임은 길게 머물러 완성된 궤적이 보이게 한다.
    f.frameDuration = (i == frames.length - 1) ? 1200 : _kGifFrameMs;
    if (gif == null) {
      gif = f;
    } else {
      gif.addFrame(f);
    }
  }
  return img.encodeGif(gif!, repeat: 0);
}

/// 진행도 0..1을 [_kGifFrames]개로 나눠 궤적을 점점 그려 나가는 프레임 목록.
List<double> _progressSteps() => [
      for (var i = 0; i < _kGifFrames; i++)
        ((i + 1) / _kGifFrames).clamp(0.02, 1.0),
    ];

// ───────────────────────── 단건(경로 보기) ─────────────────────────

RideTrackPainter _singlePainter(
  RideDetail detail, {
  required double progress,
  required bool moving,
  required bool showTurns,
  required bool showRadius,
}) =>
    RideTrackPainter(
      detail: detail,
      progress: progress,
      showMovingMarker: moving,
      showGpsPoints: false,
      smooth: true,
      showTurns: showTurns,
      showRadius: showRadius,
      mapStyle: true,
    );

Future<Uint8List> captureSingleRoutePng(
  RideDetail detail, {
  bool showTurns = false,
  bool showRadius = false,
}) async {
  final im = await _rasterize(
    _singlePainter(detail,
        progress: 1.0, moving: false, showTurns: showTurns, showRadius: showRadius),
    _kImgSize,
  );
  return _png(im);
}

Future<Uint8List> captureSingleRouteGif(
  RideDetail detail, {
  bool showTurns = false,
  bool showRadius = false,
}) async {
  final frames = <ui.Image>[];
  for (final p in _progressSteps()) {
    frames.add(await _rasterize(
      _singlePainter(detail,
          progress: p,
          moving: p < 1.0,
          showTurns: showTurns,
          showRadius: showRadius),
      _kGifSize,
    ));
  }
  return _gif(frames);
}

// ───────────────────────── 멀티(여러 경로 보기) ─────────────────────────

RideMultiTrackPainter _multiPainter(
  List<RideTrackLine> lines, {
  required double progress,
  required bool showTurns,
  required bool showRadius,
}) =>
    RideMultiTrackPainter(
      lines: lines,
      progress: progress,
      showGpsPoints: false,
      showTurns: showTurns,
      showRadius: showRadius,
    );

Future<Uint8List> captureMultiRoutePng(
  List<RideTrackLine> lines, {
  bool showTurns = false,
  bool showRadius = false,
}) async {
  final im = await _rasterize(
    _multiPainter(lines, progress: 1.0, showTurns: showTurns, showRadius: showRadius),
    _kImgSize,
  );
  return _png(im);
}

Future<Uint8List> captureMultiRouteGif(
  List<RideTrackLine> lines, {
  bool showTurns = false,
  bool showRadius = false,
}) async {
  final frames = <ui.Image>[];
  for (final p in _progressSteps()) {
    frames.add(await _rasterize(
      _multiPainter(lines,
          progress: p, showTurns: showTurns, showRadius: showRadius),
      _kGifSize,
    ));
  }
  return _gif(frames);
}
