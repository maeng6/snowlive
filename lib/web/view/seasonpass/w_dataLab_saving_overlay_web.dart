import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 데이터랩 '저장 중' 전체 화면 로딩 — 앱 공통 로딩(`CustomFullScreenDialog`)과
/// 같은 모양(흰 딤 50% · 검정 80% 박스 · 라운드 20)에 진행률만큼 차는 둥근 게이지와 안내(+취소)를 둔다. 경로 보기·여러 경로 보기 공통.
///
/// [label]  : '이미지 저장 중' / '영상 저장 중' 등.
/// [progress]: 0~100(영상 녹화 진행률). null이면 % 미표시(이미지 등 짧은 작업).
/// [onCancel]: 있으면 '취소' 버튼을 띄운다(영상 저장처럼 오래 걸릴 때).
class DataLabSavingOverlay extends StatelessWidget {
  const DataLabSavingOverlay({
    super.key,
    this.label = '이미지 저장 중',
    this.progress,
    this.onCancel,
  });

  final String label;
  final int? progress;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final String title =
        progress != null ? '$label $progress%' : '$label…';
    return Stack(
      children: [
        // 뒤쪽 탭 차단(취소 버튼은 위에 있어 탭을 받는다).
        Positioned.fill(
          child: GestureDetector(
            onTap: () {},
            child: Container(color: SDSColor.snowliveWhite.withOpacity(0.5)),
          ),
        ),
        Center(
          child: Container(
            // 진행률 자릿수가 바뀌어도 박스가 흔들리지 않게 폭을 고정한다.
            width: 190,
            padding: EdgeInsets.fromLTRB(16, 24, 16, onCancel != null ? 8 : 24),
            decoration: BoxDecoration(
              color: SDSColor.snowliveBlack.withOpacity(0.8),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    value: progress != null
                        ? progress!.clamp(0, 100) / 100
                        : null,
                    // 아직 안 찬 부분도 옅게 보여 얼마나 남았는지 알 수 있게 한다.
                    backgroundColor: SDSColor.snowliveWhite.withOpacity(0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      SDSColor.snowliveWhite,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 15,
                    height: 20 / 15,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '지도를 합성하고 있어요',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 12,
                    height: 16 / 12,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
                if (onCancel != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(
                      foregroundColor: SDSColor.snowliveWhite,
                      minimumSize: const Size(72, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text(
                      '취소',
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 14,
                        color: SDSColor.snowliveWhite,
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
