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

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/widget/ride/ride_save_profile.dart';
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

/// 지도 저장본과 같은 배치를 한 변 540 기준으로 그리는 배율.
double _scaleOf(double sz) => sz / 540;

/// 로고 아래 오른쪽 끝에 맞춘 '스키장 · 슬로프명'(줄 가운데 60).
void _paintTitle(Canvas canvas, double sz, String title) {
  if (title.trim().isEmpty) return;
  final k = _scaleOf(sz);
  final tp = TextPainter(
    text: TextSpan(
      text: title.trim(),
      style: SDSTextStyle.bold.copyWith(
        fontSize: 16 * k,
        color: SDSColor.snowliveWhite,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(
    canvas,
    Offset(sz - RideSaveHeader.side * k - tp.width, 60 * k - tp.height / 2),
  );
}

/// 지표 칩을 왼쪽에 둘지 — 오른쪽에 두면 궤적을 가리는데 왼쪽이 덜 가릴 때만.
/// 다 그린 궤적([painter])을 기준 크기로 한 번 그려 배경이 아닌 점을 센다.
Future<bool> _metricsLeft(CustomPainter painter, int count, double leftTop) async {
  if (count == 0) return false;
  const n = 540, colW = 156;
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(540, 540));
  final im = await recorder.endRecording().toImage(n, n);
  final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
  im.dispose();
  if (bd == null) return false;
  final px = bd.buffer.asUint8List();
  final bg = [px[0], px[1], px[2]];
  int ink(int x0, double top) {
    final y1 = (top + count * 33 + 2).clamp(0, n).toInt();
    var c = 0;
    for (var y = (top - 6).toInt(); y < y1; y++) {
      for (var x = x0; x < x0 + colW; x++) {
        final i = (y * n + x) * 4;
        // 슬로프 면의 옅은 칠은 빼고 선(궤적·경계)만 센다.
        if ((px[i] - bg[0]).abs() > 60 ||
            (px[i + 1] - bg[1]).abs() > 60 ||
            (px[i + 2] - bg[2]).abs() > 60) c++;
      }
    }
    return c;
  }

  final right = ink(n - colW, 86);
  return right > 0 && ink(0, leftTop) < right;
}

/// 켜둔 지표 칩(라벨+값) — 지도 저장본과 같은 스타일(검정 0.72 · 높이 29 · 간격 4).
/// [lines]는 [[라벨,값], ...] 순서. 저장 결과물에만 찍힌다(버튼류는 캡처에 없음).
void _paintMetrics(
  Canvas canvas,
  double sz,
  List<List<String>> lines, {
  required bool left,
  required double top,
}) {
  if (lines.isEmpty) return;
  final k = _scaleOf(sz), fs = 12 * k;
  final padH = 10 * k, chipH = 29 * k, gap = 4 * k;
  double y = top * k;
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
    final innerGap = 8 * k;
    final chipW = padH * 2 + lp.width + innerGap + vp.width;
    final m = left
        ? RideSaveHeader.side * k
        : sz - RideSaveHeader.side * k - chipW;
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(m, y, chipW, chipH),
      Radius.circular(8 * k),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF000000).withOpacity(0.72));
    lp.paint(canvas, Offset(m + padH, y + (chipH - lp.height) / 2));
    vp.paint(
      canvas,
      Offset(m + padH + lp.width + innerGap, y + (chipH - vp.height) / 2),
    );
    y += chipH + gap;
  }
}

/// 저장본에 얹을 것 — 윗줄(프로필·로고), 슬로프명, 켜둔 지표와 그 자리.
class _Labels {
  final RideSaveHeader header;
  final String title;
  final List<List<String>> metrics;
  final bool left;
  const _Labels(this.header, this.title, this.metrics, this.left);

  double get metricsTop => left ? _leftTop(header) : 86;
  static double _leftTop(RideSaveHeader h) => h.hasProfile ? 60 : 20;

  /// [finished]는 궤적이 다 그려진 페인터(지표 자리를 정하는 데 쓴다).
  static Future<_Labels> load(
    CustomPainter finished,
    String title,
    List<List<String>> metrics,
  ) async {
    final header = await RideSaveHeader.load();
    final left = await _metricsLeft(finished, metrics.length, _leftTop(header));
    return _Labels(header, title, metrics, left);
  }
}

/// 페인터를 [size]×[size]로 오프스크린 래스터화(+ 프로필·로고·슬로프명·지표).
Future<ui.Image> _rasterize(CustomPainter painter, int size, _Labels labels) {
  final recorder = ui.PictureRecorder();
  final sz = size.toDouble();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, sz, sz));
  painter.paint(canvas, Size(sz, sz));
  labels.header.paint(canvas, sz, k: _scaleOf(sz));
  _paintTitle(canvas, sz, labels.title);
  _paintMetrics(
    canvas,
    sz,
    labels.metrics,
    left: labels.left,
    top: labels.metricsTop,
  );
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
  String title = '',
}) async {
  final painter = _singlePainter(detail,
      progress: 1.0, moving: false, showTurns: showTurns, showRadius: showRadius);
  final labels = await _Labels.load(painter, title, metricLines);
  final im = await _rasterize(painter, _kImgSize, labels);
  return _png(im);
}

Future<Uint8List> captureSingleRouteGif(
  RideDetail detail, {
  bool showTurns = false,
  bool showRadius = false,
  List<List<String>> metricLines = const [],
  String title = '',
}) async {
  final labels = await _Labels.load(
    _singlePainter(detail,
      progress: 1.0, moving: false, showTurns: showTurns, showRadius: showRadius),
    title,
    metricLines,
  );
  final frames = <ui.Image>[];
  for (final p in _progressSteps()) {
    frames.add(await _rasterize(
      _singlePainter(detail,
          progress: p,
          moving: p < 1.0,
          showTurns: showTurns,
          showRadius: showRadius),
      _kGifSize,
      labels,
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
  String title = '',
}) async {
  final painter = _multiPainter(lines,
      progress: 1.0, showTurns: showTurns, showRadius: showRadius);
  final labels = await _Labels.load(painter, title, metricLines);
  final im = await _rasterize(painter, _kImgSize, labels);
  return _png(im);
}

Future<Uint8List> captureMultiRouteGif(
  List<RideTrackLine> lines, {
  bool showTurns = false,
  bool showRadius = false,
  List<List<String>> metricLines = const [],
  String title = '',
}) async {
  final labels = await _Labels.load(
    _multiPainter(lines,
      progress: 1.0, showTurns: showTurns, showRadius: showRadius),
    title,
    metricLines,
  );
  final frames = <ui.Image>[];
  for (final p in _progressSteps()) {
    frames.add(await _rasterize(
      _multiPainter(lines,
          progress: p, showTurns: showTurns, showRadius: showRadius),
      _kGifSize,
      labels,
    ));
  }
  return _gif(frames);
}
