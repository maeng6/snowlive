import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/widget/w_skeleton_web.dart';
import 'package:flutter/material.dart';

/// 이 아래의 시즌 어워즈 카드는 내용 대신 자리표시를 보여준다.
///
/// 자리표시를 따로 그리면 실제 카드와 높이가 어긋나 화면이 밀린다. 그래서 실제 카드를 그대로
/// 배치해 높이를 잡고 내용만 [AwardsSkeletonCover]로 가린다.
class AwardsLoading extends InheritedWidget {
  final bool loading;
  const AwardsLoading({super.key, required this.loading, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AwardsLoading>()?.loading ?? false;

  @override
  bool updateShouldNotify(AwardsLoading old) => old.loading != loading;
}

/// [child]가 차지하는 자리는 그대로 두고 그 위에 [skeleton]만 보여준다.
class AwardsSkeletonCover extends StatelessWidget {
  final Widget child;
  final Widget skeleton;
  const AwardsSkeletonCover({super.key, required this.child, required this.skeleton});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: child,
          ),
          Positioned.fill(
            child: Semantics(
              label: '불러오는 중',
              child: ClipRect(
                // 흰 카드가 넓어 공통 회색(gray200)은 무겁게 보인다. 한 단계 연하게 쓴다.
                child: SkeletonShimmer(
                  baseColor: SDSColor.gray100,
                  highlightColor: SDSColor.gray50,
                  child: skeleton,
                ),
              ),
            ),
          ),
        ],
      );
}

/// 카드 기본 자리표시 — 제목 한 줄 아래로, 카드 높이에 들어가는 만큼 두 줄짜리 행을 고르게 놓는다.
class AwardsSkeletonRows extends StatelessWidget {
  final EdgeInsets padding;
  const AwardsSkeletonRows({super.key, this.padding = EdgeInsets.zero});

  static const double _title = 14;

  /// 행 높이 38 + 최소 간격 28.
  static const double _pitch = 66;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: LayoutBuilder(
          builder: (context, c) {
            final rows = c.maxHeight < _title ? 0 : (c.maxHeight - _title) ~/ _pitch;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SkeletonLine(width: 90, height: _title),
                for (var i = 0; i < rows; i++)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SkeletonLine(width: i.isEven ? 110 : 84, height: 16),
                          const SkeletonLine(width: 34, height: 16),
                        ],
                      ),
                      SkeletonLine(width: i.isEven ? 220 : 180, height: 10),
                    ],
                  ),
              ],
            );
          },
        ),
      );
}

/// 아직 받은 내용이 하나도 없을 때 카드 높이를 잡는 견본. 글자는 화면에 보이지 않는다.
final AwardsRoundDetail kAwardsSkeletonDetail = AwardsRoundDetail(
  round: AwardsRound(
    id: '',
    label: '1월 회차',
    startDate: DateTime(2027),
    endDate: DateTime(2027, 1, 31),
    phase: AwardsPhase.live,
  ),
  myNickname: '',
  prizes: const [
    AwardsPrize(scope: 'individual', rankLabel: '개인 1등', title: '스카이 로얄 스위트 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 2등', title: '스카이 로얄 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 3등', title: '스카이 스위트 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 4·5등', title: '스카이 스탠다드 숙박권'),
    AwardsPrize(scope: 'crew', rankLabel: '크루 1팀', title: '200만원 상당 워크샵 지원 (객실 + 식사)'),
  ],
  resorts: [
    AwardsResort(
      id: '',
      name: '',
      slopes: [
        for (var i = 0; i < 8; i++)
          AwardsSlope(
            id: '$i',
            name: '슬로프',
            level: AwardsSlopeLevel.beginner,
            collected: const [],
          ),
      ],
    ),
  ],
  crew: AwardsCrew(
    id: '',
    name: '크루',
    members: [
      for (var i = 0; i < 13; i++) AwardsCrewMember(uid: '$i', nickname: '크루원', count: 0),
    ],
  ),
  applicants: [for (var i = 0; i < 10; i++) const AwardsApplicant(nickname: '응모자', tickets: 1)],
  crewApplicants: [
    for (var i = 0; i < 6; i++) const AwardsCrewApplicant(name: '크루', memberCount: 10),
  ],
);
