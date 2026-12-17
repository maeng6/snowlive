import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:flutter/material.dart';

/// 웹 공용 팝업(comp_popup, 피그마 32:27568) 카드 폭.
/// 콘텐츠(버튼) 폭 240 + 좌우 패딩 24*2.
const double kWebPopupWidth = 288;

/// 팝업 카드 셸 — 흰색, 라운드 16, 상단 30 / 좌우 24 패딩.
/// 하단 패딩은 박스/텍스트 타입 공통 24 (눈으로 맞춘 확정값).
/// 타이틀 bold 16 gray900(lh24) ↔ 8 ↔ 본문 regular 14 gray600(**lh20**, 사용자 확정).
/// 본문 색은 피그마 #666 대신 가장 가까운 토큰 gray600(#777) — 토큰 우선 규칙
class _WebPopupCard extends StatelessWidget {
  final String title;
  final String? message;
  final Widget buttons;
  final double bottomPadding;

  /// 본문 ↔ 버튼 간격(박스 30 / 텍스트 20)
  final double buttonsGap;

  const _WebPopupCard({
    required this.title,
    required this.message,
    required this.buttons,
    required this.bottomPadding,
    required this.buttonsGap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      // Overlay 직삽이라 Material 조상이 없다 → 카드 표면을 Material로 만든다
      color: SDSColor.snowliveWhite,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kWebPopupWidth),
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 30, 24, bottomPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: 16,
                  height: 24 / 16,
                  color: SDSColor.gray900,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 14,
                    height: 20 / 14,
                    color: SDSColor.gray600,
                  ),
                ),
              ],
              SizedBox(height: buttonsGap),
              buttons,
            ],
          ),
        ),
      ),
    );
  }
}

/// 팝업 우상단 **닫기 X** 공통 — 목업 확정값(프로필 카드 기준):
/// 아이콘 26 · gray900 **50%** · 카드 **우상단 16/16**.
///
/// hover에서는 **또렷해진다**(50% → 100%). 아이콘 버튼 공통 규칙은 흐려지는
/// 방향(100% → 60%)이지만, 평소가 이미 50%라 더 흐려지면 거의 안 보인다.
///
/// 카드 안에서 `Stack`의 마지막 자식으로 쓰고 `Positioned`는 이 위젯이 들고 있다 —
/// 흐름(Column) 안에 두면 줄을 차지해 타이틀이 아래로 밀린다.
class WebPopupCloseButton extends StatefulWidget {
  final VoidCallback onTap;

  const WebPopupCloseButton({super.key, required this.onTap});

  @override
  State<WebPopupCloseButton> createState() => _WebPopupCloseButtonState();
}

class _WebPopupCloseButtonState extends State<WebPopupCloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 16,
      right: 16,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedOpacity(
            opacity: _hovered ? 1 : 0.5,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: const Icon(Icons.close, size: 26, color: SDSColor.gray900),
          ),
        ),
      ),
    );
  }
}

/// 팝업 버튼 공통 — Material 리플 대신 웹 공통 인터랙션을 쓰기 위한 스타일.
/// (스플래시·오버레이 제거. hover 반응은 [_HoverFade]/배경 블렌드가 담당.)
ButtonStyle _noSplashStyle() => const ButtonStyle(
  splashFactory: NoSplash.splashFactory,
  overlayColor: WidgetStatePropertyAll(Colors.transparent),
  shadowColor: WidgetStatePropertyAll(Colors.transparent),
  // hover 색 전환을 애니메이션 없이 즉시 적용(사이드바 버튼과 동일).
  animationDuration: Duration.zero,
);

/// 텍스트류 hover 시 60% 투명 — 애니메이션 없이 즉시 전환.
/// 버튼 child 안에서 MouseRegion만 감지하고 히트는 버튼이 그대로 가진다.
class _HoverFade extends StatefulWidget {
  final Widget child;
  const _HoverFade({required this.child});

  @override
  State<_HoverFade> createState() => _HoverFadeState();
}

class _HoverFadeState extends State<_HoverFade> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Opacity(opacity: _hovered ? 0.6 : 1.0, child: widget.child),
    );
  }
}

