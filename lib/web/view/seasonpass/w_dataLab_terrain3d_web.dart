import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:com.snowlive/core/model/m_rideDetail.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/web/util/web_in_app.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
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

  /// 지형 배경 표시(지형 토글). false면 지형 메쉬를 숨기고 어두운 배경 + 궤적만
  /// (배경 없이 저장용). 뷰어에 bg=0으로 넘어간다.
  final bool showTerrainBg;

  /// 스노우라이브 로고 바닥 높이(px) — 뷰어가 이 자리에 로고를, 그 위에 속도계를 그린다.
  final double logoBottom;

  /// 속도계 오른쪽 여백(px).
  final double hudRight;

  /// 총 소요시간(초, 속도계 아래 시간 줄용). 0이면 시간 줄 숨김.
  final double durationSec;

  /// 시간 줄 모드 — false=소요시간, true=남은시간.
  final bool timeRemaining;

  /// 뷰어 속도계의 시간 줄 탭 → 소요/남은 토글(부모가 처리·저장).
  final VoidCallback? onTimeTap;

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
    this.showTerrainBg = true,
    this.durationSec = 0,
    this.timeRemaining = false,
    this.onTimeTap,
  });

  @override
  State<DataLabTerrain3DView> createState() => _DataLabTerrain3DViewState();

  // ── 데이터랩 '영상 저장'(녹화) — 화면에 떠 있는 터레인 뷰어를 대상으로 한다 ──
  /// 지금 녹화 가능한(화면에 뜬) 터레인 뷰어가 있는지.
  static bool get hasActiveTerrain => _active != null;

  /// 현재 터레인 뷰어를 처음부터 한 번 재생하며 녹화해 영상 바이트+mime을 돌려준다.
  /// 뷰어가 없거나 미지원/취소면 null. [onProgress]로 0~100 진행률을 받는다.
  static Future<({Uint8List bytes, String mime})?> recordActiveTerrain(
          {void Function(int)? onProgress}) =>
      _active?._record(onProgress: onProgress) ??
      Future<({Uint8List bytes, String mime})?>.value(null);

  /// 진행 중인 녹화 취소 요청. 뷰어에 중단을 알리고, 부모에서도 즉시 대기를 해소해
  /// (뷰어가 어느 단계에 있든) 저장 오버레이가 바로 닫히게 한다.
  static void cancelActiveRecord() => _active?._cancelRecord();

  /// 저장(캡처) 중 HUD 왼쪽 위에 찍을 '켜둔 지표' [[라벨,값],...]를 뷰어에 넘긴다.
  /// 녹화 시작 직전에 호출. 캡처 동안에만 그려지고 화면(Flutter 오버레이)과 중복되지 않는다.
  static void setActiveSaveMetrics(List<List<String>> lines) =>
      _active?._post({'type': 'route3d-metrics', 'metrics': lines});

  /// 저장(캡처) 중 지표 위에 찍을 '스키장 · 슬로프' 제목.
  static void setActiveSaveTitle(String title) =>
      _active?._post({'type': 'route3d-save-title', 'title': title});
}

int _seq = 0;

/// 현재 화면에 떠 있는 터레인 뷰어 — 데이터랩 '영상 저장'이 이걸 녹화한다.
/// (한 번에 한 탭만 보이므로 가장 마지막으로 뜬 인스턴스를 가리킨다.)
_DataLabTerrain3DViewState? _active;

class _DataLabTerrain3DViewState extends State<DataLabTerrain3DView> {
  late final String _viewType = 'snow-terrain3d-${_seq++}';
  web.HTMLIFrameElement? _frame;
  JSFunction? _onMessage;
  JSFunction? _onVisibility;

  /// 진행 중인 녹화 결과(영상 바이트+mime). 뷰어가 route3d-video 로 돌려주면 완료된다.
  Completer<({Uint8List bytes, String mime})?>? _recCompleter;
  void Function(int)? _recOnProgress;

  /// 녹화 무응답 감시 — 진행률이 올 때마다 다시 잰다.
  Timer? _recWatch;

  /// 뷰어가 [_kRecIdle] 동안 아무 신호(진행률·결과)도 안 보내면 녹화를 실패로 닫는다.
  /// 예전엔 전체 5분 고정이라, 오래 걸리는 1배속 영상은 정상 진행 중에도 끊겨 저장이 안 됐다.
  static const _kRecIdle = Duration(seconds: 90);

  void _armRecWatch() {
    _recWatch?.cancel();
    final c = _recCompleter;
    if (c == null) return;
    _recWatch = Timer(_kRecIdle, () {
      if (identical(_recCompleter, c) && !c.isCompleted) _completeRecord(null);
    });
  }

