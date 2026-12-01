import 'package:com.snowlive/core/api/ApiResponse.dart';
import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_detail_view.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';

/// 웹 데이터랩 페이지 — 시즌권 혜택으로 내 라이딩 상세 데이터를 제공한다.
/// 유료 이용 중이면 라이딩 세션 리스트(최신순)를 바로 보여주고, 미결제면
/// 혜택 소개 + 구매를 노출한다. 기존 웹 디자인 시스템(SDSColor/SDSTextStyle) 그대로.
class SeasonPassHomeViewWeb extends StatefulWidget {
  const SeasonPassHomeViewWeb({super.key});

  @override
  State<SeasonPassHomeViewWeb> createState() => _SeasonPassHomeViewWebState();
}

class _SeasonPassHomeViewWebState extends State<SeasonPassHomeViewWeb> {
  final RideDetailAPI _rideApi = RideDetailAPI();

  bool _loadingTracks = true;
  List<Map<String, dynamic>> _tracks = [];
  Worker? _paidWorker;
  Worker? _authWorker;

  // 데이터 요약 기간(기본: 로드된 라이딩의 최소~최대 날짜).
  DateTime? _sumStart;
  DateTime? _sumEnd;

  // 스키장·슬로프 필터 + 선택 누적궤적. (데이터랩은 백엔드에서 활성 기록만 내려받음)
  int? _resortFilter; // null = 전체 스키장
  int? _slopeFilter; // null = 전체 슬로프
  final Set<int> _selected = {}; // riding_track_id(=ranking_id)
  List<RideTrackLine> _cumLines = [];
  bool _cumLoading = false;
  int _cumReq = 0;

  // ───────────────────────── 필터/선택 ─────────────────────────
  List<Map<String, dynamic>> get _filteredTracks => _tracks.where((r) {
        if (_resortFilter != null &&
            (r['resort_id'] as num?)?.toInt() != _resortFilter) return false;
        if (_slopeFilter != null &&
            (r['slope_id'] as num?)?.toInt() != _slopeFilter) return false;
        return true;
      }).toList();

  void _pruneSelection() {
    final ids = _filteredTracks
        .where((r) => r['has_track'] == true && r['viewable'] == true)
        .map((r) => (r['riding_track_id'] as num).toInt())
        .toSet();
    _selected.removeWhere((id) => !ids.contains(id));
  }

  /// 행 탭 — 그 행 하나로 선택을 '대체'(단일 선택).
  void _selectOnly(int id) {
    setState(() => _selected
      ..clear()
      ..add(id));
    _reloadCum();
  }

  /// 체크박스 탭 — 누적 선택(추가/해제).
  void _toggleSelect(int id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
    _reloadCum();
  }

  void _selectAll() {
    final ids = _filteredTracks
        .where((r) => r['has_track'] == true && r['viewable'] == true)
        .map((r) => (r['riding_track_id'] as num).toInt());
    setState(() => _selected
      ..clear()
      ..addAll(ids));
    _reloadCum();
  }

  void _clearSelect() {
    setState(() => _selected.clear());
    _reloadCum();
  }