/// 웹 공용 확인 다이얼로그 — **텍스트 버튼 타입**(취소/확인 가로 1:1).
/// 모바일 앱이 신고·숨기기·삭제 전부 확인을 받으므로 맞춘다.
Future<bool> showWebConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  String confirmLabel = '확인',
  String cancelLabel = '취소',
  bool isDestructive = false,
}) async {
  final result = await showWebOverlayModal<bool>(
    context: context,
    builder: (_, close) => _WebPopupCard(
      title: title,
      message: message,
      bottomPadding: 24,
      buttonsGap: 20,
      // 버튼 폰트 17·사이 간격 10 — 앱 표준 팝업과 동일.
      buttons: Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => close(false),
              style: _noSplashStyle(),
              child: _HoverFade(
                child: Text(
                  cancelLabel,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 17,
                    color: SDSColor.gray500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextButton(
              onPressed: () => close(true),
              style: _noSplashStyle(),
              child: _HoverFade(
                child: Text(
                  confirmLabel,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 17,
                    color: isDestructive ? SDSColor.red : SDSColor.snowliveBlue,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// 안내 전용 다이얼로그 — 버튼 하나(확인)만. 환불 거절 사유 등 읽기용 메시지에 쓴다.
Future<void> showWebAlertDialog({
  required BuildContext context,
  required String title,
  String? message,
  String confirmLabel = '확인',
}) async {
  await showWebOverlayModal<bool>(
    context: context,
    builder: (_, close) => _WebPopupCard(
      title: title,
      message: message,
      bottomPadding: 24,
      buttonsGap: 20,
      buttons: TextButton(
        onPressed: () => close(true),
        style: _noSplashStyle(),
        child: _HoverFade(
          child: Text(
            confirmLabel,
            style: SDSTextStyle.bold.copyWith(
              fontSize: 17,
              color: SDSColor.snowliveBlue,
            ),
          ),
        ),
      ),
    ),
  );
}

/// 크루 가입 신청 — 신청 메시지를 입력받는 다이얼로그(앱과 동일한 UX).
/// 반환: `null`=취소 / 문자열=신청 메시지.
///
/// [defaultMessage]는 입력칸에 **글자로 채우지 않고 힌트(회색)**로 보여준다 — 채워두면
/// 진짜 글자색이라 써야 하는 내용처럼 보이고, 지우고 써야 했다. 아무것도 안 쓰고 신청하면
/// 이 문구를 대신 돌려준다(서버 `title`은 빈 값 불가 — 크루홈·크루 찾기 두 경로 모두 안전).
Future<String?> showWebCrewApplyDialog({
  required BuildContext context,
  required String crewName,
  String defaultMessage = '안녕하세요. 크루 가입 신청합니다.',
}) async {
  final controller = TextEditingController();
  String submitted() {
    final text = controller.text.trim();
    return text.isEmpty ? defaultMessage : text;
  }

  try {
    return await showWebOverlayModal<String?>(
      context: context,
      builder: (_, close) => Material(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kWebPopupWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  crewName.isEmpty ? '가입 신청하기' : '$crewName에\n가입 신청하기',
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    height: 24 / 16,
                    color: SDSColor.gray900,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F6F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: TextField(
                    controller: controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 200,
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 14,
                      height: 1.4,
                      color: SDSColor.gray900,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      counterText: '',
                      hintText: defaultMessage,
                      // 웹 입력칸 공통 힌트색(gray400) · 본문과 같은 줄높이.
                      hintStyle: SDSTextStyle.regular.copyWith(
                        fontSize: 14,
                        height: 1.4,
                        color: SDSColor.gray400,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => close(null),
                        style: _noSplashStyle(),
                        child: _HoverFade(
                          child: Text(
                            '취소',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 17,
                              color: SDSColor.gray500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        onPressed: () => close(submitted()),
                        style: _noSplashStyle(),
                        child: _HoverFade(
                          child: Text(
                            '신청하기',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 17,
                              color: SDSColor.snowliveBlue,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 본문 텍스트 수정 다이얼로그(라이브톡 글 수정 등). 입력창에 [initialText]를 채워
/// 보여주고, `저장`을 누르면 다듬은 문자열을, `취소`/배경 탭이면 `null`을 돌려준다.
Future<String?> showWebEditTextDialog({
  required BuildContext context,
  required String title,
  required String initialText,
  String hint = '',
  String confirmLabel = '저장',
  int maxLength = 500,
}) async {
  final controller = TextEditingController(text: initialText);
  try {
    return await showWebOverlayModal<String?>(
      context: context,
      builder: (_, close) => Material(
        color: SDSColor.snowliveWhite,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kWebPopupWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    height: 24 / 16,
                    color: SDSColor.gray900,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F6F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: TextField(
                    controller: controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: maxLength,
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 14,
                      height: 1.4,
                      color: SDSColor.gray900,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      counterText: '',
                      hintText: hint,
                      hintStyle: SDSTextStyle.regular.copyWith(
                        fontSize: 14,
                        color: SDSColor.gray400,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => close(null),
                        style: _noSplashStyle(),
                        child: _HoverFade(
                          child: Text(
                            '취소',
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 17,
                              color: SDSColor.gray500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        onPressed: () => close(controller.text.trim()),
                        style: _noSplashStyle(),
                        child: _HoverFade(
                          child: Text(
                            confirmLabel,
                            style: SDSTextStyle.bold.copyWith(
                              fontSize: 17,
                              color: SDSColor.snowliveBlue,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 웹 공용 팝업 — **박스 버튼 타입**(피그마 32:27568).
/// 파란 채움 주 버튼(240×48, 라운드 5) 아래에 선택적 텍스트 부 버튼이 세로로 온다.
/// 주 버튼 탭 → true, 그 외(부 버튼/배경 탭) → false.
///
/// [filledPrimary]를 false로 두면 주 버튼을 **채움 없이 검정 글자**로 그린다 —
/// 고를 것이 없는 단순 안내(피그마 218:68675 `확인` 한 개)용이다. 채움 버튼은
/// 누를 것을 권하는 모양이라 안내만 하는 팝업에는 과하다.
Future<bool> showWebBoxPopup({
  required BuildContext context,
  required String title,
  String? message,
  required String primaryLabel,
  String? secondaryLabel,
  bool barrierDismissible = true,
  bool filledPrimary = true,
  // 확인 버튼 위에 얹는 보조 액션(예: '결제 내역'). 누르면 팝업을 닫고 onExtra 실행.
  String? extraLabel,
  VoidCallback? onExtra,
}) async {
  final result = await showWebOverlayModal<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (_, close) => _WebPopupCard(
      title: title,
      message: message,
      bottomPadding: 24,
      buttonsGap: 30,
      buttons: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (extraLabel != null) ...[
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  close(true);
                  onExtra?.call();
                },
                style: _noSplashStyle().copyWith(
                  elevation: const WidgetStatePropertyAll(0),
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.hovered)
                        ? Color.alphaBlend(
                            Colors.black.withValues(alpha: 0.1),
                            SDSColor.snowliveBlue,
                          )
                        : SDSColor.snowliveBlue,
                  ),
                ),
                child: Text(
                  extraLabel,
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: SDSColor.snowliveWhite,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            height: 48,
            child: filledPrimary
                ? ElevatedButton(
                    onPressed: () => close(true),
                    // 리플 대신 hover 시 배경에 검정 10% 블렌드(사이드바·하단바와 동일).
                    style: _noSplashStyle().copyWith(
                      elevation: const WidgetStatePropertyAll(0),
                      shape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.hovered)
                            ? Color.alphaBlend(
                                Colors.black.withValues(alpha: 0.1),
                                SDSColor.snowliveBlue,
                              )
                            : SDSColor.snowliveBlue,
                      ),
                    ),
                    child: Text(
                      primaryLabel,
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 16,
                        color: SDSColor.snowliveWhite,
                      ),
                    ),
                  )
                : TextButton(
                    onPressed: () => close(true),
                    style: _noSplashStyle().copyWith(
                      shape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    child: _HoverFade(
                      child: Text(
                        primaryLabel,
                        style: SDSTextStyle.bold.copyWith(
                          fontSize: 16,
                          color: SDSColor.gray900,
                        ),
                      ),
                    ),
                  ),
          ),
          if (secondaryLabel != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => close(false),
                style: _noSplashStyle().copyWith(
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                child: _HoverFade(
                  child: Text(
                    secondaryLabel,
                    style: SDSTextStyle.bold.copyWith(
                      fontSize: 16,
                      color: SDSColor.gray900,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  return result ?? false;
}
