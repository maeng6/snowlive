/// 시즌 어워즈 모델.
///
/// 서버 작업 전에 프론트를 먼저 만든 것이라, 이 파일의 `fromJson`/`toJson` 모양이 곧
/// **서버 응답 제안**이다(`docs/season_awards_web.md`). 필드 이름은 snake_case JSON ↔
/// camelCase Dart로 1:1 대응시켰다.

/// 회차 상태. 수집 중(live) → 마감·명단 공개(closed) → 추첨 완료(drawn). 아직 안 열린
/// 회차는 upcoming.
enum AwardsPhase { upcoming, live, closed, drawn }

AwardsPhase awardsPhaseFrom(Object? raw) {
  switch (raw) {
    case 'live':
      return AwardsPhase.live;
    case 'closed':
      return AwardsPhase.closed;
    case 'drawn':
      return AwardsPhase.drawn;
    default:
      return AwardsPhase.upcoming;
  }
}

/// 눈송이 5종. 슬로프마다 이 5개를 다 모으면 도감 완성.
enum AwardsFlakeKind { needle, star, hexPlate, fern, graupel }

extension AwardsFlakeKindX on AwardsFlakeKind {
  String get label {
    switch (this) {
      case AwardsFlakeKind.needle:
        return '바늘';
      case AwardsFlakeKind.star:
        return '별';
      case AwardsFlakeKind.hexPlate:
        return '육각판';
      case AwardsFlakeKind.fern:
        return '고사리';
      case AwardsFlakeKind.graupel:
        return '싸락';
    }
  }

  /// JSON 키. 서버도 이 문자열을 쓴다.
  String get key {
    switch (this) {
      case AwardsFlakeKind.needle:
        return 'needle';
      case AwardsFlakeKind.star:
        return 'star';
      case AwardsFlakeKind.hexPlate:
        return 'hex_plate';
      case AwardsFlakeKind.fern:
        return 'fern';
      case AwardsFlakeKind.graupel:
        return 'graupel';
    }
  }

  static AwardsFlakeKind? fromKey(Object? raw) {
    for (final k in AwardsFlakeKind.values) {
      if (k.key == raw) return k;
    }
    return null;
  }
}

enum AwardsSlopeLevel { beginner, intermediate, advanced }

extension AwardsSlopeLevelX on AwardsSlopeLevel {
  String get label {
    switch (this) {
      case AwardsSlopeLevel.beginner:
        return '초급';
      case AwardsSlopeLevel.intermediate:
        return '중급';
      case AwardsSlopeLevel.advanced:
        return '상급';
    }
  }

  String get key {
    switch (this) {
      case AwardsSlopeLevel.beginner:
        return 'beginner';
      case AwardsSlopeLevel.intermediate:
        return 'intermediate';
      case AwardsSlopeLevel.advanced:
        return 'advanced';
    }
  }

  static AwardsSlopeLevel fromKey(Object? raw) {
    switch (raw) {
      case 'intermediate':
        return AwardsSlopeLevel.intermediate;
      case 'advanced':
        return AwardsSlopeLevel.advanced;
      default:
        return AwardsSlopeLevel.beginner;
    }
  }
}

/// 회차 요약(히어로의 회차 버튼용). 상세는 [AwardsRoundDetail].
class AwardsRound {
  final String id;
  final String label; // '1월 회차'
  final DateTime startDate;
  final DateTime endDate; // 이 날 자정(= 다음 날 0시)에 마감
  final AwardsPhase phase;

  const AwardsRound({
    required this.id,
    required this.label,
    required this.startDate,
    required this.endDate,
    required this.phase,
  });

  factory AwardsRound.fromJson(Map<String, dynamic> j) => AwardsRound(
        id: '${j['id']}',
        label: j['label'] as String? ?? '',
        startDate: DateTime.parse(j['start_date'] as String),
        endDate: DateTime.parse(j['end_date'] as String),
        phase: awardsPhaseFrom(j['phase']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'start_date': _date(startDate),
        'end_date': _date(endDate),
        'phase': phase.name,
      };
}

/// 경품 한 줄. [scope]는 `individual` | `crew`.
class AwardsPrize {
  final String scope;
  final String rankLabel; // '개인 1등', '크루 1팀'
  final String title; // '휘닉스파크 숙박권 스카이 로얄 스위트'

