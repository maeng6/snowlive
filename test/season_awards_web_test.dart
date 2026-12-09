import 'dart:convert';

import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_solo_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MockSeasonAwardsRepository _repo(AwardsDemoPreset p, {bool leader = true}) =>
    MockSeasonAwardsRepository(preset: p, isLeader: leader, latency: Duration.zero);

Future<SeasonAwardsViewModelWeb> _vm(AwardsDemoPreset p, {bool leader = true}) async {
  final vm = SeasonAwardsViewModelWeb(_repo(p, leader: leader));
  await vm.load();
  return vm;
}

void main() {
  group('모델', () {
    test('응모권은 응모를 마친 슬로프 수(5회 완주만 한 건 제외)', () async {
      final d = await _repo(AwardsDemoPreset.partly).fetchRound(MockSeasonAwardsRepository.round1);
      expect(d.completedCount, 3);
      expect(d.ticketCount, 2);
      expect(d.waitingCount, 1);
      expect(d.ticketsFull, isFalse);
    });

    test('응모권 4장이면 소진', () async {
      final d = await _repo(AwardsDemoPreset.max).fetchRound(MockSeasonAwardsRepository.round1);
      expect(d.ticketCount, 4);
      expect(d.ticketsFull, isTrue);
      expect(d.waitingCount, 1); // 5번째 슬로프는 5회 완주했지만 응모 불가
    });

    test('크루 완주: 1인 10회 상한·100회 목표 상한', () {
      final crew = AwardsCrew(
        id: 'c',
        name: 'x',
        members: [
          for (var i = 0; i < 12; i++)
            AwardsCrewMember(uid: '$i', nickname: 'n$i', count: i == 0 ? 37 : 10),
        ],
      );
      // 11명 × 10 + 1명(37→10) = 120 → 100으로 자른다.
      expect(crew.total, 100);
      expect(crew.participants, 12);
      expect(crew.isComplete, isTrue);
    });

    test('JSON 왕복', () async {
      final d = await _repo(AwardsDemoPreset.drawn).fetchRound(MockSeasonAwardsRepository.round1);
      final back = AwardsRoundDetail.fromJson(
        jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>,
      );
      expect(back.round.phase, AwardsPhase.drawn);
      expect(back.ticketCount, d.ticketCount);
      expect(back.crew!.total, d.crew!.total);
      expect(back.winners.length, 5);
      expect(back.crewWinners.single.name, '주말스키단');
      expect(back.allSlopes.first.collected, AwardsFlakeKind.values);
    });
  });

  group('뷰모델', () {
    test('첫 로드: 홈 → 1월 회차 상세', () async {
      final vm = await _vm(AwardsDemoPreset.ready);
      expect(vm.home!.rounds.length, 2);
      expect(vm.roundId, MockSeasonAwardsRepository.round1);
      expect(vm.detail!.isLive, isTrue);
      expect(vm.isUpcomingRound, isFalse);
    });

    test('2월 회차 선택 → upcoming', () async {
      final vm = await _vm(AwardsDemoPreset.ready);
      await vm.selectRound(MockSeasonAwardsRepository.round2);
      expect(vm.isUpcomingRound, isTrue);
      expect(vm.detail!.resorts, isEmpty);
    });

    test('슬로프 응모 → 응모권 +1, 명단 맨 앞에 내 줄, 정보 저장', () async {
      final vm = await _vm(AwardsDemoPreset.ready);
      expect(vm.detail!.ticketCount, 0);
      expect(vm.detail!.applicants.first.isMe, isFalse);
      await vm.applySlope('phoenix-3', const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678'));
      expect(vm.detail!.ticketCount, 1);
      expect(vm.detail!.applicants.first.isMe, isTrue);
      expect(vm.detail!.applicants.first.tickets, 1);
      expect(vm.detail!.applyInfo!.name, '홍길동');
      expect(vm.applicantCount, 19);
    });

    test('5회 미달 슬로프는 응모해도 바뀌지 않는다', () async {
      final vm = await _vm(AwardsDemoPreset.ready);
      await vm.applySlope('phoenix-1', const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678'));
      expect(vm.detail!.ticketCount, 0);
    });

    test('마감 후 응모는 실패', () async {
      final vm = await _vm(AwardsDemoPreset.closed);
      expect(
        () => vm.applySlope('phoenix-1', const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678')),
        throwsException,
      );
    });

    test('크루 응모(완성 + 크루장) → entered, 크루 명단 맨 앞', () async {
      final vm = await _vm(AwardsDemoPreset.partly);
      expect(vm.detail!.crew!.isComplete, isTrue);
      expect(vm.detail!.crew!.entered, isFalse);
      await vm.applyCrew(const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678'));
      expect(vm.detail!.crew!.entered, isTrue);
      expect(vm.detail!.crewApplicants.first.isMe, isTrue);
    });

    test('크루 완주 미달이면 크루 응모 실패', () async {
      final vm = await _vm(AwardsDemoPreset.ready);
      expect(
        () => vm.applyCrew(const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678')),
        throwsException,
      );
    });

    test('크루원 기여 정렬: 나 → 기여순', () async {
      final vm = await _vm(AwardsDemoPreset.collecting);
      final sorted = vm.crewMembersSorted;
      expect(sorted.first.isMe, isTrue);
      for (var i = 2; i < sorted.length; i++) {
        expect(sorted[i - 1].count >= sorted[i].count, isTrue);
      }
    });

    test('명단 검색·탭 전환 시 검색어 초기화', () async {
      final vm = await _vm(AwardsDemoPreset.partly);
      vm.selectTab(AwardsTab.list);
      vm.setQuery('카빙');
      expect(vm.visibleApplicants.map((a) => a.nickname), ['카빙장인']);
      vm.selectListTab(AwardsListTab.crew);
      expect(vm.query, '');
      vm.setQuery('클럽');
      expect(vm.visibleCrewApplicants.map((a) => a.name), ['평창카빙클럽']);
    });

    test('시연 프리셋 바꾸면 다시 로드', () async {
      final vm = await _vm(AwardsDemoPreset.fresh);
      expect(vm.detail!.completedCount, 0);
      await vm.setDemoPreset(AwardsDemoPreset.max);
      expect(vm.detail!.ticketCount, 4);
      await vm.setDemoLeader(false);
      expect(vm.detail!.crew!.isLeader, isFalse);
    });
  });

  group('날짜·전화번호', () {
    test('D-day는 마지막 날 자정 기준', () {
      final r = AwardsRound(
        id: 'r',
        label: '1월 회차',
        startDate: DateTime(2027, 1, 1),
        endDate: DateTime(2027, 1, 31),
        phase: AwardsPhase.live,
      );
      expect(awardsDaysLeft(r, DateTime(2027, 1, 4, 15)), 28);
      expect(awardsDaysLeft(r, DateTime(2027, 1, 31, 23)), 1);
      expect(awardsDaysLeft(r, DateTime(2027, 2, 1)), 0);
      expect(awardsShortDate(DateTime(2027, 1, 31)), '1/31(일)');
      expect(awardsPeriod(r), '1/1 ~ 1/31');
    });

    test('전화번호 자동 하이픈', () {
      expect(awardsFormatPhone('010'), '010');
      expect(awardsFormatPhone('0101234'), '010-1234');
      expect(awardsFormatPhone('01012345'), '010-1234-5');
      expect(awardsFormatPhone('0101234567'), '010-123-4567');
      expect(awardsFormatPhone('01012345678'), '010-1234-5678');
      expect(awardsFormatPhone('010-1234-5678-9'), '010-1234-5678');
    });

    test('전화번호 검증', () {
      expect(awardsIsValidPhone('010-1234-5678'), isTrue);
      expect(awardsIsValidPhone('011-123-4567'), isTrue);
      expect(awardsIsValidPhone('02-123-4567'), isFalse);
      expect(awardsIsValidPhone('01012345678'), isFalse);
    });
  });

  group('슬로프 묶음', () {
    AwardsSlope s(String id, int n, {bool entered = false}) => AwardsSlope(
          id: id,
          name: id,
          level: AwardsSlopeLevel.beginner,
          collected: AwardsFlakeKind.values.take(n).toList(),
          entered: entered,
        );

    test('응모 가능 → 진행 중 → 응모 완료, 묶음 안 순서는 유지', () {
      final g = awardsSlopeGroups([s('a', 2), s('b', 5), s('c', 5, entered: true), s('d', 5), s('e', 0)]);
      expect(g[0].slopes.map((x) => x.id), ['b', 'd']);
      expect(g[1].slopes.map((x) => x.id), ['a', 'e']);
      expect(g[2].slopes.map((x) => x.id), ['c']);
    });

    test('마감된 회차면 미응모 완주도 진행 중으로', () {
      final g = awardsSlopeGroups([s('b', 5)], isLive: false);
      expect(g[0].slopes, isEmpty);
      expect(g[1].slopes.length, 1);
      expect(awardsActionableCount([s('b', 5)], false), 0);
      expect(awardsActionableCount([s('b', 5), s('c', 5, entered: true)], true), 1);
    });
  });

  group('슬로프 카드 버튼', () {
    Future<void> pump(WidgetTester t, AwardsSlope s,
        {bool live = true, bool full = false}) {
      return t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 500,
            child: AwardsSlopeCard(
              slope: s,
              isLive: live,
              ticketsFull: full,
              maxTickets: 4,
              onApply: () {},
            ),
          ),
        ),
      ));
    }

    AwardsSlope slope(int n, {bool entered = false}) => AwardsSlope(
          id: 's',
          name: '호크',
          level: AwardsSlopeLevel.intermediate,
          collected: AwardsFlakeKind.values.take(n).toList(),
          entered: entered,
        );

    testWidgets('미달 → N번 더 완주, 버튼 없음', (t) async {
      await pump(t, slope(3));
      expect(find.text('2번 더 완주하면 응모할 수 있어요'), findsOneWidget);
      expect(find.text('응모하기'), findsNothing); // 미달 카드엔 버튼 없음
    });

    testWidgets('완성 → 응모하기 활성', (t) async {
      await pump(t, slope(5));
      expect(find.textContaining('지금 응모할 수 있어요'), findsOneWidget);
    });

    testWidgets('응모 완료 / 소진 / 마감', (t) async {
      await pump(t, slope(5, entered: true));
      expect(find.text('응모 완료'), findsOneWidget);
      await pump(t, slope(5), full: true);
      expect(find.text('응모권 소진'), findsOneWidget);
      await pump(t, slope(5), live: false);
      expect(find.text('응모 마감'), findsOneWidget);
    });
  });
}
