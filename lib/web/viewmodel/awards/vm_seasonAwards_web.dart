import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/data/season_awards_repository_web.dart';
import 'package:get/get.dart';

/// 시즌 어워즈 상단 탭.
enum AwardsTab { solo, crew, list, guide }

extension AwardsTabX on AwardsTab {
  String get label {
    switch (this) {
      case AwardsTab.solo:
        return '개인전';
      case AwardsTab.crew:
        return '크루전';
      case AwardsTab.list:
        return '응모자 명단';
      case AwardsTab.guide:
        return '안내';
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
  final RxBool _isLoading = false.obs;
  final RxBool _hasError = false.obs;
  final RxString _roundId = ''.obs;
  final Rx<AwardsTab> _tab = AwardsTab.solo.obs;
  final RxInt _resortIndex = 0.obs;
  final Rx<AwardsListTab> _listTab = AwardsListTab.solo.obs;
  final RxString _query = ''.obs;

  SeasonAwardsHome? get home => _home.value;
  AwardsRoundDetail? get detail => _detail.value;
  bool get isLoading => _isLoading.value;
  bool get hasError => _hasError.value;
  String get roundId => _roundId.value;
  AwardsTab get tab => _tab.value;
  int get resortIndex => _resortIndex.value;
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
    _isLoading.value = true;
    _hasError.value = false;
    try {
      final h = await _repo.fetchHome();
      _home.value = h;
      if (_roundId.value.isEmpty ||
          !h.rounds.any((r) => r.id == _roundId.value)) {
        _roundId.value = h.currentRoundId;
      }
      _detail.value = await _repo.fetchRound(_roundId.value);
    } catch (_) {
      _hasError.value = true;
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> selectRound(String id) async {
    if (id == _roundId.value) return;
    _roundId.value = id;
    _isLoading.value = true;
    try {
      _detail.value = await _repo.fetchRound(id);
      _hasError.value = false;
    } catch (_) {
      _hasError.value = true;
    } finally {
      _isLoading.value = false;
    }
  }

  void selectTab(AwardsTab t) {
    _tab.value = t;
    _query.value = '';
  }

  void selectResort(int i) => _resortIndex.value = i;

  void selectListTab(AwardsListTab t) {
    _listTab.value = t;
    _query.value = '';
  }

  void setQuery(String q) => _query.value = q;

  /// 슬로프 도감으로 응모. 성공이면 true. 실패 메시지는 예외 문구 그대로 던진다
  /// (화면이 토스트로 보여준다).
  Future<void> applySlope(String slopeId, AwardsApplyInfo info) async {
    _detail.value = await _repo.applySlope(
      roundId: _roundId.value,
      slopeId: slopeId,
      info: info,
    );
  }

  Future<void> applyCrew(AwardsApplyInfo info) async {
    _detail.value = await _repo.applyCrew(roundId: _roundId.value, info: info);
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

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// `1/31(일)` 꼴.
String awardsShortDate(DateTime d) => '${d.month}/${d.day}(${_weekdays[d.weekday - 1]})';

/// `1/1 ~ 1/31` 꼴.
String awardsPeriod(AwardsRound r) =>
    '${r.startDate.month}/${r.startDate.day} ~ ${r.endDate.month}/${r.endDate.day}';
