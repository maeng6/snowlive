import 'package:flutter/material.dart';

/// 데이터랩 '이미지 저장' 칩의 다운로드 아이콘(아래 화살표 + 받침).
/// Material `Icon`(폰트 글리프)이 이 칩 자리에서 iOS Safari 웹에서 간헐적으로 안 떠서,
/// 폰트·에셋에 의존하지 않고 캔버스에 직접 그려 어떤 렌더러·브라우저에서도 항상 보이게 한다.
/// 경로 보기·여러 경로 보기 공통.
class DataLabDownloadIcon extends StatelessWidget {
  final double size;
  final Color color;
  const DataLabDownloadIcon({super.key, this.size = 16, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _DownloadIconPainter(color)),
      );
}

/// '이미지' 아이콘(사진 프레임 + 해+산). Material 아이콘 비의존.
class DataLabImageIcon extends StatelessWidget {
  final double size;
  final Color color;
  const DataLabImageIcon({super.key, this.size = 20, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ImageIconPainter(color)),
      );
}

class _ImageIconPainter extends CustomPainter {
  final Color color;
  const _ImageIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sw = w * 0.09;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // 바깥 프레임.
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.12, h * 0.16, w * 0.76, h * 0.68),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(r, p);
    // 해.
    final fill = Paint()..color = color;
    canvas.drawCircle(Offset(w * 0.34, h * 0.38), w * 0.07, fill);
    // 산(아래쪽 폴리라인).
    final mt = Path()
      ..moveTo(w * 0.17, h * 0.74)
      ..lineTo(w * 0.40, h * 0.50)
      ..lineTo(w * 0.56, h * 0.66)
      ..lineTo(w * 0.68, h * 0.54)
      ..lineTo(w * 0.83, h * 0.74);
    canvas.drawPath(mt, p);
  }

  @override
  bool shouldRepaint(_ImageIconPainter old) => old.color != color;
}

/// '영상' 아이콘(필름 프레임 + 재생 삼각형). Material 아이콘 비의존.
class DataLabVideoIcon extends StatelessWidget {
  final double size;
  final Color color;
  const DataLabVideoIcon({super.key, this.size = 20, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _VideoIconPainter(color)),
      );
}

class _VideoIconPainter extends CustomPainter {
  final Color color;
  const _VideoIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.22, w * 0.72, h * 0.56),
        Radius.circular(w * 0.12),
      ),
      p,
    );
    // 재생 삼각형(채움).
    final tri = Path()
      ..moveTo(w * 0.42, h * 0.37)
      ..lineTo(w * 0.42, h * 0.63)
      ..lineTo(w * 0.64, h * 0.50)
      ..close();
    canvas.drawPath(tri, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_VideoIconPainter old) => old.color != color;
}

class _DownloadIconPainter extends CustomPainter {
  final Color color;
  const _DownloadIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width, h = size.height, cx = w / 2;
    canvas.drawLine(Offset(cx, h * 0.14), Offset(cx, h * 0.60), p);
    canvas.drawLine(Offset(w * 0.30, h * 0.42), Offset(cx, h * 0.64), p);
    canvas.drawLine(Offset(w * 0.70, h * 0.42), Offset(cx, h * 0.64), p);
    final tray = Path()
      ..moveTo(w * 0.20, h * 0.74)
      ..lineTo(w * 0.20, h * 0.86)
      ..lineTo(w * 0.80, h * 0.86)
      ..lineTo(w * 0.80, h * 0.74);
    canvas.drawPath(tray, p);
  }

  @override
  bool shouldRepaint(_DownloadIconPainter old) => old.color != color;
}
