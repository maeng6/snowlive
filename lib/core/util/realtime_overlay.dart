/// 실시간현황 워터마크 — 촬영 미리보기에 보이던 로고·캡션을 **실제 파일에 굽는다**.
///
/// 미리보기(`v_realtime_capture.dart`)는 위젯 `Stack`으로만 얹어서, 업로드된
/// 사진·영상에는 아무것도 남지 않았다. 여기서 같은 모양을 투명 PNG로 한 번
/// 그려두고 사진은 캔버스 합성, 영상은 ffmpeg overlay로 입혀 **둘이 똑같이**
/// 나오게 한다.
///
/// 좌표는 미리보기 정방형(375 화면에서 좌우 16을 뺀 343)을 기준으로 한 비율이다.
/// 해상도가 달라도 보이는 비율은 같다.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 미리보기 정방형 한 변(375 화면 기준). 아래 비율들의 분모다.
const double _kRef = 343;

const String _kLogoAsset = 'assets/imgs/logos/snowlive_logo_stacked.png';

/// 미리보기와 같은 값들(= 비율의 분자).
/// 레이아웃: 하단 한 줄에 **좌측 캡션(스키장·날짜) + 우측 로고**, 아래 끝을 맞춘다.
/// 로고 높이 — 옆 캡션 두 줄(Bold 14 + 간격 1 + Regular 13)에 맞춘 값.
/// 폭은 원본 비율대로 따라온다. 미리보기도 이 값을 쓴다.
const double kRealtimeLogoH = 30;
const double _kLogoOpacity = 0.7;
const double _kSideMargin = 16; // 좌/우 여백
const double _kBottomMargin = 16; // 하단 여백
const double _kCapTopPad = 14; // 그라데이션이 내용 위로 더 올라가는 만큼
const double _kCapTitleSize = 14; // 스키장 · 슬로프
const double _kCapTimeSize = 13; // 촬영 시각
const double _kCapGap = 1;
const double _kCapScrim = 0.45; // 캡션 바닥 그라데이션 농도

String formatRealtimeCaptionTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}';
}

/// [size]×[size] 투명 PNG로 로고·캡션만 그린다.
Future<Uint8List?> buildRealtimeOverlayPng({
  required int size,
  String? resortName,
  String? slopeName,
  required DateTime capturedAt,
}) async {
  try {
    final s = size.toDouble();
    final k = s / _kRef; // 미리보기 → 출력 해상도 배율
    final sideMargin = _kSideMargin * k;
    final bottomMargin = _kBottomMargin * k;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, s, s));

    // --- 로고(우측) 먼저 — 높이를 캡션에 맞추고 폭은 비율대로 따라온다 ---
    final data = await rootBundle.load(_kLogoAsset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetHeight: (kRealtimeLogoH * k).round(),
    );
    final logo = (await codec.getNextFrame()).image;
    final logoW = logo.width.toDouble();
    final logoH = logo.height.toDouble();

    // --- 캡션(좌측) 두 줄 ---
    final resort = (resortName != null && resortName.isNotEmpty) ? resortName : '';
    final title = (slopeName != null && slopeName.isNotEmpty)
        ? (resort.isEmpty ? slopeName : '$resort · $slopeName')
        : resort;
    final timeText = formatRealtimeCaptionTime(capturedAt);

    const shadow = [
      Shadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 1)),
    ];
    // 로고 자리를 빼고 남는 폭까지만 쓴다(겹치지 않게).
    final maxTextW = s - sideMargin * 2 - logoW - 12 * k;

    TextPainter paint(String text, TextStyle style) {
      return TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxTextW);
    }

    final titleTp = title.isEmpty
        ? null
        : paint(
            title,
            SDSTextStyle.bold.copyWith(
              fontSize: _kCapTitleSize * k,
              color: SDSColor.snowliveWhite,
              shadows: shadow,
            ),
          );
    final timeTp = paint(
      timeText,
      SDSTextStyle.regular.copyWith(
        fontSize: _kCapTimeSize * k,
        color: SDSColor.snowliveWhite,
        shadows: shadow,
      ),
    );

    final capH = (titleTp?.height ?? 0) +
        (titleTp == null ? 0 : _kCapGap * k) +
        timeTp.height;
    final contentH = capH > logoH ? capH : logoH;
    final contentBottom = s - bottomMargin;
    final contentTop = contentBottom - contentH;

    // --- 바닥 그라데이션 ---
    final gradTop = contentTop - _kCapTopPad * k;
    canvas.drawRect(
      Rect.fromLTWH(0, gradTop, s, s - gradTop),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, gradTop),
          Offset(0, s),
          [Colors.transparent, Colors.black.withOpacity(_kCapScrim)],
        ),
    );

    // --- 캡션·로고: 둘 다 블록 안에서 세로 가운데 ---
    // 아래 끝을 맞추면 글자 디센더 여백과 로고 PNG 여백이 달라 어긋나 보인다.
    final capTop = contentTop + (contentH - capH) / 2;
    if (titleTp != null) {
      titleTp.paint(canvas, Offset(sideMargin, capTop));
    }
    timeTp.paint(
      canvas,
      Offset(sideMargin, capTop + capH - timeTp.height),
    );

    canvas.drawImage(
      logo,
      Offset(s - sideMargin - logoW, contentTop + (contentH - logoH) / 2),
      Paint()..color = Colors.white.withOpacity(_kLogoOpacity),
    );

    final img = await recorder.endRecording().toImage(size, size);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    return png?.buffer.asUint8List();
  } catch (e) {
    debugPrint('워터마크 생성 실패: $e');
    return null;
  }
}

