import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_paymentInfo_popup_web.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/social_oauth_popup.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:com.snowlive/web/widget/w_web_toast_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';

/// 데이터랩 구매(미결제) 화면 — 피그마 3193:22233.
///
/// 중앙 1열: 배지 140 → DATA LAB → 서브카피 → 혜택 카드 400 → 필수 동의 2줄 →
/// 구매 버튼 392. 페이지 타이틀만 블록(900) 왼쪽에 붙는다.
///
/// 결제 플로우(토스 주문생성→결제창→승인)와 필수 동의 게이트는 기존
/// [SeasonPassViewModelWeb] 그대로 쓴다 — 이 화면은 껍데기만 새로 입힌 것이다.
class DataLabPaywallView extends StatefulWidget {
  /// 체험(목업) 화면에서 '이용하기'로 들어온 경우 좌상단 ← 버튼을 띄우고
  /// 누르면 이 콜백으로 체험 화면으로 돌아간다. 구독 게이트로 바로 온
  /// (진입점이 없는) 경우엔 null → 버튼 숨김.
  final VoidCallback? onBack;

  const DataLabPaywallView({super.key, this.onBack});

  @override
  State<DataLabPaywallView> createState() => _DataLabPaywallViewState();
}

/// 로그인 후 라이브로그 결제 화면으로 바로 돌아오게 하는 표시 키([markAfterLogin]).
const String kDataLabResumePaywall = 'datalab_paywall';

class _DataLabPaywallViewState extends State<DataLabPaywallView> {
  late final SeasonPassViewModelWeb _vm = Get.find<SeasonPassViewModelWeb>();
  Worker? _messageWorker;

  @override
  void initState() {
    super.initState();
    // 결제 실패·로그인 필요 같은 안내는 다크 화면에 깔 자리가 없어 공통 토스트로
    // 띄운다(웹 전체 공통). 한 번 띄우면 비워서 재진입 때 다시 뜨지 않게 한다.
    _messageWorker = ever<String?>(_vm.message, (m) {
      if (m == null || m.isEmpty || !mounted) return;
      showWebToast(context, m);
      _vm.message.value = null;
    });
  }

  @override
  void dispose() {
    _messageWorker?.dispose();
    super.dispose();
  }

