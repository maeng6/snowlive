import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 데이터랩 '이미지 저장 중' 전체 화면 커스텀 로딩 — 탭을 막고 반투명 스크림 위에
/// 스피너+안내를 띄운다. (지도 타일을 받아 합성하는 동안 중복 탭/이탈 방지.)
/// 경로 보기·여러 경로 보기에서 공통으로 쓴다.
class DataLabSavingOverlay extends StatelessWidget {
  const DataLabSavingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: Container(
        color: SDSColor.gray900.withOpacity(0.55),
        alignment: Alignment.center,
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
              const SizedBox(
                width: 38,
                height: 38,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(SDSColor.snowliveBlue),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '이미지 저장 중…',
                style: SDSTextStyle.bold
                    .copyWith(fontSize: 15, color: SDSColor.gray900),
              ),
              const SizedBox(height: 6),
              Text(
                '지도를 합성하고 있어요',
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 12, color: SDSColor.gray500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