  const AwardsPrize({required this.scope, required this.rankLabel, required this.title});

  factory AwardsPrize.fromJson(Map<String, dynamic> j) => AwardsPrize(
        scope: j['scope'] as String? ?? 'individual',
        rankLabel: j['rank_label'] as String? ?? '',
        title: j['title'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'scope': scope, 'rank_label': rankLabel, 'title': title};
}

/// 슬로프 도감 1개. [collected]는 이 회차에 이 슬로프에서 받은 눈송이(중복 없음).
class AwardsSlope {
  final String id;
  final String name;
  final AwardsSlopeLevel level;
  final List<AwardsFlakeKind> collected;

  /// 가장 최근에 받은 눈송이가 '새 것'(NEW 배지)인지 — 서버가 마지막 조회 이후 지급된
  /// 눈송이면 true로 준다.
  final bool latestIsNew;

  /// 이 도감으로 응모를 마쳤는지.
  final bool entered;

  const AwardsSlope({
    required this.id,
    required this.name,
    required this.level,
    required this.collected,
    this.latestIsNew = false,
    this.entered = false,
  });

  int get count => collected.length;
  bool get isComplete => count >= AwardsFlakeKind.values.length;

  AwardsSlope copyWith({
    List<AwardsFlakeKind>? collected,
    bool? latestIsNew,
    bool? entered,
  }) =>
      AwardsSlope(
        id: id,
        name: name,
        level: level,
        collected: collected ?? this.collected,
        latestIsNew: latestIsNew ?? this.latestIsNew,
        entered: entered ?? this.entered,
      );

  factory AwardsSlope.fromJson(Map<String, dynamic> j) => AwardsSlope(
        id: '${j['id']}',
        name: j['name'] as String? ?? '',
        level: AwardsSlopeLevelX.fromKey(j['level']),
        collected: [
          for (final k in (j['collected'] as List? ?? const []))
            if (AwardsFlakeKindX.fromKey(k) case final kind?) kind,
        ],
        latestIsNew: j['latest_is_new'] == true,
        entered: j['entered'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'level': level.key,
        'collected': [for (final k in collected) k.key],
        'latest_is_new': latestIsNew,
        'entered': entered,
      };
}

class AwardsResort {
  final String id;
  final String name;
  final List<AwardsSlope> slopes;

  const AwardsResort({required this.id, required this.name, required this.slopes});

  factory AwardsResort.fromJson(Map<String, dynamic> j) => AwardsResort(
        id: '${j['id']}',
        name: j['name'] as String? ?? '',
        slopes: [
          for (final s in (j['slopes'] as List? ?? const []))
            AwardsSlope.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'slopes': [for (final s in slopes) s.toJson()]};
}

/// 크루원 1명의 눈사람 기여. [count]는 **상한을 적용하지 않은** 원값 — 화면이
/// `min(count, perMember)`로 자른다(초과분은 눈사람에 반영되지 않는 규칙).
class AwardsCrewMember {
  final String uid;
  final String nickname;
  final bool isLeader;
  final bool isMe;
  final int count;

  const AwardsCrewMember({
    required this.uid,
    required this.nickname,
    required this.count,
    this.isLeader = false,
    this.isMe = false,
  });

  factory AwardsCrewMember.fromJson(Map<String, dynamic> j) => AwardsCrewMember(
        uid: '${j['uid']}',
        nickname: j['nickname'] as String? ?? '',
        count: (j['count'] as num?)?.toInt() ?? 0,
        isLeader: j['is_leader'] == true,
        isMe: j['is_me'] == true,
      );

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'nickname': nickname,
        'count': count,
        'is_leader': isLeader,
        'is_me': isMe,
      };
}

/// 내 크루의 눈사람 현황. 크루가 없으면 [AwardsRoundDetail.crew]가 null.
class AwardsCrew {
  final String id;
  final String name;
  final bool isLeader; // 내가 크루장인지
  final bool entered; // 이 회차에 크루 응모를 마쳤는지
  final int goal; // 100
  final int perMember; // 10
  final int minMembers; // 10
  final List<AwardsCrewMember> members;

