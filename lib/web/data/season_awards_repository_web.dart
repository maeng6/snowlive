import 'package:com.snowlive/core/model/m_season_awards.dart';

/// 시즌 어워즈 데이터 출처. 뷰모델은 이 인터페이스만 본다.
///
/// 지금은 [MockSeasonAwardsRepository](목업 데이터)만 있다. 서버가 생기면 같은 인터페이스로
/// `ApiSeasonAwardsRepository`를 만들어 [WebSeasonAwardsBinding]에서 바꿔 끼운다 —
/// 화면·뷰모델은 손대지 않는다. 엔드포인트 제안은 `docs/season_awards_web.md`.
abstract class SeasonAwardsRepository {
  Future<SeasonAwardsHome> fetchHome();
  Future<AwardsRoundDetail> fetchRound(String roundId);

  /// 5회 완주한 슬로프로 응모. 성공하면 갱신된 회차 상세를 돌려준다.
  Future<AwardsRoundDetail> applySlope({
    required String roundId,
    required String slopeId,
    required AwardsApplyInfo info,
  });

  /// 크루 완주 100회 달성 후 응모(대표자 정보 입력).
  Future<AwardsRoundDetail> applyCrew({
    required String roundId,
    required AwardsApplyInfo info,
  });
}

/// 서버 없이 화면을 검토하기 위한 시연 상태. 목업의 '시연 상태' 패널과 같은 7가지.
enum AwardsDemoPreset { fresh, collecting, ready, partly, max, closed, drawn }

extension AwardsDemoPresetX on AwardsDemoPreset {
  String get label {
    switch (this) {
      case AwardsDemoPreset.fresh:
        return '첫 방문';
      case AwardsDemoPreset.collecting:
        return '수집 중';
      case AwardsDemoPreset.ready:
        return '5회 완주 · 응모 대기';
      case AwardsDemoPreset.partly:
        return '일부 응모 완료';
      case AwardsDemoPreset.max:
        return '응모권 4장 소진';
      case AwardsDemoPreset.closed:
        return '마감 · 명단 공개';
      case AwardsDemoPreset.drawn:
        return '추첨 완료';
    }
  }

  String get description {
    switch (this) {
      case AwardsDemoPreset.fresh:
        return '완주 0회, 크루 시작 전';
      case AwardsDemoPreset.collecting:
        return '완주 진행 중, 5회 채운 슬로프 없음';
      case AwardsDemoPreset.ready:
        return '호크·펭귄 완성, 미응모';
      case AwardsDemoPreset.partly:
        return '2장 응모, 1개 응모 대기';
      case AwardsDemoPreset.max:
        return '5번째 슬로프는 응모 불가';
      case AwardsDemoPreset.closed:
        return '이의 신청 기간';
      case AwardsDemoPreset.drawn:
        return '당첨자 발표';
    }
  }
}

/// 목업 데이터 소스. 응모하면 메모리 상태가 바뀌어 다시 받아올 때 반영된다(새로고침하면
/// 초기 상태로 돌아간다). [preset]·[isLeader]는 화면의 시연 패널이 바꾼다.
class MockSeasonAwardsRepository implements SeasonAwardsRepository {
  MockSeasonAwardsRepository({
    AwardsDemoPreset preset = AwardsDemoPreset.ready,
    bool isLeader = true,
    this.latency = const Duration(milliseconds: 250),
    String? myNickname,
  })  : _preset = preset,
        _isLeader = isLeader,
        _myNickname = myNickname ?? '나' {
    _reset();
  }

  /// 네트워크 흉내. 테스트에선 [Duration.zero].
  final Duration latency;

  AwardsDemoPreset _preset;
  bool _isLeader;
  bool _isGuest = false;
  final String _myNickname;

  AwardsDemoPreset get preset => _preset;
  bool get isLeader => _isLeader;

  /// 로그인하지 않은 응답을 흉내 낸다(내 정보가 빠진 회차 상세).
  void setGuest(bool v) => _isGuest = v;

  late Map<String, AwardsRoundDetail> _rounds;

  static const String round1 = 'r2027-01';
  static const String round2 = 'r2027-02';

  void setPreset(AwardsDemoPreset p) {
    _preset = p;
    _reset();
  }

  void setLeader(bool v) {
    _isLeader = v;
    _rounds = {
      for (final e in _rounds.entries)
        e.key: e.value.copyWith(crew: e.value.crew?.copyWith(isLeader: v)),
    };
  }

