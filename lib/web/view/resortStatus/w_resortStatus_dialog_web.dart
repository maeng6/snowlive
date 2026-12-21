import 'package:flutter/material.dart';

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_resortModel.dart';
import 'package:com.snowlive/core/model/m_resortStatus.dart';
import 'package:com.snowlive/core/api/api_resortStatus.dart';
import 'package:com.snowlive/web/view/home/home_sections_web.dart' show homeResorts;
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_text_tabs_web.dart';

/// 스키장 운영현황(슬로프/리프트) + 리프트 대기시간 다이얼로그 — 웹.
///
/// 홈 '슬로프 현황' 링크가 외부 URL 대신 이 다이얼로그를 띄운다. 기본은 [initialResort]
/// (홈에서 선택된 스키장), 내부 드롭다운으로 다른 스키장을 골라 재조회할 수 있다.
/// 모든 UI 요소(오버레이 모달·닫기버튼·텍스트탭·필터메뉴·SDS 토큰)는 기존 것을 재사용.
Future<void> showResortStatusDialog(
  BuildContext context, {
  required ResortModel initialResort,
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (ctx, close) => _ResortStatusDialog(
      initialResort: initialResort,
      onClose: () => close(),
    ),
  );
}

class _ResortStatusDialog extends StatefulWidget {
  final ResortModel initialResort;
  final VoidCallback onClose;

  const _ResortStatusDialog({required this.initialResort, required this.onClose});

  @override
  State<_ResortStatusDialog> createState() => _ResortStatusDialogState();
}

class _ResortStatusDialogState extends State<_ResortStatusDialog> {
  final LayerLink _link = LayerLink();

  late ResortModel _resort;
  int _tab = 0; // 0 = 리프트(기본), 1 = 슬로프
  bool _loading = true;
  ResortStatusData? _data;
  int _reqSeq = 0; // 리조트 빠르게 바꿀 때 오래된 응답이 최신을 덮지 않게

  @override
  void initState() {
    super.initState();
    _resort = widget.initialResort;
    _load();
  }

  Future<void> _load() async {
    final seq = ++_reqSeq;
    setState(() => _loading = true);
    final resortId = (_resort.index ?? 0) + 1;
    final data = await ResortStatusAPI.fetchOverview(resortId);
    if (!mounted || seq != _reqSeq) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _pickResort() async {
    final names = [for (final r in homeResorts) r.resortName ?? ''];
    final picked = await showWebFilterMenu<String>(
      context: context,
      link: _link,
      values: names,
      labelOf: (n) => n,
      title: '스키장 선택',
    );
    if (picked == null || !mounted) return;
    for (final r in homeResorts) {
      if (r.resortName == picked) {
        if (r.index != _resort.index) {
          setState(() => _resort = r);
          _load();
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double maxW = size.width < 460 ? size.width - 48 : 420;
    final double maxH = size.height * 0.72;

    return Material(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            Container(height: 1, color: SDSColor.gray100),
            Flexible(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 스키장 드롭다운(홈과 동일 패턴) — 트리거만 CompositedTransformTarget로 감싼다.
              Expanded(
                child: CompositedTransformTarget(
                  link: _link,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: _pickResort,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _resort.resortName ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SDSTextStyle.bold
                                  .copyWith(fontSize: 18, color: SDSColor.gray900),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_down,
                              size: 20, color: SDSColor.gray900),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              WebPopupCloseButton(onTap: widget.onClose),
            ],
          ),
          const SizedBox(height: 14),
          // 리프트 / 슬로프 탭(기존 텍스트탭 위젯 재사용). 리프트가 디폴트.
          WebTextTabs<int>(
            values: const [0, 1],
            selected: _tab,
            labelOf: (v) => v == 0 ? '리프트' : '슬로프',
            onSelected: (v) => setState(() => _tab = v),
            fontSize: 16,
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const SizedBox(
        height: 220,
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: SDSColor.gray300),
          ),
        ),
      );
    }
    final d = _data;
    final isLift = _tab == 0;
    final rows = isLift ? (d?.lifts ?? const []) : (d?.slopes ?? const []);
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            '운영현황 정보가 아직 없어요.',
            style: SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray500),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shrinkWrap: true,
      itemCount: rows.length,
      separatorBuilder: (_, __) => Container(height: 1, color: SDSColor.gray50),
      itemBuilder: (_, i) {
        if (isLift) return _liftRow(d!.lifts[i]);
        return _slopeRow(d!.slopes[i]);
      },
    );
  }

  Widget _liftRow(LiftStatusLine l) {
    return _row(
      name: l.name,
      isOpen: l.isOpen,
      status: l.status,
      day: l.day,
      night: l.night,
      trailing: l.hasWait
          ? Text(
              '${l.waitMin}분',
              style: SDSTextStyle.bold.copyWith(
                fontSize: 14,
                color: SDSColor.snowliveBlue,
              ),
            )
          : null,
    );
  }

  Widget _slopeRow(SlopeStatusLine s) {
    return _row(
      name: s.name,
      isOpen: s.isOpen,
      status: s.status,
      day: s.day,
      night: s.night,
    );
  }

  Widget _row({
    required String name,
    required bool isOpen,
    required String status,
    bool? day,
    bool? night,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 15,
                    color: isOpen ? SDSColor.gray900 : SDSColor.gray400,
                  ),
                ),
                if (_dayNightText(day, night) != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    _dayNightText(day, night)!,
                    style: SDSTextStyle.regular
                        .copyWith(fontSize: 12, color: SDSColor.gray500),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (trailing != null) ...[trailing, const SizedBox(width: 10)],
          _statusBadge(status, isOpen),
        ],
      ),
    );
  }

  String? _dayNightText(bool? day, bool? night) {
    final parts = <String>[];
    if (day == true) parts.add('주간');
    if (night == true) parts.add('야간');
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Widget _statusBadge(String status, bool isOpen) {
    // 토큰만 사용: 운영중=브랜드블루(연한 배경), 그 외=회색. (독자 디자인/이모지 없음)
    final label = status.isEmpty ? (isOpen ? '운영중' : '마감') : status;
    final Color fg = isOpen ? SDSColor.snowliveBlue : SDSColor.gray500;
    final Color bg = isOpen
        ? SDSColor.snowliveBlue.withOpacity(0.10)
        : SDSColor.gray100;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(
        label,
        style: SDSTextStyle.bold.copyWith(fontSize: 12, color: fg),
      ),
    );
  }
}
