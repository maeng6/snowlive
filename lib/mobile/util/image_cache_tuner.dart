import 'package:flutter/painting.dart';

/// 화면 상태에 맞춰 Flutter 이미지 캐시 상한을 조절한다.
///
/// 라이딩(라이브온) 중엔 폰이 주머니 속=백그라운드이거나, 포그라운드여도 지도/아바타뿐이라
/// 큰 이미지 캐시가 순수 죽은 무게다. iOS는 백그라운드에서 메모리가 모자라면 제일 뚱뚱한
/// 백그라운드 앱부터 회수(jetsam)하므로, 라이딩 중 footprint를 줄이는 게 kill 방지의 핵심 레버다.
///
/// ⚠️ 과거 "백그라운드 진입 시 imageCache.clearLiveImages()"를 넣었다가 iOS 복귀 시 이미지가
///    보라색으로 깨지는 회귀가 있었다(main.dart 주석 참고). 그래서 여기서는 상한만 줄이고
///    clear()로 초과분만 evict한다 — clearLiveImages()는 호출하지 않는다.
class ImageCacheTuner {
  // 평소(브라우징: 커뮤니티·플리마켓 등 사진 리스트) — 넉넉히 유지.
  static const int _idleSize = 30;
  static const int _idleBytes = 20 << 20; // 20MB

  // 라이딩 중 — 전체화면 사진 1장(~8.6MB) 수준. 아바타/아이콘엔 차고 넘침.
  static const int _rideSize = 10;
  static const int _rideBytes = 8 << 20; // 8MB

  /// 현재 라이딩(축소 모드)인지. didHaveMemoryPressure 복원값 선택에 쓴다.
  static bool riding = false;

  /// 라이브온 시작 시: 캐시 상한 축소 + 초과분 즉시 evict(단, 라이브 이미지는 유지).
  static void enterRide() {
    riding = true;
    final c = PaintingBinding.instance.imageCache;
    c.maximumSize = _rideSize;
    c.maximumSizeBytes = _rideBytes;
    c.clear(); // 보류/비활성 캐시만 비움. clearLiveImages()는 호출하지 않음(iOS 보라색 글리치 회피).
  }

  /// 라이브오프 시: 평소 상한으로 복원.
  static void exitRide() {
    riding = false;
    final c = PaintingBinding.instance.imageCache;
    c.maximumSize = _idleSize;
    c.maximumSizeBytes = _idleBytes;
  }

  /// 시스템 메모리 경고 뒤 상한 복원값 — 라이딩 중이면 축소값으로, 아니면 평소값으로.
  /// (기존엔 무조건 20MB로 되돌려 라이딩 중에도 도로 부풀었다.)
  static void applyPressureFloor() {
    final c = PaintingBinding.instance.imageCache;
    c.maximumSize = riding ? _rideSize : _idleSize;
    c.maximumSizeBytes = riding ? _rideBytes : _idleBytes;
  }
}