  Future<T> _delay<T>(T v) => Future.delayed(latency, () => v);

  @override
  Future<SeasonAwardsHome> fetchHome() => _delay(SeasonAwardsHome(
        seasonLabel: '2027 SNOWLIVE',
        rounds: [_rounds[round1]!.round, _rounds[round2]!.round],
        // 1월 추첨(2/4)은 2월 회차가 열린 뒤라, 1월이 끝나면 기본 화면은 2월이다.
        currentRoundId: _rounds[round2]!.isLive ? round2 : round1,
      ));

  @override
  Future<AwardsRoundDetail> fetchRound(String roundId) {
    final r = _rounds[roundId];
    if (r == null) return Future.error(Exception('없는 회차: $roundId'));
    return _delay(_isGuest ? r.asGuest() : r);
  }

  @override
  Future<AwardsRoundDetail> applySlope({
    required String roundId,
    required String slopeId,
    required AwardsApplyInfo info,
  }) {
    final r = _rounds[roundId];
    if (r == null) return Future.error(Exception('없는 회차: $roundId'));
    if (!r.isLive) return Future.error(Exception('응모 기간이 끝났어요'));
    if (r.ticketsFull) return Future.error(Exception('응모권은 1인 최대 ${r.maxTickets}장까지예요'));
    final resorts = [
      for (final resort in r.resorts)
        AwardsResort(
          id: resort.id,
          name: resort.name,
          slopes: [
            for (final s in resort.slopes)
              if (s.id == slopeId && s.isComplete && !s.entered)
                s.copyWith(entered: true, latestIsNew: false)
              else
                s,
          ],
        ),
    ];
    final next = r.copyWith(resorts: resorts, applyInfo: info);
    _rounds[roundId] = next.copyWith(applicants: _withMe(next));
    return _delay(_rounds[roundId]!);
  }

  @override
  Future<AwardsRoundDetail> applyCrew({
    required String roundId,
    required AwardsApplyInfo info,
  }) {
    final r = _rounds[roundId];
    if (r == null || r.crew == null) return Future.error(Exception('크루가 없어요'));
    if (!r.isLive) return Future.error(Exception('응모 기간이 끝났어요'));
    final crew = r.crew!;
    if (!crew.isComplete) return Future.error(Exception('크루 완주가 아직 100회가 안 됐어요'));
    final next = r.copyWith(crew: crew.copyWith(entered: true), applyInfo: info);
    _rounds[roundId] = next.copyWith(crewApplicants: _withMyCrew(next));
    return _delay(_rounds[roundId]!);
  }

  // ---------------------------------------------------------------- 목업 데이터

  static const _slopeDefs = <(String, AwardsSlopeLevel)>[
    ('펭귄', AwardsSlopeLevel.beginner),
    ('도도', AwardsSlopeLevel.beginner),
    ('스패로우', AwardsSlopeLevel.beginner),
    ('호크', AwardsSlopeLevel.intermediate),
    ('파노라마', AwardsSlopeLevel.intermediate),
    ('챔피언', AwardsSlopeLevel.advanced),
    ('디지', AwardsSlopeLevel.advanced),
    ('환타지아', AwardsSlopeLevel.advanced),
  ];

  /// 시즌 어워즈는 휘닉스파크에서만 열린다(서버 계약은 목록이지만 원소는 하나).
  static const _resortNames = ['휘닉스파크'];

  static const _crewMemberNames = <(String, bool)>[
    ('보드타는곰', true),
    ('나', false), // index 1 = 나
    ('슬로프요정', false),
    ('카빙장인', false),
    ('눈사람만들자', false),
    ('리프트줄서기', false),
    ('파우더러버', false),
    ('곤돌라킹', false),
    ('그랩마스터', false),
    ('스노우깡', false),
    ('나이트스키', false),
    ('첫눈', false),
    ('베이스캠프', false),
  ];

  static const _crewCounts = <String, List<int>>{
    'zero': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'mid': [10, 7, 10, 9, 6, 4, 8, 3, 5, 2, 0, 0, 0],
    'full': [10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 6, 3, 0],
    'entered': [10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 8, 4, 1],
  };

