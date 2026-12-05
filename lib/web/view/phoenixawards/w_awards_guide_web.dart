import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:flutter/material.dart';

/// 추첨 일정 5단계. 회차 상태에 따라 '지금' 단계가 바뀐다.
const List<({String title, String desc})> kAwardsSteps = [
  (title: '수집 마감', desc: '그 달 마지막 날 자정에 수집 종료'),
  (title: '명단 공개', desc: '닉네임·크루명과 응모권 수를 공지'),
  (title: '이의 신청', desc: '2일간 누락·오류 확인 후 명단 확정'),
  (title: '공개 추첨', desc: '인스타그램 라이브로 추첨, 녹화본 게시'),
  (title: '발표와 전달', desc: '본인 확인 후 경품 전달'),
];

/// 회차 상태 → 일정에서 현재 단계(0-based).
int awardsCurrentStep(AwardsPhase phase) {
  switch (phase) {
    case AwardsPhase.upcoming:
    case AwardsPhase.live:
      return 0;
    case AwardsPhase.closed:
      return 2;
    case AwardsPhase.drawn:
      return 4;
  }
}

/// 안내 탭: 참여 방법 → 회차별 경품 → 추첨 일정 → 모두에게 공평하게.
class AwardsGuideSection extends StatelessWidget {
  final AwardsRoundDetail detail;
  const AwardsGuideSection({super.key, required this.detail});

  @override
  Widget build(BuildContext context) {
    final cur = awardsCurrentStep(detail.phase);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AwardsH2('참여 방법'),
              const SizedBox(height: 12),
              const _How(
                icon: Icon(Icons.show_chart, size: 22, color: SDSColor.gray900),
                title: '라이브온 켜고 완주',
                desc: '슬로프를 끝까지 내려오면 그 슬로프의 눈송이 1개',
              ),
              const SizedBox(height: 8),
              const _How(
                icon: AwardsFlakeIcon(AwardsFlakeKind.fern, size: 22, color: SDSColor.gray900),
                title: '개인 · 슬로프 도감',
                desc: '한 슬로프의 5종을 모으면 도감 완성 → 응모하기로 응모권 1장 (최대 4장)',
              ),
              const SizedBox(height: 8),
              _How(
                icon: SizedBox(
                  width: 22,
                  height: 22,
                  child: CustomPaint(painter: _MiniSnowmanPainter()),
                ),
                title: '크루 · 눈사람',
                desc: '크루원 1인 최대 10개씩, 100개가 쌓이면 완성 → 크루당 응모권 1장',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AwardsH2('회차별 경품'),
              const SizedBox(height: 6),
              for (var i = 0; i < detail.prizes.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: i == detail.prizes.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: Color(0xFFEEF1F5))),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 76,
                        child: Text(
                          detail.prizes[i].rankLabel,
                          style: SDSTextStyle.bold.copyWith(fontSize: 13, height: 1.5, color: SDSColor.gray900),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          detail.prizes[i].title,
                          style: SDSTextStyle.regular.copyWith(fontSize: 13, height: 1.5, color: SDSColor.gray900),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                '1~5등은 기록 순위가 아니라 추첨에서 뽑힌 순서예요. 두 회차를 합치면 개인 10명, 크루 2팀이 수상해요.',
                style: awardsTiny(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const AwardsH2('추첨 일정'),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(detail.round.label, style: awardsTiny()),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < kAwardsSteps.length; i++)
                _Step(
                  n: i + 1,
                  step: kAwardsSteps[i],
                  state: i == cur ? _StepState.current : (i < cur ? _StepState.past : _StepState.next),
                  isLast: i == kAwardsSteps.length - 1,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AwardsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AwardsH2('모두에게 공평하게'),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (_, c) {
                  final w = (c.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in _fair)
                        SizedBox(width: w, child: _Fair(title: f.$1, desc: f.$2)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

const _fair = <(String, String)>[
  ('순위 없음', '기준선을 넘으면 추첨. 많이 탄 순서로 뽑지 않아요'),
  ('1인 최대 4장', '아무리 많이 타도 응모권은 4장까지'),
  ('난이도 무관', '초급 도감도 상급 도감도 똑같이 1장'),
  ('연속 수상 없음', '1월 당첨자는 2월 추첨에서 제외'),
];

class _How extends StatelessWidget {
  final Widget icon;
  final String title;
  final String desc;
  const _How({required this.icon, required this.title, required this.desc});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SDSColor.snowliveWhite,
                borderRadius: BorderRadius.circular(11),
              ),
              child: icon,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: SDSTextStyle.bold.copyWith(fontSize: 14, height: 1.4, color: SDSColor.gray900)),
                  Text(desc, style: awardsMuted(size: 12.5)),
                ],
              ),
            ),
          ],
        ),
      );
}

enum _StepState { past, current, next }

class _Step extends StatelessWidget {
  final int n;
  final ({String title, String desc}) step;
  final _StepState state;
  final bool isLast;
  const _Step({required this.n, required this.step, required this.state, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      _StepState.current => (SDSColor.gray900, SDSColor.snowliveWhite),
      _StepState.past => (SDSColor.gray500, SDSColor.snowliveWhite),
      _StepState.next => (const Color(0xFFEEF1F6), SDSColor.gray700),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                  child: Text('$n',
                      style: SDSTextStyle.extraBold.copyWith(fontSize: 12, color: fg)),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: const Color(0xFFE3E7EE))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title,
                      style: SDSTextStyle.bold.copyWith(fontSize: 14.5, height: 1.3, color: SDSColor.gray900)),
                  Text(step.desc, style: awardsMuted(size: 12.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fair extends StatelessWidget {
  final String title;
  final String desc;
  const _Fair({required this.title, required this.desc});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: SDSTextStyle.extraBold.copyWith(fontSize: 13.5, height: 1.4, color: SDSColor.gray900)),
            const SizedBox(height: 3),
            Text(desc, style: awardsTiny(color: SDSColor.gray700)),
          ],
        ),
      );
}

/// 안내 아이콘용 작은 눈사람(원 두 개 윤곽).
class _MiniSnowmanPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..color = SDSColor.gray900;
    canvas.drawCircle(Offset(12 * s, 16 * s), 5 * s, paint);
    canvas.drawCircle(Offset(12 * s, 7 * s), 3.5 * s, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
