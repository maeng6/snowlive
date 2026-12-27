import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:get/get.dart';

/// 시즌 어워즈 상단 탭.
enum AwardsTab { solo, crew, list }

extension AwardsTabX on AwardsTab {
  String get label {
    switch (this) {
      case AwardsTab.solo:
        return '개인전';
      case AwardsTab.crew:
        return '크루전';
      case AwardsTab.list:
        return '응모자 명단';
    }
  }
}

/// 응모자 명단의 개인/크루 구분.
enum AwardsListTab { solo, crew }

/// 시즌 어워즈 화면 뷰모델.
///
/// 데이터는 [SeasonAwardsRepository] 하나로 추상화돼 있다 — 지금은 목업, 나중엔 서버.
/// 화면은 `home`·`detail`과 탭/회차/스키장/검색 선택값만 본다. 숫자 계산(응모권 수,
/// 눈사람 합계 등)은 모델([AwardsRoundDetail]·[AwardsCrew])이 한다.
class SeasonAwardsViewModelWeb extends GetxController {
  final SeasonAwardsRepository _repo;

  SeasonAwardsViewModelWeb(this._repo);

  SeasonAwardsRepository get repo => _repo;

  final Rx<SeasonAwardsHome?> _home = Rx<SeasonAwardsHome?>(null);
  final Rx<AwardsRoundDetail?> _detail = Rx<AwardsRoundDetail?>(null);

  /// 가장 최근에 추첨이 끝난 회차. 다음 회차를 보고 있어도 당첨자를 보여 주려고 따로 받는다.
  final Rx<AwardsRoundDetail?> _lastDrawn = Rx<AwardsRoundDetail?>(null);

  /// 회차별로 마지막에 받은 상세. 다시 불러오는 동안 카드 높이를 유지하는 데만 쓴다.
  final Map<String, AwardsRoundDetail> _seen = {};

  /// 마지막 조회 번호. 회차를 빠르게 바꾸거나 로그인 확인이 겹치면 먼저 보낸 요청이 늦게 올 수
  /// 있어, 번호가 다른 응답은 버린다.
  int _requestId = 0;
  final RxBool _isGuest = false.obs;
  final RxBool _isLoading = false.obs;
  final RxBool _hasError = false.obs;
  final RxString _roundId = ''.obs;
  final Rx<AwardsTab> _tab = AwardsTab.solo.obs;
  final Rx<AwardsListTab> _listTab = AwardsListTab.solo.obs;
  final RxString _query = ''.obs;

  SeasonAwardsHome? get home => _home.value;
  AwardsRoundDetail? get detail => _detail.value;

  /// 불러오는 동안 카드 높이를 잡을 상세. 같은 회차를 본 적이 있으면 그것을, 처음이면 직전에 보던
  /// 회차를 쓴다. 쓸 만한 것이 없으면 null.
  AwardsRoundDetail? get layoutDetail {
    final d = _detail.value;
    return _seen[_roundId.value] ?? (d != null && d.allSlopes.isNotEmpty ? d : null);
  }

  bool get isGuest => _isGuest.value;
  bool get isLoading => _isLoading.value;
  bool get hasError => _hasError.value;
  String get roundId => _roundId.value;
  AwardsTab get tab => _tab.value;
  AwardsListTab get listTab => _listTab.value;
  String get query => _query.value;

  AwardsRound? get round {
    final h = _home.value;
    if (h == null) return null;
    for (final r in h.rounds) {
      if (r.id == _roundId.value) return r;
    }
    return null;
  }

  /// 당첨자 카드(같은 회차) 또는 당첨자 배너(지난 회차)에 쓸 회차. 보고 있는 회차가 추첨까지 끝났으면 그 회차, 아니면
  /// 그보다 먼저 추첨이 끝난 회차. 추첨일이 다음 회차가 열린 뒤라 기본 화면만
  /// 보는 사람도 당첨자를 놓치지 않게 한다. 보여 줄 당첨자가 없으면 null.
  AwardsRoundDetail? get winnersDetail {
    final d = _detail.value;
    final last = _lastDrawn.value;
    final r = round;
    if (r == null) return null;
    if (r.phase == AwardsPhase.drawn) {
      if (d != null && d.round.id == r.id) return d.hasWinners ? d : null;
      // 회차를 막 바꿔 상세가 오기 전이면 받아 둔 것을 먼저 보여 준다.
      return last != null && last.round.id == r.id && last.hasWinners ? last : null;
    }
    if (last == null || !last.hasWinners) return null;
    return last.round.startDate.isBefore(r.startDate) ? last : null;
  }

