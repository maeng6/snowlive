import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'dart:math' as math;

import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_routeCanvas_web.dart';
import 'package:com.snowlive/web/view/seasonpass/w_dataLab_style_web.dart';
import 'package:com.snowlive/web/widget/w_web_filter_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_overlay_modal_web.dart';
import 'package:com.snowlive/web/widget/w_web_popup_web.dart';
import 'package:flutter/material.dart';

/// 라이딩 궤적 팝업(피그마 194:29206 / 195:29514).
///
/// 모달은 목업 1021×821을 기준으로 **창 크기를 따라 커진다**([DataLabPopupSize]).
/// 위는 캔버스(#1D1E1F), 아래는 **흰색** 하단바 66(고정) — 늘어난 높이는 캔버스가 먹는다.
/// 하단바: 좌 `라이딩 궤적 ｜ 슬로프명` · 가운데 탭 5개 · 우 배속/가이드.
///
/// 탭 다섯은 모두 기존 공용 위젯을 그대로 쓴다 — 이 팝업은 껍데기다.
const Size _kGuideSize = Size(1021, 821);

/// 폭 상한 — 여러 경로 팝업(1920)과 목업 비율(1021:1157)을 맞춘 값.
const double _kMaxW = 1700;

/// 하단바 글자 크기 — 목업은 12인데 실제 화면에서 작아 보여 키웠다.
/// 탭 알약 폭도 같이 넓혔다(14에서 '루트 트래킹'이 78에 안 들어간다).
const double _kBarFont = 14;

/// 타블렛(목업 197:61284) — 카드 612×670, 캔버스는 **정사각**, 하단바 58.
/// 제목이 하단바가 아니라 **캔버스 좌상단**에 올라가고, 탭도 가운데가 아니라
/// 왼쪽에 붙는다. 닫기는 카드 **아래 중앙**이다.
const double _kTabletBarH = 58;

/// 타블렛 탭 폭 — 목업은 64지만 글자가 14라 '루트 트래킹'이 빠듯하다.
/// PC와 같은 86으로 둔다(좌우 여백이 글자 양옆에 6씩 남는다).
/// 더 넓히면 폭 768짜리 타블렛에서 오른쪽 알약과 부딪힌다.
const double _kTabletTabW = 86;

/// 타블렛에서 카드 좌우로 남길 여백과 캔버스 한 변의 상·하한.
const double _kTabletMargin = 48;
const double _kTabletCanvasMin = 360;
const double _kTabletCanvasMax = 900;

/// 닫기 버튼(48)이 카드 아래에 설 자리.
const double _kCloseGap = 20;
const double _kCloseSize = 48;

/// 하단바 알약 — 배속은 **흰 바탕 + gray100 테두리**, 저장·가이드는 gray100 채움.
/// 글자는 둘 다 gray900이다.
const Color _kPillBorder = SDSColor.gray100;
const Color _kPillSoft = SDSColor.gray100;

/// 비활성 탭 글자색.
const Color _kTabOffText = Color(0xFF949494);

/// 하단바 좌측 제목 구분선 — 토큰 사이 값이라 따로 둔다.
const Color _kTitleDivider = Color(0xFFD9D9D9);

Future<void> showDataLabRoutePopup(
  BuildContext context, {
  required RideDetail detail,
  required String slopeName,
}) {
  return showWebOverlayModal<void>(
    context: context,
    builder: (_, close) =>
        _RoutePopup(detail: detail, slopeName: slopeName, onClose: close),
  );
}

class _RoutePopup extends StatefulWidget {
  final RideDetail detail;
  final String slopeName;
  final void Function([void result]) onClose;

  const _RoutePopup({
    required this.detail,
    required this.slopeName,
    required this.onClose,
  });

  @override
  State<_RoutePopup> createState() => _RoutePopupState();
}

