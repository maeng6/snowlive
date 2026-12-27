import 'dart:convert';

import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_apply_sheet_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_crew_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_hero_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_list_web.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_skeleton_web.dart';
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

/// [slowId] 회차만 늦게 답하는 저장소.
class _SlowFirstRepo extends MockSeasonAwardsRepository {
  _SlowFirstRepo(AwardsDemoPreset p) : super(preset: p, latency: Duration.zero);
  String? slowId;

  @override
  Future<AwardsRoundDetail> fetchRound(String roundId) async {
    if (roundId == slowId) await Future<void>.delayed(const Duration(milliseconds: 60));
    return super.fetchRound(roundId);
  }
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
      await vm.selectRound(MockSeasonAwardsRepository.round1);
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

    test('2월 회차가 기본 화면이어도 1월 당첨자를 함께 보여준다', () async {
      final vm = await _vm(AwardsDemoPreset.drawn);
      expect(vm.roundId, MockSeasonAwardsRepository.round2);
      expect(vm.detail!.isLive, isTrue);
      expect(vm.winnersDetail!.round.id, MockSeasonAwardsRepository.round1);
      expect(vm.winnersDetail!.winners.length, 5);
      await vm.selectRound(MockSeasonAwardsRepository.round1);
      expect(vm.winnersDetail!.round.id, MockSeasonAwardsRepository.round1);
    });

    test('회차를 빠르게 바꿔도 늦게 온 응답이 화면을 덮지 않는다', () async {
      final repo = _SlowFirstRepo(AwardsDemoPreset.drawn);
      final vm = SeasonAwardsViewModelWeb(repo);
      await vm.load();
      repo.slowId = MockSeasonAwardsRepository.round2;
      final slow = vm.selectRound(MockSeasonAwardsRepository.round2);
      await vm.selectRound(MockSeasonAwardsRepository.round1);
      await slow;
      expect(vm.roundId, MockSeasonAwardsRepository.round1);
      expect(vm.detail!.round.id, MockSeasonAwardsRepository.round1);
      expect(vm.isLoading, isFalse);
    });

    test('추첨 전에는 당첨자 카드가 없다', () async {
      for (final p in [AwardsDemoPreset.ready, AwardsDemoPreset.closed]) {
        final vm = await _vm(p);
        expect(vm.winnersDetail, isNull);
        await vm.selectRound(MockSeasonAwardsRepository.round2);
        expect(vm.winnersDetail, isNull);
      }
    });

    test('상태만 추첨 완료이고 명단이 비면 당첨자 카드가 없다', () async {
      final d = await _repo(AwardsDemoPreset.drawn).fetchRound(MockSeasonAwardsRepository.round1);
      expect(d.hasWinners, isTrue);
      final empty = AwardsRoundDetail.fromJson(
          {...d.toJson(), 'winners': <Object>[], 'crew_winners': <Object>[]});
      expect(empty.hasWinners, isFalse);
    });

    test('로그인하지 않으면 내 정보가 빠지고 명단·당첨자는 남는다', () async {
      final vm = await _vm(AwardsDemoPreset.drawn);
      await vm.selectRound(MockSeasonAwardsRepository.round1);
      expect(vm.detail!.applicants.first.isMe, isTrue);
      await vm.syncGuest(true);
      final d = vm.detail!;
      expect(vm.isGuest, isTrue);
      expect(d.crew, isNull);
      expect(d.applyInfo, isNull);
      expect(d.ticketCount, 0);
      expect(d.applicants.any((a) => a.isMe), isFalse);
      expect(d.applicants, isNotEmpty);
      expect(vm.winnersDetail!.winners.length, 5);
      await vm.syncGuest(false);
      expect(vm.detail!.crew, isNotNull);
    });

    test('추첨 뒤 카운트다운: 다음 회차가 열렸으면 진행 중으로 알린다', () async {
      final vm = await _vm(AwardsDemoPreset.drawn);
      await vm.selectRound(MockSeasonAwardsRepository.round1);
      final c = awardsCountdown(
        round: vm.round!,
        detail: vm.detail,
        now: DateTime(2027, 2, 5),
        rounds: vm.home!.rounds,
      );
      expect(c.caption, '2월 회차');
      expect(c.when, '응모 중');
    });

