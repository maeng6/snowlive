/// 라이딩 경로 재생바(공용) — 3D 루트 재생바와 동일 룩.
///
/// 둥근 pill 컨테이너(흰 바탕 + 옅은 그림자) 안에 [재생/일시정지] + [진행 슬라이더]
/// + [시간 mm:ss / mm:ss] + (선택) [처음 시점] 버튼을 둔다. 진행 트랙은 스노우라이브
/// 블루(진행)/회색(잔여)이다. 상태는 들고 있지 않은 **순수 표시 위젯**이라 맵(JS 재생)과
/// 2.5D 궤적(프레임 컨트롤러)이 각자 폴링 래퍼로 감싸 같은 모양을 공유한다.
library;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

class RoutePlaybackBar extends StatelessWidget {
  /// 현재 진행률(0~1).
  final double progress;

  /// 일시정지 상태(재생 아이콘을 보일지).
  final bool paused;

  /// 재생/일시정지 토글.
  final VoidCallback onTogglePlay;

  /// 드래그 중 연속 호출(현재 위치로 탐색).
  final ValueChanged<double> onSeek;

  /// 드래그 시작/끝(탐색 중 재생을 잠깐 멈추는 래퍼용). 없으면 안 쓴다.
  final VoidCallback? onSeekStart;
  final ValueChanged<double>? onSeekEnd;

  /// '처음 시점'(원위치) — null이면 버튼을 숨긴다(맵·루트추적).
  final VoidCallback? onReset;

  /// 총 소요시간(초). >0이면 시간 텍스트를 보인다.
  final double durationSec;

  /// 시간 텍스트 모드 — false=소요시간, true=남은시간.
  final bool timeRemaining;

  const RoutePlaybackBar({
    super.key,
    required this.progress,
    required this.paused,
    required this.onTogglePlay,
    required this.onSeek,
    this.onSeekStart,
    this.onSeekEnd,
    this.onReset,
    this.durationSec = 0,
    this.timeRemaining = false,
  });

  /// 토글(이미지/영상)·맵 재생바와 같은 테두리·그림자(= kDataLabMapShadow).
  /// 코어 위젯이라 데이터랩 스타일 파일을 끌어오지 않고 같은 값을 그대로 둔다.
  static const Color _border = Color(0xFFECECEC);
  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1)),
  ];

  String _fmt(double sec) {
    final s = sec.round().clamp(0, 86399);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final f = progress.clamp(0.0, 1.0);
    final dur = durationSec;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(22),
        boxShadow: _shadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTogglePlay,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 24,
                color: SDSColor.gray900,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                activeTrackColor: SDSColor.snowliveBlue,
                inactiveTrackColor: SDSColor.gray100,
                thumbColor: SDSColor.snowliveBlue,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              ),
              child: Slider(
                value: f,
                onChangeStart: onSeekStart == null
                    ? null
                    : (_) => onSeekStart!(),
                onChanged: onSeek,
                onChangeEnd: onSeekEnd,
              ),
            ),
          ),
          if (dur > 0) ...[
            const SizedBox(width: 4),
            Text(
              '${_fmt(timeRemaining ? dur * (1 - f) : dur * f)} / ${_fmt(dur)}',
              style: SDSTextStyle.regular.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 11,
                color: SDSColor.gray500,
              ),
            ),
          ],
          if (onReset != null) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onReset,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.restart_alt_rounded,
                      size: 18,
                      color: SDSColor.gray900,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '처음 시점',
                      style: SDSTextStyle.regular.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                        color: SDSColor.gray900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}