class _RoutePopupState extends State<_RoutePopup> {
  DataLabRouteTab _tab = DataLabRouteTab.route3d;
  double _speed = kDataLabRouteDefaultSpeed;

  /// 배속 메뉴 열림 여부.
  bool _speedMenuOpen = false;

  /// 2D 루트 탭에서 무엇을 저장할지. 영상은 웹에서 만들 수 없어
  /// 고르면 저장 버튼을 숨긴다(앱에서만 가능).
  bool _videoMode = false;

  /// 배속이 의미 있는 탭(재생이 있는 것).
  bool get _speedVisible => dataLabRouteSpeedVisible(_tab);

  /// 타블렛/모바일 — 웹 공통 브레이크포인트(1024).
  bool get _tablet => !context.isDesktop;

  double get _barH => _tablet ? _kTabletBarH : 66;
  double get _tabW => _tablet ? _kTabletTabW : 86;
  double get _pillH => _tablet ? 36 : 38;

  /// 타블렛 카드 — 캔버스를 **정사각**으로 두고 창 크기를 따라 늘고 준다.
  /// 아래 닫기 버튼 자리(48 + 간격)를 높이 계산에서 미리 뺀다.
  Size _tabletSize(BuildContext context) {
    final v = MediaQuery.of(context).size;
    final byW = v.width - _kTabletMargin * 2;
    // 모달이 화면 정중앙에 서므로 닫기 자리는 위아래 **양쪽**에서 빼야 한다.
    final byH = v.height - (_kCloseGap + _kCloseSize + 16) * 2 - _kTabletBarH;
    final canvas = math
        .min(byW, byH)
        .clamp(_kTabletCanvasMin, _kTabletCanvasMax)
        .toDouble();
    return Size(canvas, canvas + _kTabletBarH);
  }