  Future<({Uint8List bytes, String mime})?> _record(
      {void Function(int)? onProgress}) {
    if (_recCompleter != null) return _recCompleter!.future;
    _recOnProgress = onProgress;
    final c = Completer<({Uint8List bytes, String mime})?>();
    _recCompleter = c;
    // 녹화 중에는 3D 뷰어(iframe) 조작을 막는다 — 딤 처리된 바깥을 눌러도 카메라가 돌지 않게.
    try {
      _frame?.style.pointerEvents = 'none';
    } catch (_) {}
    _post({'type': 'route3d-record'});
    // 최후 안전망 — 뷰어가 응답을 멈추면(진행률이 [_kRecIdle] 동안 안 오면) 오버레이가 영구히
    // 멈추지 않게 닫는다. 진행 중이면 길어도(1배속) 끊지 않는다.
    _armRecWatch();
    return c.future;
  }

  /// 취소 — 뷰어에 중단을 알리고 즉시 대기를 null로 닫는다(오버레이 바로 닫힘·버튼 반응 보장).
  void _cancelRecord() {
    _post({'type': 'route3d-record-cancel'});
    _completeRecord(null);
  }

  void _completeRecord(({Uint8List bytes, String mime})? result) {
    final c = _recCompleter;
    _recCompleter = null;
    _recOnProgress = null;
    _recWatch?.cancel();
    _recWatch = null;
    try {
      _frame?.style.pointerEvents = '';
    } catch (_) {}
    if (c != null && !c.isCompleted) c.complete(result);
  }

  /// 뷰어가 넘긴 blob URL을 fetch해 바이트로 받아 녹화를 완료한다. 받은 뒤 URL은 해제.
  /// (base64 dataURL을 dartify/decode 하지 않아 수MB 영상에서도 UI가 멈추지 않는다.)
  void _fetchRecordBytes(String url, String mime) {
    () async {
      try {
        final resp = await web.window.fetch(url.toJS).toDart;
        final buf = (await resp.arrayBuffer().toDart) as JSArrayBuffer;
        final bytes = buf.toDart.asUint8List();
        try {
          web.URL.revokeObjectURL(url);
        } catch (_) {}
        _completeRecord(bytes.isEmpty ? null : (bytes: bytes, mime: mime));
      } catch (_) {
        try {
          web.URL.revokeObjectURL(url);
        } catch (_) {}
        _completeRecord(null);
      }
    }();
  }

  Uint8List? _dataUrlToBytes(String dataUrl) {
    try {
      final comma = dataUrl.indexOf(',');
      return base64Decode(comma >= 0 ? dataUrl.substring(comma + 1) : dataUrl);
    } catch (_) {
      return null;
    }
  }

  /// 앱(인앱 웹뷰)이 백그라운드로 가면 iframe을 비워 3D 메모리(약 100MB)를 통째로 돌려주고,
  /// 돌아오면 그때의 재생 위치·보드/스키로 다시 띄운다. PC 브라우저는 탭을 옮길 때마다
  /// 다시 불러오면 불편해서 인앱에서만 한다.
  bool _suspended = false;
  double _resumeProg = 0;

  /// 아바타 장비 — 보드/스키 선택 토글을 없애고 **유저 프로필(skiorboard)** 값으로 자동
  /// 반영한다. '스키' → ski, 그 외('스노보드'/미설정) → board. 뷰어는 gear 파라미터만 보고
  /// 그린다(HUD 토글 제거).
  String get _userGear {
    try {
      return (Get.find<UserViewModel>().user.skiorboard == '스키')
          ? 'ski'
          : 'board';
    } catch (_) {
      return 'board';
    }
  }