/// 정방형 사진에 워터마크를 구워 **새 파일**을 돌려준다. 실패하면 원본 그대로.
Future<File> bakeRealtimeOverlayOnPhoto({
  required File squareFile,
  String? resortName,
  String? slopeName,
  required DateTime capturedAt,
}) async {
  try {
    final bytes = await squareFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final base = (await codec.getNextFrame()).image;
    // 정방형 크롭을 거친 파일이라 가로=세로지만, 혹시 몰라 짧은 변을 기준으로.
    final size = base.width < base.height ? base.width : base.height;

    final overlayPng = await buildRealtimeOverlayPng(
      size: size,
      resortName: resortName,
      slopeName: slopeName,
      capturedAt: capturedAt,
    );
    if (overlayPng == null) return squareFile;

    final ovCodec = await ui.instantiateImageCodec(overlayPng);
    final overlay = (await ovCodec.getNextFrame()).image;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    );
    canvas.drawImageRect(
      base,
      Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint(),
    );
    canvas.drawImage(overlay, Offset.zero, Paint());

    final out = await recorder.endRecording().toImage(size, size);
    final outPng = await out.toByteData(format: ui.ImageByteFormat.png);
    if (outPng == null) return squareFile;

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/realtime_wm_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(outPng.buffer.asUint8List());
    return file;
  } catch (e) {
    debugPrint('사진 워터마크 합성 실패(원본 업로드): $e');
    return squareFile;
  }
}

/// 영상용 워터마크 PNG를 임시 파일로 떨궈 경로를 준다(ffmpeg 입력).
/// 영상은 긴 변 720으로 줄여 올리므로 그 크기로 그린다.
Future<File?> writeRealtimeOverlayFile({
  required int size,
  String? resortName,
  String? slopeName,
  required DateTime capturedAt,
}) async {
  final png = await buildRealtimeOverlayPng(
    size: size,
    resortName: resortName,
    slopeName: slopeName,
    capturedAt: capturedAt,
  );
  if (png == null) return null;
  try {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/realtime_wm_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(png);
    return file;
  } catch (e) {
    debugPrint('워터마크 파일 쓰기 실패: $e');
    return null;
  }
}
