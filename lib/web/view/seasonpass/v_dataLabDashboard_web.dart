import 'dart:math' as math;

import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_charts_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_paymentInfo_popup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routePopup_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/widget/w_web_sticky_sidebar_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_datePopup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_multiRoutePopup_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/viewmodel/auth/vm_authcheck_web.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 데이터랩 대시보드(유료 이용 중) — 피그마 194:24273 / 194:25479.
///
/// 상단 타이틀 + 필터칩(기간·스키장·슬로프), 통계 카드 5개, 내 라이딩 표,
/// 우측 하단 플로팅 배지(누르면 시즌권 상태 팝업).
///
/// 데이터·집계·필터 로직은 기존 라이트 화면에서 그대로 가져왔다 — 바뀐 건
/// 껍데기뿐이다. 차트 5종은 분포·백분위 데이터가 생길 때까지 자리만 비워둔다.
/// 모바일 대시보드 카드 — 목업(197:71658) 실측. 좌우 16을 뺀 343 폭에
/// 횟수·시간·거리 174, 속도 206, 점수 225, 카드 사이 12.
const double _kMobileCardH = 174;
const double _kMobileSpeedCardH = 206;
const double _kMobileScoreCardH = 225;
const double _kMobileCardGap = 12;

/// 모바일 상단 — 타이틀 y75(헤더 55 + 20) · 탭 y117 · 카드 y174.
const double _kMobileTitleTop = 20;
const double _kMobileTitleGap = 18;
const double _kMobileTabH = 43;
const double _kMobileTabGap = 14;
const double _kMobileTabTop = _kMobileTitleTop + 24 + _kMobileTitleGap;

class DataLabDashboardView extends StatefulWidget {
  const DataLabDashboardView({super.key});

  @override
  State<DataLabDashboardView> createState() => _DataLabDashboardViewState();
}

class _DataLabDashboardViewState extends State<DataLabDashboardView> {
  final RideDetailAPI _rideApi = RideDetailAPI();
  late final SeasonPassViewModelWeb _vm = Get.find<SeasonPassViewModelWeb>();

  bool _loadingTracks = true;
  List<Map<String, dynamic>> _tracks = [];

  /// 슬로프 열 폭 — 실제 슬로프명 중 가장 긴 것에 맞춘다(이름이 짧아 고정 비율로
  /// 두면 혼자 과하게 넓어진다). 목록을 받은 뒤 한 번만 잰다.
  double _slopeColW = 120;

  /// '경로 보기' 버튼 폭 — 헤더 '경로'를 버튼 한가운데에 맞추는 데 쓴다.
  double _routeBtnW = 77;
  Worker? _authWorker;
  Worker? _messageWorker;

  // 집계 기간(기본: 로드된 라이딩의 최소~최대 날짜).
  DateTime? _sumStart;
  DateTime? _sumEnd;

  // 스키장·슬로프 필터. null = 전체.
  int? _resortFilter;
  int? _slopeFilter;

  /// 모바일 탭 — 0 대시보드 / 1 전체 라이딩 기록(목업 197:71658).
  int _mobileTab = 0;

