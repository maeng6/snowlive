// 카카오 지도 위 궤적 뷰. 웹에서만 실제 지도를 그리고, 모바일/기타는 안내 스텁.
export 'kakao_ride_map_stub.dart'
    if (dart.library.html) 'kakao_ride_map_web.dart';
