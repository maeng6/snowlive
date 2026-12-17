/// 라이딩 재생바 — 3D 루트(지형) 뷰어(web/route3d/index.html)의 재생 바와 **디자인·동작 동일**.
/// 유리질(글래스) pill + 위에 분리된 '처음 시점' 알약 + 파랑/회색 스크럽 + 네이비 재생버튼 + 시간.
/// 맵 스타일·지형 OFF 2.5D 등 재생이 있는 모든 데이터랩 화면이 이 하나를 공유한다.
library;

import 'dart:ui' as ui;
import 'package:flutter/material.dart';

// route3d/index.html :root 와 동일 색.
const Color _kNavy = Color(0xFF0A1A3A);
const Color _kBlue = Color(0xFF3D83ED);
const Color _kGray = Color(0xFFD3D9E3);
const Color _kInk = Color(0xC70A1A3A); // rgba(10,26,58,.78)

class RidePlaybackBar extends StatelessWidget {
  /// 재생 진행률 0~1.
  final double progress;
  final bool playing;
  final VoidCallback onPlayPause;

  /// 스크럽: 드래그 중(onSeek)·시작·끝.
  final ValueChanged<double> onSeek;
  final ValueChanged<double>? onSeekStart;
  final ValueChanged<double>? onSeekEnd;

  /// '처음 시점' 버튼 — null이면 숨김(루트추적/follow는 route3d와 동일하게 숨긴다).
  final VoidCallback? onReset;

  /// 오른쪽 시간 라벨("m:ss / m:ss"). 비면 시간칸 생략.
  final String timeLabel;

  /// 유리 블러 사용 여부. 카카오맵(HtmlElementView 플랫폼뷰) 위에선 BackdropFilter가
  /// 아이콘 글리프를 깨뜨리고 블러도 플랫폼뷰를 못 읽으므로 false(불투명 흰 유리)로 쓴다.
  final bool blur;

  const RidePlaybackBar({
    super.key,
    required this.progress,
    required this.playing,
    required this.onPlayPause,
    required this.onSeek,
    this.onSeekStart,
    this.onSeekEnd,
    this.onReset,
    this.timeLabel = '',
    this.blur = true,
  });

  // 유리질 pill — 흰 62% + 블러 14, 흰 70% 테두리, 라운드 999, 부드러운 그림자.
  // blur=false면 블러 없이 거의 불투명한 흰 유리(플랫폼뷰 위 안전·아이콘 정상 렌더).
  Widget _glass({required Widget child, required EdgeInsets padding}) {
    final deco = BoxDecoration(
      color: Colors.white.withValues(alpha: blur ? 0.62 : 0.92),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x143C2D1E), // rgba(60,45,30,.08)
          blurRadius: 24,
          offset: Offset(0, 6),
        ),
      ],
    );
    final inner = Container(padding: padding, decoration: deco, child: child);
    if (!blur) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: inner,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: inner,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // '처음 시점' — 바 위에 10 띄운 별도 유리 알약.
        if (onReset != null) ...[
          _glass(
            padding: const EdgeInsets.all(4),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onReset,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    '처음 시점',
                    style: TextStyle(
                      color: _kNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        // 재생 바.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _glass(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                // 재생/일시정지 — 네이비 원 34, 흰 아이콘.
                GestureDetector(
                  onTap: onPlayPause,
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: _kNavy,
                      shape: BoxShape.circle,
                    ),
                    // 아이콘 폰트는 카카오맵(플랫폼뷰) 위에서 글리프가 깨져 보일 수 있어
                    // 벡터로 직접 그린다(route3d SVG와 동일 삼각형/두 막대).
                    child: CustomPaint(
                      size: const Size(14, 14),
                      painter: _PlayPausePainter(playing),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 4,
                      activeTrackColor: _kBlue,
                      inactiveTrackColor: _kGray,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const _WhiteRingThumb(),
                    ),
                    child: Slider(
                      value: progress.clamp(0.0, 1.0),
                      onChangeStart: onSeekStart,
                      onChanged: onSeek,
                      onChangeEnd: onSeekEnd,
                    ),
                  ),
                ),
                if (timeLabel.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 84,
                    child: Text(
                      timeLabel,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: _kInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 파랑 fill + 흰 2px 테두리 thumb(지름 16) — route3d 스크럽 thumb와 동일.
class _WhiteRingThumb extends SliderComponentShape {
  const _WhiteRingThumb();

  @override
  Size getPreferredSize(bool enabled, bool disabled) => const Size(16, 16);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final canvas = context.canvas;
    canvas.drawCircle(
      center,
      8,
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(center, 8, Paint()..color = Colors.white);
    canvas.drawCircle(center, 6, Paint()..color = _kBlue);
  }
}

/// 재생(▶ 삼각형) / 일시정지(‖ 두 막대) 흰 아이콘 — 폰트 의존 없이 벡터로 그린다.
class _PlayPausePainter extends CustomPainter {
  final bool playing;
  const _PlayPausePainter(this.playing);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white..isAntiAlias = true;
    final w = size.width, h = size.height;
    if (playing) {
      final bw = w * 0.26, gap = w * 0.18;
      final r = Radius.circular(bw * 0.35);
      canvas.drawRRect(
        RRect.fromLTRBR(w / 2 - gap / 2 - bw, 0, w / 2 - gap / 2, h, r), p);
      canvas.drawRRect(
        RRect.fromLTRBR(w / 2 + gap / 2, 0, w / 2 + gap / 2 + bw, h, r), p);
    } else {
      // 오른쪽을 향한 삼각형(세로 가운데), 살짝 안쪽 여백.
      final path = Path()
        ..moveTo(w * 0.12, 0)
        ..lineTo(w * 0.98, h / 2)
        ..lineTo(w * 0.12, h)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_PlayPausePainter old) => old.playing != playing;
}
