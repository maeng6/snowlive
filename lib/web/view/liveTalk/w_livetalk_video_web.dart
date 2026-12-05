/// 실시간현황 영상(.mp4/.mov) 재생.
///
/// 웹에는 `video_player`를 쓰지 않고 이 프로젝트가 이미 쓰는 방식(플랫폼 뷰 +
/// `<video>` 태그, 쿠팡 배너와 동일)을 따른다. 앱 피드와 같은 **음소거 루프
/// 자동재생**이고 컨트롤은 띄우지 않는다 — 탭은 상세 열기로 가야 해서다.
///
/// `dart:html` 구현은 [w_livetalk_video_html_web.dart]에 두고 여기서는 조건부로
/// export 한다 — 이 파일을 직접 `dart:html`로 두면 라우트 파일을 거치는 **모든 웹
/// 위젯 테스트(VM)가 컴파일에 실패**한다(쿠팡 배너 `shop_banner_image.dart`와 같은 구조).
library;

export 'w_livetalk_video_stub_web.dart'
    if (dart.library.html) 'w_livetalk_video_html_web.dart';

/// 미디어 URL이 영상인지. 모델의 `LiveTalk.isVideo`와 같은 판별인데, URL만
/// 들고 있는 자리(상세 이미지 패널)에서도 써야 해서 따로 둔다.
bool isLiveTalkVideoUrl(String? url) {
  if (url == null || url.isEmpty) return false;
  final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
  return path.contains('.mp4') || path.contains('.mov');
}
