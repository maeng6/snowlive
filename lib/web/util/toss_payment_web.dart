import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// 전역 TossPayments(clientKey) — index.html의 v2 standard SDK.
/// v2는 `new` 없이 함수 호출로 생성한다: `TossPayments(clientKey)`.
@JS('TossPayments')
external _TossPayments _tossPayments(String clientKey);

extension type _TossPayments._(JSObject _) implements JSObject {
  /// 결제창(결제창 구버전) 객체 생성. options={customerKey}.
  external _Payment payment(JSObject options);
}

extension type _Payment._(JSObject _) implements JSObject {
  /// 결제 요청(리다이렉트). 성공 시 successUrl, 실패/취소 시 failUrl로 이동.
  external JSPromise requestPayment(JSAny options);
}

/// 토스 v2 결제요청 거부(reason) 객체 {code, message}.
extension type _TossError._(JSObject _) implements JSObject {
  external String? get code;
  external String? get message;
}

class TossRedirectParams {
  final String? paymentKey;
  final String? orderId;
  final int? amount;
  const TossRedirectParams({this.paymentKey, this.orderId, this.amount});
  bool get isValid => paymentKey != null && orderId != null && amount != null;
}

String get webOrigin => web.window.location.origin;

/// 결제창 호출(토스 v2 standard · 카드/간편결제 통합결제창).
///
/// v2 `payment().requestPayment({method:'CARD', ...})`는 **카드 + 간편결제 통합결제창**을
/// 연다(v1의 '카드'는 카드만 떴다). flowMode 기본값 DEFAULT = 통합창.
/// 성공 시 successUrl, 실패/취소 시 failUrl로 토스가 리다이렉트한다.
/// 리다이렉트 전에 취소/에러가 나면 메시지를 반환, 그 외엔 null(리다이렉트됨).
Future<String?> startTossPayment({
  required String clientKey,
  required String customerKey,
  required int amount,
  required String orderId,
  required String orderName,
}) async {
  try {
    final origin = web.window.location.origin;
    final toss = _tossPayments(clientKey);
    final payment = toss.payment(
      <String, dynamic>{'customerKey': customerKey}.jsify() as JSObject,
    );
    final opts = <String, dynamic>{
      'method': 'CARD', // 카드/간편결제 통합결제창
      'amount': <String, dynamic>{'currency': 'KRW', 'value': amount},
      'orderId': orderId,
      'orderName': orderName,
      'successUrl': '$origin/#/season-pass-success',
      'failUrl': '$origin/#/season-pass-fail',
    }.jsify() as JSAny;
    await payment.requestPayment(opts).toDart;
    return null;
  } catch (e) {
    final (code, message) = _extractTossError(e);
    if (code == 'USER_CANCEL' || code == 'PAY_PROCESS_CANCELED') {
      return '결제를 취소했습니다.';
    }
    if (message != null && message.isNotEmpty) return message;
    return '결제를 진행할 수 없습니다.';
  }
}

/// 토스 거부 객체에서 {code, message} 추출. 파싱 실패 시 (null, null).
(String?, String?) _extractTossError(Object e) {
  try {
    final te = (e as JSObject) as _TossError;
    return (te.code, te.message);
  } catch (_) {
    return (null, null);
  }
}

String _queryString() {
  final loc = web.window.location;
  final search = loc.search;
  if (search.isNotEmpty && search.contains('=')) return search;
  // 해시 라우팅: '#/season-pass-success?paymentKey=...'
  final hash = loc.hash;
  final qi = hash.indexOf('?');
  if (qi >= 0) return hash.substring(qi);
  return '';
}

Map<String, String> _params() {
  final q = _queryString();
  if (q.isEmpty) return const {};
  return Uri.splitQueryString(q.startsWith('?') ? q.substring(1) : q);
}

TossRedirectParams readTossRedirectParams() {
  final p = _params();
  final amt = p['amount'];
  return TossRedirectParams(
    paymentKey: p['paymentKey'],
    orderId: p['orderId'],
    amount: amt != null ? int.tryParse(amt) : null,
  );
}

Map<String, String> readTossFailParams() => _params();
