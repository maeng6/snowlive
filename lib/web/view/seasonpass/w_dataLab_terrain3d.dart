// 지형 3D 경로 뷰어(웹 전용, three.js — web/route3d/index.html)를 화면에 끼운다.
// 웹이 아닌 곳(VM 테스트 등)은 빈 스텁.
export 'w_dataLab_terrain3d_stub.dart'
    if (dart.library.js_interop) 'w_dataLab_terrain3d_web.dart';
