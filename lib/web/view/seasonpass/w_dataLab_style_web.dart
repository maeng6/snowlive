import 'dart:ui' as ui;
export 'package:com.snowlive/web/util/web_in_app.dart';

import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/widget/ride/kakao_ride_map.dart' show kakaoMapLight;
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/util/web_in_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';

/// 데이터랩 전용 다크 토큰·치수.
///
/// 웹에서 콘텐츠 영역이 어두운 화면은 데이터랩뿐이라 전역 디자인 시스템에
/// 올리지 않고 이 화면군에서만 쓴다. 헤더·사이드바(GNB)는 다른 화면과 같은
/// 흰색 그대로다 — 어두워지는 건 콘텐츠 영역뿐이다.
///
/// 색은 되도록 기존 SDS 토큰을 그대로 쓴다(#111111=gray900, #222222=gray800,
/// #3D83ED=snowliveBlue). 토큰으로 못 덮는 건 [chipBg] 하나다.
class DataLabStyle {
  /// 페이지 배경 — 위 #111111을 30.66%까지 유지하다가 아래로 밝아진다.
  /// 목업 끝색은 #222222(=gray800)인데 카드와 같은 색이라 아래쪽에서 카드
  /// 경계가 묻혔다 → 한 단계 어두운 [pageGradientEnd]로 내린다.
  static const Color pageGradientEnd = Color(0xFF1A1A1A);

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [SDSColor.gray900, SDSColor.gray900, pageGradientEnd],
    stops: [0, 0.3066, 1],
  );

  /// 카드 표면(#222222).
  static const Color cardBg = SDSColor.gray800;

  /// 카드 그림자 — **비운다**(사용자 확정).
  ///
  /// 목업은 `0 4 20 rgba(0,0,0,0.08)`인데 다크 배경에서는 쓸 수가 없다.
  /// 카드 둘레가 #111(밝기 17)이라 검정까지 17단계뿐이다 → 8%면 17 → 16으로
  /// 한 단계라 띠가 지고, 띠가 안 질 만큼 진하게 하면 그림자가 아니라 검은
  /// 후광이 된다. 카드(#222)와 배경(#111)의 면 대비만으로 이미 떠 보인다.
  ///
  /// 다시 넣게 되면 그림자보다 **윗면 1px 하이라이트**(흰색 5% 선)가 맞다 —
  /// 가는 선이라 계조 문제가 없다.
  static const List<BoxShadow> cardShadow = [];

  /// 카드 라운드 — 통계 카드 12, '내 라이딩' 리스트 카드 20(목업).
  static const double cardRadius = 12;
  static const double listCardRadius = 20;

  /// 카드 위에 한 단계 더 눌러 앉는 행 — #111111을 50%로 깐다.
  static const Color rowBg = SDSColor.gray900;
  static const double rowOpacity = 0.5;

  /// 표 헤더·보조 버튼 바탕. gray900과 gray800 사이라 토큰이 없다.
  static const Color chipBg = Color(0xFF1B1B1B);

  /// 상단 필터칩 테두리(목업 #444).
  static const Color chipBorder = Color(0xFF444444);

  /// 본문 글자색과 어두운 면 위 글자 — 다크 화면이라 둘 다 흰색이다.
  static const Color text = SDSColor.snowliveWhite;
  static const Color onCanvas = SDSColor.snowliveWhite;
  static const Color onPage = SDSColor.snowliveWhite;

  /// 보조 설명 글자(그래프 캡션·축 라벨) — 흰색 [subText] 불투명도.
  static const Color subTextColor = Color(0x80FFFFFF);

  /// 페이지 바탕 단색(그라데이션 시작색) — 그라데이션을 깔 수 없는 자리용.
  static const Color pageBg = SDSColor.gray900;

  /// 상단 고정 바 바탕 — 페이지 배경과 같은 색이어야 바가 고정됐을 때
  /// 경계가 안 보인다.
  static const Color barBg = SDSColor.gray900;

  /// 상단 바 밑단 선 — 다크에서는 선을 긋지 않는다.
  static const Color barLine = Colors.transparent;

  /// 카드 테두리 — 카드(#222)와 배경(#111)의 면 대비로 충분해 두지 않는다.
  static const Color cardBorder = Colors.transparent;

  /// 어두운 페이지 위 상단 필터칩 바탕·테두리.
  static const Color chipOnPageBg = SDSColor.gray900;
  static const Color chipOnPageBorder = chipBorder;

  /// 표 행의 '경로 보기' 버튼 — 카드(#222)보다 한 단계 밝다(목업 #2C2C2C).
  static const Color rowButtonBg = Color(0xFF2C2C2C);
  static const Color rowButtonBorder = Colors.transparent;


  /// 궤적 캔버스 바탕 — 궤적 팝업·여러 경로 팝업이 같이 쓴다(목업 #1D1E1F).
  static const Color canvasBg = Color(0xFF1D1E1F);

  /// 표 행 구분선 — 흰색이 아니라 **검정 20%**다(목업 방식).
  static const Color tableLine = Color(0x33000000);

  /// 그래프 보조선(격자·x축 바닥선·레이더 육각형·턴 그래프 기준선) — 모든
  /// 그래프가 이 값 하나를 쓴다. 검정 20~30%는 #222 카드 위에서 거의 안
  /// 보여 40%로 둔다.
  static const Color chartLine = Color(0x66000000);

  /// 레이더(라이딩 종합 스탯) 육각형 안쪽 바탕.
  static const Color radarFill = Color(0x0D000000);

  /// 박스 버튼 hover 규칙.
  /// - **밝은 바탕**(흰색·gray100·파랑): 바탕 위에 [hoverScrim]을 덮어 살짝 어둡게.
  /// - **어두운 바탕**(#111·#2C2C2C): 더 어두워질 여지가 없다 → 대신 내용(글자)을
  ///   [hoverContentOpacity]까지 죽인다.
  static const Color hoverScrim = Color(0x14000000);
  static const double hoverContentOpacity = 0.55;

  /// 밝은 바탕 버튼의 hover 바탕색.
  static Color hovered(Color base) => Color.alphaBlend(hoverScrim, base);

  /// 본문 보조 텍스트 불투명도(설명 30% / 서브카피 50%).
  static const double dimText = 0.3;
  static const double subText = 0.5;

  /// 콘텐츠 블록 폭. 목업은 900이지만 표 열이 12개라 너무 빡빡해서
  /// 대시보드는 웹 공통 목록 최대폭([kWebDesktopListMaxWidth] 1280)을 쓴다 —
  /// 다른 목록 화면과 타이틀 좌측선이 맞는다. 좁은 화면에서는 [block]이 줄인다.
  static const double blockWidth = 900;
  static const double dashboardWidth = kWebDesktopListMaxWidth;
  static const double paywallCardWidth = 400;
  static const double paywallFormWidth = 392;

  /// 페이지 좌우 여백(웹 공통 가이드).
  static const double pagePadding = 40;

  static const String badgeAsset =
      'assets/imgs/datalab/snowlive_livelog_badge.webp';

  /// 배지 원본(600 캔버스)은 그림 둘레에 여백이 있다. 피그마도 150.15%로
  /// 확대해 중앙을 잘라 쓰므로 같은 비율로 맞춘다.
  static const double badgeZoom = 1.5015;

  /// 어드민이 교체·업로드한 배지 이미지 URL(Firestore `datalab/config.badge_url`).
  /// 비어 있으면 번들 에셋([badgeAsset])을 쓴다. 어드민이 바꾸면 실시간 반영된다.
  static final ValueNotifier<String?> badgeOverride = ValueNotifier<String?>(
    null,
  );
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _badgeSub;

  /// 배지 오버라이드 구독을 한 번만 건다(최초 [badgeImage] 호출 시 자동 시작).
  static void _ensureBadgeLoaded() {
    if (_badgeSub != null) return;
    _badgeSub = FirebaseFirestore.instance
        .collection('datalab')
        .doc('config')
        .snapshots()
        .listen((snap) {
          final u = snap.data()?['badge_url'];
          badgeOverride.value = (u is String && u.isNotEmpty) ? u : null;
        }, onError: (_) {});
  }

  /// 배지 이미지 위젯 — 어드민 오버라이드 URL이 있으면 네트워크 이미지, 없거나
  /// 로딩 실패면 번들 에셋으로 폴백한다. 5개 호출부가 공유한다.
  static Widget badgeImage({required double width, required double height}) {
    _ensureBadgeLoaded();
    Widget assetImg() => Image.asset(
      badgeAsset,
      width: width,
      height: height,
      filterQuality: FilterQuality.medium,
    );
    return ValueListenableBuilder<String?>(
      valueListenable: badgeOverride,
      builder: (_, url, __) {
        if (url == null || url.isEmpty) return assetImg();
        return Image.network(
          url,
          width: width,
          height: height,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => assetImg(),
        );
      },
    );
  }

  /// 블록을 가운데 두되 **자식이 블록 폭을 꽉 채우게** 한다.
  /// ConstrainedBox만 쓰면 maxWidth만 걸려서 텍스트·버튼이 제 폭으로 줄고
  /// 가운데로 쏠린다(타이틀이 가운데 정렬돼 보이던 원인).
  static Widget block({required Widget child, double width = blockWidth}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth < width ? constraints.maxWidth : width;
          return Center(
            child: SizedBox(width: w, child: child),
          );
        },
      );
}

