import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_season_awards.dart';
import 'package:com.snowlive/web/view/phoenixawards/w_awards_common_web.dart';
import 'package:com.snowlive/web/viewmodel/awards/vm_seasonAwards_web.dart';
import 'package:com.snowlive/web/widget/w_web_form_fields_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 휴대폰 번호 검증. `010-1234-5678` / `011-123-4567` 꼴만 통과.
final RegExp kAwardsPhonePattern = RegExp(r'^01[016789]-\d{3,4}-\d{4}$');

bool awardsIsValidPhone(String v) => kAwardsPhonePattern.hasMatch(v);

/// 숫자만 남기고 자동 하이픈. 11자리 `3-4-4`, 10자리 `3-3-4`, 그 사이는 입력 중 모양.
String awardsFormatPhone(String raw) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  final digits = d.length > 11 ? d.substring(0, 11) : d;
  if (digits.length <= 3) return digits;
  if (digits.length <= 7) return '${digits.substring(0, 3)}-${digits.substring(3)}';
  if (digits.length == 10) {
    return '${digits.substring(0, 3)}-${digits.substring(3, 6)}-${digits.substring(6)}';
  }
  return '${digits.substring(0, 3)}-${digits.substring(3, 7)}-${digits.substring(7)}';
}

class AwardsPhoneFormatter extends TextInputFormatter {
  const AwardsPhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = awardsFormatPhone(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// 응모 정보 입력 팝업. [slope]가 null이면 크루 응모(대표자 정보).
///
/// 제출 → 뷰모델 응모 → 같은 팝업 안에서 완료 화면으로 바뀐다. 완료 화면의
/// `응모자 명단 보기`는 팝업을 닫고 명단 탭으로 보낸다.
Future<void> showAwardsApplySheet(
  BuildContext context, {
  required SeasonAwardsViewModelWeb vm,
  required AwardsRoundDetail detail,
  AwardsSlope? slope,
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) => _ApplySheet(
      vm: vm,
      detail: detail,
      slope: slope,
      onClose: close,
    ),
  );
}

class _ApplySheet extends StatefulWidget {
  final SeasonAwardsViewModelWeb vm;
  final AwardsRoundDetail detail;
  final AwardsSlope? slope;
  final void Function([void result]) onClose;

  const _ApplySheet({
    required this.vm,
    required this.detail,
    required this.slope,
    required this.onClose,
  });

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.detail.applyInfo?.name ?? '');
  late final TextEditingController _phone =
      TextEditingController(text: widget.detail.applyInfo?.phone ?? '');
  late bool _agree = widget.detail.applyInfo != null;
  String? _nameError;
  String? _phoneError;
  bool _submitting = false;
  bool _done = false;

  bool get isCrew => widget.slope == null;
  bool get prefilled => widget.detail.applyInfo != null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final phone = _phone.text;
    setState(() {
      _nameError = name.length >= 2 ? null : '이름을 입력해 주세요';
      _phoneError = awardsIsValidPhone(phone) ? null : '휴대폰 번호를 정확히 입력해 주세요';
    });
    if (_nameError != null || _phoneError != null) return;
    if (!_agree) {
      showWebToast(context, '개인정보 수집·이용에 동의해 주세요');
      return;
    }
    setState(() => _submitting = true);
    final info = AwardsApplyInfo(name: name, phone: phone);
    try {
      if (isCrew) {
        await widget.vm.applyCrew(info);
      } else {
        await widget.vm.applySlope(widget.slope!.id, info);
      }
      if (!mounted) return;
      setState(() => _done = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showWebToast(context, _message(e));
    }
  }