  @override
  Widget build(BuildContext context) {
    final size = _tablet
        ? _tabletSize(context)
        : DataLabPopupSize.of(context, guide: _kGuideSize, maxWidth: _kMaxW);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: DataLabStyle.canvasBg,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Column(
              children: [
                Expanded(child: _canvas()),
                _bottomBar(),
              ],
            ),
          ),
        ),
        // 배속 메뉴가 열려 있으면 바깥 탭으로 닫는다.
        if (_speedMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _speedMenuOpen = false),
            ),
          ),
        if (_speedMenuOpen) _speedMenu(),
        // 닫기 — PC는 모달 바깥 우측 상단, 타블렛은 **카드 아래 중앙**(목업).
        if (_tablet)
          Positioned(
            left: 0,
            right: 0,
            bottom: -(_kCloseGap + _kCloseSize),
            child: Center(child: _closeButton()),
          )
        else
          Positioned(right: -68, top: 0, child: _closeButton()),
      ],
    );
  }

  // ───────────────────────── 캔버스 ─────────────────────────

  /// 타블렛은 제목이 **캔버스 좌상단**에 올라간다(목업 24, 24.5).
  Widget _canvas() => _tablet
      ? Stack(
          children: [
            Positioned.fill(child: _canvasInner()),
            Positioned(left: 24, top: 24, child: _title()),
          ],
        )
      : _canvasInner();

  Widget _canvasInner() => DataLabRouteCanvas(
    detail: widget.detail,
    tab: _tab,
    speed: _speed,
    videoMode: _videoMode,
    onVideoModeChanged: (v) => setState(() => _videoMode = v),
    // 타블렛은 제목을 캔버스 좌상단에 올려 슬로프명이 겹친다.
    showSlopeChip: !_tablet,
  );

  // ───────────────────────── 하단바 ─────────────────────────

  /// 하단바.
  /// - PC: 좌 제목 · **정중앙** 탭 · 우 알약
  /// - 타블렛: 제목은 캔버스 좌상단으로 빠지고, 탭이 **왼쪽**에 붙는다(목업)
  Widget _bottomBar() {
    if (_tablet) {
      return Container(
        height: _barH,
        color: SDSColor.snowliveWhite,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(children: [_tabs(), const Spacer(), ..._barActions()]),
      );
    }
    return Container(
      height: _barH,
      color: SDSColor.snowliveWhite,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 24),
              child: _title(),
            ),
          ),
          _tabs(),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 13),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _barActions(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 하단바 오른쪽 — 이미지 저장(2D·이미지일 때) · 배속 · 가이드.
  List<Widget> _barActions() => [
    // 2D 루트에서 '영상'을 고르면 저장 버튼을 숨긴다 —
    // 웹에서는 영상을 만들 수 없다(앱 전용).
    if (_tab == DataLabRouteTab.route2d && !_videoMode) ...[
      _pill('이미지 저장', _kPillSoft, _saveImage),
      const SizedBox(width: 8),
    ],
    if (_speedVisible) ...[_speedDropdown(), const SizedBox(width: 8)],
    _pill('가이드', _kPillSoft, _openGuide),
  ];

  /// 제목 `라이딩 궤적 ｜ 슬로프명`.
  /// PC는 흰 하단바 위라 검정 16, 타블렛은 **어두운 캔버스 위**라 흰색이다
  /// (목업 13이지만 같은 바의 탭·알약이 14라 14로 맞췄다).
  Widget _title() => Row(
    children: [
      Text(
        '라이딩 궤적',
        style: SDSTextStyle.bold.copyWith(
          fontSize: _tablet ? _kBarFont : 16,
          color: _tablet ? SDSColor.snowliveWhite : SDSColor.gray900,
        ),
      ),
      Container(
        width: 1,
        height: 11,
        margin: EdgeInsets.symmetric(horizontal: _tablet ? 10 : 14),
        color: _kTitleDivider,
      ),
      Text(
        widget.slopeName,
        style: SDSTextStyle.bold.copyWith(
          fontSize: _tablet ? _kBarFont : 16,
          color: _tablet ? SDSColor.snowliveWhite : SDSColor.gray900,
        ),
      ),
    ],
  );

  /// 탭 5개 — 목업은 402×40 안에 78×32짜리 다섯.
  /// **컨테이너 배경은 없다**(하단바와 같은 흰색). 활성 탭만 검정 알약이다.
  Widget _tabs() => SizedBox(
    height: _pillH + 8,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final t in DataLabRouteTab.values) ...[
            if (t != DataLabRouteTab.values.first) const SizedBox(width: 1),
            _tabItem(t),
          ],
        ],
      ),
    ),
  );

  Widget _tabItem(DataLabRouteTab t) {
    final on = t == _tab;
    return DataLabHover(
      builder: (hovered) => InkWell(
        onTap: () => setState(() => _tab = t),
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: _tabW,
          height: _pillH,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? SDSColor.snowliveBlack : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            kDataLabRouteTabLabels[t]!,
            style: (on ? SDSTextStyle.bold : SDSTextStyle.regular).copyWith(
              fontSize: _kBarFont,
              height: 18 / _kBarFont,
              // 활성(검정 알약)은 글자를 죽이고, 비활성은 흰 바탕 위 회색
              // 글자라 반대로 진해지게 한다 — 둘 다 "조금 어두워지는" 쪽이다.
              color: on
                  ? SDSColor.snowliveWhite.withOpacity(
                      hovered ? DataLabStyle.hoverContentOpacity : 1,
                    )
                  : (hovered ? SDSColor.gray700 : _kTabOffText),
            ),
          ),
        ),
      ),
    );
  }

  /// 배속 — 생김새는 웹 공통 드롭다운 패널([WebFilterDropdownPanel])을 그대로 쓰되,
  /// **팝업 Stack 안에 직접** 올린다. 공통 `showWebFilterMenu`는 앵커에 붙는
  /// CompositedTransformFollower를 쓰는데, 이 팝업은 별도 Overlay 레이어라
  /// 앵커 연결이 끊겨 패널이 아예 그려지지 않는다(showWhenUnlinked: false).
  Widget _speedDropdown() => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: () => setState(() => _speedMenuOpen = !_speedMenuOpen),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: _pillH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          // 밝은 바탕이라 바탕을 살짝 어둡게 해서 hover를 표시한다.
          color: hovered
              ? DataLabStyle.hovered(SDSColor.snowliveWhite)
              : SDSColor.snowliveWhite,
          border: Border.all(color: _kPillBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _speedLabel(_speed),
              style: SDSTextStyle.regular.copyWith(
                fontSize: _kBarFont,
                height: 18 / _kBarFont,
                color: SDSColor.gray900,
              ),
            ),
            const SizedBox(width: 6),
            // 화살표는 검정 원 안의 흰 ∨(목업 16×16).
            Container(
              width: 16,
              height: 16,
              decoration: const BoxDecoration(
                color: SDSColor.snowliveBlack,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 12,
                color: SDSColor.snowliveWhite,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static String _speedLabel(double v) =>
      '${v == v.roundToDouble() ? v.round() : v}x';

  /// 배속 메뉴 — 하단바 바로 위, 배속 칩 쪽에 붙는다.
  Widget _speedMenu() => Positioned(
    right: 92,
    bottom: _barH + 8,
    child: WebFilterDropdownPanel<double>(
      title: '재생 속도',
      values: kDataLabRouteSpeeds,
      labelOf: (v) => '${_speedLabel(v)} 배속',
      minWidth: 120,
      onPick: (v) => setState(() {
        _speed = v;
        _speedMenuOpen = false;
      }),
    ),
  );

  Widget _pill(String label, Color bg, VoidCallback onTap) => DataLabHover(
    builder: (hovered) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: _pillH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // 밝은 바탕이라 바탕을 살짝 어둡게 해서 hover를 표시한다.
          color: hovered ? DataLabStyle.hovered(bg) : bg,
          border: Border.all(color: hovered ? DataLabStyle.hovered(bg) : bg),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: SDSTextStyle.regular.copyWith(
            fontSize: _kBarFont,
            height: 18 / _kBarFont,
            color: SDSColor.gray900,
          ),
        ),
      ),
    ),
  );

  /// 닫기 — 모달 카드 **바깥**이라 Material 조상이 없다. InkWell을 쓰려면
  /// 자기 Material을 들고 있어야 한다(없으면 "No Material widget found"로 터짐).
  /// 닫기 — 목업은 **흰 원 + 검정 X**다. 모달 카드 바깥이라 Material 조상이
  /// 없으므로 자기 Material을 들고 있어야 한다.
  Widget _closeButton() => Material(
    color: SDSColor.snowliveWhite,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: widget.onClose,
      child: const SizedBox(
        width: 48,
        height: 48,
        child: Icon(Icons.close, size: 22, color: SDSColor.gray900),
      ),
    ),
  );

  // ───────────────────────── 액션 ─────────────────────────

  /// 조작법 — 3D 뷰의 도움말(i) 말풍선에 있던 내용 그대로.
  Future<void> _openGuide() => showWebBoxPopup(
    context: context,
    title: '조작 방법',
    message:
        'alt + 휠 = 줌인·줌아웃\n'
        'alt + 드래그 = 회전\n'
        '더블클릭 = 원위치',
    primaryLabel: '확인',
    filledPrimary: false,
  );

  void _saveImage() {
    // 이미지 저장은 기존 공용 경로(ride_image_save)를 그대로 쓴다 — 다음 단계에서
    // 캔버스 캡처 키를 연결한다.
    showWebBoxPopup(
      context: context,
      title: '이미지 저장',
      message: '캔버스 캡처 연결은 다음 단계에서 붙입니다.',
      primaryLabel: '확인',
      filledPrimary: false,
    );
  }
}
