import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// 데이터랩 전용 토큰·치수.
///
/// 처음에는 콘텐츠 영역만 어두운 다크 화면이었는데, 숫자·표가 많아 읽기
/// 어려워 **라이트로 돌렸다**(사용자 확정). 색은 되도록 기존 SDS 토큰을
/// 그대로 쓴다. 헤더·사이드바(GNB)는 원래부터 다른 화면과 같은 흰색이다.
///
/// 궤적 캔버스([canvasBg])만 어둡게 남는다 — 3D·위성지도 위라 밝게 하면
/// 궤적 선이 묻힌다.
class DataLabStyle {
  /// 본문 글자색 — 카드/배경이 밝아져 흰색 대신 이 값을 쓴다.
  /// 보조 글자는 [subText]·[dimText] 불투명도를 씌워 쓴다.
  static const Color text = SDSColor.gray900;

  /// 어두운 면(페이지 배경·상단 바·궤적 캔버스) 위 글자.
  static const Color onCanvas = SDSColor.snowliveWhite;
  static const Color onPage = SDSColor.snowliveWhite;

  /// 페이지 배경 — 어두운 단색. 카드만 밝아서 카드가 또렷하게 떠 보인다.
  /// 그라데이션 구조는 남겨 두고 양끝을 같은 색으로 둬 위아래 변화가 없다.
  static const Color pageGradientEnd = SDSColor.gray800;

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [SDSColor.gray800, SDSColor.gray800, pageGradientEnd],
    stops: [0, 0.3066, 1],
  );

  /// 페이지 바탕 단색(그라데이션 시작색) — 상단 고정 바·스크롤 영역처럼
  /// 그라데이션을 깔 수 없는 자리에서 쓴다.
  static const Color pageBg = SDSColor.gray800;

  /// 카드 표면 — 어두운 배경 위에 뜨는 밝은 면.
  static const Color cardBg = SDSColor.snowliveWhite;

  /// 카드 그림자 — **비운다**(사용자 확정). 배경([pageBg])과 카드(흰색)의
  /// 면 대비만으로 충분히 떠 보인다. 목업값은 `0 4 20 rgba(0,0,0,0.08)`.
  static const List<BoxShadow> cardShadow = [];

  /// 카드 테두리 — 그림자를 비운 대신 둘레에 연회색 선을 둔다.
  /// 웹 공통 연회색 라인과 같은 gray100(SDS에 150 단계는 없다).
  static const Color cardBorder = SDSColor.gray100;

  /// 카드 라운드 — 통계 카드 12, '내 라이딩' 리스트 카드 20(목업).
  static const double cardRadius = 12;
  static const double listCardRadius = 20;

  /// 카드 위에 한 단계 더 눌러 앉는 행.
  static const Color rowBg = SDSColor.gray50;
  static const double rowOpacity = 1;

  /// 표 헤더·보조 버튼 바탕.
  static const Color chipBg = SDSColor.gray100;

  /// 어두운 페이지 배경 위에 얹는 알약(상단 필터칩) — 배경(gray800)보다
  /// 한 단계 눌러 깔고 테두리로 윤곽을 잡는다(사용자 확정).
  static const Color chipOnPageBg = SDSColor.gray900;
  static const Color chipOnPageBorder = SDSColor.gray700;

  /// 상단 고정 바 바탕 — 페이지 배경과 같은 색이어야 바가 고정됐을 때
  /// 경계가 안 보인다(사용자 확정).
  static const Color barBg = SDSColor.gray800;

  /// 상단 바 밑단 선 — 배경(gray800)보다 한 단계 **밝은** 회색.
  /// gray900은 거의 검정이라 선이 아니라 그림자처럼 보였다.
  static const Color barLine = SDSColor.gray700;

  /// 상단 필터칩 테두리.
  static const Color chipBorder = SDSColor.gray200;

  /// 표 행의 '경로 보기' 버튼 — 행마다 반복되므로 면으로 채우지 않고
  /// 흰 바탕 + 테두리로 윤곽만 잡는다.
  static const Color rowButtonBg = SDSColor.snowliveWhite;
  static const Color rowButtonBorder = SDSColor.gray200;

  /// 궤적 캔버스 바탕 — 궤적 팝업·여러 경로 팝업이 같이 쓴다(목업 #1D1E1F).
  static const Color canvasBg = Color(0xFF1D1E1F);

  /// 표 행 구분선 — 밝은 바탕이라 연회색 선이다(웹 공통 라인과 같은 gray100).
  static const Color tableLine = SDSColor.gray100;

  /// 박스 버튼 hover 규칙.
  /// - **밝은 바탕**(흰색·gray100·파랑): 바탕 위에 [hoverScrim]을 덮어 살짝 어둡게.
  /// - **어두운 바탕**(#111·#2C2C2C): 더 어두워질 여지가 없다 → 대신 내용(글자)을
  ///   [hoverContentOpacity]까지 죽인다.
  static const Color hoverScrim = Color(0x14000000);
  static const double hoverContentOpacity = 0.55;

  /// 밝은 바탕 버튼의 hover 바탕색.
  static Color hovered(Color base) => Color.alphaBlend(hoverScrim, base);

  /// 보조 설명 글자(그래프 캡션·축 라벨). 밝은 바탕에서는 본문색에
  /// 불투명도를 씌우는 것보다 회색 토큰을 그대로 쓰는 게 또렷하다.
  static const Color subTextColor = SDSColor.gray500;

  /// 본문 보조 텍스트 불투명도(설명 30% / 서브카피 50%).
  static const double dimText = 0.3;
  static const double subText = 0.5;

  /// 콘텐츠 블록 폭. 목업은 900이지만 표 열이 12개라 너무 빡빡해서
  /// 대시보드는 웹 공통 목록 최대폭(1280)을 쓴다 — 좁은 화면에서는
  /// [block]이 알아서 줄인다.
  static const double blockWidth = 900;
  static const double dashboardWidth = 1200;
  static const double paywallCardWidth = 400;
  static const double paywallFormWidth = 392;

  /// 페이지 좌우 여백(웹 공통 가이드).
  static const double pagePadding = 40;

  static const String badgeAsset =
      'assets/imgs/datalab/snowlive_pro_badge.webp';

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

/// 앱 인앱 웹뷰 여부 — 앱이 URL에 붙인 `inapp=1`로 판정한다.
///
/// 해시 라우팅이라 쿼리가 fragment(`#/...?inapp=1`)에 실릴 수 있어 양쪽 모두
/// 확인한다. 셸(`w_web_shell`)의 판정과 같은 규칙이며, 결제 UI 숨김처럼
/// 셸 밖에서도 같은 판정이 필요해 공용 함수로 뺐다.
///
/// 인앱 웹뷰에서는 앱스토어/플레이스토어 정책상 **웹 안에서 직접 결제 UI를
/// 노출하지 않는다** — 결제는 앱이 외부 브라우저로 띄운다. 따라서 결제 버튼·
/// 가격·환불 등 결제 동선은 이 값이 true면 숨긴다.
bool webIsInApp() {
  try {
    final b = Uri.base;
    if (b.queryParameters['inapp'] == '1') return true;
    final frag = b.fragment;
    final qi = frag.indexOf('?');
    if (qi >= 0 &&
        Uri.splitQueryString(frag.substring(qi + 1))['inapp'] == '1') {
      return true;
    }
  } catch (_) {}
  return false;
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
