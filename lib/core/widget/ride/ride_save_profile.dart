import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 경로 저장본(이미지·영상) 맨 윗줄 — 왼쪽 프로필 사진·닉네임, 오른쪽 스노우라이브 로고.
/// 크기와 자리는 지도 저장본(web/index.html)·지형 3D 저장본(web/route3d)과 같다:
/// 좌우 여백 20 · 줄 세로 가운데 32 · 사진 24 · 닉네임 18 · 로고 폭 132.
class RideSaveHeader {
  final String name;
  final ui.Image? photo;
  final ui.Image? logo;

  const RideSaveHeader({this.name = '', this.photo, this.logo});

  static const double side = 20, midY = 32, logoW = 132;
  static const double _photo = 24, _nameX = 53;

  bool get hasProfile => name.isNotEmpty;

  static const String _defaultPhoto =
      'assets/imgs/profile/img_profile_default_circle.png';
  static const String _logoAsset =
      'assets/imgs/logos/snowliveLogo_main_white.png';

  /// 로그인한 사용자의 사진·닉네임과 로고를 받아 온다. 로그인 정보가 없으면 프로필은 비운다.
  /// 사진을 못 받으면 기본 사진을 쓴다(저장이 오래 막히지 않게 2.5초까지만 기다린다).
  static Future<RideSaveHeader> load() async {
    var name = '', url = '';
    if (Get.isRegistered<UserViewModel>()) {
      try {
        final user = Get.find<UserViewModel>().user;
        name = '${user.display_name ?? ''}'.trim();
        final thumb = '${user.profile_image_url_user_thumb ?? ''}';
        url = thumb.isNotEmpty ? thumb : '${user.profile_image_url_user ?? ''}';
      } catch (_) {}
    }
    return resolve(name: name, url: url);
  }

  static Future<RideSaveHeader> resolve({
    required String name,
    required String url,
  }) async {
    final logo = await _image(const AssetImage(_logoAsset));
    if (name.isEmpty) return RideSaveHeader(logo: logo);
    ui.Image? photo;
    if (url.isNotEmpty) {
      // 웹: 화면이 <img>로 받아 둔 캐시(CORS 헤더 없음)와 섞이지 않게 주소를 달리한다.
      final u = kIsWeb ? '$url${url.contains('?') ? '&' : '?'}sncap=1' : url;
      photo = await _image(NetworkImage(u));
    }
    photo ??= await _image(const AssetImage(_defaultPhoto));
    return RideSaveHeader(name: name, photo: photo, logo: logo);
  }

  static Future<ui.Image?> _image(ImageProvider provider) {
    final done = Completer<ui.Image?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish(ui.Image? im) {
      if (done.isCompleted) return;
      done.complete(im);
      stream.removeListener(listener);
    }

    listener = ImageStreamListener(
      (info, _) => finish(info.image.clone()),
      onError: (_, __) => finish(null),
    );
    stream.addListener(listener);
    return done.future.timeout(
      const Duration(milliseconds: 2500),
      onTimeout: () {
        finish(null);
        return null;
      },
    );
  }

  /// 폭 [width]인 캔버스의 윗줄에 그린다. [k]는 기준 크기(위 숫자들)에 곱하는 배율.
  void paint(Canvas canvas, double width, {double k = 1}) {
    canvas.save();
    canvas.scale(k);
    final w = width / k;
    _paintLogo(canvas, w);
    if (hasProfile) _paintProfile(canvas, w);
    canvas.restore();
  }

  void _paintLogo(Canvas canvas, double w) {
    final im = logo;
    if (im == null) return;
    final h = logoW * im.height / im.width;
    canvas.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      Rect.fromLTWH(w - side - logoW, midY - h / 2, logoW, h),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _paintProfile(Canvas canvas, double w) {
    final im = photo;
    var x = side;
    if (im != null) {
      const r = _photo / 2;
      const c = Offset(side + r, midY);
      canvas.drawCircle(
        c,
        r + 1,
        Paint()
          ..color = SDSColor.snowliveWhite
          ..isAntiAlias = true,
      );
      final s = math.min(im.width, im.height).toDouble();
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
      canvas.drawImageRect(
        im,
        Rect.fromLTWH((im.width - s) / 2, (im.height - s) / 2, s, s),
        Rect.fromCircle(center: c, radius: r),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      x = _nameX;
    }
    // 로고 앞 12까지만 쓰고, 넘치면 …으로 줄인다.
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: SDSTextStyle.bold.copyWith(
          fontSize: 18,
          height: 1.2,
          leadingDistribution: TextLeadingDistribution.even,
          color: SDSColor.snowliveWhite,
          shadows: const [
            Shadow(
              color: Color(0x80000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, w - side - logoW - 12 - x));
    tp.paint(canvas, Offset(x, midY - tp.height / 2));
  }
}

/// 위젯으로 겹쳐 그릴 때(지형을 끈 3D 저장본).
class RideSaveHeaderPainter extends CustomPainter {
  final RideSaveHeader header;
  const RideSaveHeaderPainter(this.header);

  @override
  void paint(Canvas canvas, Size size) => header.paint(canvas, size.width);

  @override
  bool shouldRepaint(RideSaveHeaderPainter old) => old.header != header;
}

/// 정사각 궤적 그림 위에 윗줄을 따로 붙인 저장본. 궤적이 그림 끝까지 차 있어 겹치지 않게
/// [rideSaveHeaderH]만큼 위를 늘린다.
const double rideSaveHeaderH = 56;

Future<ui.Image> composeRideSaveImage({
  required int width,
  required int bodyHeight,
  required double k,
  required RideSaveHeader header,
  required void Function(Canvas canvas) paintBody,
}) async {
  final top = (rideSaveHeaderH * k / 2).round() * 2; // 영상 인코더는 짝수 높이만 받는다
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), (top + bodyHeight).toDouble()),
    Paint()..color = const Color(0xFF0B1220), // 궤적 그림 배경과 같은 색
  );
  canvas.save();
  canvas.translate(0, top.toDouble());
  paintBody(canvas);
  canvas.restore();
  header.paint(canvas, width.toDouble(), k: k);
  final picture = recorder.endRecording();
  final im = await picture.toImage(width, top + bodyHeight);
  picture.dispose();
  return im;
}