  String _src({double start = 0, String? gear}) =>
      '/route3d/index.html?embed=1'
      '&slope=${Uri.encodeComponent(widget.slopeKey)}'
      '&bottom=${widget.bottomInset.round()}'
      '&speed=${widget.speed}'
      '${widget.follow ? '&follow=1' : ''}'
      '&logoBottom=${widget.logoBottom.round()}'
      '&hudRight=${widget.hudRight.round()}'
      '${start > 0 ? '&start=${start.toStringAsFixed(4)}' : ''}'
      '${(gear ?? _userGear) == 'ski' ? '&gear=ski' : ''}'
      '${widget.showTerrainBg ? '' : '&bg=0'}'
      // 뷰어 파일은 작아서(25KB) 매번 새로 받는다 — 고친 뒤 iframe이 옛 파일을 쓰지 않게.
      '&v=${DateTime.now().millisecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _active = this; // 데이터랩 '영상 저장' 녹화 대상(가장 최근에 뜬 터레인 뷰어)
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
      // 뷰어 속도계의 시간 줄 탭 → 소요/남은 토글(부모가 저장·재전달).
      if (data['type'] == 'route3d-time-toggle') widget.onTimeTap?.call();
      // 영상 저장 — 진행률·결과(webm data URL)를 받는다.
      if (data['type'] == 'route3d-record-progress') {
        if (_recCompleter != null) _armRecWatch(); // 진행 중 — 무응답 감시 다시 재기
        _recOnProgress?.call((data['value'] as num?)?.toInt() ?? 0);
      }
      if (data['type'] == 'route3d-video') {
        final mime = (data['mime'] as String?) ?? 'video/webm';
        if (data['ok'] == true && data['url'] is String) {
          // blob URL을 fetch로 바이트만 받는다(거대 base64 문자열 변환 없이 — 메인 스레드 멈춤 방지).
          _fetchRecordBytes(data['url'] as String, mime);
        } else if (data['ok'] == true && data['dataUrl'] is String) {
          final bytes = _dataUrlToBytes(data['dataUrl'] as String);
          _completeRecord(bytes == null ? null : (bytes: bytes, mime: mime));
        } else {
          _completeRecord(null); // 미지원·취소·실패 모두 null
        }
      }
      // 녹화 중(_recCompleter != null)에는 메모리 회수를 하지 않는다 — 백그라운드 갔다 와도
      // 영상 저장이 끊기지 않게(iframe을 비우면 녹화가 통째로 사라진다).
      if (data['type'] == 'route3d-hidden' &&
          webIsInApp() &&
          !_suspended &&
          _recCompleter == null) {
        _resumeProg = (data['prog'] as num?)?.toDouble() ?? 0;
        _suspended = true;
        _navFrameReplace('about:blank'); // 페이지를 비워 WebGL·텍스처 메모리를 해제(히스토리 X)
      }
    }).toJS;
    web.window.addEventListener('message', _onMessage);
    _onVisibility = ((web.Event _) {
      if (!_suspended || web.document.hidden) return;
      _suspended = false;
      _navFrameReplace(_src(start: _resumeProg));
    }).toJS;
    web.document.addEventListener('visibilitychange', _onVisibility);
  }

  /// iframe을 다른 URL로 보낸다 — **히스토리를 쌓지 않게** location.replace로.
  /// (src 재지정은 세션 히스토리에 엔트리를 추가해, 백그라운드 복귀 시 라이브로그
  ///  화면의 뒤로가기(가짜 히스토리 1칸 인터셉트)가 iframe 내비게이션에 먹혀 꼬인다.)
  void _navFrameReplace(String url) {
    try {
      final w = _frame?.contentWindow;
      if (w != null) {
        w.location.replace(url);
        return;
      }
    } catch (_) {}
    _frame?.src = url; // 폴백(최초 로드 등 contentWindow 없을 때)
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
            // 눈길 자국 궤적을 맵 스타일과 **똑같은 좌표(track)** 로 그리게 넘긴다([[lng,lat],...]).
            'track': widget.detail.track,
            // 턴 점(맵 스타일 턴 마커와 동일): 상대 t(ms)·side(좌+1/우-1). 아바타가 이 지점마다 턴.
            'imu': [
              for (final e in widget.detail.imuEvents) {'t': e.t, 'side': e.side},
            ],
          };
    final hud = demo
        ? null
        : {
            'spd': s.spd,
            'score': widget.detail.record?.score ?? 0,
            'distance': widget.detail.record?.distance ?? 0,
            // 속도계 아래 시간 줄(소요/남은).
            'durationSec': widget.durationSec,
            'timeRemaining': widget.timeRemaining,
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
    if (old.showTerrainBg != widget.showTerrainBg) {
      _post({'type': 'route3d-bg', 'show': widget.showTerrainBg});
    }
    if (old.timeRemaining != widget.timeRemaining) {
      _post({'type': 'route3d-time', 'remaining': widget.timeRemaining});
    }
    if (old.logoBottom != widget.logoBottom || old.hudRight != widget.hudRight) {
      _post({'type': 'route3d-logo', 'bottom': widget.logoBottom, 'hudRight': widget.hudRight});
    }
  }

  @override
  void dispose() {
    if (identical(_active, this)) _active = null;
    _completeRecord(null); // 진행 중 녹화가 있으면 null로 닫아 대기 해소
    if (_onMessage != null) web.window.removeEventListener('message', _onMessage);
    if (_onVisibility != null) {
      web.document.removeEventListener('visibilitychange', _onVisibility);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
