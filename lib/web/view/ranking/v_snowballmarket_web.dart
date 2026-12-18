import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_snowball.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/web/routes/routes_web.dart';
import 'package:com.snowlive/web/view/ranking/w_snowball_item_sheet_web.dart';
import 'package:com.snowlive/web/view/ranking/w_snowball_web_common.dart';
import 'package:com.snowlive/web/viewmodel/ranking/vm_snowball_web.dart';
import 'package:com.snowlive/web/widget/w_network_image_web.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 웹 눈송이 상점 홈 — `#/snowball-market`.
/// 앱 [SnowballMarketHomeView]와 동일한 구성·문구·애셋을 세로(폰) 레이아웃으로 재현.
/// 순서: 히어로 → 브랜드 미션 → 내가 획득한 눈송이 → 참여 가능한 게임 → 수령 가능한 경품
/// (그리드, '참여 방법' 시트) → 함께 하는 브랜드 → 안내사항.
///
/// 앱과 다른 점은 하단 버튼 하나다. 웹에는 `눈송이 pay`가 없고 `눈송이 상점 참여하기`가
/// 스노우라이브 앱으로 보낸다(눈송이는 앱에서 라이브를 켜야 모인다).
class SnowballMarketHomeViewWeb extends StatefulWidget {
  const SnowballMarketHomeViewWeb({super.key});

  @override
  State<SnowballMarketHomeViewWeb> createState() =>
      _SnowballMarketHomeViewWebState();
}

/// 본문 영역이 이 폭 이상이면 넓은 화면 배치, 미만이면 앱과 같은 폰 배치.
/// (화면 폭이 아니라 GNB를 뺀 본문 폭 기준이라 사이드바가 있어도 맞게 갈린다.)
const double _kWideBreakpoint = 960;
const double _kWideMaxWidth = 1120;
const double _kWidePad = 32;

