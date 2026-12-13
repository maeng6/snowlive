import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/web_external_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// 눈송이 상점 애셋 경로(앱과 동일한 애셋을 그대로 사용).
String snowAsset(String name) => 'assets/imgs/imgs/snowballShop/$name';

const String kWhiteBall = 'icon_snowballshop_whiteball.png';
const String kGoldBall = 'icon_snowballshop_goldball.png';

/// 앱 상점은 세로(폰) 레이아웃이라, 웹에서도 동일한 세로 화면을 가운데에 띄운다.
const double kSnowballPhoneWidth = 480;

/// 눈송이 상점 공용 스캐폴드.
///
/// 상/하 그라데이션(#1D242E→#030C19) 배경 위에, 폰 폭([kSnowballPhoneWidth])으로
/// 제한된 세로 화면을 가운데 띄운다. [appBarColor]를 주면 상단 바 배경을 그 색으로
/// (상점별 테마색) 칠한다. [actions]로 잔량 pill 등을 우측에 붙일 수 있다.
///
/// PC에서는 가운데 칼럼 양옆이 빈 배경인데, 스크롤 영역은 칼럼 안에만 있어서 양옆에서
/// 휠을 굴리면 아무 일도 안 일어났다. 그래서 배경 전체에서 휠 입력을 받아 칼럼 안의
/// 세로 스크롤로 넘겨준다([_forwardWheel]).
class SnowballPhoneScaffold extends StatefulWidget {
  const SnowballPhoneScaffold({
    super.key,
    required this.child,
    this.title,
    this.appBarColor,
    this.scaffoldGradient,
    this.backgroundColor,
    this.actions,
    this.bottomBar,
    this.showBack = true,
    this.maxWidth = kSnowballPhoneWidth,
  });

  final Widget child;
  final String? title;
  final Color? appBarColor;
  final Gradient? scaffoldGradient;
  final Color? backgroundColor;
  final List<Widget>? actions;
  final Widget? bottomBar;
  final bool showBack;

  /// 가운데 칼럼 최대 폭. 기본은 폰 폭, 넓은 화면 배치를 쓰는 화면은 더 넓게 준다.
  final double maxWidth;

  @override
  State<SnowballPhoneScaffold> createState() => _SnowballPhoneScaffoldState();
}

class _SnowballPhoneScaffoldState extends State<SnowballPhoneScaffold> {
  final GlobalKey _bodyKey = GlobalKey();

  /// 본문에서 가장 바깥의 세로 스크롤을 찾는다(안쪽 그리드는 스크롤 안 함).
  ScrollableState? _findVerticalScrollable() {
    final root = _bodyKey.currentContext as Element?;
    if (root == null) return null;
    ScrollableState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (st.position.axis == Axis.vertical) {
          found = st;
          return;
        }
      }
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  /// 휠 입력을 칼럼 안 스크롤로 넘긴다. 포인터가 칼럼 위에 있으면 그 스크롤이 먼저
  /// 등록해 이기므로(pointerSignalResolver는 첫 등록만 처리) 두 번 굴러가지 않는다.
  void _forwardWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      final scrollable = _findVerticalScrollable();
      if (scrollable == null) return;
      scrollable.position.pointerScroll(
        (e as PointerScrollEvent).scrollDelta.dy,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final scaffoldGradient = widget.scaffoldGradient;
    final backgroundColor = widget.backgroundColor;
    final appBarColor = widget.appBarColor;
    final showBack = widget.showBack;
    final gradient =
        scaffoldGradient ??
        const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D242E), Color(0xFF030C19)],
        );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _forwardWheel,
      child: Container(
        decoration: BoxDecoration(
          gradient: backgroundColor == null ? gradient : null,
          color: backgroundColor,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxWidth),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              // 뒤로가기·제목·액션이 모두 없으면(넓은 웹 배치) 빈 상단 바를 두지 않는다.
              appBar: (!showBack && title == null && widget.actions == null)
                  ? null
                  : PreferredSize(
                preferredSize: const Size.fromHeight(52),
                child: AppBar(
                  elevation: 0,
                  surfaceTintColor: Colors.transparent,
                  backgroundColor: appBarColor ?? Colors.transparent,
                  centerTitle: true,
                  automaticallyImplyLeading: false,
                  leading: showBack
                      ? IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 20,
                            color: Colors.white,
                          ),
                          splashRadius: 20,
                        )
                      : null,
                  title: title == null
                      ? null
                      : Text(
                          title,
                          style: SDSTextStyle.bold.copyWith(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                  actions: widget.actions,
                ),
              ),
              body: KeyedSubtree(key: _bodyKey, child: widget.child),
              bottomNavigationBar: widget.bottomBar,
            ),
          ),
        ),
      ),
    );
  }
}

/// 하얀/황금 눈송이 잔량 pill (홈 상단·상점 앱바 공용).
class SnowballBalancePills extends StatelessWidget {
  const SnowballBalancePills({
    super.key,
    required this.white,
    required this.gold,
    this.compact = false,
  });