/// 데이터랩 팝업(궤적·여러 경로)의 실제 크기.
///
/// 목업 한 벌로 고정하면 넓은 모니터에서 팝업만 작게 떠 있어 허전하다 →
/// **목업의 바깥 여백을 유지한 채** 창 크기를 따라가고, 너무 커지지 않게 상한을 둔다.
/// 목업 프레임(1440×1081)에서는 정확히 목업 크기가 나온다.
class DataLabPopupSize {
  /// 목업 프레임 크기 — 바깥 여백을 뽑는 기준.
  static const Size guideFrame = Size(1440, 1081);

  /// 창이 아주 좁거나 낮을 때의 바닥값.
  static const double minWidth = 760;
  static const double minHeight = 520;

  /// 창을 아무리 키워도 여기까지만.
  static const double maxHeight = 1100;

  /// [guide]는 목업 크기, [maxWidth]는 그 팝업의 폭 상한.
  static Size of(
    BuildContext context, {
    required Size guide,
    required double maxWidth,
  }) {
    final v = MediaQuery.of(context).size;
    // 목업이 쓰던 바깥 여백(가로 283 / 세로 260)을 그대로 떼고 남는 만큼 쓴다.
    final w = (v.width - (guideFrame.width - guide.width))
        .clamp(minWidth, maxWidth)
        .toDouble();
    final h = (v.height - (guideFrame.height - guide.height))
        .clamp(minHeight, maxHeight)
        .toDouble();
    return Size(w, h);
  }
}


