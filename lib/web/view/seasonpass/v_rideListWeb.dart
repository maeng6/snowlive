import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/core/widget/ride/w_ride_multi_track_painter.dart';
import 'package:com.snowlive/web/widget/w_web_back_icon_web.dart';
import 'package:com.snowlive/web/widget/w_web_icon_button_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 웹 "내 라이딩 궤적" 목록(데이터랩). 어드민 라이딩 조회 그리드와 동일한 컬럼/필터.
/// 행 클릭 = 선택 토글 → 궤적 표시. 여러 개 선택 = 누적 궤적. 전체보기/전체해제 지원.
class RideListViewWeb extends StatefulWidget {
  const RideListViewWeb({super.key});

  @override
  State<RideListViewWeb> createState() => _RideListViewWebState();
}

class _RideListViewWebState extends State<RideListViewWeb> {
  final RideDetailAPI _api = RideDetailAPI();
  bool _loading = true;
  int? _userId;
  List<Map<String, dynamic>> _all = [];

  // 필터(어드민과 동일): 상태 / 슬로프 / 날짜.
  String _status = 'active'; // active|inactive|all|test|backfill|device_blocked
  int? _slopeId; // null = 전체 슬로프
  String _date = ''; // 'YYYY-MM-DD' 또는 빈값

