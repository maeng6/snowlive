import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 서버 연결 전 검토용 시연 패널. 목업 저장소([MockSeasonAwardsRepository])일 때만
/// 화면 맨 아래에 뜬다 — `ApiSeasonAwardsRepository`로 바꿔 끼우면 저절로 사라진다.
class AwardsDemoControls extends StatelessWidget {
  final AwardsDemoPreset? preset;
  final bool isLeader;
  final ValueChanged<AwardsDemoPreset> onPreset;
  final ValueChanged<bool> onLeader;
  final bool isGuest;
  final ValueChanged<bool> onGuest;

  const AwardsDemoControls({
    super.key,
    required this.preset,
    required this.isLeader,
    required this.onPreset,
    required this.onLeader,
    required this.isGuest,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SDSColor.gray50,
        borderRadius: BorderRadius.circular(kAwardsRadius),
        border: Border.all(color: SDSColor.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AwardsBadge('DEMO', accent: true),
              const SizedBox(width: 8),
              Text(
                '시연 상태 · 서버 연결 전 임시',
                style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray900),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '검토용 패널이에요. 서버 API를 연결하면 사라집니다.',
            style: awardsTiny(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in AwardsDemoPreset.values)
                _Pill(
                  label: p.label,
                  on: p == preset,
                  onTap: () => onPreset(p),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('크루 내 역할', style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray700)),
              const SizedBox(width: 10),
              _Pill(label: '크루장', on: isLeader, onTap: () => onLeader(true)),
              const SizedBox(width: 6),
              _Pill(label: '크루원', on: !isLeader, onTap: () => onLeader(false)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('로그인', style: SDSTextStyle.bold.copyWith(fontSize: 13, color: SDSColor.gray700)),
              const SizedBox(width: 10),
              _Pill(label: '로그인함', on: !isGuest, onTap: () => onGuest(false)),
              const SizedBox(width: 6),
              _Pill(label: '로그인 안 함', on: isGuest, onTap: () => onGuest(true)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Pill({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: on ? SDSColor.gray900 : SDSColor.gray200),
            ),
            child: Text(
              label,
              style: SDSTextStyle.bold.copyWith(
                fontSize: 13,
                height: 16 / 13,
                color: on ? SDSColor.snowliveWhite : SDSColor.gray700,
              ),
            ),
          ),
        ),
      );
}