  /// 타블렛/모바일 — 웹 공통 브레이크포인트(1024).
  bool get _tablet => !context.isDesktop;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: DataLabStyle.pageGradient),
      child: Stack(
        children: [
          _scrollBody(context),
          // 체험 화면에서 들어왔을 때만 좌상단 ← 버튼(브라우저 뒤로가기와 동일).
          // 앱 웹뷰는 네이티브 뒤로가기 바가 같은 일을 해서 숨긴다.
          if (widget.onBack != null && !webIsInApp())
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: (_tablet ? 24 : DataLabStyle.pagePadding) - 8,
              child: _BackButton(onTap: widget.onBack!),
            ),
        ],
      ),
    );
  }

  Widget _scrollBody(BuildContext context) {
    return SingleChildScrollView(
        child: Padding(
          // 페이지 좌우 여백 — PC 40 / 타블렛 24(목업).
          padding: EdgeInsets.symmetric(
            horizontal: _tablet ? 24 : DataLabStyle.pagePadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 진입 화면은 상단 페이지 타이틀 없이 배지부터 시작한다(피그마 개정).
              const SizedBox(height: 150),
              _badge(),
              const SizedBox(height: 30),
              _logoTitle(),
              const SizedBox(height: 5),
              _subCopy(),
              const SizedBox(height: 40),
              _benefitsCard(),
              // 앱 인앱 웹뷰(inapp=1)에서는 스토어 정책상 웹 안에 결제 UI를
              // 절대 노출하지 않는다 — 동의·구매버튼·결제정보(환불 포함)를
              // 모두 숨긴다. 결제는 앱이 '이용하기'로 외부 브라우저를 띄워
              // 그쪽에서만 진행한다(그 창은 inapp 마커가 없어 UI가 보인다).
              if (!webIsInApp()) ...[
                const SizedBox(height: 40),
                _consents(),
                const SizedBox(height: 40),
                _purchaseButton(),
                const SizedBox(height: 12),
                _exploreButton(),
                const SizedBox(height: 20),
                _paymentInfoButton(),
              ] else ...[
                // 앱 웹뷰는 결제 UI가 없어도 둘러보기는 보여 준다(결제가 아니다).
                const SizedBox(height: 40),
                _exploreButton(),
              ],
              const SizedBox(height: 120),
            ],
          ),
        ),
      );
  }

  /// 배지 140 — 원본 둘레 여백만큼 확대해 중앙을 자른다(피그마와 동일 비율).
  Widget _badge() => Center(
    child: SizedBox(
      width: 140,
      height: 140,
      child: ClipRect(
        child: OverflowBox(
          maxWidth: 140 * DataLabStyle.badgeZoom,
          maxHeight: 140 * DataLabStyle.badgeZoom,
          child: DataLabStyle.badgeImage(
            width: 140 * DataLabStyle.badgeZoom,
            height: 140 * DataLabStyle.badgeZoom,
          ),
        ),
      ),
    ),
  );

  Widget _logoTitle() => Text(
    '라이브로그',
    textAlign: TextAlign.center,
    style: SDSTextStyle.extraBold.copyWith(
      fontSize: 24,
      height: 29 / 24,
      color: SDSColor.snowliveWhite,
    ),
  );

  Widget _subCopy() => Opacity(
    opacity: DataLabStyle.subText,
    child: Text(
      '시즌권 혜택으로 내 라이딩 상세 데이터를 확인하세요',
      textAlign: TextAlign.center,
      style: SDSTextStyle.regular.copyWith(
        fontSize: 15,
        height: 16 / 13,
        color: SDSColor.snowliveWhite,
      ),
    ),
  );

  // ───────────────────────── 혜택 카드 ─────────────────────────

  Widget _benefitsCard() => DataLabStyle.block(
    width: DataLabStyle.paywallCardWidth,
    child: Container(
      // 위 여백만 조금 줄인다(아래는 목업 30 유지).
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
      decoration: BoxDecoration(
        color: DataLabStyle.cardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: SDSColor.snowliveBlack.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  '시즌권 혜택',
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
              ),
              Opacity(
                opacity: DataLabStyle.dimText,
                child: Text(
                  '라이딩 상세 데이터',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: _tablet ? 12 : 13,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _benefitRow('라이딩 세션별 상세 기록', '세션마다 라이딩 시간 · 경사 · 거리 · 속도 · 점수를 한 눈에'),
          // 행 간격 — PC 10 / 타블렛 8(목업).
          SizedBox(height: _tablet ? 8 : 10),
          _benefitRow('라이딩 궤적 애니메이션', '내 라이딩 경로를 궤적 이미지로 보고 재생 애니메이션으로 보기'),
        ],
      ),
    ),
  );

  /// 혜택 행 — 높이 PC 72 / 타블렛 64(목업).
  Widget _benefitRow(String title, String desc) => Container(
    height: _tablet ? 64 : 72,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    decoration: BoxDecoration(
      color: DataLabStyle.rowBg.withOpacity(DataLabStyle.rowOpacity),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: SDSTextStyle.bold.copyWith(
            fontSize: _tablet ? 14 : 15,
            color: SDSColor.snowliveWhite,
          ),
        ),
        const SizedBox(height: 4),
        // 목업은 설명이 딱 한 줄이다. 같은 13px이라도 Pretendard 렌더 폭이
        // 피그마보다 조금 넓어 끝 글자가 잘리므로, 넘칠 때만 살짝 줄여
        // 한 줄을 지킨다(말줄임 대신).
        Opacity(
          opacity: DataLabStyle.dimText,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              desc,
              maxLines: 1,
              softWrap: false,
              style: SDSTextStyle.regular.copyWith(
                fontSize: _tablet ? 12 : 13,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  // ───────────────────────── 필수 동의 ─────────────────────────

  Widget _consents() => DataLabStyle.block(
    width: DataLabStyle.paywallFormWidth,
    child: Obx(() {
      final until = dataLabDotDate(_vm.validUntil.value);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _consentRow(
            value: _vm.agreeTerms,
            text:
                '본 시즌권은 ${until.isEmpty ? '시즌 종료일' : until}까지 이용 '
                '가능하며, 결제 시점과 무관하게 종료일은 동일합니다.',
          ),
          const SizedBox(height: 16),
          _consentRow(
            value: _vm.agreeRefund,
            text: '유료 기능 이용을 시작한 이후에는 환불이 제한됨에 동의합니다.',
          ),
        ],
      );
    }),
  );

  Widget _consentRow({required RxBool value, required String text}) => Obx(() {
    final checked = value.value;
    return InkWell(
      onTap: () => value.value = !checked,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DataLabCheck(checked: checked, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: SDSTextStyle.regular.copyWith(
                fontSize: _tablet ? 13 : 14,
                height: 20 / (_tablet ? 13 : 14),
                color: SDSColor.snowliveWhite,
              ),
            ),
          ),
        ],
      ),
    );
  });

  // ───────────────────────── 구매 ─────────────────────────

  /// 로그인 화면으로 보낸다. 로그인 화면은 직전 경로(/season-pass)로 돌려보내고,
  /// 돌아온 라이브로그 화면은 이 표시를 보고 체험 대시보드 대신 결제 화면을 띄운다.
  void _goLoginForPurchase() {
    markAfterLogin(kDataLabResumePaywall);
    Get.toNamed(WebRoutes.login);
  }

  Widget _purchaseButton() => DataLabStyle.block(
    width: DataLabStyle.paywallFormWidth,
    child: Obx(() {
      // 비로그인은 동의 여부와 관계없이 눌러서 로그인으로 간다(로그인 후 이 화면으로 복귀).
      final guest = _vm.isGuest;
      final enabled = guest ? !_vm.isSubmitting.value : _vm.canPurchase;
      return SizedBox(
        height: 48,
        child: ElevatedButton(
          onPressed: enabled
              ? (guest ? _goLoginForPurchase : () => _vm.purchase())
              : null,
          style:
              ElevatedButton.styleFrom(
                backgroundColor: SDSColor.snowliveBlue,
                disabledBackgroundColor: SDSColor.gray700,
                elevation: 0,
                splashFactory: NoSplash.splashFactory,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ).copyWith(
                // 밝은 바탕 버튼은 hover에 바탕을 살짝 어둡게 한다.
                overlayColor: const WidgetStatePropertyAll(
                  DataLabStyle.hoverScrim,
                ),
              ),
          child: _vm.isSubmitting.value
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: SDSColor.snowliveWhite,
                  ),
                )
              : Text(
                  '${dataLabComma(_vm.price.value)}원 라이브로그 프로 멤버십 구매',
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    height: 20 / 16,
                    color: SDSColor.snowliveWhite.withOpacity(
                      enabled ? 1 : 0.4,
                    ),
                  ),
                ),
        ),
      );
    }),
  );

  /// '라이브로그 둘러보기' — 구매 버튼과 같은 모양(높이 48·모서리 5·굵게 16)에 색만 흰 바탕 +
  /// 검정 글씨. 목업 데이터로 같은 대시보드를 보는 체험 페이지(`/season-pass-demo`)로 간다.
  Widget _exploreButton() => DataLabStyle.block(
    width: DataLabStyle.paywallFormWidth,
    child: SizedBox(
      height: 48,
      child: ElevatedButton(
        // 체험 화면에서 왔으면(onBack) 그 화면으로 돌아가고, 아니면 체험 페이지로 간다.
        onPressed: widget.onBack ?? () => Get.toNamed(WebRoutes.seasonPassDemo),
        style: ElevatedButton.styleFrom(
          backgroundColor: SDSColor.snowliveWhite,
          elevation: 0,
          splashFactory: NoSplash.splashFactory,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ).copyWith(
          overlayColor: const WidgetStatePropertyAll(DataLabStyle.hoverScrim),
        ),
        child: Text(
          '라이브로그 둘러보기',
          style: SDSTextStyle.bold.copyWith(
            fontSize: 16,
            height: 20 / 16,
            color: SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  /// 구매내역·환불은 목업에서 빠졌지만 접수 경로는 남아야 한다 →
  /// '내 결제 정보' 텍스트 버튼으로 팝업을 연다(면·테두리 없음).
  Widget _paymentInfoButton() => Center(
    child: TextButton(
      onPressed: () => showDataLabPaymentInfoPopup(context, _vm),
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        animationDuration: Duration.zero,
        // 목업 높이 28 = 글줄 20 + 위아래 4.
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(0, 0)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        // 텍스트류 hover 공통 — 60%로 흐려진다.
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered)
              ? SDSColor.snowliveWhite.withOpacity(0.6)
              : SDSColor.snowliveWhite,
        ),
      ),
      child: Text(
        '내 결제 정보',
        style: SDSTextStyle.regular.copyWith(fontSize: 16, height: 20 / 16),
      ),
    ),
  );
}

/// 구독 판별 중(자동로그인 복원·상태조회) 화면 — 배경만 데이터랩 다크로 깔고
/// 기존 풀스크린 인디케이터(CustomFullScreenDialog와 같은 로티)를 그대로 쓴다.
class DataLabLoadingView extends StatelessWidget {
  const DataLabLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: DataLabStyle.pageGradient),
      alignment: Alignment.center,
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
  }
}

/// 결제 안내 화면 좌상단 뒤로가기(←) — 체험 화면으로 돌아간다. 어두운 배경 위라
/// 흰색 아이콘, 눌림 영역은 44 확보.
class _BackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: DataLabIcon('back', size: 22, color: DataLabStyle.onPage),
            ),
          ),
        ),
      );
}