  final int white;
  final int gold;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(snowAsset(kWhiteBall), height: 16),
          const SizedBox(width: 4),
          Text('$white',
              style: SDSTextStyle.regular
                  .copyWith(color: Colors.white, fontSize: 13)),
          const SizedBox(width: 8),
          Image.asset(snowAsset(kGoldBall), height: 16),
          const SizedBox(width: 4),
          Text('$gold',
              style: SDSTextStyle.regular
                  .copyWith(color: Colors.white, fontSize: 13)),
        ]),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _pill(kWhiteBall, '하얀 눈송이', white),
        const SizedBox(width: 5),
        _pill(kGoldBall, '황금 눈송이', gold),
      ],
    );
  }

  Widget _pill(String icon, String label, int count) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(width: 1, color: Colors.white.withOpacity(0.2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(snowAsset(icon), height: 16),
        const SizedBox(width: 4),
        Text(label,
            style: SDSTextStyle.regular
                .copyWith(color: Colors.white.withOpacity(0.7), fontSize: 13)),
        const SizedBox(width: 6),
        Text('$count',
            style: SDSTextStyle.regular.copyWith(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
      ]),
    );
  }
}

/// `눈송이 상점 참여하기` — 웹에서는 눈송이를 모으거나 눈송이 Pay를 쓸 수 없어서
/// 스노우라이브 앱으로 보낸다.
/// - 휴대폰 기기 또는 모바일 폭: `앱에서 참여하기` 버튼으로 바로 이동.
/// - PC 폭: 휴대폰으로 스캔할 QR을 띄운다(버튼을 눌러도 PC에는 앱을 설치할 수 없다).
///
/// 이동 주소 [kAppDeepLinkUrl]은 접속한 기기의 UA로 서버가 분기한다
/// (iOS → 앱스토어, Android → Play, 데스크톱 → 랜딩).
Future<void> showSnowballJoinAppDialog(BuildContext context) {
  // 휴대폰 기기이거나 모바일 폭(<768)이면 QR 대신 앱 이동 버튼. QR은 PC 폭에서만 쓴다
  // (휴대폰 화면에 뜬 QR은 그 휴대폰으로 스캔할 수 없다).
  final isPhone =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android ||
      context.screenType == WebScreenType.mobile;
  return showDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.6),
    builder: (ctx) {
      return Dialog(
        backgroundColor: const Color(0xFF3D83ED),
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isPhone)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(snowAsset(kWhiteBall), height: 56),
                      const SizedBox(width: 6),
                      Image.asset(snowAsset(kGoldBall), height: 56),
                    ],
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    color: Colors.white,
                    child: QrImageView(
                      data: kAppDeepLinkUrl,
                      version: QrVersions.auto,
                      size: 180,
                      padding: EdgeInsets.zero,
                      backgroundColor: Colors.white,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  '눈송이 상점은 앱에서 참여해요',
                  style: SDSTextStyle.bold.copyWith(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  isPhone
                      ? '스노우라이브 앱에서 라이브를 켜고\n휘닉스 파크를 달리면 눈송이를 모아\n경품으로 교환할 수 있어요.'
                      : '휴대폰 카메라로 QR을 스캔해\n스노우라이브 앱을 받아 주세요.\n앱에서 라이브를 켜고 휘닉스 파크를 달리면\n눈송이를 모을 수 있어요.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Colors.white.withOpacity(0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (isPhone)
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        launchUrl(
                          Uri.parse(kAppDeepLinkUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: Colors.white,
                        foregroundColor: SDSColor.snowliveBlack,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      child: const Text(
                        '앱에서 참여하기',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    '닫기',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// 상품 교환 QR(구매 기록용). 데이터는 recordId.
Future<void> showSnowballItemQrDialog(
  BuildContext context, {
  required String qrData,
  Widget? footer,
}) {
  return _showQrDialog(
    context,
    qrData: qrData,
    borderColor: const Color(0xFF073819),
    title: '상품 교환 QR',
    desc: '경품 수령처에서 QR 코드를 스캔하고\n경품을 수령해 주세요!',
    footer: footer,
  );
}

Future<void> _showQrDialog(
  BuildContext context, {
  required String qrData,
  required Color borderColor,
  required String title,
  required String desc,
  Widget? footer,
}) {
  return showDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.6),
    builder: (ctx) {
      return Dialog(
        backgroundColor: const Color(0xFF3D83ED),
        insetPadding: const EdgeInsets.all(24),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration:
                    BoxDecoration(border: Border.all(color: borderColor, width: 6)),
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: SDSTextStyle.bold
                      .copyWith(fontSize: 16, color: Colors.white),
                  textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(desc,
                  style: TextStyle(
                      fontSize: 13, color: Colors.white.withOpacity(0.6)),
                  textAlign: TextAlign.center),
              if (footer != null) ...[const SizedBox(height: 24), footer],
            ],
          ),
        ),
      );
    },
  );
}

/// 공용 안내/결과 팝업(교환 완료·부족·실패·응모 완료 등).
Future<void> showSnowballInfoDialog(
  BuildContext context, {
  required String title,
  required String message,
  String buttonText = '확인',
}) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.fromLTRB(28, 36, 28, 0),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title,
            textAlign: TextAlign.center,
            style:
                SDSTextStyle.bold.copyWith(color: SDSColor.gray900, fontSize: 16)),
        const SizedBox(height: 8),
        Text(message,
            textAlign: TextAlign.center,
            style: SDSTextStyle.regular
                .copyWith(color: SDSColor.gray500, fontSize: 14, height: 1.4)),
      ]),
      actionsPadding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      actions: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFF3D83ED),
              foregroundColor: Colors.white,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            child: Text(buttonText,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ),
      ],
    ),
  );
}