  static const _personalList = <(String, int)>[
    ('파우더헌터', 4), ('설원의고양이', 4), ('카빙장인', 3), ('보드타는곰', 4), ('새벽첫곤돌라', 2),
    ('스키초보탈출', 1), ('라이브온켜', 3), ('펭귄졸업반', 1), ('휘팍주민', 4), ('눈송이수집가', 4),
    ('슬로프요정', 2), ('모글은무서워', 1), ('나이트러버', 3), ('리프트탑승권', 2), ('겨울만기다림', 4),
    ('스노우깡', 1), ('베이스캠프', 2), ('정설차따라', 3),
  ];

  static const _crewList = <(String, int)>[
    ('휘팍보더스', 24), ('설원의질주', 17), ('평창카빙클럽', 31), ('주말스키단', 12),
    ('나이트크루', 15), ('겨울방학', 10), ('하이원패밀리', 19),
  ];

  static const prizes = <AwardsPrize>[
    AwardsPrize(scope: 'individual', rankLabel: '개인 1등', title: '스카이 로얄 스위트 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 2등', title: '스카이 로얄 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 3등', title: '스카이 스위트 숙박권'),
    AwardsPrize(scope: 'individual', rankLabel: '개인 4·5등', title: '스카이 스탠다드 숙박권'),
    AwardsPrize(scope: 'crew', rankLabel: '크루 1팀', title: '200만원 상당 워크샵 지원 (객실 + 식사)'),
  ];