  final Set<int> _selected = {};
  List<RideTrackLine> _lines = [];
  bool _tracksLoading = false;
  int _trackReq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = Get.isRegistered<UserViewModel>()
        ? Get.find<UserViewModel>().user.user_id
        : null;
    final userId = (uid is int) ? uid : int.tryParse('$uid');
    if (userId == null) {
      setState(() => _loading = false);
      return;
    }
    _userId = userId;
    final res = await _api.fetchRideList(userId: userId);
    if (!mounted) return;
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      _all = (res.data['tracks'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    setState(() => _loading = false);
  }

  // ── 필터링 ──
  bool _matchStatus(Map<String, dynamic> r) {
    final active = r['active'] == true;
    final isTest = r['is_test'] == true;
    final blocked = r['device_blocked'] == true;
    final backfill = r['is_backfill'] == true;
    switch (_status) {
      case 'inactive':
        return !active && !isTest;
      case 'all':
        return !isTest;
      case 'test':
        return isTest;
      case 'backfill':
        return backfill;
      case 'device_blocked':
        return blocked;
      case 'active':
      default:
        return active && !isTest;
    }
  }

  List<Map<String, dynamic>> get _filtered {
    return _all.where((r) {
      if (!_matchStatus(r)) return false;
      if (_slopeId != null && (r['slope_id'] as num?)?.toInt() != _slopeId) {
        return false;
      }
      if (_date.isNotEmpty) {
        final pt = (r['pass_time']?.toString() ?? '');
        if (!pt.startsWith(_date)) return false;
      }
      return true;
    }).toList();
  }

  List<DropdownMenuItem<int?>> get _slopeItems {
    final seen = <int, String>{};
    for (final r in _all) {
      final sid = (r['slope_id'] as num?)?.toInt();
      if (sid != null && !seen.containsKey(sid)) {
        seen[sid] = r['slope']?.toString() ?? '슬로프 $sid';
      }
    }
    final items = <DropdownMenuItem<int?>>[
      const DropdownMenuItem(value: null, child: Text('전체 슬로프')),
    ];
    final entries = seen.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    for (final e in entries) {
      items.add(DropdownMenuItem(value: e.key, child: Text(e.value)));
    }
    return items;
  }

  void _pruneSelectionToFiltered() {
    final ids = _filtered
        .where((r) => r['has_track'] == true && r['viewable'] == true)
        .map((r) => (r['riding_track_id'] as num).toInt())
        .toSet();
    _selected.removeWhere((id) => !ids.contains(id));
  }

  Future<void> _reloadTracks() async {
    final req = ++_trackReq;
    if (_selected.isEmpty) {
      setState(() => _lines = []);
      return;
    }
    setState(() => _tracksLoading = true);
    final res = await _api.fetchRideTracks(
        userId: _userId!, ids: _selected.toList());
    if (!mounted || req != _trackReq) return;
    final lines = <RideTrackLine>[];
    if (res.success && res.data is Map && res.data['tracks'] is List) {
      for (final e in (res.data['tracks'] as List)) {
        lines.add(RideTrackLine.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    setState(() {
      _lines = lines;
      _tracksLoading = false;
    });
  }

  void _toggle(int id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
    _reloadTracks();
  }

  void _selectAll() {
    final ids = _filtered
        .where((r) => r['has_track'] == true && r['viewable'] == true)
        .map((r) => (r['riding_track_id'] as num).toInt());
    setState(() => _selected
      ..clear()
      ..addAll(ids));
    _reloadTracks();
  }

  void _clearAll() {
    setState(() => _selected.clear());
    _reloadTracks();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SDSColor.snowliveWhite,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (Navigator.of(context).canPop()) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: WebIconButton(
                      onTap: Get.back,
                      padding: const EdgeInsets.fromLTRB(0, 0, 4, 0),
                      icon: const WebBackIcon(size: 24),
                    ),
                  ),
                  const SizedBox(height: SDSSpacing.sm),
                ],
                Text('라이딩 궤적',
                    style: SDSTextStyle.extraBold
                        .copyWith(fontSize: 22, color: SDSColor.gray900)),
                const SizedBox(height: SDSSpacing.lg),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_all.isEmpty)
                  Text('아직 기록된 궤적이 없어요. 폴리곤 라이딩 후 확인해주세요.',
                      style: SDSTextStyle.regular
                          .copyWith(fontSize: 14, color: SDSColor.gray500))
                else ...[
                  _trajectoryPanel(),
                  const SizedBox(height: SDSSpacing.md),
                  _toolbar(),
                  const SizedBox(height: SDSSpacing.sm),
                  _grid(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trajectoryPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 340,
            child: CustomPaint(
              painter: RideMultiTrackPainter(lines: _lines),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _tracksLoading
              ? '궤적 불러오는 중…'
              : (_selected.isEmpty
                  ? '기록을 선택하면 궤적이 표시돼요. 여러 개 선택하면 누적 궤적이에요.'
                  : '선택 ${_selected.length}개 · 누적 궤적'),
          style: SDSTextStyle.regular
              .copyWith(fontSize: 12, color: SDSColor.gray500),
        ),
      ],
    );
  }

  Widget _toolbar() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _statusDropdown(),
        _slopeDropdown(),
        _dateField(),
        _btn('전체보기', _selectAll, filled: true),
        _btn('전체 해제', _clearAll),
      ],
    );
  }

  Widget _statusDropdown() {
    const labels = {
      'active': '활성',
      'inactive': '비활성',
      'all': '전체',
      'test': '테스트',
      'backfill': '백필',
      'device_blocked': '기기차단',
    };
    return _dropdownBox(
      DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _status,
          isDense: true,
          style:
              SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray900),
          items: labels.entries
              .map((e) =>
                  DropdownMenuItem(value: e.key, child: Text('상태: ${e.value}')))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _status = v;
              _pruneSelectionToFiltered();
            });
            _reloadTracks();
          },
        ),
      ),
    );
  }

  Widget _slopeDropdown() {
    return _dropdownBox(
      DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _slopeId,
          isDense: true,
          style:
              SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray900),
          items: _slopeItems,
          onChanged: (v) {
            setState(() {
              _slopeId = v;
              _pruneSelectionToFiltered();
            });
            _reloadTracks();
          },
        ),
      ),
    );
  }

  Widget _dateField() {
    return SizedBox(
      width: 150,
      child: TextField(
        style: SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray900),
        decoration: InputDecoration(
          isDense: true,
          hintText: '날짜 YYYY-MM-DD',
          hintStyle:
              SDSTextStyle.regular.copyWith(fontSize: 12, color: SDSColor.gray400),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: SDSColor.gray200),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: SDSColor.gray200),
          ),
        ),
        onChanged: (v) {
          setState(() {
            _date = v.trim();
            _pruneSelectionToFiltered();
          });
          _reloadTracks();
        },
      ),
    );
  }

  Widget _dropdownBox(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: SDSColor.gray200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
  }

  Widget _btn(String label, VoidCallback onTap, {bool filled = false}) {
    return InkWell(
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
  }

  Widget _grid() {
    final rows = _filtered;
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text('조건에 맞는 기록이 없어요.',
            style: SDSTextStyle.regular
                .copyWith(fontSize: 13, color: SDSColor.gray500)),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 40,
        dataRowMinHeight: 40,
        dataRowMaxHeight: 48,
        columnSpacing: 22,
        headingTextStyle:
            SDSTextStyle.bold.copyWith(fontSize: 12, color: SDSColor.gray600),
        dataTextStyle:
            SDSTextStyle.regular.copyWith(fontSize: 13, color: SDSColor.gray900),
        showCheckboxColumn: true,
        onSelectAll: (v) => (v == true) ? _selectAll() : _clearAll(),
        columns: const [
          DataColumn(label: Text('슬로프')),
          DataColumn(label: Text('날짜')),
          DataColumn(label: Text('거리(m)'), numeric: true),
          DataColumn(label: Text('평균(km/h)'), numeric: true),
          DataColumn(label: Text('최고(km/h)'), numeric: true),
          DataColumn(label: Text('점수'), numeric: true),
          DataColumn(label: Text('경사'), numeric: true),
          DataColumn(label: Text('커버(%)'), numeric: true),
          DataColumn(label: Text('시간')),
        ],
        rows: rows.map(_dataRow).toList(),
      ),
    );
  }

  DataRow _dataRow(Map<String, dynamic> r) {
    final id = (r['riding_track_id'] as num).toInt();
    final selectable = r['has_track'] == true && r['viewable'] == true;
    final selected = _selected.contains(id);
    final backfill = r['is_backfill'] == true;
    final inactive = r['active'] != true;

    final baseColor = backfill
        ? const Color(0xFFFCE4E4) // 어드민 백필행 음영과 동일
        : null;
    final textColor = selectable
        ? (inactive ? SDSColor.gray500 : SDSColor.gray900)
        : SDSColor.gray400;

    return DataRow(
      selected: selected,
      onSelectChanged: selectable ? (_) => _toggle(id) : null,
      color: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return SDSColor.snowliveBlue.withValues(alpha: 0.10);
        }
        return baseColor;
      }),
      cells: [
        DataCell(Text(r['slope']?.toString() ?? '-',
            style: SDSTextStyle.bold.copyWith(fontSize: 13, color: textColor))),
        DataCell(Text(_shortDate(r['pass_time']?.toString()),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_num(r['distance']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_num(r['avg_speed']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_num(r['max_speed']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_num(r['score']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_num(r['gradient']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(r['coverage'] == null ? '-' : '${r['coverage']}',
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
        DataCell(Text(_dur(r['duration_s']),
            style: TextStyle(color: textColor, fontFamily: 'Pretendard'))),
      ],
    );
  }

  String _num(dynamic v) {
    if (v is num) {
      return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    }
    return '0';
  }

  String _shortDate(String? s) {
    if (s == null || s.isEmpty) return '-';
    final v = s.replaceAll('T', ' ');
    return v.length >= 16 ? v.substring(5, 16) : v;
  }

  String _dur(dynamic v) {
    if (v is! num) return '-';
    final s = v.toInt();
    final m = s ~/ 60;
    final sec = s % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }
}