/// 천단위 콤마(7700 → 7,700).
String dataLabComma(int v) => v.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// 서버 날짜('2027-03-31' / '2027-03-31T..')를 목업 표기('2027. 03. 31')로.
/// 형식이 다르면 원문을 그대로 돌려준다.
String dataLabDotDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
  if (m == null) return raw;
  return '${m[1]}. ${m[2]}. ${m[3]}';
}

/// 마우스를 올렸는지를 [builder]로 넘겨주는 껍데기. 박스 버튼 hover 공통.
/// 커서도 같이 포인터로 바꾼다.
class DataLabHover extends StatefulWidget {
  final Widget Function(bool hovered) builder;

  const DataLabHover({super.key, required this.builder});

  @override
  State<DataLabHover> createState() => _DataLabHoverState();
}

class _DataLabHoverState extends State<DataLabHover> {
  bool _on = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => _on = true),
    onExit: (_) => setState(() => _on = false),
    child: widget.builder(_on),
  );
}

/// 데이터랩 체크 아이콘 — 피그마 `icon_list`를 그대로 그린다.
///
/// 24 기준 좌표: 반지름 12 원 + `M6.5 11.5 L11 16 L18.5 8.5`(stroke 2, 라운드 조인).
/// 체크/미체크가 **모양은 같고 색만 다르다**(다크 197:59376 · 197:59380,
/// 흰 배경 목록 195:29928). 기존 PNG는 밝은 배경용 한 벌뿐이라 다크에서는
/// 켜진 것처럼 보였다 → 색만 갈아끼우도록 직접 그린다.
class DataLabCheck extends StatelessWidget {
  final bool checked;
  final double size;