  const AwardsCrew({
    required this.id,
    required this.name,
    required this.members,
    this.isLeader = false,
    this.entered = false,
    this.goal = 100,
    this.perMember = 10,
    this.minMembers = 10,
  });

  int get memberCount => members.length;

  /// 눈사람에 쌓인 눈송이(1인 상한 적용, 목표 상한 적용).
  int get total {
    var sum = 0;
    for (final m in members) {
      sum += m.count < perMember ? m.count : perMember;
    }
    return sum > goal ? goal : sum;
  }

  int get participants => members.where((m) => m.count > 0).length;
  bool get isComplete => total >= goal;
  int get remaining => goal - total < 0 ? 0 : goal - total;

  AwardsCrewMember? get me {
    for (final m in members) {
      if (m.isMe) return m;
    }
    return null;
  }

  AwardsCrew copyWith({bool? isLeader, bool? entered, List<AwardsCrewMember>? members}) =>
      AwardsCrew(
        id: id,
        name: name,
        members: members ?? this.members,
        isLeader: isLeader ?? this.isLeader,
        entered: entered ?? this.entered,
        goal: goal,
        perMember: perMember,
        minMembers: minMembers,
      );

  factory AwardsCrew.fromJson(Map<String, dynamic> j) => AwardsCrew(
        id: '${j['id']}',
        name: j['name'] as String? ?? '',
        isLeader: j['is_leader'] == true,
        entered: j['entered'] == true,
        goal: (j['goal'] as num?)?.toInt() ?? 100,
        perMember: (j['per_member'] as num?)?.toInt() ?? 10,
        minMembers: (j['min_members'] as num?)?.toInt() ?? 10,
        members: [
          for (final m in (j['members'] as List? ?? const []))
            AwardsCrewMember.fromJson(Map<String, dynamic>.from(m as Map)),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'is_leader': isLeader,
        'entered': entered,
        'goal': goal,
        'per_member': perMember,
        'min_members': minMembers,
        'members': [for (final m in members) m.toJson()],
      };
}

/// 응모자 명단 한 줄(개인). 닉네임과 응모권 수만 — 실명·연락처는 내려주지 않는다.
class AwardsApplicant {
  final String nickname;
  final int tickets;
  final bool isMe;

  const AwardsApplicant({required this.nickname, required this.tickets, this.isMe = false});

  factory AwardsApplicant.fromJson(Map<String, dynamic> j) => AwardsApplicant(
        nickname: j['nickname'] as String? ?? '',
        tickets: (j['tickets'] as num?)?.toInt() ?? 0,
        isMe: j['is_me'] == true,
      );

  Map<String, dynamic> toJson() => {'nickname': nickname, 'tickets': tickets, 'is_me': isMe};
}

/// 응모자 명단 한 줄(크루).
class AwardsCrewApplicant {
  final String name;
  final int memberCount;
  final bool isMe;

  const AwardsCrewApplicant({required this.name, required this.memberCount, this.isMe = false});

  factory AwardsCrewApplicant.fromJson(Map<String, dynamic> j) => AwardsCrewApplicant(
        name: j['name'] as String? ?? '',
        memberCount: (j['member_count'] as num?)?.toInt() ?? 0,
        isMe: j['is_me'] == true,
      );

  Map<String, dynamic> toJson() => {'name': name, 'member_count': memberCount, 'is_me': isMe};
}

/// 당첨자 한 줄. [rank]는 추첨에서 뽑힌 순서(개인 1~5). 크루는 null.
class AwardsWinner {
  final int? rank;
  final String name;
  final String prize;

  const AwardsWinner({required this.name, required this.prize, this.rank});

  factory AwardsWinner.fromJson(Map<String, dynamic> j) => AwardsWinner(
        rank: (j['rank'] as num?)?.toInt(),
        name: j['name'] as String? ?? '',
        prize: j['prize'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'rank': rank, 'name': name, 'prize': prize};
}

/// 응모 때 받는 본인 정보. 두 번째 응모부터 자동으로 채운다.
class AwardsApplyInfo {
  final String name;
  final String phone; // '010-1234-5678'

  const AwardsApplyInfo({required this.name, required this.phone});

