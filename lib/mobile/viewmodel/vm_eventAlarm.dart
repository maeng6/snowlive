import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 이벤트 "새 이벤트" 빨간점 + 이벤트·소식 탭 N뱃지.
///
/// 예전엔 `event/viewer`의 `viewer:[]`, `eventTab_notice/notice`의 `uid:[]` 두 배열에
/// '읽은 유저'를 누적했다. 둘 다 읽은 사람 수만큼 무한정 커졌고, 리스너가 매 스냅샷 전체
/// 배열을 재다운로드했다. 커뮤니티/오픈채팅과 동일하게, 공유 문서엔 **`lastPostAt`(Timestamp)
/// 한 개만** 두고(새 글 등록 시 bump), 읽음 기준선은 **기기 로컬(prefs)에 uid별**로 저장한다.
/// 판정: `lastPostAt(ms) > 저장된 읽음 시각`.
class EventAlarmViewModel extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 새 이벤트 여부 (빨간점 표시용)
  RxBool hasNewEvent = false.obs;

  // 이벤트·소식 탭 N뱃지 여부
  RxBool hasNewEventTab = false.obs;

  // Firestore 스트림 구독
  StreamSubscription<DocumentSnapshot>? _alarmSubscription;
  StreamSubscription<DocumentSnapshot>? _eventTabSubscription;

  SharedPreferences? _prefs;

  // 현재 유저 ID
  int? _myUserId;

  int _eventLatestMs = 0;
  int _tabLatestMs = 0;

  String get _eventSeenKey => 'event_last_seen_ms_${_myUserId ?? 0}';
  String get _tabSeenKey => 'eventtab_last_seen_ms_${_myUserId ?? 0}';

  int _eventSeenMs() => _prefs?.getInt(_eventSeenKey) ?? 0;
  int _tabSeenMs() => _prefs?.getInt(_tabSeenKey) ?? 0;

  @override
  void onClose() {
    _alarmSubscription?.cancel();
    _eventTabSubscription?.cancel();
    super.onClose();
  }

  /// 알람 스트림 구독 시작
  /// [userId] 현재 로그인한 유저의 ID
  Future<void> startListening(int userId) async {
    _myUserId = userId;
    _prefs ??= await SharedPreferences.getInstance();

    // 기존 구독 해제
    _alarmSubscription?.cancel();
    _eventTabSubscription?.cancel();

    // Firestore 스트림 구독: event/viewer 문서 (빨간점) — lastPostAt 한 개만.
    _alarmSubscription = _firestore
        .collection('event')
        .doc('viewer')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final ts = snapshot.data()?['lastPostAt'];
        _eventLatestMs = ts is Timestamp ? ts.millisecondsSinceEpoch : 0;
        hasNewEvent.value = _eventLatestMs > _eventSeenMs();
      } else {
        _eventLatestMs = 0;
        hasNewEvent.value = false;
      }
    }, onError: (e) {
      print('❌ 이벤트 알람 스트림 오류: $e');
    });

    // Firestore 스트림 구독: eventTab_notice/notice 문서 (N뱃지) — lastPostAt 한 개만.
    _eventTabSubscription = _firestore
        .collection('eventTab_notice')
        .doc('notice')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final ts = snapshot.data()?['lastPostAt'];
        _tabLatestMs = ts is Timestamp ? ts.millisecondsSinceEpoch : 0;
        hasNewEventTab.value = _tabLatestMs > _tabSeenMs();
      } else {
        _tabLatestMs = 0;
        hasNewEventTab.value = false;
      }
    }, onError: (e) {
      print('❌ 이벤트탭 N뱃지 스트림 오류: $e');
    });
  }

  /// 알람 스트림 구독 중지 (백그라운드 전환 시 호출)
  void stopListening() {
    _alarmSubscription?.cancel();
    _alarmSubscription = null;
    _eventTabSubscription?.cancel();
    _eventTabSubscription = null;
  }

  /// 알람 스트림 재시작 (포어그라운드 복귀 시 호출)
  void resumeListening() {
    if (_myUserId != null && _alarmSubscription == null) {
      startListening(_myUserId!);
    }
  }

  /// 이벤트 읽음 처리 — 이 계정의 읽음 기준선을 최신으로(로컬, Firestore 쓰기 없음).
  Future<void> markAsRead() async {
    if (_myUserId == null) return;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setInt(_eventSeenKey, _eventLatestMs);
    hasNewEvent.value = false;
    print('✅ 이벤트 읽음 처리 완료');
  }

  /// 이벤트·소식 탭 읽음 처리 — 이 계정의 탭 읽음 기준선을 최신으로(로컬).
  Future<void> markEventTabAsRead() async {
    if (_myUserId == null) return;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setInt(_tabSeenKey, _tabLatestMs);
    hasNewEventTab.value = false;
    print('✅ 이벤트탭 읽음 처리 완료');
  }

  /// 새 이벤트 등록 시: event/viewer의 lastPostAt를 지금으로 bump → 모든 기기 빨간점.
  Future<void> clearAllReadStatus() async {
    try {
      await _firestore
          .collection('event')
          .doc('viewer')
          .set({'lastPostAt': FieldValue.serverTimestamp()});
      print('✅ 이벤트 알람 초기화 (새 이벤트 등록)');
    } catch (e) {
      print('❌ 이벤트 알람 초기화 실패: $e');
    }
  }
}