  /// 어두운 바탕(구매 화면) 위면 true, 흰 바탕(여러 경로 목록)이면 false.
  final bool onDark;

  const DataLabCheck({
    super.key,
    required this.checked,
    this.size = 24,
    this.onDark = true,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _CheckPainter(
        // 다크 미체크는 목업 그대로 gray700(#444) 원 + gray500(#949494) 체크,
        // 흰 배경 미체크는 gray200(#DEDEDE) 원 + 흰 체크다.
        fill: checked
            ? SDSColor.snowliveBlue
            : (onDark ? SDSColor.gray700 : SDSColor.gray200),
        stroke: checked
            ? SDSColor.snowliveWhite
            : (onDark ? SDSColor.gray500 : SDSColor.snowliveWhite),
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  final Color fill;
  final Color stroke;

  _CheckPainter({required this.fill, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, 12 * k, Paint()..color = fill);
    final path = Path()
      ..moveTo(6.5 * k, 11.5 * k)
      ..lineTo(11 * k, 16 * k)
      ..lineTo(18.5 * k, 8.5 * k);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeJoin = StrokeJoin.round
        ..color = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) =>
      old.fill != fill || old.stroke != stroke;
}

/// 앱 공통 로딩 박스(`CustomFullScreenDialog`)와 같은 모양 — 90 정사각,
/// 검정 80%, 라운드 20, 흰 로티. 웹은 `Get.dialog`를 쓰지 않으므로(셸 안쪽
/// Navigator에 붙어 딤이 잘린다) 다이얼로그가 아니라 **위젯으로** 쓴다.
class DataLabLoadingBox extends StatelessWidget {
  const DataLabLoadingBox({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 90,
    height: 90,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: SDSColor.snowliveBlack.withOpacity(0.8),
    ),
    child: Lottie.asset('assets/json/loadings_wht_final.json'),
  );
}

/// 여러 경로 불러오는 중 — 공통 로딩 박스 + (많이 고르면) '경로 불러오는 중 50/150'.
/// 기존 경로 위에 겹쳐 띄운다(조작은 막는다). [total]이 25 이하이거나 받기가 끝나 지도를
/// 그리는 중([done] == [total])이면 숫자 대신 로딩만.
class DataLabRouteLoadingOverlay extends StatelessWidget {
  final int done;
  final int total;
  const DataLabRouteLoadingOverlay({super.key, this.done = 0, this.total = 0});

  @override
  Widget build(BuildContext context) {
    final showCount = total > 25 && done < total;
    return Positioned.fill(
      child: AbsorbPointer(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DataLabLoadingBox(),
              if (showCount) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: SDSColor.snowliveBlack.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '경로 불러오는 중 $done/$total',
                    style: SDSTextStyle.regular.copyWith(
                      fontSize: 13,
                      height: 16 / 13,
                      color: SDSColor.snowliveWhite,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 데이터랩 아이콘(SVG) — Material 아이콘과 같은 모양을 SVG로 둔 것.
///
/// 아이콘 폰트(MaterialIcons)는 배포 빌드마다 쓰는 글자만 남겨 잘리는데 파일
/// 이름이 같아, 예전 폰트가 캐시된 폰에서는 새로 쓴 글자가 빈칸으로 나온다.
/// 이미지 파일은 그 영향을 받지 않아 데이터랩 화면의 아이콘은 이걸 쓴다.
/// [name]은 `assets/imgs/icons/icon_datalab_<name>.svg`.
class DataLabIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;

  /// 데이터랩 전용이 아닌 공용 에셋을 쓸 때 경로(예: 커뮤니티 사진 아이콘).
  final String? asset;
  const DataLabIcon(
    this.name, {
    super.key,
    this.size = 16,
    this.color = SDSColor.snowliveWhite,
    this.asset,
  });

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset ?? 'assets/imgs/icons/icon_datalab_$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// 드롭다운 화살표(⌄) — Material `keyboard_arrow_down_rounded`와 같은 모양.
class DataLabArrowDown extends StatelessWidget {
  final double size;
  final Color color;
  const DataLabArrowDown({
    super.key,
    this.size = 16,
    this.color = SDSColor.snowliveWhite,
  });

  @override
  Widget build(BuildContext context) =>
      DataLabIcon('arrow_down', size: size, color: color);
}

/// 앱 인앱 웹뷰의 서브 헤더(경로 보기·여러 경로 보기) 타이틀 크기 — 바로 위
/// 앱 뒤로가기 바(44)와 한 덩어리로 보이게 더 줄인다.
const double kDataLabInAppTitleSize = 17;

/// 모바일 웹의 서브 헤더(경로 보기·여러 경로 보기) 타이틀 크기 — 웹 공통(20)보다
/// 한 단계 작게 둔다.
const double kDataLabMobileTitleSize = 18;

/// 타블렛 웹의 서브 헤더 타이틀 크기 — 웹 공통 타블렛(24)은 이 화면엔 커서 20.
const double kDataLabTabletTitleSize = 20;

/// 경로 보기·여러 경로 보기 서브 헤더 타이틀 크기. 인앱 17 / 모바일 18 /
/// 타블렛 20 / PC는 null(웹 공통 [webSubPageTitleSize]). 화면 구성은 타블렛도
/// 모바일과 같고 타이틀만 따로 둔다(사용자 확정).
double? dataLabSubHeaderTitleSize(BuildContext context) {
  if (webIsInApp()) return kDataLabInAppTitleSize;
  return switch (context.screenType) {
    WebScreenType.mobile => kDataLabMobileTitleSize,
    WebScreenType.tablet => kDataLabTabletTitleSize,
    WebScreenType.desktop => null,
  };
}

/// 경로 보기·여러 경로 보기 서브 헤더 여백 — 앱 인앱 웹뷰는 앱 바 바로 아래라
/// 위 여백을 8로 줄인다(그 외는 웹 공통 [webSubPagePadding]).
EdgeInsets dataLabSubHeaderPadding(BuildContext context) {
  // 타블렛도 모바일 값(좌우·위 16)을 쓴다 — 경로 화면은 둘이 같은 모양이다.
  final p = context.isDesktop
      ? webSubPagePadding(context, bottom: 16)
      : const EdgeInsets.fromLTRB(16, 16, 16, 16);
  return webIsInApp() ? p.copyWith(top: 8) : p;
}

/// 가로 칩 줄(경로 보기·여러 경로 보기의 지표·턴·반경·배경) — 폭을 넘치면
/// 오른쪽 끝이 점점 투명해지고(그라데이션 마스크) 좌우로 밀어서 본다.
/// 끝까지 밀면 마스크가 사라진다. 마우스로도 끌 수 있다(PC 확인용).
/// 가로 칩 줄(경로 보기·여러 경로 보기의 지표·턴·반경·배경) — 폭을 넘치면
/// 오른쪽 끝이 점점 투명해지고(그라데이션 마스크) 좌우로 밀어서 본다.
/// 끝까지 밀면 마스크가 사라진다. 마우스로도 끌 수 있다(PC 확인용).
class DataLabChipScroller extends StatefulWidget {
  final List<Widget> children;
  final double height;
  final double gap;

  /// 넘칠 때 오른쪽 끝을 흐리게 하는 폭.
  final double fadeWidth;

  const DataLabChipScroller({
    super.key,
    required this.children,
    required this.height,
    this.gap = 8,
    this.fadeWidth = 24,
  });

  @override
  State<DataLabChipScroller> createState() => _DataLabChipScrollerState();
}

class _DataLabChipScrollerState extends State<DataLabChipScroller> {
  final ScrollController _ctrl = ScrollController();
  bool _moreRight = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  void _update() {
    if (!mounted || !_ctrl.hasClients) return;
    final p = _ctrl.position;
    final more = p.pixels < p.maxScrollExtent - 0.5;
    if (more != _moreRight) setState(() => _moreRight = more);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 칩 구성·폭이 바뀌면(탭 전환 등) 넘침 여부를 다시 잰다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    final row = ScrollConfiguration(
      behavior: const _DataLabDragScrollBehavior(),
      child: SingleChildScrollView(
        controller: _ctrl,
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.children.length; i++) ...[
              if (i > 0) SizedBox(width: widget.gap),
              widget.children[i],
            ],
          ],
        ),
      ),
    );
    // 마스크는 항상 씌우고 끝 색만 바꾼다 — 넘침 여부로 ShaderMask를 넣었다
    // 뺐다 하면 그 아래 스크롤 뷰가 새로 만들어져, 끝까지 미는 순간 위치가
    // 0으로 튀어 스와이프가 안 먹었다.
    final fadeEnd = _moreRight ? Colors.transparent : Colors.black;
    return SizedBox(
      height: widget.height,
      // 오른쪽 끝 1px을 잘라 낸다 — 카카오 지도(HTML 플랫폼 뷰) 위에서 마스크가
      // 합성될 때 그 마지막 한 줄에 칩 색이 남아 세로선으로 보였다(360px).
      // 마스크는 끝 2px 전에 이미 투명이라 잘라도 모양은 같다.
      child: ClipRect(
        clipper: const _InsetRightClipper(1),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            colors: [Colors.black, Colors.black, fadeEnd, fadeEnd],
            stops: [
              0,
              ((r.width - widget.fadeWidth) / r.width).clamp(0.0, 1.0),
              ((r.width - 2) / r.width).clamp(0.0, 1.0),
              1,
            ],
          ).createShader(r),
          child: row,
        ),
      ),
    );
  }
}

/// 오른쪽만 [inset]만큼 안쪽으로 자르는 클리퍼.
class _InsetRightClipper extends CustomClipper<Rect> {
  final double inset;
  const _InsetRightClipper(this.inset);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, (size.width - inset).clamp(0.0, size.width), size.height);

  @override
  bool shouldReclip(covariant _InsetRightClipper old) => old.inset != inset;
}

/// 웹 기본 스크롤은 마우스 드래그가 안 된다 — 칩 줄은 끌어서 넘기게 한다.
class _DataLabDragScrollBehavior extends MaterialScrollBehavior {
  const _DataLabDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  Widget buildScrollbar(BuildContext c, Widget child, ScrollableDetails d) =>
      child;
}

/// 지도·궤적 캔버스 위에 뜬 버튼·칩·바의 그림자 — 위성지도처럼 복잡한 배경에서
/// 살짝 떠 보이게 아주 옅게 둔다(0 1px 4px 검정 12%).
const List<BoxShadow> kDataLabMapShadow = [
  BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1)),
];