    test('당첨자 제외 안내는 앞선 회차가 있는 진행 중 회차에만', () async {
      final vm = await _vm(AwardsDemoPreset.drawn);
      expect(awardsMonth(vm.round!), '2월');
      expect(awardsExcludeNote(vm.round, vm.home!.rounds), '1월 당첨자는 2월 추첨에서 제외돼요');
      await vm.selectRound(MockSeasonAwardsRepository.round1);
      expect(awardsExcludeNote(vm.round, vm.home!.rounds), isNull);
      final live = await _vm(AwardsDemoPreset.ready);
      expect(awardsExcludeNote(live.round, live.home!.rounds), isNull);
      await live.selectRound(MockSeasonAwardsRepository.round2);
      expect(awardsExcludeNote(live.round, live.home!.rounds), isNull);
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

  test('크루 이름 뒤 조사', () {
    expect(awardsSubject('눈길크루'), '눈길크루가');
    expect(awardsSubject('주말스키단'), '주말스키단이');
    expect(awardsSubject('SNOW'), 'SNOW이(가)');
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

    test('마감된 회차면 미응모 완주도 응모하지 않은 슬로프로', () {
      final g = awardsSlopeGroups([s('b', 5)], isLive: false);
      expect(g[0].slopes, isEmpty);
      expect(g[1].slopes.length, 1);
      expect(g[1].label, '응모하지 않은 슬로프');
      expect(awardsActionableCount([s('b', 5)], false), 0);
      expect(awardsActionableCount([s('b', 5), s('c', 5, entered: true)], true), 1);
    });
  });

  // 테스트 글꼴은 실제보다 넓어 모바일 한 줄 글이 넘친다. 넓은 폭만 본다.
  for (final width in [768.0, 1440.0]) {
    for (final p in [AwardsDemoPreset.fresh, AwardsDemoPreset.partly, AwardsDemoPreset.closed]) {
      testWidgets('불러오는 동안에도 카드 높이가 그대로다($width, ${p.name})', (t) async {
        t.view.physicalSize = Size(width, 4000);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final d = (await t.runAsync(
          () => _repo(p).fetchRound(MockSeasonAwardsRepository.round1),
        ))!;
        for (final card in <Widget>[
          AwardsMySummary(detail: d, onTab: (_) {}),
          AwardsSoloSection(detail: d, onApply: (_) {}),
          AwardsCrewSection(detail: d, membersSorted: d.crew!.members, onApply: () {}),
          AwardsListSection(
            detail: d,
            listTab: AwardsListTab.solo,
            query: '',
            applicants: d.applicants,
            crewApplicants: d.crewApplicants,
            totalTickets: 0,
            onListTab: (_) {},
            onQuery: (_) {},
          ),
        ]) {
          Future<double> height(bool loading) async {
            await t.pumpWidget(MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AwardsLoading(loading: loading, child: card),
                ),
              ),
            ));
            expect(t.takeException(), isNull, reason: '${card.runtimeType}');
            return t.getSize(find.byType(card.runtimeType)).height;
          }

          final loaded = await height(false);
          expect(await height(true), loaded, reason: '${card.runtimeType}');
        }
      });
    }
  }

  for (final width in [320.0, 375.0, 768.0, 1440.0]) {
    testWidgets('지난 회차 당첨자 배너는 한 줄이고 누르면 이동한다($width)', (t) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var taps = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AwardsWinnersBanner(
                round: AwardsRound(
                  id: 'r',
                  label: '1월 회차',
                  startDate: DateTime(2027, 1, 1),
                  endDate: DateTime(2027, 1, 31),
                  phase: AwardsPhase.drawn,
                ),
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(AwardsWinnersBanner)).height, 48);
      await t.tap(find.text('1월 당첨자 보러가기'));
      expect(taps, 1);
    });
  }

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
      await pump(t, slope(3), live: false);
      expect(find.text('응모가 끝났어요'), findsOneWidget);
      expect(find.textContaining('더 완주하면'), findsNothing);
    });
  });
}
