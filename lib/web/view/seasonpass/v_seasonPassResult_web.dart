import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/util/toss_payment.dart';
import 'package:com.snowlive/web/viewmodel/seasonpass/vm_seasonPass_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 토스 결제 성공 리다이렉트 → 서버 승인 확정.
class SeasonPassSuccessViewWeb extends StatefulWidget {
  const SeasonPassSuccessViewWeb({super.key});

  @override
  State<SeasonPassSuccessViewWeb> createState() => _SeasonPassSuccessViewWebState();
}

class _SeasonPassSuccessViewWebState extends State<SeasonPassSuccessViewWeb> {
  bool _loading = true;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _confirm();
  }

  Future<void> _confirm() async {
    final vm = Get.isRegistered<SeasonPassViewModelWeb>()
        ? Get.find<SeasonPassViewModelWeb>()
        : Get.put(SeasonPassViewModelWeb());
    final ok = await vm.confirmFromRedirect();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _ok = ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _ResultScaffold(
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          : _ResultBody(
              title: _ok ? '결제가 완료되었습니다' : '결제 승인에 실패했습니다',
              desc: _ok
                  ? '시즌권이 활성화되었습니다. 이제 유료 기능을 이용할 수 있어요.'
                  : '결제가 정상적으로 확정되지 않았습니다. 시즌권 화면에서 다시 시도하거나 고객센터로 문의해주세요.',
              accent: _ok ? SDSColor.snowliveBlue : SDSColor.red,
            ),
    );
  }
}

/// 토스 결제 실패/취소 리다이렉트.
/// 토스가 failUrl로 리다이렉트해 이 화면으로 들어오면, 사용자가 버튼을 누르지
/// 않아도 곧바로 페이월(시즌권 화면)로 자동 복귀시킨다. 취소 사유는 공통 토스트로.
class SeasonPassFailViewWeb extends StatefulWidget {
  const SeasonPassFailViewWeb({super.key});

  @override
  State<SeasonPassFailViewWeb> createState() => _SeasonPassFailViewWebState();
}

class _SeasonPassFailViewWebState extends State<SeasonPassFailViewWeb> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final p = readTossFailParams();
      final msg = p['message'];
      // 페이월이 vm.message를 공통 토스트로 띄우므로, 사유를 넘겨준다.
      if (Get.isRegistered<SeasonPassViewModelWeb>()) {
        Get.find<SeasonPassViewModelWeb>().message.value =
            (msg != null && msg.isNotEmpty) ? msg : '결제가 취소되었습니다.';
      }
      Get.offAllNamed(WebRoutes.seasonPass);
    });
  }

  @override
  Widget build(BuildContext context) {
    // 리다이렉트 직전 잠깐만 보이는 과도 화면.
    return const _ResultScaffold(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ResultScaffold extends StatelessWidget {
  final Widget child;
  const _ResultScaffold({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SDSColor.snowliveWhite,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ResultBody extends StatelessWidget {
  final String title;
  final String desc;
  final Color accent;
  const _ResultBody(
      {required this.title, required this.desc, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title,
            style: SDSTextStyle.extraBold.copyWith(fontSize: 20, color: accent)),
        const SizedBox(height: SDSSpacing.md),
        Text(desc,
            style:
                SDSTextStyle.regular.copyWith(fontSize: 14, color: SDSColor.gray700)),
        const SizedBox(height: SDSSpacing.xl),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: () => Get.offAllNamed(WebRoutes.seasonPass),
            style: ElevatedButton.styleFrom(
              backgroundColor: SDSColor.snowliveBlue,
              elevation: 0,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('라이브로그로 돌아가기',
                style: SDSTextStyle.bold
                    .copyWith(fontSize: 15, color: SDSColor.snowliveWhite)),
          ),
        ),
      ],
    );
  }
}
