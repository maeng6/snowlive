import 'package:com.snowlive/web/view/friend/v_friendHome_web.dart';
import 'package:flutter/material.dart';

/// 웹 친구 허브 — 상단바의 친구 아이콘·GNB `친구` 메뉴가 모두 이 화면으로 온다.
/// 본문은 친구 목록 화면([FriendHomeViewWeb])을 그대로 쓴다.
class FriendsHubViewWeb extends StatelessWidget {
  const FriendsHubViewWeb({super.key});

  @override
  Widget build(BuildContext context) {
    return const FriendHomeViewWeb();
  }
}
