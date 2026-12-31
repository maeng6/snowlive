import 'package:com.snowlive/core/api/api_seasonPass.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/util/toss_payment.dart';
import 'package:get/get.dart';

/// 웹 시즌권 페이지 뷰모델.
/// 구매상태 조회 / 구매내역 / 토스 결제 시작 / 리다이렉트 승인 / 환불 신청.
class SeasonPassViewModelWeb extends GetxController {
  final SeasonPassAPI _api = SeasonPassAPI();

  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;

  // 구독상태
  final RxBool isPaid = false.obs;
  // 로그인 유저 기준으로 구독 여부를 '실제로 한 번이라도 확정'했는지.
  // 새로고침 직후엔 자동로그인이 비동기라 uid가 없어 조회가 '미결제'로 떨어지는데,
  // 이 플래그가 false인 동안은 결제화면 대신 풀스크린 인디케이터를 띄운다.
  final RxBool statusResolved = false.obs;
  final RxnString season = RxnString();
  final RxnString seasonName = RxnString();
  // 기본 표시가는 14,900원(2026/27 시즌가). 비로그인이면 status를 못 불러(user_id 필수)
  // 이 값이 그대로 보이므로 시즌가가 바뀌면 같이 고친다. 서버 status가 오면 그 값으로 덮어쓴다.
  final RxInt price = 14900.obs;
  final RxnString validUntil = RxnString();
  final Rxn<Map<String, dynamic>> currentPass = Rxn<Map<String, dynamic>>();

  // 구매내역
  final RxList<Map<String, dynamic>> history = <Map<String, dynamic>>[].obs;

  // 결제 화면 필수 동의 체크(멀티플랫폼/전자상거래법)
  final RxBool agreeTerms = false.obs; // 종료일/결제 고지
  final RxBool agreeRefund = false.obs; // 이용 시작 후 환불 제한

  final RxnString message = RxnString();

  bool get canPurchase => agreeTerms.value && agreeRefund.value && !isSubmitting.value;

  /// 비로그인(게스트) 여부. 결제 화면은 보여 주되 구매 버튼은 로그인으로 보낸다.
  bool get isGuest => _uid == null;

  int? get _uid {
    if (!Get.isRegistered<UserViewModel>()) return null;
    final id = Get.find<UserViewModel>().user.user_id;
    if (id is int) return id;
    return int.tryParse('$id');
  }

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<void> refreshAll() async {
    await loadStatus();
    await loadHistory();
  }

  // uid 확보 재시도 가드(동시 다발 방지). 인앱 웹뷰는 커스텀토큰 로그인이 비동기라
  // onInit/인증워커가 돌 때 아직 user_id가 없을 수 있다 → 생길 때까지 폴링해 다시 조회한다.
  bool _awaitingUid = false;

  Future<void> loadStatus() async {
    var uid = _uid;
    // uid가 아직 없으면(자동로그인·커스텀토큰 로그인 복원 중) 생길 때까지 바운드 폴링.
    //   Firebase 인증'됨'과 UserViewModel.user_id 로드 사이 틈에 호출돼도 결국 조회된다.
    //   (인증상태 워커 재조회만으로는 그 틈을 못 메워 '미결제'로 굳던 버그 수정.)
    if (uid == null) {
      if (_awaitingUid) return;      // 이미 폴링 중이면 중복 시작 안 함
      _awaitingUid = true;
      try {
        for (int i = 0; i < 40 && uid == null; i++) {   // 최대 ~20초
          await Future.delayed(const Duration(milliseconds: 500));
          uid = _uid;
        }
      } finally {
        _awaitingUid = false;
      }
      if (uid == null) return;       // 끝내 비로그인(게스트) → 결제/둘러보기 화면
    }
    isLoading.value = true;
    try {
      final res = await _api.fetchStatus(userId: uid);
      if (res.success && res.data is Map) {
        final d = Map<String, dynamic>.from(res.data);
        isPaid.value = d['is_paid'] == true;
        season.value = d['season']?.toString();
        seasonName.value = d['season_name']?.toString();
        price.value = (d['price'] is int) ? d['price'] : int.tryParse('${d['price']}') ?? 0;
        validUntil.value = d['valid_until']?.toString();
        currentPass.value = d['pass'] is Map ? Map<String, dynamic>.from(d['pass']) : null;
        // 로그인 유저 기준 구독 여부가 실제로 확정됐다.
        statusResolved.value = true;
      }
    } catch (_) {
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadHistory() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final res = await _api.fetchHistory(userId: uid);
      if (res.success && res.data is Map && res.data['history'] is List) {
        history.assignAll(List<Map<String, dynamic>>.from(
            (res.data['history'] as List).map((e) => Map<String, dynamic>.from(e))));
      }
    } catch (_) {}
  }