  void _reset() {
    final p = _preset;
    final List<int> counts;
    final Set<int> entered;
    final String crewKey;
    final AwardsPhase phase;
    int? newOn;
    switch (p) {
      case AwardsDemoPreset.fresh:
        counts = [0, 0, 0, 0, 0, 0, 0, 0];
        entered = {};
        crewKey = 'zero';
        phase = AwardsPhase.live;
      case AwardsDemoPreset.collecting:
        counts = [3, 1, 0, 4, 2, 0, 1, 0];
        entered = {};
        crewKey = 'mid';
        phase = AwardsPhase.live;
      case AwardsDemoPreset.ready:
        counts = [5, 2, 0, 5, 3, 1, 0, 0];
        entered = {};
        crewKey = 'mid';
        phase = AwardsPhase.live;
        newOn = 3;
      case AwardsDemoPreset.partly:
        counts = [5, 5, 1, 5, 3, 0, 2, 0];
        entered = {0, 3};
        crewKey = 'full';
        phase = AwardsPhase.live;
      case AwardsDemoPreset.max:
        counts = [5, 5, 5, 5, 5, 2, 0, 1];
        entered = {0, 1, 2, 3};
        crewKey = 'entered';
        phase = AwardsPhase.live;
      case AwardsDemoPreset.closed:
        counts = [5, 5, 1, 5, 3, 0, 2, 0];
        entered = {0, 3};
        crewKey = 'entered';
        phase = AwardsPhase.closed;
      case AwardsDemoPreset.drawn:
        counts = [5, 5, 1, 5, 3, 0, 2, 0];
        entered = {0, 3};
        crewKey = 'entered';
        phase = AwardsPhase.drawn;
    }

    final slopes = <AwardsSlope>[
      for (var i = 0; i < _slopeDefs.length; i++)
        AwardsSlope(
          id: 'phoenix-$i',
          name: _slopeDefs[i].$1,
          level: _slopeDefs[i].$2,
          collected: AwardsFlakeKind.values.take(counts[i]).toList(),
          latestIsNew: newOn == i,
          entered: entered.contains(i),
        ),
    ];
    final resorts = <AwardsResort>[
      for (var i = 0; i < _resortNames.length; i++)
        AwardsResort(
          id: 'resort-$i',
          name: _resortNames[i],
          slopes: slopes,
        ),
    ];
    final crewCounts = _crewCounts[crewKey]!;
    final crew = AwardsCrew(
      id: 'crew-1',
      name: '눈길크루',
      isLeader: _isLeader,
      entered: crewKey == 'entered',
      members: [
        for (var i = 0; i < _crewMemberNames.length; i++)
          AwardsCrewMember(
            uid: 'u$i',
            nickname: i == 1 ? _myNickname : _crewMemberNames[i].$1,
            isLeader: _crewMemberNames[i].$2,
            isMe: i == 1,
            count: crewCounts[i],
          ),
      ],
    );

    final round1Info = AwardsRound(
      id: round1,
      label: '1월 회차',
      startDate: DateTime(2027, 1, 1),
      endDate: DateTime(2027, 1, 31),
      phase: phase,
    );
    final round2Info = AwardsRound(
      id: round2,
      label: '2월 회차',
      startDate: DateTime(2027, 2, 1),
      endDate: DateTime(2027, 2, 28),
      phase: phase == AwardsPhase.live ? AwardsPhase.upcoming : AwardsPhase.live,
    );

    final base = AwardsRoundDetail(
      round: round1Info,
      myNickname: _myNickname,
      applyInfo: entered.isNotEmpty
          ? const AwardsApplyInfo(name: '홍길동', phone: '010-1234-5678')
          : null,
      prizes: prizes,
      resorts: resorts,
      crew: crew,
      applicants: const [],
      crewApplicants: const [],
      winners: phase == AwardsPhase.drawn
          ? const [
              AwardsWinner(rank: 1, name: '휘팍주민', prize: '스카이 로얄 스위트'),
              AwardsWinner(rank: 2, name: '설원의고양이', prize: '스카이 로얄'),
              AwardsWinner(rank: 3, name: '펭귄졸업반', prize: '스카이 스위트'),
              AwardsWinner(rank: 4, name: '나이트러버', prize: '스카이 스탠다드'),
              AwardsWinner(rank: 5, name: '라이브온켜', prize: '스카이 스탠다드'),
            ]
          : const [],
      crewWinners: phase == AwardsPhase.drawn
          ? const [AwardsWinner(name: '주말스키단', prize: '워크샵 지원 200만원 상당')]
          : const [],
      objectionPeriodLabel: '2/1~2/2',
      drawDateLabel: '2/4',
      nextRoundStartLabel: '2/1(월)',
    );
    final detail1 = base.copyWith(
      applicants: _withMe(base),
      crewApplicants: _withMyCrew(base),
    );

    // 회차가 바뀌면 완주 횟수는 0부터 다시 쌓인다.
    const round2Counts = [2, 0, 0, 1, 0, 0, 0, 0];
    _rounds = {
      round1: detail1,
      round2: round2Info.phase == AwardsPhase.live
          ? AwardsRoundDetail(
              round: round2Info,
              myNickname: _myNickname,
              applyInfo: base.applyInfo,
              prizes: prizes,
              resorts: [
                AwardsResort(
                  id: 'resort-0',
                  name: _resortNames.first,
                  slopes: [
                    for (var i = 0; i < _slopeDefs.length; i++)
                      AwardsSlope(
                        id: 'phoenix-$i',
                        name: _slopeDefs[i].$1,
                        level: _slopeDefs[i].$2,
                        collected: AwardsFlakeKind.values.take(round2Counts[i]).toList(),
                      ),
                  ],
                ),
              ],
              crew: crew.copyWith(entered: false, members: [
                for (var i = 0; i < crew.members.length; i++)
                  AwardsCrewMember(
                    uid: crew.members[i].uid,
                    nickname: crew.members[i].nickname,
                    isLeader: crew.members[i].isLeader,
                    isMe: crew.members[i].isMe,
                    count: i < 5 ? 3 : 0,
                  ),
              ]),
              applicants: [
                for (final (n, _) in _personalList.take(4)) AwardsApplicant(nickname: n, tickets: 1),
              ],
              crewApplicants: const [],
              objectionPeriodLabel: '3/1~3/2',
              drawDateLabel: '3/4',
            )
          : AwardsRoundDetail(
              round: round2Info,
              myNickname: _myNickname,
              prizes: prizes,
              resorts: const [],
              applicants: const [],
              crewApplicants: const [],
              nextRoundStartLabel: '2/1(월)',
            ),
    };
  }

  /// 명단(개인): 응모했으면 내 줄을 맨 앞에.
  List<AwardsApplicant> _withMe(AwardsRoundDetail r) => [
        if (r.ticketCount > 0)
          AwardsApplicant(nickname: r.myNickname, tickets: r.ticketCount, isMe: true),
        for (final (n, t) in _personalList) AwardsApplicant(nickname: n, tickets: t),
      ];

  List<AwardsCrewApplicant> _withMyCrew(AwardsRoundDetail r) => [
        if (r.crew?.entered == true)
          AwardsCrewApplicant(name: r.crew!.name, memberCount: r.crew!.memberCount, isMe: true),
        for (final (n, c) in _crewList) AwardsCrewApplicant(name: n, memberCount: c),
      ];
}