  String _message(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring('Exception: '.length) : '응모에 실패했어요';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Padding(
            padding: _done
                ? const EdgeInsets.fromLTRB(24, 32, 24, 24)
                : const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: _done ? _doneView() : _formView(),
          ),
        ),
      ),
    );
  }

  Widget _formView() {
    final d = widget.detail;
    final nextTicket = isCrew ? 1 : d.ticketCount + 1;
    final slopeName = widget.slope?.name ?? '';
    String resortName = '';
    for (final r in d.resorts) {
      if (r.slopes.any((s) => s.id == widget.slope?.id)) resortName = r.name;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(isCrew ? '크루 응모하기' : '응모 정보 입력', style: awardsBold(20, 28)),
        Text(awardsKeepWords('당첨 시 본인 확인과 경품 전달에만 사용해요.'), style: awardsMuted()),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: kAwardsBlueText.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                isCrew ? '${d.crew?.name ?? ''} · 크루 완주 100회 달성' : '$resortName $slopeName · 5회 완주',
                style: awardsBold(14, 20),
              ),
              Text(
                isCrew
                    ? '크루 응모권 1장 · 대표자 정보 입력'
                    : '응모권 $nextTicket번째 장 · 1인 최대 ${d.maxTickets}장',
                style: awardsTiny(color: SDSColor.gray600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _label(isCrew ? '대표자 이름' : '이름'),
        WebFormTextField(
          label: '',
          controller: _name,
          hint: '실명을 입력해 주세요',
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 16),
        _label('휴대폰 번호'),
        WebFormTextField(
          label: '',
          controller: _phone,
          hint: '010-0000-0000',
          keyboardType: TextInputType.phone,
          inputFormatters: const [AwardsPhoneFormatter()],
          errorText: _phoneError,
          onChanged: (_) {
            if (_phoneError != null) setState(() => _phoneError = null);
          },
        ),
        if (prefilled) ...[
          const SizedBox(height: 8),
          Text('지난 응모 때 입력한 정보를 불러왔어요', style: awardsTiny()),
        ],
        const SizedBox(height: 16),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _agree = !_agree),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SDSColor.gray50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: SDSColor.snowliveWhite,
                      gradient: _agree ? kAwardsButtonGradient : null,
                      borderRadius: BorderRadius.circular(6),
                      border: _agree ? null : Border.all(width: 1.5, color: SDSColor.gray300),
                    ),
                    child: _agree
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '[필수] 개인정보 수집·이용 동의',
                          style: awardsBold(14, 20),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          awardsKeepWords(
                              '수집 항목: 이름, 휴대폰 번호 · 목적: 당첨자 본인 확인 및 경품 전달 · 보유 기간: 경품 전달 완료 후 즉시 파기'),
                          style: awardsTiny(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        AwardsButton(
          label: _submitting ? '응모 중…' : '제출하고 응모하기',
          kind: AwardsButtonKind.primary,
          block: true,
          onTap: _submitting ? null : _submit,
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => widget.onClose(),
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            foregroundColor: SDSColor.gray700,
            splashFactory: NoSplash.splashFactory,
          ),
          child: Text('취소', style: awardsBold(15, 20, color: const Color(0xFF4D4D4D))),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: awardsBold(13, 18)),
      );

  Widget _doneView() {
    final d = widget.vm.detail ?? widget.detail;
    final t = d.ticketCount;
    final crewName = d.crew?.name ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: AwardsTicket(filled: true, width: 100)),
        const SizedBox(height: 18),
        Text(
          isCrew ? '크루 응모 완료' : '응모 완료',
          textAlign: TextAlign.center,
          style: awardsBold(20, 28),
        ),
        const SizedBox(height: 8),
        Text(
          awardsKeepWords(
              '${isCrew ? '${awardsSubject(crewName)} ${d.round.label} 크루 추첨에 들어갔어요.' : '응모권 $t장으로 ${d.round.label} 추첨에 참여해요.'}\n${d.drawDateLabel.isEmpty ? '' : '${d.drawDateLabel} '}인스타그램 라이브로 추첨해요.'),
          textAlign: TextAlign.center,
          style: awardsRegular(14, 20, color: const Color(0xFF4D4D4D)),
        ),
        if (!isCrew) ...[
          const SizedBox(height: 6),
          Text('내 응모권 $t/${d.maxTickets}장', textAlign: TextAlign.center, style: awardsTiny()),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AwardsButton(
                label: '응모자 명단 보기',
                kind: AwardsButtonKind.secondary,
                block: true,
                onTap: () {
                  widget.onClose();
                  widget.vm.selectTab(AwardsTab.list);
                  widget.vm.selectListTab(isCrew ? AwardsListTab.crew : AwardsListTab.solo);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AwardsButton(
                label: '확인',
                kind: AwardsButtonKind.primary,
                block: true,
                onTap: () => widget.onClose(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
