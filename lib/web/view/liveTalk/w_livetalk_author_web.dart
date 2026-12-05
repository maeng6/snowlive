/// 라이브톡 작성자 표시 규칙. 피드·상세·댓글이 같이 쓴다.
///
/// 서버는 익명 글의 `user_info`를 **완전히는** 치환해주지 않는다(프로필 사진
/// URL이 그대로 남아 온다). 앱과 같은 규칙으로 클라에서 한 번 더 막는다.
library;

import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:flutter/material.dart';

/// 익명이면 닉네임을 '익명'으로 고정한다.
String liveTalkAuthorName(bool? isAnonymous, String? name) {
  if (isAnonymous == true) return '익명';
  return (name != null && name.isNotEmpty) ? name : '익명';
}

/// 익명이면 프로필 사진을 쓰지 않는다(기본 이미지로 떨어진다).
String? liveTalkAuthorAvatarUrl(bool? isAnonymous, String? url) =>
    isAnonymous == true ? null : url;

/// 익명이면 프로필 미리보기 팝업으로 가지 않는다.
int? liveTalkAuthorUserId(bool? isAnonymous, int? userId) =>
    isAnonymous == true ? null : userId;

/// 라이브톡 기본 프로필 이미지 — 앱과 같은 스노우라이브 로고 원형.
/// (웹 공통 [WebAvatar]의 폴백은 `Icons.person`이라 라이브톡만 다르다.)
Widget liveTalkDefaultAvatar(double size) => Image.asset(
      'assets/imgs/profile/img_profile_default_circle.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    );

/// 실시간현황(스키장이 붙은 글)의 장소 뱃지. 앱 피드와 같은 규격.
Widget liveTalkPlaceBadge(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: SDSColor.blue50,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SDSTextStyle.bold.copyWith(
          fontSize: 12,
          color: SDSColor.snowliveBlue,
        ),
      ),
    );

/// 스키장·슬로프를 각각 뱃지로 놓은 줄. 둘 다 없으면 null.
Widget? liveTalkPlaceBadges(String? resort, String? slope) {
  final hasResort = resort != null && resort.isNotEmpty;
  final hasSlope = slope != null && slope.isNotEmpty;
  if (!hasResort && !hasSlope) return null;
  return Row(
    children: [
      if (hasResort) Flexible(child: liveTalkPlaceBadge(resort)),
      if (hasResort && hasSlope) const SizedBox(width: 4),
      if (hasSlope) Flexible(child: liveTalkPlaceBadge(slope)),
    ],
  );
}