class _SnowballMarketHomeViewWebState extends State<SnowballMarketHomeViewWeb> {
  final SnowballShopViewModelWeb vm = Get.find<SnowballShopViewModelWeb>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await vm.fetchHome();
    await vm.fetchUserRecords();
    await vm.fetchSponsors(); // 게스트도 브랜드가 보이도록 공개 엔드포인트로 별도 로드
    // 경품 그리드(일반 상점 목록) 첫 페이지 — 앱 홈과 같은 조건.
    await vm.fetchShop(isTierOnly: false, isForMission: false);
  }

  /// 스크롤 끝에 가까워지면 경품 다음 페이지를 이어 받는다(앱 `_onScroll`과 동일).
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200 &&
        vm.hasMore &&
        !vm.isMoreLoading.value) {
      vm.fetchNextPageShop();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= _kWideBreakpoint;
      return _buildScaffold(wide);
    });
  }

  /// 마지막 빌드 기준 넓은 화면 배치 여부(참여 방법을 팝업/바텀시트 중 무엇으로 띄울지).
  bool _wide = false;

  Widget _buildScaffold(bool wide) {
    _wide = wide;
    return SnowballPhoneScaffold(
      maxWidth: wide ? _kWideMaxWidth : kSnowballPhoneWidth,
      // 웹(넓은 화면)은 GNB로 이동하므로 뒤로가기 버튼을 두지 않는다.
      showBack: !wide,
      // 넓은 화면은 참여 버튼을 본문(내가 획득한 눈송이 옆)에 두고 하단 고정 바는 없앤다.
      bottomBar: wide
          ? null
          : Obx(() => vm.canEnterShop ? _bottomBar() : const SizedBox.shrink()),
      child: Obx(() {
        // 상점 공개 게이트 — 어드민 설정(Firestore)이 로드될 때까지 로딩, 이후 입장 판정.
        if (!vm.marketLoaded) {
          return const Center(
            child: SizedBox(width: 24, height: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white54)),
          );
        }
        if (!vm.canEnterShop) {
          return _closedState(!vm.shopOpen
              ? '아직 눈송이 상점이 열리지 않았어요.'
              : '이 계정은 아직 눈송이 상점 이용 대상이 아니에요.');
        }
        if (vm.isLoading.value && vm.summary.isEmpty) {
          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white54),
            ),
          );
        }
        return RefreshIndicator(
          color: Colors.white,
          backgroundColor: SDSColor.snowliveBlue,
          onRefresh: _load,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView(
              padding: EdgeInsets.only(top: wide ? 40 : 8, bottom: 24),
              children: wide ? _wideChildren() : [
                _hero(),
                const SizedBox(height: 20),
                // 어드민에서 '브랜드 미션 노출'을 끄면 이 영역 전체를 숨긴다.
                Obx(() => vm.brandMissionVisible
                    ? _brandMissionSection()
                    : const SizedBox.shrink()),
                const SizedBox(height: 48),
                _myRecordsSection(),
                const SizedBox(height: 48),
                _prizeSection(),
                const SizedBox(height: 96),
                _sponsorSection(),
                const SizedBox(height: 60),
                _noticeSection(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ── 넓은 화면 배치
  // 1행: 히어로(폰 폭 그대로) | 내가 획득한 눈송이 + 참여 버튼
  // 2행: 브랜드 미션 카드(가로) → 게임·경품 6열 → 브랜드 4열 → 안내사항
  List<Widget> _wideChildren() {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: _kWidePad),
        // 오른쪽 패널을 히어로와 같은 높이로 늘려 위아래 끝을 맞춘다
        // (패널 안에서 참여 버튼은 맨 아래 = 히어로 일러스트 하단과 같은 선).
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: kSnowballPhoneWidth, child: _hero()),
            const SizedBox(width: 40),
            Expanded(child: _wideSidePanel()),
          ]),
        ),
      ),
      Obx(() => vm.brandMissionVisible
          ? Padding(
              padding: const EdgeInsets.fromLTRB(_kWidePad, 72, _kWidePad, 0),
              child: _brandMissionWide(),
            )
          : const SizedBox.shrink()),
      const SizedBox(height: 72),
      _prizeSection(columns: 6, hPad: _kWidePad),
      const SizedBox(height: 96),
      _sponsorSection(columns: 4, hPad: _kWidePad),
      const SizedBox(height: 60),
      _noticeSection(hPad: _kWidePad),
      const SizedBox(height: 48),
    ];
  }

  /// 넓은 화면 첫 줄 오른쪽 패널: 내가 획득한 눈송이 → 참여 방법 3단계 → 참여 버튼.
  Widget _wideSidePanel() {
    Widget step(String n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12), shape: BoxShape.circle),
              child: Text(n,
                  style: SDSTextStyle.bold.copyWith(fontSize: 12, color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: SDSTextStyle.regular
                      .copyWith(fontSize: 14, color: Colors.white.withOpacity(0.8))),
            ),
          ]),
        );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141F30),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      padding: const EdgeInsets.all(32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _myRecordsSection(wide: true),
        const SizedBox(height: 32),
        Divider(height: 1, color: Colors.white.withOpacity(0.08)),
        const SizedBox(height: 28),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('참여 방법',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _openGuideSheet,
              child: Text('자세히',
                  style: SDSTextStyle.bold
                      .copyWith(fontSize: 13, color: Colors.white.withOpacity(0.6))),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        step('1', '스노우라이브 앱에서 라이브를 켜요.'),
        step('2', '휘닉스 파크를 달리며 하얀·황금 눈송이를 모아요.'),
        step('3', '호크 리프트 옆 눈송이 상점에서 경품으로 교환해요.'),
        const Spacer(),
        const SizedBox(height: 24),
        _joinButton(),
      ]),
    );
  }

  /// 넓은 화면용 브랜드 미션: 왼쪽 문구·버튼, 오른쪽 배너.
  Widget _brandMissionWide() {
    return Container(
      decoration:
          BoxDecoration(color: const Color(0xFF18273E), borderRadius: BorderRadius.circular(16)),
      padding: const EdgeInsets.all(32),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('브랜드 미션',
                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('주어진 미션을 빠르게 완수하고,\n25/26 신상 의류의 주인이 될 기회를 잡아라!',
                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 15, height: 1.5)),
            const SizedBox(height: 24),
            SizedBox(width: 240, child: _brandMissionButton()),
          ]),
        ),
        const SizedBox(width: 32),
        SizedBox(
          width: 420,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _goBrand,
              child: _img('brand_banner', 'icon_snowballshop_store_brand.png'),
            ),
          ),
        ),
      ]),
    );
  }

  // ── 입장 불가/준비중 상태
  Widget _closedState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(snowAsset('icon_snb_nodata.png'), width: 72, height: 72,
              errorBuilder: (_, __, ___) => const Icon(Icons.ac_unit, color: Colors.white38, size: 56)),
          const SizedBox(height: 14),
          Text(message,
              textAlign: TextAlign.center,
              style: SDSTextStyle.regular.copyWith(color: Colors.white.withOpacity(0.8), fontSize: 15, height: 1.5)),
        ]),
      ),
    );
  }

  // ── 어드민 이미지 오버라이드 헬퍼 ──
  /// 영역 키 오버라이드(Firestore)가 있으면 그 URL, 없으면 번들 에셋 ImageProvider.
  ImageProvider _imgProvider(String key, String asset) {
    final url = vm.imgUrl(key);
    return url != null ? NetworkImage(url) : AssetImage(snowAsset(asset));
  }

  /// 오버라이드 반영 이미지 위젯. images 맵 변경 시 갱신되도록 Obx로 감싼다.
  Widget _img(String key, String asset, {double? width, double? height, BoxFit? fit}) {
    return Obx(() {
      final url = vm.imgUrl(key);
      return url != null
          ? Image.network(url, width: width, height: height, fit: fit)
          : Image.asset(snowAsset(asset), width: width, height: height, fit: fit);
    });
  }

  /// 하얀/황금 눈송이(색상 한글 '하얀'=하얀, 그 외=황금). 오버라이드 반영.
  Widget _ball(String? color, {double? height}) => _img(
        color == '하얀' ? 'white_ball' : 'gold_ball',
        color == '하얀' ? kWhiteBall : kGoldBall,
        height: height,
      );

  // ── 상단 히어로(일러스트 + 타이틀 + 잔량 + 황금 공지)
  Widget _hero() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _img('hero_bg', 'img_snowballshop_store.png',
            width: double.infinity, fit: BoxFit.fitWidth),
        Positioned(
          top: 16,
          left: 0,
          right: 0,
          child: Center(
            child: _img('hero_title', 'icon_snowballshop_store_title.png',
                height: 95),
          ),
        ),
        Positioned(
          top: 118,
          left: 0,
          right: 0,
          child: Center(
            child: Text('휘닉스 파크에서 눈송이를 찾아라!',
                style: SDSTextStyle.bold.copyWith(fontSize: 15, color: Colors.white)),
          ),
        ),
        Positioned(
          top: 154,
          left: 0,
          right: 0,
          child: SnowballBalancePills(white: vm.whiteRemaining, gold: vm.goldRemaining),
        ),
        Positioned(
          bottom: -10,
          left: 0,
          right: 0,
          child: Obx(() {
            final data = vm.goldNotice.value;
            final ment = (data?['ment'] as String?) ?? '';
            if (data == null || data.isEmpty || ment.isEmpty) {
              return Center(
                child: Text('황금 눈송이 소식이 아직 없네요..',
                    style: SDSTextStyle.regular.copyWith(color: Colors.white, fontSize: 13)),
              );
            }
            return Center(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.only(left: 50),
                  child: _img('gold_bubble', 'icon_snowballshop_bubble.png', width: 17),
                ),
                IntrinsicWidth(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    decoration: BoxDecoration(
                        color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: Text(ment,
                        style: SDSTextStyle.bold
                            .copyWith(color: SDSColor.snowliveBlack, fontSize: 13)),
                  ),
                ),
              ]),
            );
          }),
        ),
      ],
    );
  }

  // ── 브랜드 미션
  Widget _brandMissionSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(children: [
        const SizedBox(height: 60),
        const Text('브랜드 미션',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        Text('주어진 미션을 빠르게 완수하고,',
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13)),
        Text('25/26 신상 의류의 주인이 될 기회를 잡아라!',
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13)),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _goBrand,
          child: _img('brand_banner', 'icon_snowballshop_store_brand.png'),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 20, left: 40, right: 40),
          child: SizedBox(width: double.infinity, child: _brandMissionButton()),
        ),
      ]),
    );
  }

  Widget _brandMissionButton() {
    return ElevatedButton(
      onPressed: _goBrand,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('브랜드 미션 보러가기',
            style: SDSTextStyle.extraBold.copyWith(color: Colors.black, fontSize: 13)),
        _img('brand_arrow', 'icon_snowballshop_arrow_b.png', width: 16, height: 16),
      ]),
    );
  }

  Future<void> _goBrand() async {
    await vm.fetchMissionStatus();
    Get.toNamed(WebRoutes.snowballMarketBrand);
  }

  // ── 내가 획득한 눈송이(최대 3개 + 새로고침/자세히)
  Widget _myRecordsSection({bool wide = false}) {
    return Column(
        crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
      const Text('내가 획득한 눈송이',
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 16),
        child: Obx(() {
          final records = vm.userSnowballRecords;
          final preview = records.take(3).toList();
          return Column(children: [
            if (preview.isEmpty)
              _recordBox(null)
            else
              for (final r in preview) ...[_recordBox(r), const SizedBox(height: 8)],
            const SizedBox(height: 12),
            Row(
                mainAxisAlignment: wide ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: [
              ElevatedButton(
                onPressed: () async {
                  await vm.fetchUserRecords();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C899D),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text('새로고침',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13)),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: _showRecordsDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text('자세히 보기',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 13)),
              ),
            ]),
          ]);
        }),
      ),
    ]);
  }

  Widget _recordBox(SnowballRecord? r) {
    final empty = r == null;
    String timeText = '';
    if (!empty) {
      final dt = DateTime.tryParse(r.passTime ?? '') ?? DateTime.now();
      timeText =
          '${dt.month.toString().padLeft(2, '0')}.${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        image: DecorationImage(
            image: _imgProvider('record_box_bg', 'icon_snowballshop_store_box_1.png'),
            fit: BoxFit.cover),
      ),
      child: Row(children: [
        if (!empty)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _ball(r.color, height: 20),
          ),
        Expanded(
          child: Text(
            empty
                ? '아직 획득한 눈송이가 없어요!'
                : '${r.slopeName}에서 ${r.color} 눈송이 1개 획득',
            style: SDSTextStyle.regular.copyWith(color: SDSColor.snowliveBlack, fontSize: 14),
          ),
        ),
        if (!empty)
          Text(timeText,
              style: SDSTextStyle.regular
                  .copyWith(color: SDSColor.snowliveBlack.withOpacity(0.4), fontSize: 12)),
      ]),
    );
  }

  void _showRecordsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('내가 획득한 눈송이',
                  style: SDSTextStyle.bold.copyWith(fontSize: 16, color: SDSColor.gray900)),
              const SizedBox(height: 16),
              Flexible(
                child: Obx(() {
                  final records = vm.userSnowballRecords;
                  if (records.isEmpty) {
                    return Center(
                      child: Text('아직 획득한 눈송이가 없어요',
                          style:
                              SDSTextStyle.regular.copyWith(color: SDSColor.gray500, fontSize: 14)),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final r = records[i];
                      final dt = DateTime.tryParse(r.passTime ?? '') ?? DateTime.now();
                      final f =
                          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';
                      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _ball(r.color, height: 20),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r.slopeName}에서 ${r.color} 눈송이 1개를 획득했습니다.',
                                style: SDSTextStyle.regular
                                    .copyWith(color: SDSColor.gray900, fontSize: 14)),
                            Text(f,
                                style: SDSTextStyle.regular
                                    .copyWith(color: SDSColor.gray500, fontSize: 13)),
                          ]),
                        ),
                      ]);
                    },
                  );
                }),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ── 참여 가능한 게임 → 수령 가능한 경품 (앱과 동일)
  // 현장에서 눈송이 페이로 결제하고 참여하는 게임(`is_field_game`)과 경품을 구역으로 나눈다.
  // '참여 방법' 링크는 첫 구역 타이틀 줄 오른쪽. 게임이 없으면 게임 구역을 숨기고 링크는 경품 구역으로.
  Widget _prizeSection({int columns = 3, double hPad = 16}) {
    return Obx(() {
      final hasGames = vm.shopItems.any((e) => e.isGame);
      final showGames = hasGames || vm.isLoading.value;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (showGames) ...[
          _itemSection('참여 가능한 게임', games: true, columns: columns, hPad: hPad, guideLink: true),
          const SizedBox(height: 32),
        ],
        _itemSection('수령 가능한 경품',
            games: false, columns: columns, hPad: hPad, guideLink: !showGames),
      ]);
    });
  }

  Widget _itemSection(String title,
      {required bool games, required int columns, required double hPad, bool guideLink = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          if (guideLink) _guideLink(),
        ]),
        const SizedBox(height: 16),
        _prizeGrid(columns, games: games),
      ]),
    );
  }

  Widget _guideLink() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openGuideSheet,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Text('참여 방법',
                style: SDSTextStyle.bold
                    .copyWith(fontSize: 13, color: Colors.white.withOpacity(0.7))),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: Colors.white.withOpacity(0.7)),
          ]),
        ),
      ),
    );
  }

  Widget _prizeGrid(int columns, {required bool games}) {
    return Obx(() {
      final items = vm.shopItems.where((e) => e.isGame == games).toList();
      if (vm.isLoading.value && items.isEmpty) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white54)),
          ),
        );
      }
      if (items.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text(games ? '준비 중인 게임이 없어요' : '준비 중인 경품이 없어요',
                style: SDSTextStyle.regular
                    .copyWith(fontSize: 14, color: Colors.white.withOpacity(0.6))),
          ),
        );
      }
      return Column(children: [
        // 고정 비율 그리드 대신 줄마다 내용 높이에 맞춘다(앱과 동일, 빈 여백 방지).
        for (var i = 0; i < items.length; i += columns) ...[
          if (i > 0) const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var c = 0; c < columns; c++) ...[
              if (c > 0) SizedBox(width: columns > 3 ? 16 : 10),
              Expanded(
                child: i + c < items.length ? _prizeCard(items[i + c]) : const SizedBox.shrink(),
              ),
            ],
          ]),
        ],
        // 다음 페이지 로딩 표시는 마지막(경품) 구역에만.
        if (!games && vm.isMoreLoading.value)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white54)),
            ),
          ),
      ]);
    });
  }

  /// 그리드 한 칸: 정사각 이미지 + 상품명 + 눈송이 가격(하얀·황금, 둘 다 0이면 숨김).
  /// 잔여 수량은 앱처럼 숨기고, 품절이면 어둡게 덮는다.
  Widget _prizeCard(SnowballShopItem item) {
    final soldOut = item.itemCount == 0;
    Widget price(String asset, int n) => Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(snowAsset(asset), height: 12),
          const SizedBox(width: 4),
          Text('$n',
              style: SDSTextStyle.regular
                  .copyWith(fontSize: 12, color: Colors.white.withOpacity(0.7))),
        ]);
    return MouseRegion(
      cursor: soldOut ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: soldOut ? null : () => _openPrize(item),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(fit: StackFit.expand, children: [
                Container(color: Colors.white),
                WebNetworkImage(
                  url: item.imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  fallback:
                      Image.asset('assets/imgs/imgs/img_flea_default.png', fit: BoxFit.cover),
                ),
                if (soldOut) Container(color: SDSColor.sBlue900.withOpacity(0.8)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(item.name ?? '상품 이름',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: SDSTextStyle.bold.copyWith(fontSize: 12, color: Colors.white)),
          if (item.hasPrice) ...[
            const SizedBox(height: 4),
            Row(children: [
              if (item.whitePrice > 0) price(kWhiteBall, item.whitePrice),
              if (item.whitePrice > 0 && item.goldPrice > 0) const SizedBox(width: 8),
              if (item.goldPrice > 0) price(kGoldBall, item.goldPrice),
            ]),
          ],
        ]),
      ),
    );
  }

  /// 목록이 갱신됐을 수 있으니 최신 수량으로 다시 확인한 뒤 상세·교환 시트를 띄운다(앱과 동일).
  void _openPrize(SnowballShopItem item) {
    final latest = vm.shopItems.firstWhereOrNull((u) => u.snowballItemId == item.snowballItemId);
    if ((latest?.itemCount ?? 0) == 0) return;
    showSnowballItemSheetWeb(context, latest!);
  }

  /// '참여 방법' → 눈송이 모으기 / 눈송이 상점 이용하기 안내 시트(앱 `_openGuideBottomSheet`).
  /// 넓은 화면은 가운데 팝업(두 카드 가로 배치), 폰 배치는 앱처럼 바텀시트.
  void _openGuideSheet() {
    if (_wide) {
      showDialog(
        context: context,
        barrierColor: Colors.black.withOpacity(0.6),
        builder: (ctx) => Dialog(
          backgroundColor: const Color(0xFF0F1A2B),
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  const SizedBox(width: 40),
                  Expanded(
                    child: Text('눈송이 상점 참여 방법',
                        textAlign: TextAlign.center,
                        style: SDSTextStyle.bold.copyWith(color: Colors.white, fontSize: 18)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(Icons.close, color: Colors.white.withOpacity(0.7), size: 22),
                    splashRadius: 20,
                  ),
                ]),
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: _guideCollectBox()),
                    const SizedBox(width: 16),
                    Expanded(child: _guideUseBox()),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
      return;
    }

    final maxH = MediaQuery.of(context).size.height * 0.85;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: kSnowballPhoneWidth, maxHeight: maxH),
      builder: (_) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0F1A2B),
            borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 12),
              Container(
                height: 4,
                width: 36,
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 20),
              Text('눈송이 상점 참여 방법',
                  style: SDSTextStyle.bold.copyWith(color: Colors.white, fontSize: 18)),
              const SizedBox(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(children: [
                    _guideCollectBox(),
                    const SizedBox(height: 16),
                    _guideUseBox(),
                  ]),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  // 참여 방법 안내 카드(앱 `_openGuideBottomSheet`와 같은 문구·애셋).
  Widget _guideBox(List<Widget> children) => Container(
        width: double.infinity,
        decoration:
            BoxDecoration(color: const Color(0xFF18273E), borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
        child: Column(children: children),
      );

  Widget _guideTitle(String t) =>
      Text(t, style: SDSTextStyle.bold.copyWith(color: Colors.white, fontSize: 16));

  Widget _guideBody(String t, {bool accent = false}) => Text(t,
      textAlign: TextAlign.center,
      style: SDSTextStyle.regular.copyWith(
          fontSize: 13, color: accent ? const Color(0xFFBDD7FF) : Colors.white.withOpacity(0.6)));

  Widget _guideCollectBox() => _guideBox([
        SizedBox(
          height: 100,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _img('collect_white_ball', kWhiteBall, height: 60),
            const SizedBox(width: 6),
            _img('collect_gold_ball', kGoldBall, height: 60),
          ]),
        ),
        const SizedBox(height: 16),
        _guideTitle('눈송이 모으기'),
        const SizedBox(height: 8),
        _guideBody('라이브를 켜고 휘닉스 파크에서 라이딩 시 일정 확률로\n하얀 눈송이 혹은 황금 눈송이를 획득할 수 있어요!'),
        const SizedBox(height: 8),
        _guideBody('단, 황금 눈송이는 1시간에 한 번 랜덤으로 등장해요.\n황금 눈송이가 내리는 위치는 매시 정각마다\n눈송이 상점에서 알려드릴게요.',
            accent: true),
      ]);

  Widget _guideUseBox() => _guideBox([
        _img('use_store_banner', 'icon_snowballshop_store_banner.png', height: 100),
        const SizedBox(height: 16),
        _guideTitle('눈송이 상점 이용하기'),
        const SizedBox(height: 8),
        _guideBody('1. 앱에서 모은 눈송이 확인\n2. 호크 리프트 옆 눈송이 상점 부스 방문\n3. 눈송이로 확률 게임 참여 → 경품 현장 수령!'),
        const SizedBox(height: 8),
        _guideBody('*경품 목록은 스노우라이브 앱에서 지금 바로 확인해보세요!', accent: true),
      ]);

  // ── 함께 하는 브랜드
  Widget _sponsorSection({int columns = 2, double hPad = 16}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 8),
      // 폰 배치는 앱처럼 제목 가운데, 넓은 배치는 다른 섹션 제목과 맞춰 왼쪽.
      child: Column(
          crossAxisAlignment:
              columns > 2 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
        Text('함께 하는 브랜드',
            style: SDSTextStyle.bold.copyWith(fontSize: 20, color: Colors.white)),
        const SizedBox(height: 20),
        Obx(() {
          final list = vm.sponsors;
          if (list.isEmpty) return const SizedBox.shrink();
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: columns > 2 ? 16 : 10,
              childAspectRatio: 1 / 0.9,
            ),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final s = list[i];
              return GestureDetector(
                onTap: () {
                  if ((s.landingUrl ?? '').isNotEmpty) otherShare(contents: s.landingUrl!);
                },
                child: Column(children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                          color: const Color(0xFF141F30),
                          borderRadius: BorderRadius.circular(4)),
                      child: WebNetworkImage(
                        url: s.logoUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: 4,
                        fallback: Image.asset('assets/imgs/imgs/img_flea_default.png',
                            fit: BoxFit.cover),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(s.name ?? '브랜드 이름',
                      overflow: TextOverflow.ellipsis,
                      style: SDSTextStyle.regular.copyWith(fontSize: 14, color: Colors.white)),
                ]),
              );
            },
          );
        }),
      ]),
    );
  }

  // ── 안내사항
  Widget _noticeSection({double hPad = 16}) {
    final style = TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('안내사항',
            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Text('· 당일 획득한 눈송이는 반드시 당일에 모두 사용해야 합니다.\n사용하지 않은 눈송이는 다음 날 자동으로 소멸되니 꼭 모두 사용해 주세요.',
            style: style),
      ]),
    );
  }

  // ── 하단 버튼: 웹은 눈송이 pay 대신 앱으로 보내는 `눈송이 상점 참여하기` 하나만 둔다.
  Widget _bottomBar() {
    return Container(
      color: const Color(0xFF050E1B),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: _joinButton(),
      ),
    );
  }

  Widget _joinButton() {
    return SizedBox(
      width: double.infinity,
      // 웹 기본(컴팩트 밀도)에서는 패딩만으로 높이가 낮게 나와 높이를 고정한다.
      height: 52,
      child: ElevatedButton(
        onPressed: () => showSnowballJoinAppDialog(context),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF3D83ED),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: const Text('눈송이 상점 참여하기',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }
}
