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
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart'
    show kDataLabBrandLogoAsset;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;

/// 이미지 저장 한 변(px). 정사각으로 뽑는다.
const int _kImgSize = 1080;

/// GIF 한 변(px)·프레임 수·프레임 간격(ms). 인코딩 시간을 아끼려 이미지보다 작게.
const int _kGifSize = 540;
const int _kGifFrames = 40;
const int _kGifFrameMs = 60;

/// 스노우라이브 로고(흰색 가로형) — 한 번 읽어 두고 저장 이미지마다 오른쪽 아래에 찍는다.
ui.Image? _logo;
Future<ui.Image?> _loadLogo() async {
  if (_logo != null) return _logo;
  try {
    final data = await rootBundle.load(kDataLabBrandLogoAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    _logo = (await codec.getNextFrame()).image;
  } catch (_) {}
  return _logo;
}

/// 오른쪽 '위' 로고(화면 앱과 같은 자리) — 폭은 한 변의 17%, 여백 3.5%. 옅은 그림자 먼저.
void _paintLogo(Canvas canvas, double sz, ui.Image logo) {
  final w = sz * 0.17, h = w * logo.height / logo.width, m = sz * 0.035;
  final dst = Rect.fromLTWH(sz - m - w, m, w, h);
  final src = Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble());
  canvas.drawImageRect(
    logo,
    src,
    dst.shift(Offset(0, sz * 0.002)),
    Paint()
      ..colorFilter = const ColorFilter.mode(Color(0x59000000), BlendMode.srcIn)
      ..imageFilter = ui.ImageFilter.blur(sigmaX: sz * 0.003, sigmaY: sz * 0.003),
  );
  canvas.drawImageRect(logo, src, dst, Paint()..filterQuality = FilterQuality.high);
}

/// 켜둔 지표 칩(라벨+값)을 왼쪽 위에 그린다 — 화면 오버레이와 같은 스타일(검정 0.72 알약).
/// [lines]는 [[라벨,값], ...] 순서. 저장 결과물에만 찍힌다(버튼류는 캡처에 없음).
void _paintMetrics(Canvas canvas, double sz, List<List<String>> lines) {
  if (lines.isEmpty) return;
  final fs = sz * 0.024; // 칩 글자 크기(1080→~26)
  final padH = fs * 0.85, padV = fs * 0.5, gap = fs * 0.7, m = sz * 0.03;
  double y = m;
  for (final ln in lines) {
    final label = ln.isNotEmpty ? ln[0] : '';
    final value = ln.length > 1 ? ln[1] : '';
    final lp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: fs,
          color: const Color(0xFFFFFFFF).withOpacity(0.7),
          fontFamily: 'Pretendard',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final vp = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: fs,
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w700,
          fontFamily: 'Pretendard',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final innerGap = fs * 0.6;
    final chipW = padH * 2 + lp.width + innerGap + vp.width;
    final chipH = padV * 2 + fs * 1.2;
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(m, y, chipW, chipH),
      Radius.circular(fs * 0.5),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF000000).withOpacity(0.72));
    final ty = y + (chipH - fs * 1.2) / 2;
    lp.paint(canvas, Offset(m + padH, ty));
    vp.paint(canvas, Offset(m + padH + lp.width + innerGap, ty));
    y += chipH + gap;
  }
}

/// 페인터를 [size]×[size]로 오프스크린 래스터화(+ 스노우라이브 로고 + 켜둔 지표 칩).
Future<ui.Image> _rasterize(
  CustomPainter painter,
  int size, {
  List<List<String>> metricLines = const [],
}) async {
  final logo = await _loadLogo();
  final recorder = ui.PictureRecorder();
  final sz = size.toDouble();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, sz, sz));
  painter.paint(canvas, Size(sz, sz));
  _paintMetrics(canvas, sz, metricLines);
  if (logo != null) _paintLogo(canvas, sz, logo);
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
  List<List<String>> metricLines = const [],
}) async {
  final im = await _rasterize(
    _singlePainter(detail,
        progress: 1.0, moving: false, showTurns: showTurns, showRadius: showRadius),
    _kImgSize,
    metricLines: metricLines,
  );
  return _png(im);
}

Future<Uint8List> captureSingleRouteGif(
  RideDetail detail, {
  bool showTurns = false,
  bool showRadius = false,
  List<List<String>> metricLines = const [],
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
      metricLines: metricLines,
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
  List<List<String>> metricLines = const [],
}) async {
  final im = await _rasterize(
    _multiPainter(lines, progress: 1.0, showTurns: showTurns, showRadius: showRadius),
    _kImgSize,
    metricLines: metricLines,
  );
  return _png(im);
}

Future<Uint8List> captureMultiRouteGif(
  List<RideTrackLine> lines, {
  bool showTurns = false,
  bool showRadius = false,
  List<List<String>> metricLines = const [],
}) async {
  final frames = <ui.Image>[];
  for (final p in _progressSteps()) {
    frames.add(await _rasterize(
      _multiPainter(lines,
          progress: p, showTurns: showTurns, showRadius: showRadius),
      _kGifSize,
      metricLines: metricLines,
    ));
  }
  return _gif(frames);
}
