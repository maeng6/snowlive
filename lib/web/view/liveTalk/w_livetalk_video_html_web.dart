/// `liveTalkVideoView`의 웹 구현(DOM `<video>`). 직접 import 하지 말고
/// `w_livetalk_video_web.dart`(조건부 export)를 쓸 것 — `dart:html`은 VM(테스트·모바일)
/// 에서 컴파일이 안 된다(쿠팡 배너 `shop_banner_image*.dart`와 같은 구조).
library;

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

/// 플랫폼뷰(factory)는 viewType마다 한 번만 등록할 수 있어, 이미 등록한 건 건너뛴다.
final Set<String> _registered = {};

/// 음소거 루프 자동재생 `<video>`. [fit]은 CSS `object-fit` 값.
///
/// ⚠️ `IgnorePointer`가 필요하다 — 플랫폼 뷰가 제스처 아레나에 먼저 들어가
/// 바깥 카드의 탭(상세 열기)을 가로챈다(쿠팡 배너에서 실측된 동작).
Widget liveTalkVideoView({
  required String url,
  double radius = 0,
  String fit = 'contain',
  String background = '#000',
}) {
  final viewType = 'livetalk-video-${url.hashCode}-$fit-$radius';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final video = html.VideoElement()
        ..src = url
        ..autoplay = true
        // 자동재생은 음소거여야 브라우저가 막지 않는다.
        ..muted = true
        ..loop = true
        ..controls = false
        ..preload = 'auto'
        ..style.cssText = 'width:100%;height:100%;object-fit:$fit;'
            'display:block;pointer-events:none;background:$background;'
            'border-radius:${radius}px;';
      // iOS 사파리는 속성으로 줘야 전체화면으로 안 튄다.
      video.setAttribute('playsinline', 'true');
      video.setAttribute('webkit-playsinline', 'true');
      // src 세팅만으로 재생이 안 걸리는 브라우저가 있어 한 번 더 민다.
      video.play().catchError((_) {});
      return video;
    });
  }
  return IgnorePointer(child: HtmlElementView(viewType: viewType));
}
