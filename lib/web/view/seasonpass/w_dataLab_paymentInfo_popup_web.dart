import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 구매 내역 팝업(피그마 3193:23183) — 카드 390, 행 좌 라벨 / 우 값.
/// 공통 팝업(288 고정, 타이틀+본문+버튼)으로는 내역 리스트가 안 들어가서
/// 셸 규칙(라운드 16 · 패딩 24/30 · 타이틀 bold 16 · 닫기 X 26)만 따라 따로 만든다.
const double _kCardWidth = 390;

/// 행 안쪽 여백 — 카드 패딩 24에 6을 더해 목업의 30을 만든다.
const double _kRowInset = 6;

Future<void> showDataLabPaymentInfoPopup(
  BuildContext context,
  SeasonPassViewModelWeb vm,
) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) => _PaymentInfoCard(vm: vm, onClose: close),
  );
}

/// 시즌권별 환불 신청 버튼 — 가격 아래에 작게 붙는다.
const double _kRefundBtnH = 26;
const double _kRefundBtnW = 64;

class _PaymentInfoCard extends StatelessWidget {
  final SeasonPassViewModelWeb vm;
  final void Function([void result]) onClose;

  const _PaymentInfoCard({required this.vm, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _kCardWidth),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '구매 내역',
                    textAlign: TextAlign.center,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 16,
                      height: 24 / 16,
                      color: SDSColor.gray900,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Obx(() {
                        if (vm.history.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              '구매내역이 없습니다.',
                              textAlign: TextAlign.center,
                              style: SDSTextStyle.regular.copyWith(
                                fontSize: 14,
                                color: SDSColor.gray500,
                              ),
                            ),
                          );
                        }
                        final rows = <Widget>[];
                        for (var i = 0; i < vm.history.length; i++) {
                          if (i > 0) {
                            rows.add(
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: _kRowInset,
                                  vertical: 20,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: SDSColor.gray100,
                                ),
                              ),
                            );
                          }
                          rows.add(_historyBlock(context, vm.history[i]));
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: rows,
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 30),
                  _confirmButton(),
                ],
              ),
            ),
            WebPopupCloseButton(onTap: onClose),
          ],
        ),
      ),
    );
  }

  /// 결제 한 건 — 일시 / 상태 / 시즌권 + 금액.
  /// 환불 신청은 아직 목업이 없어 임시로 블록 오른쪽 끝에 붙여둔다.
  Widget _historyBlock(BuildContext context, Map<String, dynamic> h) {
    final status = h['status']?.toString();
    final refundReq = h['refund_request']?.toString();
    final isCoupon = h['is_coupon'] == true;
    // 환불 거절(REJECTED)이면 다시 신청할 수 있어야 하므로, 아직 환불 자격(7일 이내·
    // 실결제)이 남아 있으면 '환불 요청' 버튼을 다시 띄운다. 접수중(REQUESTED)·완료만 버튼 숨김.
    final refundable =
        !isCoupon &&
        h['refund_status'] == null &&
        h['refundable'] == true &&
        (refundReq == null || refundReq == 'REJECTED');

    String statusText;
    Color statusColor;
    if (isCoupon) {
      // 쿠폰으로 해금한 이력 — 결제가 아니므로 '쿠폰 사용'으로 표시.
      statusText = '쿠폰 사용';
      statusColor = SDSColor.gray500;
    } else if (status == 'REFUNDED') {
      statusText = '환불 완료';
      statusColor = SDSColor.gray500;
    } else if (refundReq == 'REQUESTED') {
      statusText = '환불 신청 접수';
      statusColor = SDSColor.snowliveBlue;
    } else {
      statusText = '결제 완료';
      statusColor = SDSColor.snowliveBlue;
    }

    final amount = (h['amount'] is int)
        ? h['amount'] as int
        : int.tryParse('${h['amount']}') ?? 0;

    // 쿠폰 해금분은 '사용 일시'(쿠폰 사용시각), 결제분은 '결제 일시'(결제시각).
    final dateLabel = isCoupon ? '사용 일시' : '결제 일시';
    final dateValue = isCoupon
        ? dataLabDotDate(h['coupon_redeemed_at']?.toString())
        : dataLabDotDate(_paidAt(h));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kRowInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(dateLabel, dateValue),
          const SizedBox(height: 12),
          _row('결제 상태', statusText, valueColor: statusColor),
          const SizedBox(height: 12),
          _row(
            '${h['season'] ?? ''} 시즌권',
            '${dataLabComma(amount)}원',
            valueBold: true,
          ),
          if (refundable) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: _refundButton(context, h['order_id']?.toString() ?? ''),
            ),
          ] else if (refundReq == 'REJECTED') ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: _rejectedButton(
                context,
                h['refund_admin_note']?.toString() ?? '',
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 결제 일시 — 서버가 내려주는 키가 환경마다 달라 후보를 순서대로 본다.
  String? _paidAt(Map<String, dynamic> h) {
    for (final k in ['paid_at', 'approved_at', 'created_at', 'purchased_at']) {
      final v = h[k]?.toString();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  Widget _row(
    String label,
    String value, {
    Color? valueColor,
    bool valueBold = false,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: SDSTextStyle.regular.copyWith(
            fontSize: 14,
            color: SDSColor.gray600,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value.isEmpty ? '-' : value,
          textAlign: TextAlign.right,
          style: (valueBold ? SDSTextStyle.bold : SDSTextStyle.regular)
              .copyWith(fontSize: 14, color: valueColor ?? SDSColor.gray900),
        ),
      ),
    ],
  );

  /// 환불 신청 — 금액 옆에 붙는 작은 회색 테두리 알약.
  Widget _refundButton(BuildContext context, String orderId) => SizedBox(
    height: _kRefundBtnH,
    width: _kRefundBtnW,
    child: InkWell(
      onTap: () => _requestRefund(context, orderId),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '환불 신청',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 12,
            color: SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  /// 환불 거절됨 — 환불 신청 버튼 자리에 회색으로. 누르면 거절 사유를 다이얼로그로.
  Widget _rejectedButton(BuildContext context, String reason) => SizedBox(
    height: _kRefundBtnH,
    width: 80,
    child: InkWell(
      onTap: () => showWebAlertDialog(
        context: context,
        title: '환불 거절됨',
        message: reason.trim().isEmpty
            ? '환불 요청이 거절되었습니다.\n자세한 내용은 고객센터로 문의해 주세요.'
            : reason.trim(),
      ),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: SDSColor.gray200),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '환불 거절됨',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 12,
            color: SDSColor.gray500,
          ),
        ),
      ),
    ),
  );

  /// 확인 — ElevatedButton은 hover에서 elevation이 뜨고 머티리얼 ink가
  /// 번져 데이터랩의 다른 버튼과 달라 보인다. 공통 방식([DataLabHover] +
  /// 바탕을 직접 어둡게)으로 그린다.
  Widget _confirmButton() => DataLabHover(
    builder: (hovered) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: hovered
              ? DataLabStyle.hovered(SDSColor.gray50)
              : SDSColor.gray50,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          '확인',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 16,
            color: SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  Future<void> _requestRefund(BuildContext context, String orderId) async {
    final ok = await showWebConfirmDialog(
      context: context,
      title: '환불 신청',
      message: '환불을 신청하시겠어요?\n신청 접수 후 영업일 기준 3일 이내에 안내드립니다.',
      confirmLabel: '신청',
      isDestructive: true,
    );
    if (ok != true) return;
    await vm.requestRefund(orderId);
    final m = vm.message.value;
    if (m != null && m.isNotEmpty) {
      // 팝업이 닫혔을 수도 있어 context 대신 앱 루트 오버레이에 띄운다.
      showWebToast(null, m);
      vm.message.value = null;
    }
  }
}