/// 알약(StadiumBorder) 모양 그대로 [kDataLabMapShadow]를 깐다 — Material 버튼용.
Widget dataLabPillShadow(Widget child) => DecoratedBox(
  decoration: const ShapeDecoration(
    shape: StadiumBorder(),
    shadows: kDataLabMapShadow,
  ),
  child: child,
);

/// 켜진(검정) 알약 테두리 — 검정 바탕과 구분되는 회색 윤곽.
const Color kDataLabPillOnBorder = SDSColor.gray700;

/// 켜고 끄는 알약(지표·턴·반경·배경) 안 글자 — 왼쪽에 작은 체크 아이콘을 붙인다.
/// 꺼짐: 흰 바탕 위 gray400 체크 / 켜짐: 검정 바탕 위 흰 체크.
class DataLabToggleLabel extends StatelessWidget {
  final String label;
  final bool on;
  final double fontSize;
  final double lineHeight;

  /// 체크 아이콘을 붙일지 — 켜고 끄는 토글만. '배경'처럼 패널을 여는 버튼은 뺀다.
  final bool check;
  const DataLabToggleLabel({
    super.key,
    required this.label,
    required this.on,
    required this.fontSize,
    required this.lineHeight,
    this.check = true,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (check) ...[
        DataLabIcon(
          'check',
          size: 13,
          color: on ? SDSColor.snowliveWhite : SDSColor.gray400,
        ),
        const SizedBox(width: 3),
      ],
      Text(
        label,
        style: SDSTextStyle.bold.copyWith(
          fontSize: fontSize,
          height: lineHeight / fontSize,
          color: on ? SDSColor.snowliveWhite : SDSColor.gray900,
        ),
      ),
    ],
  );
}