  /// 지금 보는 회차가 아직 안 열린 회차인지(2월 회차 카드).
  bool get isUpcomingRound => round?.phase == AwardsPhase.upcoming;

  /// 명단 탭 배지 숫자(개인 응모자 수).
  int get applicantCount => _detail.value?.applicants.length ?? 0;

  /// 명단: 지금 세그먼트·검색어가 반영된 개인 응모자.
  List<AwardsApplicant> get visibleApplicants {
    final d = _detail.value;
    if (d == null) return const [];
    return filterByName(d.applicants, _query.value, (a) => a.nickname);
  }

  List<AwardsCrewApplicant> get visibleCrewApplicants {
    final d = _detail.value;
    if (d == null) return const [];
    return filterByName(d.crewApplicants, _query.value, (a) => a.name);
  }

  /// 개인 명단의 전체 응모권 합.
  int get totalTickets {
    var sum = 0;
    for (final a in _detail.value?.applicants ?? const <AwardsApplicant>[]) {
      sum += a.tickets;
    }
    return sum;
  }

  /// 크루원 기여 정렬: 나 → 기여 많은 순.
  List<AwardsCrewMember> get crewMembersSorted {
    final crew = _detail.value?.crew;
    if (crew == null) return const [];
    final list = [...crew.members];
    list.sort((a, b) {
      if (a.isMe != b.isMe) return a.isMe ? -1 : 1;
      return b.count.compareTo(a.count);
    });
    return list;
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// 홈(회차 목록) → 기본 회차 상세. 당겨서 새로고침도 이걸 쓴다.
  Future<void> load() async {
    final request = ++_requestId;
    _isLoading.value = true;
    _hasError.value = false;
    try {
      final h = await _repo.fetchHome();
      if (request != _requestId) return;
      _home.value = h;
      if (_roundId.value.isEmpty ||
          !h.rounds.any((r) => r.id == _roundId.value)) {
        _roundId.value = h.currentRoundId;
      }
      final d = await _repo.fetchRound(_roundId.value);
      // 당첨자까지 받은 뒤 한 번에 보여줘야 배너가 늦게 끼어들어 화면이 밀리지 않는다.
      final drawn = await _fetchLastDrawn(h, d);
      if (request != _requestId) return;
      _lastDrawn.value = drawn;
      _setDetail(d);
    } catch (_) {
      if (request == _requestId) _hasError.value = true;
    } finally {
      if (request == _requestId) _isLoading.value = false;
    }
  }

  void _setDetail(AwardsRoundDetail d) {
    _seen[d.round.id] = d;
    _detail.value = d;
  }

  /// 당첨자는 곁들이는 정보라, 못 받아도 화면 전체를 오류로 두지 않는다.
  Future<AwardsRoundDetail?> _fetchLastDrawn(SeasonAwardsHome h, AwardsRoundDetail d) async {
    AwardsRound? target;
    for (final r in h.rounds) {
      if (r.phase != AwardsPhase.drawn) continue;
      if (target == null || r.startDate.isAfter(target.startDate)) target = r;
    }
    if (target == null) return null;
    if (d.round.id == target.id) return d;
    try {
      return await _repo.fetchRound(target.id);
    } catch (_) {
      return null;
    }
  }

  /// 로그인 상태가 정해지거나 바뀌면 부른다. 내 정보가 응답에 섞여 있어 다시 받는다.
  Future<void> syncGuest(bool guest) async {
    _isGuest.value = guest;
    _seen.clear();
    _mock?.setGuest(guest);
    await load();
  }

  Future<void> selectRound(String id) async {
    if (id == _roundId.value) return;
    final home = _home.value;
    _roundId.value = id;
    final request = ++_requestId;
    _isLoading.value = true;
    try {
      final d = await _repo.fetchRound(id);
      // 첫 조회가 끝나기 전에 회차를 바꾸면 그 조회가 버려지므로 당첨자도 여기서 받는다.
      final drawn = _lastDrawn.value ?? (home == null ? null : await _fetchLastDrawn(home, d));
      if (request != _requestId) return;
      _lastDrawn.value = drawn;
      _setDetail(d);
      _hasError.value = false;
    } catch (_) {
      if (request == _requestId) _hasError.value = true;
    } finally {
      if (request == _requestId) _isLoading.value = false;
    }
  }

  void selectTab(AwardsTab t) {
    _tab.value = t;
    _query.value = '';
  }


  void selectListTab(AwardsListTab t) {
    _listTab.value = t;
    _query.value = '';
  }

  void setQuery(String q) => _query.value = q;

  /// 슬로프 도감으로 응모. 성공이면 true. 실패 메시지는 예외 문구 그대로 던진다
  /// (화면이 토스트로 보여준다).
  Future<void> applySlope(String slopeId, AwardsApplyInfo info) async {
    _setDetail(await _repo.applySlope(
      roundId: _roundId.value,
      slopeId: slopeId,
      info: info,
    ));
  }

  Future<void> applyCrew(AwardsApplyInfo info) async {
    _setDetail(await _repo.applyCrew(roundId: _roundId.value, info: info));
  }

  // ----------------------------------------------------------- 시연(목업) 전용

  MockSeasonAwardsRepository? get _mock =>
      _repo is MockSeasonAwardsRepository ? _repo : null;

  /// 서버 연결 전 시연 패널이 보일지(목업 저장소일 때만).
  bool get hasDemoControls => _mock != null;
  AwardsDemoPreset? get demoPreset => _mock?.preset;
  bool get demoIsLeader => _mock?.isLeader ?? false;

  Future<void> setDemoPreset(AwardsDemoPreset p) async {
    final m = _mock;
    if (m == null) return;
    m.setPreset(p);
    _roundId.value = MockSeasonAwardsRepository.round1;
    await load();
  }

  Future<void> setDemoGuest(bool v) => syncGuest(v);

  Future<void> setDemoLeader(bool v) async {
    final m = _mock;
    if (m == null) return;
    m.setLeader(v);
    await load();
  }
}

/// 이름 부분 일치(공백 제거, 대소문자 무시). 빈 검색어면 전부.
List<T> filterByName<T>(List<T> items, String query, String Function(T) nameOf) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return [for (final it in items) if (nameOf(it).toLowerCase().contains(q)) it];
}

