import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 커뮤니티 "새 글" 빨간점 + N뱃지.
///
/// 예전엔 `community/community` 문서의 `viewer:[user_id...]` 배열에 '읽은 유저'를 누적했다.
/// 이 배열은 시즌 내내 읽은 사람 수만큼 무한정 커졌고, 이 핫 리스너가 '누가 읽든' 매 스냅샷
/// 전체 배열을 재다운로드해 메모리/트래픽을 갉아먹었다. 오픈채팅과 동일하게,
/// 공유 문서엔 **`lastPostAt`(Timestamp) 한 개만** 두고(새 글 등록 시 bump), 읽음 기준선은
/// **기기 로컬(prefs)에 uid별**로 저장한다. 판정: `lastPostAt(ms) > 저장된 읽음 시각`.
/// Firestore 쓰기(arrayUnion)도 사라져 경합도 준다.
class CommunityAlarmViewModel extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 새 커뮤니티 게시글 여부 (빨간점 + N뱃지 표시용)
  RxBool hasNewCommunity = false.obs;

  // Firestore 스트림 구독
  StreamSubscription<DocumentSnapshot>? _alarmSubscription;

  SharedPreferences? _prefs;

  // 현재 유저 ID
  int? _myUserId;

  /// 공유 문서의 최신 글 시각(ms). 스냅샷마다 갱신.
  int _latestMs = 0;

  /// 읽음 기준선 키(계정별). 같은 기기라도 계정이 다르면 읽음을 공유하지 않는다.
  String get _seenKey => 'community_last_seen_ms_${_myUserId ?? 0}';

  int _seenMs() => _prefs?.getInt(_seenKey) ?? 0;

  @override
  void onClose() {
    _alarmSubscription?.cancel();
    super.onClose();
  }

  /// 알람 스트림 구독 시작
  /// [userId] 현재 로그인한 유저의 ID
  Future<void> startListening(int userId) async {
    _myUserId = userId;
    _prefs ??= await SharedPreferences.getInstance();
    print('🔔 커뮤니티 알람 startListening 호출 - userId: $userId');

    // 기존 구독 해제
    _alarmSubscription?.cancel();

    // Firestore 스트림 구독: community/community 문서. lastPostAt(Timestamp) 한 개만 읽는다.
    _alarmSubscription = _firestore
        .collection('community')
        .doc('community')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>?;
        final ts = data?['lastPostAt'];
        _latestMs = ts is Timestamp ? ts.millisecondsSinceEpoch : 0;

        final next = _latestMs > _seenMs();
        final changed = hasNewCommunity.value != next;
        hasNewCommunity.value = next;

        // 이 리스너는 '새 글 등록'마다만 바뀐다(읽음은 로컬). 상태가 실제로 바뀔 때만 가볍게 남긴다.
        if (changed) {
          // ignore: avoid_print
          print('🔔 커뮤니티 알람 상태: ${next ? "새 게시글 있음" : "읽음"}');
        }
      } else {
        _latestMs = 0;
        hasNewCommunity.value = false;
        print('🔔 커뮤니티 알람: community/community 문서가 존재하지 않음');
      }
    }, onError: (e) {
      print('❌ 커뮤니티 알람 스트림 오류: $e');
    });
  }

  /// 알람 스트림 구독 중지 (백그라운드 전환 시 호출)
  void stopListening() {
    _alarmSubscription?.cancel();
    _alarmSubscription = null;
  }

  /// 알람 스트림 재시작 (포어그라운드 복귀 시 호출)
  void resumeListening() {
    if (_myUserId != null && _alarmSubscription == null) {
      startListening(_myUserId!);
    }
  }

  /// 커뮤니티 읽음 처리 — 이 계정의 읽음 기준선을 최신 글 시각으로 올린다(로컬, Firestore 쓰기 없음).
  Future<void> markAsRead() async {
    if (_myUserId == null) return;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setInt(_seenKey, _latestMs);
    hasNewCommunity.value = false;
    print('✅ 커뮤니티 읽음 처리 완료');
  }

  /// 새 게시글 등록 시: 공유 문서의 lastPostAt를 지금으로 bump → 모든 기기에서 빨간점이 뜬다.
  /// (예전 `viewer:[]` 비우기를 대체. 문서를 통째로 덮어써 레거시 viewer 배열도 함께 제거한다.)
  Future<void> clearAllReadStatus() async {
    try {
      await _firestore
          .collection('community')
          .doc('community')
          .set({'lastPostAt': FieldValue.serverTimestamp()});
      print('✅ 커뮤니티 알람 초기화 (새 게시글 등록)');
    } catch (e) {
      print('❌ 커뮤니티 알람 초기화 실패: $e');
    }
  }
}
