import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 데이터랩 '저장 중' 전체 화면 커스텀 로딩 — 탭을 막고 반투명 스크림 위에
/// 스피너+안내(+진행률+취소)를 띄운다. 경로 보기·여러 경로 보기 공통.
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
            child: Container(color: SDSColor.gray900.withOpacity(0.55)),
          ),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: SDSColor.snowliveWhite,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: SDSColor.gray900.withOpacity(0.2),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    value:
                        progress != null ? (progress!.clamp(0, 100)) / 100 : null,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        SDSColor.snowliveBlue),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: SDSTextStyle.bold
                      .copyWith(fontSize: 15, color: SDSColor.gray900),
                ),
                const SizedBox(height: 6),
                Text(
                  '지도를 합성하고 있어요',
                  style: SDSTextStyle.regular
                      .copyWith(fontSize: 12, color: SDSColor.gray500),
                ),
                if (onCancel != null) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SDSColor.gray700,
                        side: BorderSide(color: SDSColor.gray300),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                      ),
                      child: Text('취소',
                          style: SDSTextStyle.bold.copyWith(fontSize: 13)),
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