  /// 구매하기: 주문 생성 → 토스 결제창(리다이렉트).
  Future<void> purchase() async {
    final uid = _uid;
    if (uid == null) {
      message.value = '로그인이 필요합니다.';
      return;
    }
    if (!canPurchase) {
      message.value = '필수 고지에 동의해주세요.';
      return;
    }
    isSubmitting.value = true;
    message.value = null;
    try {
      final res = await _api.prepare(userId: uid);
      if (!res.success || res.data is! Map) {
        final err = res.data is Map ? (res.data['message'] ?? res.data['error']) : '주문 생성 실패';
        message.value = '$err';
        return;
      }
      final d = Map<String, dynamic>.from(res.data);
      final err = await startTossPayment(
        clientKey: d['client_key']?.toString() ?? '',
        customerKey: d['customer_key']?.toString() ?? 'user_$uid',
        amount: (d['amount'] is int) ? d['amount'] : int.tryParse('${d['amount']}') ?? 0,
        orderId: d['order_id']?.toString() ?? '',
        orderName: d['order_name']?.toString() ?? '스노우라이브 시즌권',
      );
      // 성공 시 리다이렉트되어 이 지점에 도달하지 않음. err가 있으면 취소/실패.
      if (err != null) message.value = err;
    } catch (e) {
      message.value = '결제 중 오류가 발생했습니다.';
    } finally {
      isSubmitting.value = false;
    }
  }

  /// 리다이렉트 복귀(성공 페이지)에서 승인 확정. 성공 여부 반환.
  /// 주의: 리다이렉트 직후엔 로그인 세션이 아직 복원되지 않아 _uid가 null일 수 있다.
  /// 서버는 order_id로 주문을 찾아 승인하므로 uid 없이도 승인은 진행한다(중단 금지).
  Future<bool> confirmFromRedirect() async {
    final p = readTossRedirectParams();
    if (!p.isValid) return false;
    isSubmitting.value = true;
    try {
      final res = await _api.confirm(
        userId: _uid,
        paymentKey: p.paymentKey!,
        orderId: p.orderId!,
        amount: p.amount!,
      );
      if (res.success) {
        await refreshAll();
        return true;
      }
      message.value = res.data is Map ? '${res.data['error'] ?? '승인 실패'}' : '승인 실패';
      return false;
    } catch (_) {
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// 환불 신청.
  Future<bool> requestRefund(String orderId, {String reason = ''}) async {
    final uid = _uid;
    if (uid == null) return false;
    isSubmitting.value = true;
    try {
      final res = await _api.requestRefund(userId: uid, orderId: orderId, reason: reason);
      if (res.success) {
        message.value = res.data is Map
            ? '${res.data['message'] ?? '환불 신청이 접수되었습니다.'}'
            : '환불 신청이 접수되었습니다.';
        await loadHistory();
        return true;
      }
      message.value = res.data is Map ? '${res.data['message'] ?? res.data['error'] ?? '신청 실패'}' : '신청 실패';
      return false;
    } catch (_) {
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }
}