/// 지도·궤적 캔버스 위 알약 버튼 공통 규격(경로 보기·여러 경로 보기).
const double kDataLabMapPillH = 32;
const double kDataLabMapPillPadH = 12;
const double kDataLabMapPillFont = 13;
const double kDataLabMapPillLineH = 16;

/// 실행 알약(이미지 저장·가이드 등) — 흰 바탕 · gray200 테두리 · 13 bold ·
/// 앞 아이콘(선택) · 옅은 그림자.
class DataLabMapPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  const DataLabMapPill({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
  });

  @override
  Widget build(BuildContext context) => dataLabPillShadow(
    Material(
      color: SDSColor.snowliveWhite,
      shape: const StadiumBorder(side: BorderSide(color: SDSColor.gray200)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Container(
          height: kDataLabMapPillH,
          padding: const EdgeInsets.symmetric(horizontal: kDataLabMapPillPadH),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 2)],
              Text(
                label,
                style: SDSTextStyle.bold.copyWith(
                  fontSize: kDataLabMapPillFont,
                  height: kDataLabMapPillLineH / kDataLabMapPillFont,
                  color: SDSColor.gray900,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 켜고 끄는 알약(지표·턴·반경·배경) — 꺼짐: 흰 바탕 + gray200 테두리 /
/// 켜짐: 검정 바탕 + [kDataLabPillOnBorder] 테두리. 체크 아이콘은 [check].
class DataLabMapToggle extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  final bool check;
  const DataLabMapToggle({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.check = true,
  });

  @override
  Widget build(BuildContext context) => dataLabPillShadow(
    Material(
      color: on ? SDSColor.gray900 : SDSColor.snowliveWhite,
      shape: StadiumBorder(
        side: BorderSide(color: on ? kDataLabPillOnBorder : SDSColor.gray200),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Container(
          height: kDataLabMapPillH,
          padding: const EdgeInsets.symmetric(horizontal: kDataLabMapPillPadH),
          alignment: Alignment.center,
          child: DataLabToggleLabel(
            label: label,
            on: on,
            fontSize: kDataLabMapPillFont,
            lineHeight: kDataLabMapPillLineH,
            check: check,
          ),
        ),
      ),
    ),
  );
}

/// 경로 화면·저장 이미지의 스노우라이브 로고(흰색 가로형) — "스노우라이브 데이터" 홍보용.
/// 위성·어두운 배경 위라 흰 로고에 옅은 그림자를 깔아 밝은 지도에서도 읽히게 한다.
const String kDataLabBrandLogoAsset = 'assets/imgs/logos/snowliveLogo_main_white.png';
const double kDataLabBrandLogoW = 176;
const double kDataLabBrandLogoH = kDataLabBrandLogoW * 33 / 292; // 원본 292×33

class DataLabBrandLogo extends StatelessWidget {
  final double width;

  /// 카카오 지도 위에 놓이는지 — 그렇다면 밝은 일반 지도일 때 검정 로고로 바꾼다([kakaoMapLight]).
  final bool onMap;

  /// 밝은 배경(3D 루트·루트추적) 위 — 항상 검정 로고.
  final bool dark;
  const DataLabBrandLogo({
    super.key,
    this.width = kDataLabBrandLogoW,
    this.onMap = false,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) => dark
      ? _dark()
      : onMap
      ? ValueListenableBuilder<bool>(
          valueListenable: kakaoMapLight,
          builder: (_, light, __) => light ? _dark() : _white(),
        )
      : _white();

  /// 밝은 지도용 — 검정 로고, 그림자 없음.
  Widget _dark() => IgnorePointer(
    child: Image.asset(
      kDataLabBrandLogoAsset,
      width: width,
      color: SDSColor.gray900,
      colorBlendMode: BlendMode.srcIn,
    ),
  );

  Widget _white() => IgnorePointer(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // 그림자: 같은 로고를 검정 35%로 칠해 1px 아래에 흐리게.
        Positioned(
          left: 0,
          top: 1,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
            child: Image.asset(
              kDataLabBrandLogoAsset,
              width: width,
              color: const Color(0x59000000),
              colorBlendMode: BlendMode.srcIn,
            ),
          ),
        ),
        Image.asset(kDataLabBrandLogoAsset, width: width),
      ],
    ),
  );
}

/// 휴대폰 경로 화면의 로고 폭 — 아래쪽이 버튼들로 차 있어 위쪽 버튼 줄 아래 오른쪽에 조금 작게 둔다.
const double kDataLabBrandLogoMobileW = 132;
