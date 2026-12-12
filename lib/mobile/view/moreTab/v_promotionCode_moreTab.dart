import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/api/api_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

/// 프로모션 코드 입력 화면.
/// 코드를 입력해 적용하면 (내부적으로) 해당 시즌 유료기능이 해금된다.
/// 화면에는 어떤 기능인지(라이브로그 등) 드러내지 않고 '프로모션 코드'로만 표기한다.
class PromotionCodeView extends StatefulWidget {
  const PromotionCodeView({super.key});

  @override
  State<PromotionCodeView> createState() => _PromotionCodeViewState();
}

class _PromotionCodeViewState extends State<PromotionCodeView> {
  final TextEditingController _controller = TextEditingController();
  final RideDetailAPI _api = RideDetailAPI();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();

  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _controller.text.trim().toUpperCase();
    if (code.isEmpty) {
      Get.snackbar('프로모션 코드', '코드를 입력해주세요.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      final res = await _api.redeemPromotionCode(
        userId: _userViewModel.user.user_id,
        code: code,
      );
      if (!mounted) return;
      if (res.success) {
        _controller.clear();
        await _showResultDialog(
          success: true,
          message: '프로모션 코드가 정상 적용되었어요.',
        );
      } else {
        final msg = (res.error is Map && res.error['message'] != null)
            ? res.error['message'].toString()
            : '코드를 적용할 수 없어요. 코드를 다시 확인해주세요.';
        await _showResultDialog(success: false, message: msg);
      }
    } catch (_) {
      if (!mounted) return;
      await _showResultDialog(
        success: false,
        message: '네트워크 오류가 발생했어요. 잠시 후 다시 시도해주세요.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showResultDialog(
      {required bool success, required String message}) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          message,
          style: SDSTextStyle.regular
              .copyWith(fontSize: 15, color: SDSColor.gray900),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (success) Navigator.pop(context); // 성공 시 설정으로 복귀
            },
            child: Text(
              '확인',
              style: SDSTextStyle.bold
                  .copyWith(fontSize: 15, color: SDSColor.snowliveBlue),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        toolbarHeight: 44,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg',
                width: 26, height: 26),
            highlightColor: Colors.transparent,
          ),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                '프로모션 코드 입력',
                style: SDSTextStyle.bold
                    .copyWith(fontSize: 22, color: SDSColor.gray900),
              ),
              const SizedBox(height: 10),
              Text(
                '보유하신 프로모션 코드를 입력하면 혜택이 적용됩니다.',
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 14, color: SDSColor.gray500),
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _controller,
                enabled: !_submitting,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                inputFormatters: [
                  UpperCaseTextFormatter(),
                  LengthLimitingTextInputFormatter(20),
                ],
                style: SDSTextStyle.bold.copyWith(
                    fontSize: 16, color: SDSColor.gray900, letterSpacing: 1.5),
                decoration: InputDecoration(
                  hintText: '코드를 입력하세요',
                  hintStyle: SDSTextStyle.regular
                      .copyWith(fontSize: 16, color: SDSColor.gray300),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: SDSColor.gray200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: SDSColor.snowliveBlue),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: SDSColor.gray100),
                  ),
                ),
                onSubmitted: (_) => _submitting ? null : _submit(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: TextButton.styleFrom(
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                    ),
                    elevation: 0,
                    minimumSize: const Size(100, 56),
                    backgroundColor: SDSColor.snowliveBlue,
                    disabledBackgroundColor: SDSColor.gray200,
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          '적용하기',
                          style: SDSTextStyle.bold.copyWith(
                              fontSize: 16, color: Colors.white),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 입력값을 대문자로 강제(코드는 대문자 체계).
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