  factory AwardsApplyInfo.fromJson(Map<String, dynamic> j) => AwardsApplyInfo(
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};
}

/// 회차 상세 — 화면이 보는 전부. `GET /api/awards/rounds/{id}/` 응답 제안.
class AwardsRoundDetail {
  final AwardsRound round;
  final int maxTickets; // 4
  final String myNickname;

  /// 지난 응모 때 저장된 정보. 없으면 null.
  final AwardsApplyInfo? applyInfo;

  final List<AwardsPrize> prizes;
  final List<AwardsResort> resorts;
  final AwardsCrew? crew;
  final List<AwardsApplicant> applicants;
  final List<AwardsCrewApplicant> crewApplicants;
  final List<AwardsWinner> winners;
  final List<AwardsWinner> crewWinners;

  /// 이의 신청 기간 / 추첨일 / 다음 회차 시작 — 서버가 문구 그대로 준다
  /// (`'2/1~2/2'`, `'2/4'`, `'2/1(월)'`). 날짜 계산 규칙이 바뀌어도 앱 배포가 필요 없다.
  final String objectionPeriodLabel;
  final String drawDateLabel;
  final String nextRoundStartLabel;

  const AwardsRoundDetail({
    required this.round,
    required this.myNickname,
    required this.prizes,
    required this.resorts,
    required this.applicants,
    required this.crewApplicants,
    this.maxTickets = 4,
    this.applyInfo,
    this.crew,
    this.winners = const [],
    this.crewWinners = const [],
    this.objectionPeriodLabel = '',
    this.drawDateLabel = '',
    this.nextRoundStartLabel = '',
  });

  AwardsPhase get phase => round.phase;
  bool get isLive => phase == AwardsPhase.live;

  /// 아직 안 열린 회차(완주 0부터 시작 예정). 집계/응모 전이라 '끝났어요'가 아니라 '시작 전'으로 다뤄야 한다.
  bool get notStarted => phase == AwardsPhase.upcoming;

  /// 완주 현황을 진행형(완주하면 응모) 문구로 보여줄지 — 진행 중이거나 아직 시작 전이면 true,
  /// 마감·추첨 끝난 회차만 false(그때만 '끝났어요'로 말한다).
  bool get showsProgress => isLive || notStarted;

  List<AwardsSlope> get allSlopes => [for (final r in resorts) ...r.slopes];

  /// 응모를 **마친** 도감 수 = 내 응모권. (완성만 하고 응모 안 한 건 세지 않는다.)
  int get ticketCount => allSlopes.where((s) => s.entered).length;
  int get completedCount => allSlopes.where((s) => s.isComplete).length;

  /// 완성했는데 아직 응모 전인 도감 수.
  int get waitingCount => allSlopes.where((s) => s.isComplete && !s.entered).length;
  bool get ticketsFull => ticketCount >= maxTickets;

  /// 보여 줄 당첨자가 있는지. 상태만 먼저 바뀌고 명단이 비어 있으면 false.
  bool get hasWinners =>
      phase == AwardsPhase.drawn && (winners.isNotEmpty || crewWinners.isNotEmpty);

  /// 로그인하지 않은 사람에게 보이는 모양 — 회차·경품·명단·당첨자만 남기고 내 정보는 뺀다.
  AwardsRoundDetail asGuest() => AwardsRoundDetail(
        round: round,
        maxTickets: maxTickets,
        myNickname: '',
        prizes: prizes,
        resorts: const [],
        applicants: [
          for (final a in applicants) AwardsApplicant(nickname: a.nickname, tickets: a.tickets),
        ],
        crewApplicants: [
          for (final a in crewApplicants)
            AwardsCrewApplicant(name: a.name, memberCount: a.memberCount),
        ],
        winners: winners,
        crewWinners: crewWinners,
        objectionPeriodLabel: objectionPeriodLabel,
        drawDateLabel: drawDateLabel,
        nextRoundStartLabel: nextRoundStartLabel,
      );

