import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/web/util/web_in_app.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// 지형 3D 경로 뷰어 — `web/route3d/index.html`(three.js, 팀원 시안)을 iframe으로
/// 끼우고, 준비되면 이 라이딩(슬로프 축 + 샘플)을 같은 출처 postMessage로 넘긴다.
///
/// 지형은 슬로프마다 미리 구운 파일(`web/route3d/assets/<slopeKey>/`)이 있어야
/// 그려진다 — 있는 슬로프만 이 뷰어를 쓰고 나머지는 기존 3D([RideRoute3DView]).
/// [demoRide]면 라이딩 대신 그 폴더의 샘플 ride.json을 쓴다(테스트용).
class DataLabTerrain3DView extends StatefulWidget {
  final RideDetail detail;
  final String slopeKey;

  /// 아래 재생 바를 올릴 높이(앱의 바닥 탭 줄 + safe area).
  final double bottomInset;

  /// 재생 배속(앱의 배속 버튼).
  final double speed;
  final bool demoRide;

  /// 루트추적 — 카메라가 라이더 뒤를 따라간다(직접 돌리기·옮기기는 막힌다).
  final bool follow;

  /// 스노우라이브 로고 바닥 높이(px) — 뷰어가 이 자리에 로고를, 그 위에 속도계를 그린다.
  final double logoBottom;

  /// 속도계 오른쪽 여백(px).
  final double hudRight;

  const DataLabTerrain3DView({
    super.key,
    required this.detail,
    required this.slopeKey,
    this.bottomInset = 0,
    this.speed = 8,
    this.demoRide = false,
    this.follow = false,
    this.logoBottom = 20,
    this.hudRight = 20,
  });

  @override
  State<DataLabTerrain3DView> createState() => _DataLabTerrain3DViewState();
}

int _seq = 0;

class _DataLabTerrain3DViewState extends State<DataLabTerrain3DView> {
  late final String _viewType = 'snow-terrain3d-${_seq++}';
  web.HTMLIFrameElement? _frame;
  JSFunction? _onMessage;
  JSFunction? _onVisibility;

  /// 앱(인앱 웹뷰)이 백그라운드로 가면 iframe을 비워 3D 메모리(약 100MB)를 통째로 돌려주고,
  /// 돌아오면 그때의 재생 위치·보드/스키로 다시 띄운다. PC 브라우저는 탭을 옮길 때마다
  /// 다시 불러오면 불편해서 인앱에서만 한다.
  bool _suspended = false;
  double _resumeProg = 0;
  String _resumeGear = 'board';

  String _src({double start = 0, String gear = 'board'}) =>
      '/route3d/index.html?embed=1'
      '&slope=${Uri.encodeComponent(widget.slopeKey)}'
      '&bottom=${widget.bottomInset.round()}'
      '&speed=${widget.speed}'
      '${widget.follow ? '&follow=1' : ''}'
      '&logoBottom=${widget.logoBottom.round()}'
      '&hudRight=${widget.hudRight.round()}'
      '${start > 0 ? '&start=${start.toStringAsFixed(4)}' : ''}'
      '${gear == 'ski' ? '&gear=ski' : ''}'
      // 뷰어 파일은 작아서(25KB) 매번 새로 받는다 — 고친 뒤 iframe이 옛 파일을 쓰지 않게.
      '&v=${DateTime.now().millisecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final f = web.document.createElement('iframe') as web.HTMLIFrameElement;
      f.src = _src();
      f.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%'
        ..display = 'block';
      _frame = f;
      return f;
    });
    _onMessage = ((web.MessageEvent e) {
      if (e.origin != web.window.location.origin) return;
      final src = e.source;
      if (_frame == null || src == null || src != _frame!.contentWindow) return;
      final data = e.data.dartify();
      if (data is! Map) return;
      if (data['type'] == 'route3d-ready') _sendRide();
      if (data['type'] == 'route3d-hidden' && webIsInApp() && !_suspended) {
        _resumeProg = (data['prog'] as num?)?.toDouble() ?? 0;
        _resumeGear = data['gear'] == 'ski' ? 'ski' : 'board';
        _suspended = true;
        _frame?.src = 'about:blank'; // 페이지를 비워 WebGL·텍스처 메모리를 해제
      }
    }).toJS;
    web.window.addEventListener('message', _onMessage);
    _onVisibility = ((web.Event _) {
      if (!_suspended || web.document.hidden) return;
      _suspended = false;
      _frame?.src = _src(start: _resumeProg, gear: _resumeGear);
    }).toJS;
    web.document.addEventListener('visibilitychange', _onVisibility);
  }

  void _post(Object msg) {
    _frame?.contentWindow?.postMessage(msg.jsify(), web.window.location.origin.toJS);
  }

  /// 라이딩 + 속도계 자료를 넘긴다. 속도계(오른쪽 아래)는 뷰어가 직접 그린다 —
  /// 앱이 재생 중 계속 다시 그리면 같은 메인 스레드를 나눠 써서 3D가 끊겼다.
  /// 속도는 기록의 spd(기존 3D·지표와 같은 데이터), 점수·거리는 진행 비율만큼 누적.
  /// 데모(샘플 라이딩)는 기록과 다른 라이딩이라 속도계 자료를 보내지 않는다(뷰어 계산 속도만).
  void _sendRide() {
    final s = widget.detail.samples;
    final demo = widget.demoRide || s == null;
    final ride = demo
        ? null
        : {
            'slope': {'axis': widget.detail.slope?.axis ?? const []},
            'samples': {'lat': s.lat, 'lng': s.lng, 't': s.t},
          };
    final hud = demo
        ? null
        : {
            'spd': s.spd,
            'score': widget.detail.record?.score ?? 0,
            'distance': widget.detail.record?.distance ?? 0,
          };
    _post({'type': 'route3d-ride', 'ride': ride, 'hud': hud});
    _post({'type': 'route3d-speed', 'value': widget.speed});
  }

  @override
  void didUpdateWidget(covariant DataLabTerrain3DView old) {
    super.didUpdateWidget(old);
    if (old.speed != widget.speed) {
      _post({'type': 'route3d-speed', 'value': widget.speed});
    }
    if (old.logoBottom != widget.logoBottom || old.hudRight != widget.hudRight) {
      _post({'type': 'route3d-logo', 'bottom': widget.logoBottom, 'hudRight': widget.hudRight});
    }
  }

  @override
  void dispose() {
    if (_onMessage != null) web.window.removeEventListener('message', _onMessage);
    if (_onVisibility != null) {
      web.document.removeEventListener('visibilitychange', _onVisibility);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