  Future<void> _reloadCum() async {
    final req = ++_cumReq;
    if (_selected.isEmpty) {
      setState(() => _cumLines = []);
      return;
    }
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) return;
    setState(() => _cumLoading = true);
    final res =
        await _rideApi.fetchRideTracks(userId: userId, ids: _selected.toList());
    if (!mounted || req != _cumReq) return;
    final lines = <RideTrackLine>[];
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      for (final e in (res.data['tracks'] as List)) {
        lines.add(RideTrackLine.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    setState(() {
      _cumLines = lines;
      _cumLoading = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadTracks();
    // 뷰모델은 fenix로 살아있어 onInit이 재진입마다 돌지 않는다 → 진입할 때마다
    // 구독상태를 다시 불러와, 어드민의 정지/해제가 즉시 반영되게 한다.
    final vm = Get.find<SeasonPassViewModelWeb>();
    vm.refreshAll();
    // 결제가 확정되면(미결제→이용중) 라이딩 리스트를 다시 불러온다.
    _paidWorker = ever<bool>(vm.isPaid, (_) => _loadTracks());
    // ⚠️ 새로고침 직후엔 자동로그인(Firebase 세션 복원→서버 로그인)이 비동기라
    // 이 시점엔 user_id가 아직 없다 → 구독상태 조회가 '미결제'로 떨어져 결제화면이
    // 뜬다. 인증이 확정되는 순간 구독상태·라이딩을 다시 불러온다.
    if (Get.isRegistered<AuthCheckViewModelWeb>()) {
      _authWorker = ever(Get.find<AuthCheckViewModelWeb>().statusRx, (_) {
        vm.refreshAll();
        _loadTracks();
      });
    }
  }

  @override
  void dispose() {
    _paidWorker?.dispose();
    _authWorker?.dispose();
    super.dispose();
  }

  Future<void> _loadTracks() async {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) {
      if (mounted) setState(() => _loadingTracks = false);
      return;
    }
    final res = await _rideApi.fetchRideList(userId: userId);
    if (!mounted) return;
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      _tracks = (res.data['tracks'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      // 실제 라이딩 시각(pass_time) 기준 최신순. created_at은 DB 적재 시각이라
      // 더미는 전부 같은 값이 될 수 있어 날짜 구분이 안 된다.
      _tracks.sort((a, b) => _whenStr(b).compareTo(_whenStr(a)));
      // 데이터 요약 기본 기간: 로드된 라이딩의 최소~최대 날짜.
      final dates = _tracks
          .map((t) => DateTime.tryParse(_datePart(_when(t))))
          .whereType<DateTime>()
          .toList();
      if (dates.isNotEmpty) {
        dates.sort();
        _sumStart ??= dates.first;
        _sumEnd ??= dates.last;
      }
    }
    setState(() => _loadingTracks = false);
  }

  @override
  Widget build(BuildContext context) {
    final vm = Get.find<SeasonPassViewModelWeb>();
    return Container(
      color: SDSColor.snowliveWhite,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            // 라이딩 그리드(9열)가 가로스크롤 없이 들어가도록 넉넉히 넓힌다.
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('데이터랩',
                    style: SDSTextStyle.extraBold
                        .copyWith(fontSize: 24, color: SDSColor.gray900)),
                const SizedBox(height: 4),
                Text('시즌권 혜택으로 내 라이딩 상세 데이터를 확인하세요.',
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 14, color: SDSColor.gray600)),
                const SizedBox(height: SDSSpacing.lg),
                Obx(() {
                  // 구독 판별 중(자동로그인 복원 중·상태조회 중·아직 1회도 확정 안 됨)에는
                  // 결제화면이 번쩍 떴다 사라지지 않게 스라 풀스크린 인디케이터를 띄운다.
                  final authStatus = Get.isRegistered<AuthCheckViewModelWeb>()
                      ? Get.find<AuthCheckViewModelWeb>().statusRx.value
                      : WebAuthStatus.authenticated;
                  final determining = authStatus == WebAuthStatus.checking ||
                      vm.isLoading.value ||
                      (authStatus == WebAuthStatus.authenticated &&
                          !vm.statusResolved.value);
                  if (determining) {
                    return _fullScreenLoading();
                  }
                  final children = <Widget>[];
                  if (vm.isPaid.value) {
                    children
                      ..add(_statusCard(vm))
                      ..add(const SizedBox(height: SDSSpacing.md))
                      ..add(_dataSummaryCard())
                      ..add(const SizedBox(height: SDSSpacing.md))
                      ..add(_ridingListCard());
                  } else {
                    children
                      ..add(_benefitsCard())
                      ..add(const SizedBox(height: SDSSpacing.md))
                      ..add(_purchaseCard(context, vm));
                  }
                  children
                    ..add(const SizedBox(height: SDSSpacing.md))
                    ..add(_historyCard(context, vm))
                    ..add(const SizedBox(height: SDSSpacing.md))
                    ..add(_messageBox(vm));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 구독 판별 중 표시하는 스라 풀스크린 인디케이터(CustomFullScreenDialog와 동일 로티).
  Widget _fullScreenLoading() => Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 120),
        child: Container(
          width: 90,
          height: 90,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: SDSColor.snowliveBlack.withOpacity(0.8),
          ),
          child: Lottie.asset('assets/json/loadings_wht_final.json'),
        ),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: SDSColor.snowliveWhite,
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );

  Widget _sectionTitle(String t) => Text(t,
      style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900));

  // ───────────────────────── 혜택/구매 (미결제) ─────────────────────────

  Widget _benefitsCard() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('시즌권 혜택 — 라이딩 상세 데이터'),
            const SizedBox(height: SDSSpacing.md),
            _benefitRow('라이딩 세션별 상세 기록',
                '세션마다 라이딩 시간 · 경사 · 거리 · 속도 · 점수를 한눈에'),
            const SizedBox(height: SDSSpacing.sm),
            _benefitRow('라이딩 궤적 · 애니메이션',
                '내 라이딩 경로를 궤적 이미지로 보고 재생 애니메이션으로 다시보기'),
          ],
        ),
      );

  Widget _benefitRow(String title, String desc) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 14, color: SDSColor.gray900)),
          const SizedBox(height: 2),
          Text(desc,
              style: SDSTextStyle.regular
                  .copyWith(fontSize: 13, color: SDSColor.gray600)),
        ],
      );

  Widget _purchaseCard(BuildContext context, SeasonPassViewModelWeb vm) {
    return Obx(() {
      final priceText = '${_comma(vm.price.value)}원';
      final until = vm.validUntil.value ?? '시즌 종료일';
      return _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('구매'),
            const SizedBox(height: SDSSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(priceText,
                    style: SDSTextStyle.extraBold
                        .copyWith(fontSize: 22, color: SDSColor.snowliveBlue)),
                const SizedBox(width: 8),
                Text('/ $until 까지',
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 13, color: SDSColor.gray500)),
              ],
            ),
            const SizedBox(height: SDSSpacing.md),
            _consentRow(
              value: vm.agreeTerms,
              text:
                  '본 시즌권은 $until까지 이용 가능하며, 결제 시점과 무관하게 종료일은 동일합니다.',
            ),
            const SizedBox(height: SDSSpacing.sm),
            _consentRow(
              value: vm.agreeRefund,
              text: '유료 기능 이용을 시작한 이후에는 환불이 제한됨에 동의합니다.',
            ),
            const SizedBox(height: SDSSpacing.md),
            SizedBox(
              height: 48,
              child: Obx(() => ElevatedButton(
                    onPressed: vm.canPurchase ? () => vm.purchase() : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SDSColor.snowliveBlue,
                      disabledBackgroundColor: SDSColor.gray200,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: vm.isSubmitting.value
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text('구매하기',
                            style: SDSTextStyle.bold.copyWith(
                                fontSize: 15, color: SDSColor.snowliveWhite)),
                  )),
            ),
          ],
        ),
      );
    });
  }

  Widget _consentRow({required RxBool value, required String text}) {
    return Obx(() => InkWell(
          onTap: () => value.value = !value.value,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: value.value,
                  onChanged: (v) => value.value = v ?? false,
                  activeColor: SDSColor.snowliveBlue,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text,
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 13, color: SDSColor.gray700)),
              ),
            ],
          ),
        ));
  }

  // ───────────────────────── 이용 중 / 라이딩 리스트 ─────────────────────────

  Widget _statusCard(SeasonPassViewModelWeb vm) {
    final until = vm.validUntil.value;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('이용 중'),
          const SizedBox(height: SDSSpacing.sm),
          Text(
            '${vm.seasonName.value ?? '시즌권'} 이용 중입니다.'
            '${until != null ? '  ($until 까지)' : ''}',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 14, color: SDSColor.gray700),
          ),
        ],
      ),
    );
  }

  // 그리드 열(속도 지표는 최고속도·평균속도 둘 다 표시):
  // 선택 | 스키장 | 슬로프 | 거리(m) | 최고속도 | 평균속도 | 경사도 | 진행률 | 거리점수 | 경사점수 | 속도점수 | 총점 | 시각.
  static const List<String> _colHeads = [
    '선택', '스키장', '슬로프', '거리(m)', '최고속도', '평균속도', '경사도', '진행률',
    '거리점수', '경사점수', '속도점수', '총점', '시각',
  ];
  // 각 열의 가변폭 비율(Expanded flex). 카드 너비를 꽉 채워 가로스크롤이 없다.
  static const List<int> _colFlex = [
    34, 80, 80, 60, 60, 60, 56, 56, 64, 64, 64, 54, 92,
  ];
  // 선택(0)은 가운데. 숫자 열(거리~총점, index 3~11)은 오른쪽 정렬. 시각(12)은 왼쪽.
  static const int _selCol = 0;
  static const int _firstNumericCol = 3;
  static const int _lastNumericCol = 11;

  /// 날짜 그룹 교차 음영 — 스노우라이브 블루를 옅게(0.06의 1.3배인 0.078).
  static final Color _kRowShade =
      SDSColor.snowliveBlue.withValues(alpha: 0.078);

  // ───────────────────────── 데이터 요약 ─────────────────────────

  /// 선택 기간 [_sumStart, _sumEnd] 안의 라이딩 집계.
  Map<String, dynamic> _computeSummary() {
    int count = 0, spdN = 0;
    double dur = 0, dist = 0, spdSum = 0, maxSpd = 0, scoreSum = 0;
    for (final t in _filteredTracks) {
      final day = DateTime.tryParse(_datePart(_when(t)));
      if (day == null) continue;
      if (_sumStart != null && day.isBefore(_sumStart!)) continue;
      if (_sumEnd != null && day.isAfter(_sumEnd!)) continue;
      count++;
      dur += (t['duration_s'] as num?)?.toDouble() ?? 0;
      dist += (t['distance'] as num?)?.toDouble() ?? 0;
      final av = (t['avg_speed'] as num?)?.toDouble() ?? 0;
      if (av > 0) {
        spdSum += av;
        spdN++;
      }
      final mx = (t['max_speed'] as num?)?.toDouble() ?? 0;
      if (mx > maxSpd) maxSpd = mx;
      scoreSum += (t['score'] as num?)?.toDouble() ?? 0;
    }
    return {
      'count': count,
      'dur': dur,
      'dist': dist,
      'avg': spdN > 0 ? spdSum / spdN : 0.0,
      'max': maxSpd,
      'score': scoreSum,
    };
  }

  /// 거리: 1000m 미만은 m, 이상은 km(소수 2자리).
  String _fmtDistance(double m) =>
      m < 1000 ? '${m.round()}m' : '${(m / 1000).toStringAsFixed(2)}km';

  /// 초 → "N시간 M분" / "M분 S초" / "S초".
  String _fmtDurSec(double sec) {
    final s = sec.round();
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
    if (h > 0) return '$h시간 $m분';
    if (m > 0) return '$m분 $ss초';
    return '$ss초';
  }

  String _ymdDot(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool isStart) async {
    final init = (isStart ? _sumStart : _sumEnd) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      final day = DateTime(picked.year, picked.month, picked.day);
      if (isStart) {
        _sumStart = day;
        if (_sumEnd != null && _sumEnd!.isBefore(day)) _sumEnd = day;
      } else {
        _sumEnd = day;
        if (_sumStart != null && _sumStart!.isAfter(day)) _sumStart = day;
      }
    });
  }

  Widget _dateField(String label, DateTime? value, bool isStart) => InkWell(
        onTap: () => _pickDate(isStart),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: SDSColor.gray200),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today,
                  size: 15, color: SDSColor.gray500),
              const SizedBox(width: 8),
              Text(
                value != null ? _ymdDot(value) : label,
                style: SDSTextStyle.regular.copyWith(
                    fontSize: 13,
                    color: value != null ? SDSColor.gray900 : SDSColor.gray500),
              ),
            ],
          ),
        ),
      );

  Widget _summaryTile(String label, String value) => Container(
        width: 150,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: SDSColor.gray50,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 12, color: SDSColor.gray500)),
            const SizedBox(height: 4),
            Text(value,
                style: SDSTextStyle.extraBold
                    .copyWith(fontSize: 18, color: SDSColor.snowliveBlue)),
          ],
        ),
      );

  Widget _dataSummaryCard() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('데이터 요약'),
            const SizedBox(height: 4),
            Text('기간을 선택하면 그 기간의 라이딩을 합산해 보여줍니다.',
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 12, color: SDSColor.gray500)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _dateField('시작날짜', _sumStart, true)),
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('~',
                        style:
                            TextStyle(fontSize: 14, color: SDSColor.gray500))),
                Expanded(child: _dateField('종료날짜', _sumEnd, false)),
              ],
            ),
            const SizedBox(height: 14),
            Builder(builder: (_) {
              final s = _computeSummary();
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _summaryTile('슬로프 횟수', '${s['count']}회'),
                  _summaryTile('라이딩 시간', _fmtDurSec(s['dur'] as double)),
                  _summaryTile('라이딩 거리', _fmtDistance(s['dist'] as double)),
                  _summaryTile(
                      '최고속도', '${(s['max'] as double).toStringAsFixed(1)}km/h'),
                  _summaryTile(
                      '평균속도', '${(s['avg'] as double).toStringAsFixed(1)}km/h'),
                  _summaryTile(
                      '합산점수', (s['score'] as double).toStringAsFixed(1)),
                ],
              );
            }),
          ],
        ),
      );

  Widget _ridingListCard() {
    final rows = _filteredTracks;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('내 라이딩'),
          const SizedBox(height: SDSSpacing.sm),
          if (_loadingTracks)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            _cumPanel(),
            const SizedBox(height: 10),
            _toolbar(),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                    _tracks.isEmpty
                        ? '아직 기록된 라이딩이 없어요. 폴리곤 라이딩 후 확인해주세요.'
                        : '조건에 맞는 라이딩이 없어요.',
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 14, color: SDSColor.gray500)),
              )
            else
              _rideTable(rows),
            const SizedBox(height: 8),
            Text('행을 누르면 그 궤적만 표시돼요. 체크박스를 켜면 누적으로 겹쳐 봅니다. '
                '(행을 길게 누르면 상세 재생 · 지도는 Ctrl+휠로 확대·축소)',
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 12, color: SDSColor.gray500)),
          ],
        ],
      ),
    );
  }

  /// 선택한 라이딩의 궤적(누적) 패널.
  Widget _cumPanel() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KakaoMultiTrackMapView(lines: _cumLines, height: 300),
          const SizedBox(height: 6),
          Text(
            _cumLoading
                ? '궤적 불러오는 중…'
                : (_selected.isEmpty
                    ? '행을 선택하면 궤적이 표시돼요.'
                    : '선택 ${_selected.length}개 · 누적 궤적'),
            style:
                SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.gray500),
          ),
        ],
      );

  /// 필터(스키장·슬로프) + 전체보기/전체해제.
  Widget _toolbar() {
    // 스키장 목록.
    final resortItems = <DropdownMenuItem<int?>>[
      const DropdownMenuItem(value: null, child: Text('전체 스키장')),
    ];
    final rseen = <int, String>{};
    for (final r in _tracks) {
      final rid = (r['resort_id'] as num?)?.toInt();
      if (rid != null && !rseen.containsKey(rid)) {
        rseen[rid] = r['resort_name']?.toString() ?? '스키장 $rid';
      }
    }
    for (final e in (rseen.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value)))) {
      resortItems.add(DropdownMenuItem(value: e.key, child: Text(e.value)));
    }
    // 슬로프 목록(선택된 스키장으로 한정).
    final slopeItems = <DropdownMenuItem<int?>>[
      const DropdownMenuItem(value: null, child: Text('전체 슬로프')),
    ];
    final seen = <int, String>{};
    for (final r in _tracks) {
      if (_resortFilter != null &&
          (r['resort_id'] as num?)?.toInt() != _resortFilter) continue;
      final sid = (r['slope_id'] as num?)?.toInt();
      if (sid != null && !seen.containsKey(sid)) {
        seen[sid] = r['slope']?.toString() ?? '슬로프 $sid';
      }
    }
    for (final e in (seen.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value)))) {
      slopeItems.add(DropdownMenuItem(value: e.key, child: Text(e.value)));
    }
    // 현재 슬로프 선택이 스키장 필터 밖이면 무효화.
    final slopeValue = seen.containsKey(_slopeFilter) ? _slopeFilter : null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _dropBox(DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
            value: _resortFilter,
            isDense: true,
            style: SDSTextStyle.regular
                .copyWith(fontSize: 13, color: SDSColor.gray900),
            items: resortItems,
            onChanged: (v) {
              setState(() {
                _resortFilter = v;
                _slopeFilter = null; // 스키장 바뀌면 슬로프 초기화
                _pruneSelection();
              });
              _reloadCum();
            },
          ),
        )),
        _dropBox(DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
            value: slopeValue,
            isDense: true,
            style: SDSTextStyle.regular
                .copyWith(fontSize: 13, color: SDSColor.gray900),
            items: slopeItems,
            onChanged: (v) {
              setState(() {
                _slopeFilter = v;
                _pruneSelection();
              });
              _reloadCum();
            },
          ),
        )),
        _toolBtn('전체보기', _selectAll, filled: true),
        _toolBtn('전체 해제', _clearSelect),
      ],
    );
  }

  Widget _dropBox(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );

  Widget _toolBtn(String label, VoidCallback onTap, {bool filled = false}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: filled ? SDSColor.snowliveBlue : SDSColor.snowliveWhite,
            border: Border.all(
                color: filled ? SDSColor.snowliveBlue : SDSColor.gray200),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label,
              style: SDSTextStyle.bold.copyWith(
                  fontSize: 13,
                  color: filled ? SDSColor.snowliveWhite : SDSColor.gray700)),
        ),
      );

  /// 9열 그리드 표. 가변폭 열이라 카드 너비를 꽉 채우고 가로스크롤이 없다.
  /// 같은 날짜 그룹은 같은 배경색이고, 날짜가 바뀔 때마다 흰색↔옅은 회색으로
  /// 번갈아 칠해 날짜 구분을 돕는다(날짜 기준=실제 라이딩 시각 pass_time).
  Widget _rideTable(List<Map<String, dynamic>> rows) {
    // 날짜 그룹별 음영 플래그.
    final shaded = <bool>[];
    String? prevDate;
    bool shade = false; // 첫 그룹은 흰색
    for (final t in rows) {
      final d = _datePart(_when(t));
      if (prevDate != null && d != prevDate) shade = !shade;
      shaded.add(shade);
      prevDate = d;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tableHeader(),
        for (var i = 0; i < rows.length; i++)
          _tableRow(
            rows[i],
            shaded[i],
            isGroupStart: i == 0 ||
                _datePart(_when(rows[i])) != _datePart(_when(rows[i - 1])),
            isGroupEnd: i == rows.length - 1 ||
                _datePart(_when(rows[i])) != _datePart(_when(rows[i + 1])),
          ),
      ],
    );
  }

  Widget _tableHeader() => Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: SDSColor.gray200)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < _colHeads.length; i++)
              _cell(_colHeads[i], _colFlex[i],
                  header: true,
                  right: i >= _firstNumericCol && i <= _lastNumericCol,
                  center: i == _selCol),
          ],
        ),
      );

  Widget _tableRow(Map<String, dynamic> t, bool shaded,
      {bool isGroupStart = false, bool isGroupEnd = false}) {
    final viewable = t['viewable'] == true;
    final selectable = viewable && t['has_track'] == true;
    final id = (t['riding_track_id'] as num).toInt();
    final selected = _selected.contains(id);
    final when = _when(t);
    final cov = t['coverage'];

    // 배경: 선택>날짜그룹 음영.
    final bg = selected
        ? SDSColor.snowliveBlue.withValues(alpha: 0.14)
        : (shaded ? _kRowShade : SDSColor.snowliveWhite);

    const line = BorderSide(color: SDSColor.snowliveBlue, width: 1.2);
    return InkWell(
      onTap: selectable ? () => _selectOnly(id) : null,
      onLongPress: viewable ? () => _openRideDialog(id) : null,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            top: isGroupStart ? line : BorderSide.none,
            bottom: isGroupEnd ? line : BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            _selCellW(_colFlex[_selCol], selectable, selected, id),
            _cell('${t['resort_name'] ?? '-'}', _colFlex[1]),
            _cell('${t['slope'] ?? '-'}', _colFlex[2]),
            _cell('${t['distance'] ?? 0}', _colFlex[3], right: true),
            _cell('${t['max_speed'] ?? 0}', _colFlex[4], right: true),
            _cell('${t['avg_speed'] ?? 0}', _colFlex[5], right: true),
            _cell('${t['gradient'] ?? 0}%', _colFlex[6], right: true),
            _cell(cov == null ? '-' : '$cov%', _colFlex[7], right: true),
            _cell(_numStr(t['score_dist']), _colFlex[8], right: true),
            _cell(_numStr(t['score_grad']), _colFlex[9], right: true),
            _cell(_numStr(t['score_speed']), _colFlex[10], right: true),
            _cell('${t['score'] ?? 0}', _colFlex[11],
                right: true, color: SDSColor.gray900),
            _cell(_passLabel(when), _colFlex[12]),
          ],
        ),
      ),
    );
  }

  /// 선택 체크 셀 — 이 셀을 탭하면 '누적' 선택(행 탭은 단일 대체). 체크박스만 독립 탭.
  Widget _selCellW(int flex, bool selectable, bool selected, int id) => Expanded(
        flex: flex,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: selectable ? () => _toggleSelect(id) : null,
          child: Center(
            child: Icon(
              selected
                  ? Icons.check_box
                  : (selectable
                      ? Icons.check_box_outline_blank
                      : Icons.remove),
              size: 18,
              color: selected
                  ? SDSColor.snowliveBlue
                  : (selectable ? SDSColor.gray400 : SDSColor.gray200),
            ),
          ),
        ),
      );

  /// 라이딩 궤적을 **다이얼로그**로 띄운다(페이지 이동 없음). 상세 화면과 같은
  /// API(fetchRideDetail)·공통 위젯(RideDetailView)을 그대로 재사용한다.
  void _openRideDialog(int trackId) {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    final maxH = (Get.context != null)
        ? MediaQuery.of(Get.context!).size.height * 0.85
        : 640.0;

    Get.dialog(
      Dialog(
        backgroundColor: SDSColor.snowliveWhite,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: maxH),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('라이딩 궤적',
                          style: SDSTextStyle.extraBold
                              .copyWith(fontSize: 18, color: SDSColor.gray900)),
                    ),
                    InkWell(
                      onTap: Get.back,
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.close, size: 22, color: SDSColor.gray500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: userId == null
                        ? _dialogNotice('로그인이 필요해요.')
                        : FutureBuilder<ApiResponse>(
                            future: _rideApi.fetchRideDetail(
                                userId: userId, trackId: trackId),
                            builder: (ctx, snap) {
                              if (snap.connectionState != ConnectionState.done) {
                                return const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              }
                              final res = snap.data;
                              if (res != null &&
                                  res.success &&
                                  res.data is Map) {
                                final detail = RideDetail.fromJson(
                                    Map<String, dynamic>.from(res.data));
                                return RideDetailView(detail: detail);
                              }
                              return _dialogNotice(
                                  '라이딩 궤적 상세는 시즌권 이용 중일 때 볼 수 있어요.');
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogNotice(String msg) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 4),
        child: Text(msg,
            style: SDSTextStyle.regular
                .copyWith(fontSize: 14, color: SDSColor.gray600)),
      );

  Widget _cell(String text, int flex,
      {bool header = false, bool right = false, bool center = false, Color? color}) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: center
              ? TextAlign.center
              : (right ? TextAlign.right : TextAlign.left),
          style: (header ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
            fontSize: 12,
            color: color ?? (header ? SDSColor.gray700 : SDSColor.gray800),
          ),
        ),
      ),
    );
  }

  /// 표시·그룹핑 기준 시각 — 실제 라이딩 시각(pass_time) 우선, 없으면 created_at.
  String _when(Map<String, dynamic> t) =>
      (t['pass_time'] ?? t['created_at'] ?? '').toString();

  /// 정렬 키(최신순). _when과 같은 기준.
  String _whenStr(Map<String, dynamic> t) => _when(t);

  /// "2026-10-19T12:34:.." / "2026-10-19 12:34"에서 날짜(yyyy-MM-dd).
  String _datePart(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  /// 시각 라벨(어드민과 동일: MM-DD HH:MM).
  String _passLabel(String when) {
    final s = when.replaceAll('T', ' ');
    final mmdd = s.length >= 10 ? s.substring(5, 10) : s;
    final hm = s.length >= 16 ? s.substring(11, 16) : '';
    return hm.isEmpty ? mmdd : '$mmdd $hm';
  }

  /// 숫자 표시(없으면 '-').
  String _numStr(dynamic v) => v == null ? '-' : '$v';

  /// 천단위 콤마(예: 7700 → 7,700).
  String _comma(num v) => v
      .toInt()
      .toString()
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  /// "0:03:21" / "0:03:21.123" → "3분 21초" 형태로 짧게.

  // ───────────────────────── 구매내역 ─────────────────────────

  Widget _historyCard(BuildContext context, SeasonPassViewModelWeb vm) => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('구매내역'),
            const SizedBox(height: SDSSpacing.sm),
            Obx(() {
              if (vm.history.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text('구매내역이 없습니다.',
                      style: SDSTextStyle.regular
                          .copyWith(fontSize: 13, color: SDSColor.gray500)),
                );
              }
              return Column(
                children:
                    vm.history.map((h) => _historyRow(context, vm, h)).toList(),
              );
            }),
          ],
        ),
      );

  Widget _historyRow(
      BuildContext context, SeasonPassViewModelWeb vm, Map<String, dynamic> h) {
    final status = h['status']?.toString();
    final refundable = h['refund_status'] == null && h['refundable'] == true;
    final refundReq = h['refund_request']?.toString();
    String statusText;
    Color statusColor;
    if (status == 'REFUNDED') {
      statusText = '환불 완료';
      statusColor = SDSColor.gray500;
    } else if (refundReq == 'REQUESTED') {
      statusText = '환불 신청 접수';
      statusColor = SDSColor.snowliveBlue;
    } else {
      statusText = '결제 완료';
      statusColor = SDSColor.gray700;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${h['season'] ?? ''} 시즌권  ${_comma((h['amount'] is int) ? h['amount'] : int.tryParse('${h['amount']}') ?? 0)}원',
                    style: SDSTextStyle.bold
                        .copyWith(fontSize: 14, color: SDSColor.gray900)),
                const SizedBox(height: 2),
                Text(statusText,
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 12, color: statusColor)),
              ],
            ),
          ),
          if (refundable && refundReq == null)
            TextButton(
              onPressed: () =>
                  _confirmRefund(context, vm, h['order_id']?.toString() ?? ''),
              child: Text('환불 신청',
                  style: SDSTextStyle.bold
                      .copyWith(fontSize: 13, color: SDSColor.red)),
            ),
        ],
      ),
    );
  }

  void _confirmRefund(
      BuildContext context, SeasonPassViewModelWeb vm, String orderId) {
    Get.dialog(AlertDialog(
      backgroundColor: SDSColor.snowliveWhite,
      title: Text('환불 신청',
          style:
              SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900)),
      content: Text(
        '환불을 신청하시겠어요? 신청 접수 후 영업일 기준 3일 이내에 안내드립니다.',
        style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray700),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(),
          child: Text('취소',
              style: SDSTextStyle.regular.copyWith(color: SDSColor.gray500)),
        ),
        TextButton(
          onPressed: () async {
            Get.back();
            await vm.requestRefund(orderId);
          },
          child: Text('신청',
              style: SDSTextStyle.bold.copyWith(color: SDSColor.red)),
        ),
      ],
    ));
  }

  Widget _messageBox(SeasonPassViewModelWeb vm) => Obx(() {
        final m = vm.message.value;
        if (m == null || m.isEmpty) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SDSColor.blue50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(m,
              style: SDSTextStyle.regular
                  .copyWith(fontSize: 13, color: SDSColor.gray700)),
        );
      });
}