  AwardsRoundDetail copyWith({
    AwardsRound? round,
    AwardsApplyInfo? applyInfo,
    List<AwardsResort>? resorts,
    AwardsCrew? crew,
    List<AwardsApplicant>? applicants,
    List<AwardsCrewApplicant>? crewApplicants,
  }) =>
      AwardsRoundDetail(
        round: round ?? this.round,
        maxTickets: maxTickets,
        myNickname: myNickname,
        applyInfo: applyInfo ?? this.applyInfo,
        prizes: prizes,
        resorts: resorts ?? this.resorts,
        crew: crew ?? this.crew,
        applicants: applicants ?? this.applicants,
        crewApplicants: crewApplicants ?? this.crewApplicants,
        winners: winners,
        crewWinners: crewWinners,
        objectionPeriodLabel: objectionPeriodLabel,
        drawDateLabel: drawDateLabel,
        nextRoundStartLabel: nextRoundStartLabel,
      );

  factory AwardsRoundDetail.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> maps(Object? raw) => [
          for (final e in (raw as List? ?? const [])) Map<String, dynamic>.from(e as Map),
        ];
    final me = Map<String, dynamic>.from(j['me'] as Map? ?? const {});
    return AwardsRoundDetail(
      round: AwardsRound.fromJson(Map<String, dynamic>.from(j['round'] as Map)),
      maxTickets: (j['max_tickets'] as num?)?.toInt() ?? 4,
      myNickname: me['nickname'] as String? ?? '',
      applyInfo: me['apply_info'] is Map
          ? AwardsApplyInfo.fromJson(Map<String, dynamic>.from(me['apply_info'] as Map))
          : null,
      prizes: [for (final p in maps(j['prizes'])) AwardsPrize.fromJson(p)],
      resorts: [for (final r in maps(j['resorts'])) AwardsResort.fromJson(r)],
      crew: j['crew'] is Map
          ? AwardsCrew.fromJson(Map<String, dynamic>.from(j['crew'] as Map))
          : null,
      applicants: [for (final a in maps(j['applicants'])) AwardsApplicant.fromJson(a)],
      crewApplicants: [
        for (final a in maps(j['crew_applicants'])) AwardsCrewApplicant.fromJson(a),
      ],
      winners: [for (final w in maps(j['winners'])) AwardsWinner.fromJson(w)],
      crewWinners: [for (final w in maps(j['crew_winners'])) AwardsWinner.fromJson(w)],
      objectionPeriodLabel: j['objection_period_label'] as String? ?? '',
      drawDateLabel: j['draw_date_label'] as String? ?? '',
      nextRoundStartLabel: j['next_round_start_label'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'round': round.toJson(),
        'max_tickets': maxTickets,
        'me': {'nickname': myNickname, 'apply_info': applyInfo?.toJson()},
        'prizes': [for (final p in prizes) p.toJson()],
        'resorts': [for (final r in resorts) r.toJson()],
        'crew': crew?.toJson(),
        'applicants': [for (final a in applicants) a.toJson()],
        'crew_applicants': [for (final a in crewApplicants) a.toJson()],
        'winners': [for (final w in winners) w.toJson()],
        'crew_winners': [for (final w in crewWinners) w.toJson()],
        'objection_period_label': objectionPeriodLabel,
        'draw_date_label': drawDateLabel,
        'next_round_start_label': nextRoundStartLabel,
      };
}

/// 시즌 홈 — 회차 목록과 기본 선택 회차. `GET /api/awards/home/` 응답 제안.
class SeasonAwardsHome {
  final String seasonLabel; // '2027 SNOWLIVE'
  final List<AwardsRound> rounds;
  final String currentRoundId;

  const SeasonAwardsHome({
    required this.seasonLabel,
    required this.rounds,
    required this.currentRoundId,
  });

  factory SeasonAwardsHome.fromJson(Map<String, dynamic> j) => SeasonAwardsHome(
        seasonLabel: j['season_label'] as String? ?? '',
        rounds: [
          for (final r in (j['rounds'] as List? ?? const []))
            AwardsRound.fromJson(Map<String, dynamic>.from(r as Map)),
        ],
        currentRoundId: '${j['current_round_id']}',
      );

  Map<String, dynamic> toJson() => {
        'season_label': seasonLabel,
        'rounds': [for (final r in rounds) r.toJson()],
        'current_round_id': currentRoundId,
      };
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