  /// 모바일 탭 줄을 상단에 고정하려면 페이지 스크롤 위치가 필요하다.
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadTracks();
    _messageWorker = ever<String?>(_vm.message, (m) {
      if (m == null || m.isEmpty || !mounted) return;
      showWebToast(context, m);
      _vm.message.value = null;
    });
    if (Get.isRegistered<AuthCheckViewModelWeb>()) {
      _authWorker = ever(
        Get.find<AuthCheckViewModelWeb>().statusRx,
        (_) => _loadTracks(),
      );
    }
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    _messageWorker?.dispose();
    _scrollCtrl.dispose();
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
      _tracks.sort((a, b) => _when(b).compareTo(_when(a)));
      final dates = _tracks
          .map((t) => DateTime.tryParse(_datePart(_when(t))))
          .whereType<DateTime>()
          .toList();
      if (dates.isNotEmpty) {
        dates.sort();
        _sumStart ??= dates.first;
        _sumEnd ??= dates.last;
      }
      _measureSlopeColumn();
    }
    setState(() => _loadingTracks = false);
  }

  /// 슬로프 열 폭의 기준이 되는 이름 — **전체 슬로프 가운데 가장 긴 것**이다.
  /// 서버가 슬로프 목록을 내려주지 않아 상수로 둔다. 더 긴 이름이 생기면
  /// 여기만 고치면 열 폭이 따라간다.
  static const String _longestSlopeName = '레인보우파라다이스';

  /// 열 폭은 위 기준 이름으로 잡되, 혹시 그보다 긴 이름이 기록에 들어오면
  /// 그쪽에 맞춘다(잘리지 않게).
  void _measureSlopeColumn() {
    final body = SDSTextStyle.regular.copyWith(fontSize: 14);
    var w = _textWidth(_longestSlopeName, body);
    final head = _textWidth('슬로프', SDSTextStyle.bold.copyWith(fontSize: 14));
    if (head > w) w = head;
    for (final t in _tracks) {
      final tw = _textWidth('${t['slope'] ?? ''}', body);
      if (tw > w) w = tw;
    }
    // _cell 좌우 패딩(5+5)과 폰트 로딩 전 측정 오차를 감안한 여유.
    _slopeColW = w + 24;
    // 버튼 폭 = 글자 + 좌우 패딩 12*2.
    _routeBtnW =
        _textWidth(
          '경로 보기',
          SDSTextStyle.bold.copyWith(fontSize: 14, height: 16 / 14),
        ) +
        24;
  }

  double _textWidth(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  // ───────────────────────── 필터·집계 ─────────────────────────

  List<Map<String, dynamic>> get _filteredTracks => _tracks.where((r) {
    if (_resortFilter != null &&
        (r['resort_id'] as num?)?.toInt() != _resortFilter)
      return false;
    if (_slopeFilter != null &&
        (r['slope_id'] as num?)?.toInt() != _slopeFilter)
      return false;
    final day = DateTime.tryParse(_datePart(_when(r)));
    if (day == null) return false;
    if (_sumStart != null && day.isBefore(_sumStart!)) return false;
    if (_sumEnd != null && day.isAfter(_sumEnd!)) return false;
    return true;
  }).toList();

  /// 기간·필터가 적용된 라이딩의 합계. 기존 라이트 화면과 같은 계산이다.
  Map<String, dynamic> get _summary {
    int count = 0, spdN = 0;
    double dur = 0, dist = 0, spdSum = 0, scoreSum = 0, maxSpd = 0;
    for (final t in _filteredTracks) {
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

  /// 선택 기간의 모든 날짜(과거 → 최신). 기록이 없는 날도 자리를 차지한다.
  List<DateTime> get _days {
    var s = _sumStart, e = _sumEnd;
    // 전체 기간 — 축을 비우면 차트가 통째로 사라진다 → 불러온 기록의 처음~마지막 날.
    if (s == null || e == null) {
      final days = <DateTime>[
        for (final t in _filteredTracks)
          if (DateTime.tryParse(_datePart(_when(t))) != null)
            DateTime.parse(_datePart(_when(t))),
      ]..sort();
      if (days.isEmpty) return const [];
      s ??= days.first;
      e ??= days.last;
    }
    final out = <DateTime>[];
    for (var d = s; !d.isAfter(e); d = d.add(const Duration(days: 1))) {
      out.add(d);
    }
    return out;
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// 날짜별 합계(과거 → 최신).
  List<double> _series(double Function(Map<String, dynamic> t) pick) {
    final byDay = <String, double>{};
    for (final t in _filteredTracks) {
      final k = _datePart(_when(t));
      byDay[k] = (byDay[k] ?? 0) + pick(t);
    }
    return [for (final d in _days) byDay[_dayKey(d)] ?? 0];
  }

  /// 누적 시리즈(거리 라인용).
  List<double> _cumulative(List<double> xs) {
    var acc = 0.0;
    return [for (final v in xs) acc += v];
  }

  String get _rangeStartLabel => _days.isEmpty ? '' : _ymdShort(_days.first);
  String get _rangeEndLabel => _days.isEmpty ? '' : _ymdShort(_days.last);

  String _ymdShort(DateTime d) =>
      '${d.year % 100}.${d.month.toString().padLeft(2, '0')}.'
      '${d.day.toString().padLeft(2, '0')}';

  /// 날짜(yyyy-MM-dd)별 묶음. 최신 날짜부터.
  List<MapEntry<String, List<Map<String, dynamic>>>> get _byDate {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final t in _filteredTracks) {
      map.putIfAbsent(_datePart(_when(t)), () => []).add(t);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) MapEntry(k, map[k]!)];
  }

  // ───────────────────────── 빌드 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) => _page(c.maxWidth));
  }

  /// 필터칩 + 배지 묶음은 **카드(블록) 우측 끝**에 정렬한다.
  /// 블록(최대 1200)이 가운데 서므로 블록 바깥 여백은 `(avail - 블록)/2`이고,
  /// 창이 좁아지면 그 값이 페이지 여백(40)으로 수렴한다 → 어느 폭에서든
  /// 배지 오른쪽이 카드 오른쪽과 같은 선에 선다.
  /// 타블렛/모바일 레이아웃 — 웹 공통 브레이크포인트(1024)를 그대로 쓴다.
  bool get _tablet => !context.isDesktop;

  /// 모바일(≤768)은 구조가 다르다 — 통계 카드 1열 + 표가 별도 탭.
  bool get _mobile => context.screenType == WebScreenType.mobile;

  /// 페이지 좌우 여백 — PC 40 / 타블렛 24(목업).
  double get _pagePad =>
      _mobile ? 16 : (_tablet ? 24 : DataLabStyle.pagePadding);

  double _blockSideGap(double avail) {
    final blockW = (avail - DataLabStyle.pagePadding * 2).clamp(
      0.0,
      DataLabStyle.dashboardWidth,
    );
    return (avail - blockW) / 2;
  }

  Widget _page(double avail) {
    return Container(
      // 콘텐츠가 뷰포트보다 짧을 때를 위한 바탕(그라데이션 시작색).
      color: SDSColor.gray900,
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: _scrollCtrl,
            // 그라데이션은 **페이지 전체 높이** 기준이다(목업도 스크롤을 내릴수록
            // 밝아진다) → 뷰포트가 아니라 스크롤 콘텐츠에 입힌다.
            child: Container(
              decoration: const BoxDecoration(
                gradient: DataLabStyle.pageGradient,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: _pagePad),
                child: DataLabStyle.block(
                  width: DataLabStyle.dashboardWidth,
                  child: _mobile ? _mobileBody() : _wideBody(),
                ),
              ),
            ),
          ),
          ..._floatingControls(avail),
        ],
      ),
    );
  }

  /// PC·타블렛 — 한 화면에 통계 2행 + 표.
  Widget _wideBody() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 58),
      _header(),
      const SizedBox(height: 49),
      _statRow1(),
      const SizedBox(height: 15),
      _statRow2(),
      const SizedBox(height: 48),
      _ridingCard(),
      SizedBox(height: _tablet ? 34 : 40),
      _paymentInfoButton(),
      // 페이지 끝 여백 — 버튼이 화면 밑단에 붙어 보이지 않게.
      // 타블렛은 바닥에 필터 바가 떠 있어 더 넉넉히 둔다.
      SizedBox(height: _tablet ? 150 : 100),
    ],
  );

  /// 모바일 — 목업(197:71658) 기준. 타이틀 아래 탭 줄이 상단에 고정되고,
  /// 대시보드 탭은 통계 카드 1열, 기록 탭은 표만 보여준다.
  Widget _mobileBody() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // 목업: 타이틀 y75(헤더 55 + 20) → 탭 y117 → 카드 y174.
      const SizedBox(height: _kMobileTitleTop),
      _header(),
      const SizedBox(height: _kMobileTitleGap),
      WebStickySidebar(
        controller: _scrollCtrl,
        naturalTop: _kMobileTabTop,
        stickyTop: 0,
        child: _mobileTabs(),
      ),
      const SizedBox(height: _kMobileTabGap),
      if (_mobileTab == 0) _statColumnMobile() else _ridingCard(),
      const SizedBox(height: 34),
      _paymentInfoButton(),
      // 바닥에 필터 칩이 떠 있어 넉넉히 둔다.
      const SizedBox(height: 150),
    ],
  );

  /// 모바일 탭 줄 — `대시보드 ｜ 전체 라이딩 기록`(목업 197:72199).
  /// 상단에 고정될 때 뒤 카드가 비치지 않게 바탕을 깐다. 페이지 그라데이션이
  /// gray900 → #1A1A1A로 아주 얕아서 시작색 한 가지로 덮어도 티가 안 난다.
  Widget _mobileTabs() => Container(
    color: SDSColor.gray900,
    height: _kMobileTabH,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _mobileTabText('대시보드', 0),
        Container(
          width: 1,
          height: 15,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          color: SDSColor.gray700,
        ),
        _mobileTabText('전체 라이딩 기록', 1),
      ],
    ),
  );

  Widget _mobileTabText(String label, int index) {
    final on = _mobileTab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _mobileTab = index),
      child: Text(
        label,
        style: SDSTextStyle.bold.copyWith(
          fontSize: 16,
          color: on ? SDSColor.snowliveWhite : SDSColor.gray600,
        ),
      ),
    );
  }

  /// 타이틀. 필터칩은 화면에 떠 있어서([_floatingControls]) 여기 없다.
  Widget _header() => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      '데이터랩',
      style: SDSTextStyle.bold.copyWith(
        // 목업 PC 32 / 타블렛 20 / 모바일 24.
        fontSize: _mobile ? 24 : (_tablet ? 20 : 32),
        color: SDSColor.snowliveWhite,
      ),
    ),
  );

  Widget _chip({
    required Widget child,
    required VoidCallback? onTap,
    EdgeInsets padding = const EdgeInsets.only(left: 14, right: 9),
  }) => dataLabChipShell(child: child, onTap: onTap, padding: padding);

  TextStyle get _chipTextStyle => dataLabChipTextStyle;

  Widget _dateChip() => _chip(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    onTap: _pickRange,
    child: (_sumStart == null || _sumEnd == null)
        // 전체 기간이면 '전체 기간 — 전체 기간'이 되지 않게 한 줄로 둔다.
        ? Text('전체 기간', style: _chipTextStyle)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_ymdDot(_sumStart), style: _chipTextStyle),
              Container(
                width: 8,
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: DataLabStyle.chipBorder,
              ),
              Text(_ymdDot(_sumEnd), style: _chipTextStyle),
            ],
          ),
  );

  Widget _resortChip() {
    final items = <int?, String>{null: '전체 스키장'};
    for (final t in _tracks) {
      final id = (t['resort_id'] as num?)?.toInt();
      if (id != null) items[id] = '${t['resort_name'] ?? id}';
    }
    return _dropChip(
      label: items[_resortFilter] ?? '전체 스키장',
      items: items,
      value: _resortFilter,
      onChanged: (v) => setState(() {
        _resortFilter = v;
        _slopeFilter = null; // 스키장이 바뀌면 슬로프 선택은 초기화한다.
      }),
      title: '스키장',
    );
  }

  /// 스키장을 고른 상태면 그 스키장의 슬로프만, 아니면 **전체 슬로프**를 담는다.
  Widget _slopeChip() {
    final items = <int?, String>{null: '전체 슬로프'};
    for (final t in _tracks) {
      if (_resortFilter != null &&
          (t['resort_id'] as num?)?.toInt() != _resortFilter) {
        continue;
      }
      final id = (t['slope_id'] as num?)?.toInt();
      if (id != null) items[id] = '${t['slope'] ?? id}';
    }
    return _dropChip(
      label: items[_slopeFilter] ?? '전체 슬로프',
      items: items,
      value: _slopeFilter,
      onChanged: (v) => setState(() => _slopeFilter = v),
      title: '슬로프',
    );
  }

  /// 드롭다운은 웹 공통 메뉴를 쓴다 — 중고거래·랭킹 필터와 같은 생김새·동작.

  /// 드롭다운은 웹 공통 메뉴를 쓴다 — 중고거래·랭킹 필터와 같은 생김새·동작.
  /// 트리거는 **별도 위젯**이어야 한다(공통 메뉴가 트리거 context의 RenderBox로
  /// 앵커 폭을 잰다 — 화면 context를 넘기면 패널이 열리지 않는다).
  Widget _dropChip({
    required String label,
    required Map<int?, String> items,
    required int? value,
    required ValueChanged<int?> onChanged,
    required String title,
  }) => DataLabDropChip(
    label: label,
    items: items,
    onChanged: onChanged,
    title: title,
  );

  // ───────────────────────── 통계 카드 ─────────────────────────

  // 카드 하나씩 — PC·타블렛은 가로 2행으로, 모바일은 세로 1열로 같은 걸 쓴다.
  Widget _countCard(Map<String, dynamic> s) => _statCard(
    label: '슬로프 횟수',
    value: '${_comma(s['count'] as int)}회',
    chart: DataLabBarChart(
      values: _series((t) => 1),
      gradient: const [Color(0xFF3D83ED), Color(0xFF234B87)],
    ),
  );

  Widget _timeCard(Map<String, dynamic> s) => _statCard(
    label: '라이딩 시간',
    value: _fmtDurSec(s['dur'] as double),
    chart: DataLabBarChart(
      values: _series((t) => (t['duration_s'] as num?)?.toDouble() ?? 0),
      gradient: const [Color(0xFF5736B7), Color(0xFF412472)],
    ),
  );

  Widget _distCard(Map<String, dynamic> s) => _statCard(
    label: '라이딩 거리',
    value: _fmtDistance(s['dist'] as double),
    valueOnRight: true,
    chart: DataLabLineChart(
      values: _cumulative(
        _series((t) => ((t['distance'] as num?)?.toDouble() ?? 0) / 1000),
      ),
    ),
  );

  /// 1행 — 목업은 290×174지만, 축 라벨을 12로 키우면서 아래가 눌려
  /// 카드 높이를 200으로 올렸다.
  Widget _statRow1() {
    final s = _summary;
    return SizedBox(
      height: 200,
      child: Row(
        children: [
          Expanded(child: _countCard(s)),
          const SizedBox(width: 15),
          Expanded(child: _timeCard(s)),
          const SizedBox(width: 15),
          Expanded(child: _distCard(s)),
        ],
      ),
    );
  }

  /// 모바일 — 같은 카드를 전체폭 1열로. 높이는 목업(197:71658) 실측값이고,
  /// 가로 2행보다 폭이 넓어져 차트가 눌리지 않는다.
  Widget _statColumnMobile() {
    final s = _summary;
    const gap = SizedBox(height: _kMobileCardGap);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: _kMobileCardH, child: _countCard(s)),
        gap,
        SizedBox(height: _kMobileCardH, child: _timeCard(s)),
        gap,
        SizedBox(height: _kMobileCardH, child: _distCard(s)),
        gap,
        SizedBox(
          height: _kMobileSpeedCardH,
          child: _speedCard(avg: s['avg'] as double, max: s['max'] as double),
        ),
        gap,
        SizedBox(height: _kMobileScoreCardH, child: _scoreCard(s)),
      ],
    );
  }

  /// 2행 — 목업은 445×206이지만, 분포 차트와 축 라벨이 들어가며 높이를 키웠다.
  Widget _statRow2() {
    final s = _summary;
    return SizedBox(
      height: 250,
      child: Row(
        children: [
          // 목업 비율 — PC는 1:1(443:443), 타블렛은 443:303.
          Expanded(
            flex: _tablet ? 443 : 1,
            child: _speedCard(avg: s['avg'] as double, max: s['max'] as double),
          ),
          const SizedBox(width: 10),
          Expanded(flex: _tablet ? 303 : 1, child: _scoreCard(s)),
        ],
      ),
    );
  }

  /// 평균·최고 속도 카드 — 목업처럼 좌(평균) / 세로 구분선 / 우(최고) 2단이다.
  /// 아래 분포 차트는 전체 라이더 분포 데이터가 생기면 들어간다.
  Widget _speedCard({required double avg, required double max}) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: DataLabStyle.cardBg,
      borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
      boxShadow: DataLabStyle.cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _speedPart('평균 속도', '${avg.toStringAsFixed(2)} km/h'),
              ),
              Container(
                width: 1,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                // 선은 흰색이 아니라 검정 투명도로 — 레이더 격자와 같은 방식.
                color: SDSColor.snowliveBlack.withOpacity(0.2),
              ),
              Expanded(
                child: _speedPart('최고 속도', '${max.toStringAsFixed(2)} km/h'),
              ),
            ],
          ),
        ),
        const Spacer(),
        DataLabDistributionChart(
          buckets: _dummySpeedBuckets,
          minSpeed: _kSpeedMin,
          maxSpeed: _kSpeedMax,
          myAvg: avg,
          myMax: max,
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${_kSpeedMin.round()}km/h', style: _axisLabelStyle),
            Text('전체 라이더 분포', style: _axisLabelStyle),
            Text('${_kSpeedMax.round()}km/h', style: _axisLabelStyle),
          ],
        ),
      ],
    ),
  );

  /// 라벨·값 크기는 다른 통계 카드와 똑같이 간다(목업은 값이 18이지만
  /// 카드끼리 글자 크기가 달라 보이는 게 더 어색하다).
  Widget _speedPart(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: SDSTextStyle.regular.copyWith(
          fontSize: _tablet ? 12 : 14,
          color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: SDSTextStyle.bold.copyWith(
          fontSize: _statValueFont,
          color: SDSColor.snowliveWhite,
        ),
      ),
    ],
  );

  /// 분포가 덮는 속도 범위(목업 18~88km/h).
  static const double _kSpeedMin = 18;
  static const double _kSpeedMax = 88;

  /// **더미 분포** — 전체 라이더 속도 집계 API가 없어서 종 모양을 만들어 쓴다.
  /// API가 생기면 이 getter만 실제 버킷 배열로 바꾸면 된다.
  static final List<double> _dummySpeedBuckets = () {
    const n = 52;
    const mu = 24.0, sigma = 9.0;
    return [
      for (var i = 0; i < n; i++)
        math.exp(-math.pow(i - mu, 2) / (2 * sigma * sigma)),
    ];
  }();

  /// 합산 점수 카드 — 좌측에 점수·백분위 문구, 우측에 5축 레이더.
  ///
  /// 레이더 각 축의 100% 기준과 백분위(상위 N%)는 전체 라이더 통계가 있어야
  /// 정해진다. 지금은 [_kRadarRef] 더미 기준으로 그린다.
  Widget _scoreCard(Map<String, dynamic> s) {
    final values = <double>[
      (s['count'] as int) / _kRadarRef[0],
      (s['dur'] as double) / _kRadarRef[1],
      (s['dist'] as double) / 1000 / _kRadarRef[2],
      (s['avg'] as double) / _kRadarRef[3],
      (s['max'] as double) / _kRadarRef[4],
    ].map((v) => v.clamp(0.0, 1.0)).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
        boxShadow: DataLabStyle.cardShadow,
      ),
      child: Row(
        // 목업의 레이더는 카드 **오른쪽·아래 패딩에 맞춰** 붙는다.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '합산 점수',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: _tablet ? 12 : 14,
                    color: SDSColor.snowliveWhite.withOpacity(
                      DataLabStyle.subText,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  (s['score'] as double).toStringAsFixed(2),
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: _statValueFont,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
                const Spacer(),
                Text('합산 점수가 스노우라이브 유저 중 상위 --%에 속해요', style: _axisLabelStyle),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Align(
            alignment: Alignment.bottomRight,
            // 타블렛 카드는 303폭이라 레이더를 줄여야 글 자리가 남는다(목업 격자 87).
            child: DataLabRadarChart(
              values: values,
              labels: const ['횟수', '시간', '거리', '평균속도', '최고속도'],
              radius: _tablet ? 44 : 56,
              labelPad: _tablet ? 30 : 42,
              labelSize: _tablet ? 10 : 12,
            ),
          ),
        ],
      ),
    );
  }

  /// 레이더 축의 **더미 기준값**(횟수 / 초 / km / km/h / km/h).
  /// 전체 라이더 통계가 생기면 이 상수를 서버 값으로 바꾼다.
  static const List<double> _kRadarRef = [200, 36000, 100, 60, 100];

  /// 통계 카드 한 장 — 라벨 + 값 + (차트 자리).
  /// 차트는 분포·백분위 데이터가 생기면 이 빈 영역에 들어간다.
  Widget _statCard({
    required String label,
    required String value,
    bool valueOnRight = false,
    double? valueSize,
    Widget? chart,
  }) {
    final labelWidget = Text(
      label,
      style: SDSTextStyle.regular.copyWith(
        fontSize: _tablet ? 12 : 14,
        color: SDSColor.snowliveWhite.withOpacity(DataLabStyle.subText),
      ),
    );
    final valueWidget = Text(
      value,
      style: SDSTextStyle.bold.copyWith(
        fontSize: valueSize ?? _statValueFont,
        color: SDSColor.snowliveWhite,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(DataLabStyle.cardRadius),
        boxShadow: DataLabStyle.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (valueOnRight)
            // 라벨을 값과 같은 줄에 두되 **위로 붙인다** — 가운데 정렬로 두면
            // 값(24)이 커서 라벨이 다른 카드보다 아래로 내려간다.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: labelWidget),
                // 24px 글자는 글줄 위 여백이 커서 top을 맞춰도 아래로 내려
                // 보인다 → 그만큼 끌어올려 라벨과 눈높이를 맞춘다.
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: valueWidget,
                ),
              ],
            )
          else ...[
            labelWidget,
            const SizedBox(height: 4),
            valueWidget,
          ],
          const Spacer(),
          if (chart != null) ...[
            chart,
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_rangeStartLabel, style: _axisLabelStyle),
                Text(_rangeEndLabel, style: _axisLabelStyle),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 차트 축·보조 문구 — 목업 PC 10 / 타블렛 10에서 **둘 다 +2**.
  TextStyle get _axisLabelStyle => SDSTextStyle.regular.copyWith(
    fontSize: 12,
    color: SDSColor.snowliveWhite.withOpacity(0.2),
  );

  // ───────────────────────── 내 라이딩 ─────────────────────────

  /// 열 구성은 **지금 코드가 보여주던 항목 그대로**다(디자인 열은 최신이 아님).
  /// 날짜는 그룹 머리글로 빠지고, 최고속도는 노이즈가 커서 넣지 않는다.
  /// **'경로'가 맨 앞**이다 — 가로 스크롤 끝에 두면 버튼을 누를 때마다 표를
  /// 오른쪽으로 밀어야 한다(사용자 확정). 앞에 두면 고정 영역에 들어가 항상 보인다.
  static const List<String> _colHeads = [
    '경로',
    '시간',
    '스키장',
    '슬로프',
    '거리(m)',
    '최고속도',
    '평균속도',
    '경사도',
    '진행률',
    '거리점수',
    '경사점수',
    '속도점수',
    '총점',
  ];

  /// 슬로프(index 3)는 고정폭이라 flex를 쓰지 않는다(값은 자리 맞춤용).
  static const List<int> _colFlex = [
    80,
    55,
    85,
    0,
    65,
    70,
    70,
    65,
    65,
    65,
    65,
    65,
    60,
  ];
  static const int _slopeCol = 3;

  /// '경로' 열 폭(버튼 + 좌우 여백).
  static const double _kRouteColW = 97;

  /// 가로 스크롤 때 왼쪽에 고정하는 열 — 경로 · 시간.
  static const int _stickyCols = 2;

  Widget _ridingCard() => Container(
    // 타이틀·버튼 행이 커진 만큼 위 여백도 같이 늘린다.
    padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
    decoration: BoxDecoration(
      color: DataLabStyle.cardBg,
      // 리스트 카드만 라운드가 20이다(통계 카드는 12).
      borderRadius: BorderRadius.circular(DataLabStyle.listCardRadius),
      boxShadow: DataLabStyle.cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '내 라이딩',
                style: SDSTextStyle.bold.copyWith(
                  // 목업은 PC 16 / 타블렛 16 → 둘 다 +2.
                  fontSize: 18,
                  color: SDSColor.snowliveWhite,
                ),
              ),
            ),
            _smallChip('여러 경로 한 번에 보기', _openMultiRoute),
          ],
        ),
        const SizedBox(height: 20),
        if (_loadingTracks)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_byDate.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                _tracks.isEmpty
                    ? '아직 기록된 라이딩이 없어요. 폴리곤 라이딩 후 확인해주세요.'
                    : '조건에 맞는 라이딩이 없어요.',
                style: SDSTextStyle.regular.copyWith(
                  fontSize: 14,
                  color: SDSColor.snowliveWhite.withOpacity(
                    DataLabStyle.subText,
                  ),
                ),
              ),
            ),
          )
        else
          _scrollableTable(),
      ],
    ),
  );

  /// 표가 제 폭([_kTableMinW])보다 좁은 자리에 들어가면 **가로로 스크롤**한다.
  /// 열이 13개라 타블렛에서는 그대로는 다 안 들어간다. 행이 `Expanded`로
  /// 폭을 나누므로 스크롤 안에서는 폭을 고정해 줘야 한다(무한 폭이면 터진다).
  static const double _kTableMinW = 1130;

  /// 표가 제 폭([_kTableMinW])보다 좁은 자리에 들어가면 **가로로 스크롤**한다.
  /// 열이 13개라 타블렛에서는 그대로는 다 안 들어간다.
  ///
  /// 열을 왼쪽에 고정하지 않는다 — 고정하면 경계에서 내용이 잘려 표가 둘로
  /// 나뉘어 보인다(사용자 확정). 대신 `경로 보기`를 **맨 앞 열**에 둬서
  /// 기본 상태에서 바로 누를 수 있게 했다.
  /// 행이 `Expanded`로 폭을 나누므로 스크롤 안에서는 폭을 고정해 줘야 한다
  /// (무한 폭이면 터진다).
  Widget _scrollableTable() => LayoutBuilder(
    builder: (context, c) {
      final full = math.max(c.maxWidth, _kTableMinW);
      // 다 들어가면 쪼갤 필요가 없다 — 한 덩어리로 그린다.
      if (full <= c.maxWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final g in _byDate) ...[
              _dateHead(g.key),
              _tableHeader(),
              for (final t in g.value) _tableRow(t),
              const SizedBox(height: _kGroupGap),
            ],
          ],
        );
      }
      // 좁으면 가로로 스크롤하되 **경로·시간 두 열은 왼쪽에 고정**한다.
      // 고정 열을 Stack 위에 올려야 스크롤 내용이 그 뒤로 지나간다.
      return Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(left: _stickyContentW),
            child: ScrollConfiguration(
              // 웹 기본값에는 마우스 드래그가 없어 손으로 끌 수 없다.
              behavior: const _TableScrollBehavior(),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                // 끝에서 튕기지 않고 딱 멈춘다 — macOS/iOS 기본은 Bouncing이라
                // 오른쪽 끝을 지나쳤다 되돌아온다.
                physics: const ClampingScrollPhysics(),
                child: SizedBox(
                  width: full - _stickyContentW,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final g in _byDate) ...[
                        const SizedBox(height: _kDateHeadH),
                        _tableHeader(skipSticky: true),
                        for (final t in g.value) _tableRow(t, skipSticky: true),
                        const SizedBox(height: _kGroupGap),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _stickyContentW + _kStickyFadeW,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final g in _byDate) ...[
                  _dateHead(g.key, pinned: true),
                  _stickyCell(header: true),
                  for (final t in g.value) _stickyCell(track: t),
                  const ColoredBox(
                    color: DataLabStyle.cardBg,
                    child: SizedBox(height: _kGroupGap, width: double.infinity),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );

  /// 고정 열이 글자를 그리는 폭. 표 왼쪽 여백은 타블렛 10 / PC 20이라
  /// const가 될 수 없다.
  double get _stickyContentW => _tableInset.left + _kRouteColW + _kTimeColW;
  static const double _kTimeColW = 78;

  /// 고정 열 오른쪽에 덧대는 페이드 — 스크롤되는 글자가 경계에서 뚝 잘리지
  /// 않고 흐려지며 뒤로 들어가게 한다.
  static const double _kStickyFadeW = 16;

  /// 날짜 머리글 한 덩어리(글줄 18 + 아래 간격)와 그룹 사이 간격.
  static const double _kDateHeadH = 45;
  static const double _kGroupGap = 36;

  /// 날짜 머리글. 고정 열 쪽은 폭이 좁아 [OverflowBox]로 넘겨 그린다
  /// (스크롤되는 표 위에 겹쳐 그려지므로 가려지지 않는다).
  Widget _dateHead(String key, {bool pinned = false}) {
    final text = Text(
      _ymdDotStr(key),
      maxLines: 1,
      softWrap: false,
      style: SDSTextStyle.bold.copyWith(
        fontSize: 16,
        color: SDSColor.snowliveWhite,
      ),
    );
    if (!pinned) {
      return SizedBox(
        height: _kDateHeadH,
        child: Align(alignment: Alignment.centerLeft, child: text),
      );
    }
    return ColoredBox(
      color: DataLabStyle.cardBg,
      child: SizedBox(
        height: _kDateHeadH,
        child: Align(
          alignment: Alignment.centerLeft,
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: 300,
            child: text,
          ),
        ),
      ),
    );
  }

  /// 고정 열 한 줄(경로 + 시간) — 뒤로 표가 지나가므로 바탕을 꼭 칠한다.
  Widget _stickyCell({Map<String, dynamic>? track, bool header = false}) {
    final bg = header ? DataLabStyle.chipBg : DataLabStyle.cardBg;
    const line = Border(bottom: BorderSide(color: DataLabStyle.tableLine));
    return SizedBox(
      height: _rowH,
      child: Row(
        children: [
          Container(
            width: _stickyContentW,
            padding: EdgeInsets.only(left: _tableInset.left),
            decoration: BoxDecoration(color: bg, border: header ? null : line),
            child: Row(
              children: [
                if (header)
                  SizedBox(
                    width: _kRouteColW,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: _routeBtnW,
                        child: Center(
                          child: Text(
                            _colHeads[0],
                            style: SDSTextStyle.regular.copyWith(
                              fontSize: _cellFont,
                              color: SDSColor.snowliveWhite.withOpacity(
                                DataLabStyle.subText,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  _routeCell(track!),
                SizedBox(
                  width: _kTimeColW,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        header ? _colHeads[1] : _hm(_when(track!)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SDSTextStyle.regular.copyWith(
                          fontSize: _cellFont,
                          color: SDSColor.snowliveWhite.withOpacity(
                            header ? DataLabStyle.subText : 0.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 페이드 — 행 구분선은 여기까지 이어 그려야 선이 끊겨 보이지 않는다.
          Container(
            width: _kStickyFadeW,
            decoration: BoxDecoration(
              border: header ? null : line,
              gradient: LinearGradient(colors: [bg, bg.withOpacity(0)]),
            ),
          ),
        ],
      ),
    );
  }

  /// PC는 좌 20 / 우 10(버튼이 끝에 붙게). 타블렛은 폭이 빠듯해 좌우 10이다.
  EdgeInsets get _tableInset => _tablet
      ? const EdgeInsets.symmetric(horizontal: 10)
      : const EdgeInsets.only(left: 20, right: 10);

  /// 표 행·헤더 높이와 글자 — PC 54/14, 타블렛 41/13(목업).
  /// 목업 타블렛은 41이지만 좁은 화면에서 답답해 48로 키웠다(사용자 확정).
  double get _rowH => _tablet ? 48 : 54;

  /// 통계 카드 값 — PC 24 / 타블렛 20(목업).
  double get _statValueFont => _tablet ? 20 : 24;

  /// 목업은 PC 12 / 타블렛 13이지만 화면에서 작아 **둘 다 +2** 했다(사용자 확정).
  double get _cellFont => _tablet ? 15 : 14;

  /// [skipTime]이면 0번(시간) 열을 빼고 그린다 — 그 열은 왼쪽에 고정돼 있다.
  /// [skipSticky]면 고정된 앞 두 열(경로·시간)을 빼고 그린다.
  Widget _tableHeader({bool skipSticky = false}) => Container(
    height: _rowH,
    padding: skipSticky
        ? EdgeInsets.only(right: _tableInset.right)
        : _tableInset,
    decoration: const BoxDecoration(color: DataLabStyle.chipBg),
    child: Row(
      children: [
        for (var i = skipSticky ? _stickyCols : 0; i < _colHeads.length; i++)
          if (i == 0)
            // '경로'는 **버튼 폭 안에서** 가운데로 선다. Align 없이 SizedBox만
            // 겹치면 바깥(열 폭 97)의 꽉 찬 제약이 이겨서 열 가운데로 간다.
            SizedBox(
              width: _kRouteColW,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: _routeBtnW,
                  child: Center(
                    child: Text(
                      _colHeads[i],
                      style: SDSTextStyle.regular.copyWith(
                        fontSize: _cellFont,
                        color: SDSColor.snowliveWhite.withOpacity(
                          DataLabStyle.subText,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (i == _slopeCol)
            _fixedCell(_colHeads[i], _slopeColW, header: true)
          else
            // 모든 항목은 좌측 정렬이다(사용자 확정) — 숫자 열도 오른쪽으로
            // 붙이지 않는다.
            _cell(_colHeads[i], _colFlex[i], header: true),
      ],
    ),
  );

  Widget _tableRow(Map<String, dynamic> t, {bool skipSticky = false}) {
    final cov = t['coverage'];
    return Container(
      height: _rowH,
      padding: skipSticky
          ? EdgeInsets.only(right: _tableInset.right)
          : _tableInset,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DataLabStyle.tableLine)),
      ),
      child: Row(
        children: [
          if (!skipSticky) ...[
            _routeCell(t),
            _cell(_hm(_when(t)), _colFlex[1]),
          ],
          _cell('${t['resort_name'] ?? '-'}', _colFlex[2]),
          _fixedCell('${t['slope'] ?? '-'}', _slopeColW),
          _cell('${t['distance'] ?? 0}', _colFlex[4]),
          _cell('${t['max_speed'] ?? 0}', _colFlex[5]),
          _cell('${t['avg_speed'] ?? 0}', _colFlex[6]),
          _cell('${t['gradient'] ?? 0}%', _colFlex[7]),
          _cell(cov == null ? '-' : '$cov%', _colFlex[8]),
          _cell(_numStr(t['score_dist']), _colFlex[9]),
          _cell(_numStr(t['score_grad']), _colFlex[10]),
          _cell(_numStr(t['score_speed']), _colFlex[11]),
          _cell(
            '${t['score'] ?? 0}',
            _colFlex[12],
            color: SDSColor.snowliveWhite,
          ),
        ],
      ),
    );
  }

  /// 경로 열 — 고정폭이라 가로 스크롤 때 왼쪽에 붙어 있는다.
  Widget _routeCell(Map<String, dynamic> t) => SizedBox(
    width: _kRouteColW,
    child: Align(
      alignment: Alignment.centerLeft,
      child: t['viewable'] == true
          ? _smallChip(
              '경로 보기',
              () => _openRideDialog(
                (t['riding_track_id'] as num).toInt(),
                '${t['slope'] ?? ''}',
              ),
              fontSize: 14,
              vertical: 9,
              background: DataLabStyle.rowButtonBg,
            )
          : const SizedBox.shrink(),
    ),
  );

  /// 폭이 내용에 맞춰 정해지는 셀(슬로프 전용).
  Widget _fixedCell(String text, double width, {bool header = false}) =>
      SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SDSTextStyle.regular.copyWith(
                fontSize: _cellFont,
                color: SDSColor.snowliveWhite.withOpacity(
                  header ? DataLabStyle.subText : 0.8,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _cell(
    String text,
    int flex, {
    bool header = false,
    bool right = false,
    bool center = false,
    Color? color,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Align(
          alignment: center
              ? Alignment.center
              : (right ? Alignment.centerRight : Alignment.centerLeft),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // 다크 배경에선 같은 두께도 굵어 보여 헤더까지 regular로 둔다.
            style: SDSTextStyle.regular.copyWith(
              fontSize: _cellFont,
              color:
                  color ??
                  SDSColor.snowliveWhite.withOpacity(
                    header ? DataLabStyle.subText : 0.8,
                  ),
            ),
          ),
        ),
      ),
    );
  }

  /// 보조 알약 버튼(여러 경로 보기 · 경로 보기).
  Widget _smallChip(
    String label,
    VoidCallback onTap, {
    double fontSize = 15,
    double vertical = 10,
    Color background = SDSColor.gray900,
  }) => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: vertical),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        // 글줄 16 고정 — 폰트 메트릭에 따라 버튼 높이가 들쭉날쭉하지 않게.
        // 경로 보기는 16 + 패딩 9*2 = 34. 행 54 안에서 위아래 여백이 정확히 10이 된다.
        child: Text(
          label,
          style: SDSTextStyle.bold.copyWith(
            fontSize: fontSize,
            height: 16 / fontSize,
            // 어두운 바탕이라 바탕 대신 글자를 죽여 hover를 표시한다.
            color: SDSColor.snowliveWhite.withOpacity(
              hovered ? DataLabStyle.hoverContentOpacity : 1,
            ),
          ),
        ),
      ),
    ),
  );

  // ───────────────────────── 팝업·액션 ─────────────────────────

  /// 기간 선택 — 목업의 연·월·일 휠 팝업.
  /// `전체 기간 보기`를 고르면 start·end가 null로 와서 기간 제한이 사라진다.
  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDataLabDatePopup(
      context,
      start: _sumStart,
      end: _sumEnd,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _sumStart = picked.start;
      _sumEnd = picked.end;
    });
  }

  /// 궤적 팝업 — 목업의 탭 구성(3D·추적·맵·2D·그래프).
  Future<void> _openRideDialog(int trackId, String slopeName) async {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) return;
    final res = await _rideApi.fetchRideDetail(
      userId: userId,
      trackId: trackId,
    );
    if (!mounted) return;
    if (!res.success || res.data is! Map) {
      showWebToast(context, '궤적을 불러오지 못했어요.');
      return;
    }
    final detail = RideDetail.fromJson(Map<String, dynamic>.from(res.data));
    if (!mounted) return;
    await showDataLabRoutePopup(context, detail: detail, slopeName: slopeName);
  }

  /// 여러 경로 한 번에 보기 — 지금 화면의 **필터가 걸린 목록**을 그대로 넘긴다.
  Future<void> _openMultiRoute() async {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user?.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) return;
    await showDataLabMultiRoutePopup(
      context,
      tracks: _filteredTracks,
      userId: userId,
    );
  }

  /// 필터칩 + 시즌권 배지 — **스크롤과 무관하게 화면 위에 떠 있다.**
  /// 우측 하단은 오픈채팅 버튼과 겹쳐서 우측 상단에 둔다.
  static const double _kBadgeSize = 72;

  /// 배지와 필터칩 사이 간격.
  static const double _kBadgeGap = 30;

  /// 묶음 위쪽 — 72짜리 배지의 세로 중심이 타이틀 중심과 맞는 값.
  static const double _kControlsTop = 40;

  /// PC — 필터칩 + 배지를 한 줄로 묶어 **카드 우측 끝**에 맞춰 띄운다.
  /// 타블렛 — 목업대로 **필터칩은 바닥 가운데**, 배지는 우측 상단에 따로 띄운다.
  List<Widget> _floatingControls(double avail) {
    if (_tablet) {
      return [
        Positioned(
          left: 0,
          right: 0,
          bottom: _kTabletBarBottom,
          // 모바일은 칩 3개가 한 줄에 안 들어간다 — 다 들어가면 가운데,
          // 넘치면 좌측부터 가로 스크롤. (웹 기본 동작은 마우스 드래그를
          // 빼므로 표와 같은 ScrollBehavior를 쓴다.)
          // 높이를 칩 높이로 못 박는다 — 안 그러면 Center가 Stack 높이만큼
          // 늘어나 바닥에서 넘친다.
          child: _mobile
              ? SizedBox(
                  height: _kChipHeight,
                  child: ScrollConfiguration(
                    behavior: _TableScrollBehavior(),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: _pagePad),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: (avail - _pagePad * 2).clamp(0.0, 4000.0),
                        ),
                        child: Center(child: _filterChips()),
                      ),
                    ),
                  ),
                )
              : Center(child: _filterChips()),
        ),
        Positioned(right: _pagePad, top: _pagePad, child: _badge()),
      ];
    }
    return [
      Positioned(
        top: _kControlsTop,
        right: _blockSideGap(avail),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _filterChips(),
            const SizedBox(width: _kBadgeGap),
            _badge(),
          ],
        ),
      ),
    ];
  }

  /// 바닥에서 띄우는 높이(목업 44).
  static const double _kTabletBarBottom = 44;

  Widget _filterChips() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _dateChip(),
      const SizedBox(width: 6),
      _resortChip(),
      const SizedBox(width: 6),
      // 스키장을 안 골라도 슬로프만 따로 고를 수 있다 → 항상 꺼내 둔다.
      _slopeChip(),
    ],
  );

  Widget _badge() => DataLabHover(
    builder: (hovered) => Opacity(
      opacity: hovered ? DataLabStyle.hoverContentOpacity : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openSeasonPassPopup,
        child: SizedBox(
          width: _kBadgeSize,
          height: _kBadgeSize,
          child: ClipRect(
            child: OverflowBox(
              maxWidth: _kBadgeSize * DataLabStyle.badgeZoom,
              maxHeight: _kBadgeSize * DataLabStyle.badgeZoom,
              child: Image.asset(
                DataLabStyle.badgeAsset,
                width: _kBadgeSize * DataLabStyle.badgeZoom,
                height: _kBadgeSize * DataLabStyle.badgeZoom,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openSeasonPassPopup() async {
    final until = dataLabDotDate(_vm.validUntil.value);
    await showWebBoxPopup(
      context: context,
      title: '${_vm.seasonName.value ?? '시즌권'} 이용 중',
      message: until.isEmpty ? '데이터랩 프로 멤버십을 이용 중입니다.' : '$until까지 이용할 수 있어요.',
      primaryLabel: '확인',
      filledPrimary: false,
    );
  }

  /// 구매 내역 — 목업(197:59142)은 표의 '경로 보기'와 같은 어두운 알약이다
  /// (#111 · 라운드 6 · 좌우 12 / 상하 10 · bold 13 → 87×36).
  Widget _paymentInfoButton() => Center(
    // 글자는 목업 13이지만 바로 위 '여러 경로 한 번에 보기' 알약과 맞춰 15다.
    // 높이는 40(= 글줄 16 + 상하 12) — 목업 36보다 한 단계 크다.
    child: _smallChip(
      '내 결제 정보',
      () => showDataLabPaymentInfoPopup(context, _vm),
      vertical: 12,
    ),
  );

  // ───────────────────────── 포맷 ─────────────────────────

  String _when(Map<String, dynamic> t) =>
      (t['pass_time'] ?? t['created_at'] ?? '').toString();

  String _datePart(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  /// "2026-11-24T16:50:12" → "16:50".
  String _hm(String when) {
    final s = when.replaceAll('T', ' ');
    return s.length >= 16 ? s.substring(11, 16) : '-';
  }

  String _ymdDot(DateTime? d) => d == null
      ? '전체 기간'
      : '${d.year}. ${d.month.toString().padLeft(2, '0')}. '
            '${d.day.toString().padLeft(2, '0')}';

  String _ymdDotStr(String ymd) => _ymdDot(DateTime.tryParse(ymd)) == '전체 기간'
      ? ymd
      : _ymdDot(DateTime.parse(ymd));

  String _fmtDistance(double m) =>
      m < 1000 ? '${m.round()}m' : '${(m / 1000).toStringAsFixed(2)}km';

  String _fmtDurSec(double sec) {
    final s = sec.round();
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
    if (h > 0) return '$h시간 $m분';
    if (m > 0) return '$m분 $ss초';
    return '$ss초';
  }

  String _numStr(dynamic v) => v == null ? '-' : '$v';

  String _comma(num v) => v.toInt().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
}

/// 상단 필터칩 공통 셸 — 바탕 #111 · 테두리 #444 · 라운드 29 · **높이 36**(목업).
/// 높이를 고정하지 않으면 글줄·테두리 때문에 37 안팎으로 흔들린다.
const double _kChipHeight = 36;

TextStyle get dataLabChipTextStyle => SDSTextStyle.bold.copyWith(
  fontSize: 13,
  height: 16 / 13,
  color: SDSColor.snowliveWhite,
);

Widget dataLabChipShell({
  required Widget child,
  required VoidCallback? onTap,
  EdgeInsets padding = const EdgeInsets.only(left: 14, right: 9),
}) => DataLabHover(
  builder: (hovered) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      height: _kChipHeight,
      alignment: Alignment.center,
      padding: padding,
      decoration: BoxDecoration(
        color: SDSColor.gray900,
        border: Border.all(color: DataLabStyle.chipBorder),
        borderRadius: BorderRadius.circular(29),
        boxShadow: [
          BoxShadow(
            color: SDSColor.snowliveBlack.withOpacity(0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // 바탕이 #111이라 더 어두워질 수 없다 → 내용을 죽여 hover를 표시한다.
      child: Opacity(
        opacity: hovered ? DataLabStyle.hoverContentOpacity : 1,
        child: child,
      ),
    ),
  ),
);

/// 스키장·슬로프 필터 칩 — **트리거만 담은 위젯**이어야 공통 메뉴 앵커가 맞는다.
class DataLabDropChip extends StatefulWidget {
  final String label;
  final Map<int?, String> items;
  final ValueChanged<int?> onChanged;
  final String title;

  const DataLabDropChip({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    required this.title,
  });

  @override
  State<DataLabDropChip> createState() => _DataLabDropChipState();
}

class _DataLabDropChipState extends State<DataLabDropChip> {
  final LayerLink _link = LayerLink();

  /// 공통 메뉴는 null을 '선택 안 함'으로 보므로 전체(null)를 센티넬로 바꿔 넘긴다.
  static const int _all = -1;

  Future<void> _open() async {
    final keys = [for (final k in widget.items.keys) k ?? _all];
    final picked = await showWebFilterMenu<int>(
      context: context,
      link: _link,
      values: keys,
      labelOf: (v) => widget.items[v == _all ? null : v] ?? '',
      title: widget.title,
    );
    if (picked == null) return;
    widget.onChanged(picked == _all ? null : picked);
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
    link: _link,
    child: dataLabChipShell(
      onTap: _open,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.label, style: dataLabChipTextStyle),
          const SizedBox(width: 1),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: SDSColor.snowliveWhite,
          ),
        ],
      ),
    ),
  );
}

/// 표 가로 스크롤 — 웹 기본 [ScrollBehavior]는 dragDevices에 마우스가 없어
/// 손으로 끌 수 없다. 휠 스크롤만으로는 가로 이동이 어려워 마우스를 넣는다.
class _TableScrollBehavior extends MaterialScrollBehavior {
  const _TableScrollBehavior();

  /// 끝에서 튕기지 않게(= 딱 멈추게) 고정한다.
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
