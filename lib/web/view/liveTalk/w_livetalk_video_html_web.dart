/// `liveTalkVideoView`의 웹 구현(DOM `<video>`). 직접 import 하지 말고
/// `w_livetalk_video_web.dart`(조건부 export)를 쓸 것 — `dart:html`은 VM(테스트·모바일)
/// 에서 컴파일이 안 된다(쿠팡 배너 `shop_banner_image*.dart`와 같은 구조).
library;

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

/// 플랫폼뷰(factory)는 viewType마다 한 번만 등록할 수 있어, 이미 등록한 건 건너뛴다.
final Set<String> _registered = {};

/// `<video>`가 확실히 **음소거 자동재생**으로 시작하도록 민다.
///
/// 크롬·사파리는 "muted가 play() 시점에 확정"이어야 자동재생을 허용한다. Dart의
/// `..muted = true` 프로퍼티만으로는 간헐적으로 적용이 안 돼(특히 아직 DOM에 안 붙은
/// 엘리먼트) 자동재생이 막히고, 그러면 영상이 **검은 첫 프레임에서 멈춰** "무한 로딩"
/// 처럼 보인다. 그래서 defaultMuted·속성·프로퍼티를 모두 세팅하고, 메타데이터가
/// 올라오는 시점(onCanPlay/onLoadedData)에 한 번 더 play()를 시도한다.
void _primeAutoplay(html.VideoElement video) {
  video.defaultMuted = true;
  video.muted = true;
  video.setAttribute('muted', '');
  video.setAttribute('autoplay', '');
  video.setAttribute('playsinline', 'true');
  video.setAttribute('webkit-playsinline', 'true');
  void tryPlay() {
    video.play().catchError((_) {});
  }

  tryPlay();
  video.onCanPlay.listen((_) => tryPlay());
  video.onLoadedData.listen((_) => tryPlay());
}

/// 음소거 루프 자동재생 `<video>`. [fit]은 CSS `object-fit` 값.
///
/// [controls]가 true면 재생/일시정지 컨트롤을 띄우고 포인터를 받는다(상세 화면 —
/// 자동재생이 막혀도 사용자가 직접 재생할 수 있어야 한다). false면 피드용으로
/// 컨트롤 없이 음소거 자동재생만 하고, 탭이 **바깥 카드(상세 열기)로 가도록**
/// `IgnorePointer`로 감싼다(플랫폼 뷰가 제스처 아레나를 먼저 먹는 쿠팡 배너 이슈).
Widget liveTalkVideoView({
  required String url,
  double radius = 0,
  String fit = 'contain',
  String background = '#000',
  bool controls = false,
}) {
  final viewType = 'livetalk-video-${url.hashCode}-$fit-$radius-$controls';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final video = html.VideoElement()
        ..autoplay = true
        ..muted = true
        ..loop = true
        ..controls = controls
        ..preload = 'auto'
        ..style.cssText = 'width:100%;height:100%;object-fit:$fit;'
            'display:block;${controls ? '' : 'pointer-events:none;'}'
            'background:$background;border-radius:${radius}px;';
      // 자동재생/음소거를 확정한 뒤 src를 건다(속성이 먼저 서야 자동재생이 허용됨).
      _primeAutoplay(video);
      video.src = url;
      // src 세팅 후 로드를 명시적으로 걸어 canplay 이벤트가 확실히 뜨게 한다.
      video.load();
      return video;
    });
  }
  final view = HtmlElementView(viewType: viewType);
  // 컨트롤이 있으면 탭(재생)을 받아야 하므로 IgnorePointer로 감싸지 않는다.
  return controls ? view : IgnorePointer(child: view);
}
