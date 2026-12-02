import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 데이터랩 전용 다크 토큰·치수.
///
/// 웹에서 콘텐츠 영역이 어두운 화면은 데이터랩뿐이라 전역 디자인 시스템에
/// 올리지 않고 이 화면군에서만 쓴다. 헤더·사이드바(GNB)는 다른 화면과 같은
/// 흰색 그대로다 — 어두워지는 건 콘텐츠 영역뿐이다.
///
/// 색은 되도록 기존 SDS 토큰을 그대로 쓴다(#111111=gray900, #222222=gray800,
/// #3D83ED=snowliveBlue). 토큰으로 못 덮는 건 [chipBg] 하나다.
class DataLabStyle {
  /// 페이지 배경 — 위 #111111을 30.66%까지 유지하다가 아래 #222222로.
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [SDSColor.gray900, SDSColor.gray900, SDSColor.gray800],
    stops: [0, 0.3066, 1],
  );

  /// 카드 표면(#222222).
  static const Color cardBg = SDSColor.gray800;

  /// 카드 위에 한 단계 더 눌러 앉는 행 — #111111을 50%로 깐다.
  static const Color rowBg = SDSColor.gray900;
  static const double rowOpacity = 0.5;

  /// 표 헤더·보조 버튼 바탕. gray900과 gray800 사이라 토큰이 없다.
  static const Color chipBg = Color(0xFF1B1B1B);

  /// 상단 필터칩 테두리(목업 #444).
  static const Color chipBorder = Color(0xFF444444);

  /// 표 행의 '경로 보기' 버튼 — 카드(#222)보다 한 단계 밝다(목업 #2C2C2C).
  static const Color rowButtonBg = Color(0xFF2C2C2C);

  /// 궤적 캔버스 바탕 — 궤적 팝업·여러 경로 팝업이 같이 쓴다(목업 #1D1E1F).
  static const Color canvasBg = Color(0xFF1D1E1F);

  /// 표 행 구분선 — 흰색이 아니라 **검정 20%**다(목업 방식).
  static const Color tableLine = Color(0x33000000);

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

  static const String badgeAsset = 'assets/imgs/datalab/snowlive_pro_badge.webp';

  /// 동의 체크 — 온보딩 약관과 같은 에셋을 쓴다.
  /// 미체크 에셋은 밝은 배경용(연회색 원)이라 다크 위에서는 체크된 것처럼
  /// 보인다 → [uncheckedOpacity]로 눌러서 어두운 회색 원으로 보이게 한다.
  static const String checkOnAsset = 'assets/imgs/icons/icon_check_filled.png';
  static const String checkOffAsset =
      'assets/imgs/icons/icon_check_unfilled.png';
  static const double uncheckedOpacity = 0.22;

  /// 배지 원본(600 캔버스)은 그림 둘레에 여백이 있다. 피그마도 150.15%로
  /// 확대해 중앙을 잘라 쓰므로 같은 비율로 맞춘다.
  static const double badgeZoom = 1.5015;

  /// 블록을 가운데 두되 **자식이 블록 폭을 꽉 채우게** 한다.
  /// ConstrainedBox만 쓰면 maxWidth만 걸려서 텍스트·버튼이 제 폭으로 줄고
  /// 가운데로 쏠린다(타이틀이 가운데 정렬돼 보이던 원인).
  static Widget block({required Widget child, double width = blockWidth}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final w =
              constraints.maxWidth < width ? constraints.maxWidth : width;
          return Center(child: SizedBox(width: w, child: child));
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
  static Size of(BuildContext context,
      {required Size guide, required double maxWidth}) {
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
    RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// 서버 날짜('2027-03-31' / '2027-03-31T..')를 목업 표기('2027. 03. 31')로.
/// 형식이 다르면 원문을 그대로 돌려준다.
String dataLabDotDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
  if (m == null) return raw;
  return '${m[1]}. ${m[2]}. ${m[3]}';
}