/// 마감까지 남은 날. 회차 마지막 날 자정(= 다음 날 0시) 기준. 지났으면 0.
int awardsDaysLeft(AwardsRound r, DateTime now) {
  final deadline = DateTime(r.endDate.year, r.endDate.month, r.endDate.day + 1);
  final today = DateTime(now.year, now.month, now.day);
  final d = deadline.difference(today).inDays;
  return d < 0 ? 0 : d;
}

/// [date] 0시까지 남은 날. 지났으면 0.
int awardsDaysUntil(DateTime date, DateTime now) {
  final d = DateTime(date.year, date.month, date.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
  return d < 0 ? 0 : d;
}

/// 서버가 문구로 주는 `2/4` 꼴 날짜를 [after] 이후의 가장 가까운 날로 바꾼다.
/// 모양이 다르면 null(화면은 숫자 없이 문구만 보여준다).
DateTime? awardsParseMonthDay(String label, {required DateTime after}) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})').firstMatch(label.trim());
  if (m == null) return null;
  final month = int.parse(m[1]!);
  final day = int.parse(m[2]!);
  final d = DateTime(after.year, month, day);
  return d.isBefore(after) ? DateTime(after.year + 1, month, day) : d;
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// `1/31(일)` 꼴.
String awardsShortDate(DateTime d) => '${d.month}/${d.day}(${_weekdays[d.weekday - 1]})';

/// `1월 회차` → `1월`.
String awardsMonth(AwardsRound r) => r.label.replaceFirst(' 회차', '');

/// 앞선 회차가 있는 진행 중 회차에만 붙는 당첨자 제외 안내. 해당 없으면 null.
/// 오픈 전 회차는 안내 카드가 같은 내용을 말하고, 끝난 회차에는 더 필요 없다.
String? awardsExcludeNote(AwardsRound? round, List<AwardsRound> rounds) {
  if (round == null || round.phase != AwardsPhase.live) return null;
  AwardsRound? prev;
  for (final r in rounds) {
    if (!r.startDate.isBefore(round.startDate)) continue;
    if (prev == null || r.startDate.isAfter(prev.startDate)) prev = r;
  }
  return prev == null ? null : '${awardsMonth(prev)} 당첨자는 ${awardsMonth(round)} 추첨에서 제외돼요';
}

/// `1/1 ~ 1/31` 꼴.
String awardsPeriod(AwardsRound r) =>
    '${r.startDate.month}/${r.startDate.day} ~ ${r.endDate.month}/${r.endDate.day}';
