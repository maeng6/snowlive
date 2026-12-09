import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_liveTalk.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/web/util/responsive_web.dart';
import 'package:com.snowlive/web/widget/w_network_image_web.dart';
import 'package:com.snowlive/web/widget/w_web_more_menu_web.dart';
import 'package:com.snowlive/web/widget/w_web_profile_tap_web.dart';
import 'package:com.snowlive/web/view/liveTalk/w_livetalk_author_web.dart';
import 'package:com.snowlive/web/view/liveTalk/w_livetalk_video_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 좋아요/댓글 아이콘 — 모바일 앱([v_liveTalk_feedItem.dart])과 같은 에셋.
const String kLiveTalkLikeOnAsset = 'assets/imgs/icons/icon_livetalk_like_on.svg';
const String kLiveTalkLikeOffAsset = 'assets/imgs/icons/icon_livetalk_like_off.svg';
const String kLiveTalkReplyOnAsset = 'assets/imgs/icons/icon_livetalk_reply_on.svg';
const String kLiveTalkReplyOffAsset = 'assets/imgs/icons/icon_livetalk_reply_off.svg';

/// 카드 사이 간격 — PC·태블릿 44 / 모바일 40 (둘 다 목업 32에서 넓힘, 사용자 확정).
/// 구분선 없이 여백으로만 글을 나눈다. 카드 자체에는 상하 패딩이 없으므로
/// **쓰는 쪽이** 이 간격을 넣는다.
double liveTalkFeedItemGap(BuildContext context) =>
    context.screenType == WebScreenType.mobile ? 40 : 44;

/// 본문 사진 규격. 로딩 자리표시 비율은 어림값 —
/// 스켈레톤([LiveTalkFeedSkeleton])이 **같은 값을 써야** 스켈레톤 → 사진 전환에서
/// 크기가 튀지 않는다.
///
/// 사진 높이 상한 = 열 너비 × 이 비율(4:5 — 인스타그램 피드의 세로 한계).
///
/// 인스타그램 피드와 같은 규칙(사용자 확정) — **항상 폭을 꽉 채우고**, 높이는
/// 원본 비율대로 늘되 이 상한까지만. 상한을 넘는 사진(라이딩 카드 등)은 위아래가
/// 잘린다(인스타는 업로드 때 크롭시키지만 우리는 크롭 단계가 없어 표시에서 자른다).
///
/// ⚠️ 라이딩 카드를 **타입으로 구분할 방법이 없다** — 응답에 타입 필드가 없고
/// 저장 경로도 사진과 공용(`livetalk/{userId}_{ts}.{ext}`)이다. 확장자도 단서가
/// 못 된다: 카드는 항상 `.png`지만 앱에서 PNG 사진을 고르면 그것도 `.png`다
/// (`vm_liveTalk.dart`의 `_uploadImage`). 카드를 따로 다루려면 서버 필드가 필요하다.
const double kLiveTalkFeedImageMaxRatio = 1.25;
const double kLiveTalkFeedImageRatio = 1;
const double kLiveTalkFeedImageRadius = 4;
// 첨부 이미지는 피드 열 너비를 꽉 채운다(비율 그대로).
const double kLiveTalkFeedImageScale = 1;

/// 라이브톡 피드 1건. 세 폭 공용 — 폭에 따라 달라지는 건 바깥 열 너비뿐이다.
///
/// 목업에 닉네임 오른쪽으로 리조트명(`휘닉스`)이 있지만 API에 필드가 없어서
/// 넣지 않았다(user_info는 user_id/display_name/profile_image_url뿐).
class LiveTalkFeedItemWeb extends StatelessWidget {
  final LiveTalk item;

  /// 이미지(또는 라이딩 카드)를 탭했을 때.
  final VoidCallback onTapImage;

  /// 댓글 수를 탭했을 때. 데스크탑·태블릿은 상세 오버레이, 모바일은 댓글 화면.
  final VoidCallback onTapComment;

  final VoidCallback onTapLike;

  /// null이면 ⋯를 그리지 않는다(현재는 항상 그린다).
  final List<WebMoreAction> moreActions;
  final ValueChanged<WebMoreAction> onMoreAction;

  const LiveTalkFeedItemWeb({
    super.key,
    required this.item,
    required this.onTapImage,
    required this.onTapComment,
    required this.onTapLike,
    required this.moreActions,
    required this.onMoreAction,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = item.description != null && item.description!.trim().isNotEmpty;
    final hasImage = item.imageUrl != null && item.imageUrl!.isNotEmpty;

    // 카드에는 패딩·구분선이 없다(피그마 80:217022) — 글 사이는 여백
    // [kLiveTalkFeedItemGap]으로만 나눈다.
    //
    // 순서는 헤더 → **사진 → 글** → 액션이다(사용자 결정). 목업은 글이 사진 위지만,
    // 사진을 헤더 바로 아래에 두면 카드마다 사진 위치가 일정해 훑기 좋고 글이
    // 캡션처럼 읽힌다.
    //
    // 모바일은 블록 사이를 2씩 좁힌다(사용자 확정) — 카드 안이 조밀해질수록
    // 구분선 없이도 카드 사이 여백이 더 또렷하게 읽힌다.
    final tighten = context.screenType == WebScreenType.mobile ? 2.0 : 0.0;

    // 장소 뱃지가 붙으면 헤더가 두 줄이 되고 뱃지 밑변이 사진에 바짝 붙는다.
    // 그 경우에만 헤더↔사진 간격을 한 단계 넓힌다.
    final hasPlaceBadge = (item.resortName?.isNotEmpty ?? false) ||
        (item.slopeName?.isNotEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        if (hasImage) ...[
          SizedBox(height: (hasPlaceBadge ? 14 : 10) - tighten),
          _buildImage(),
        ],
        if (hasText) ...[
          // 사진 ↔ 글은 조금 넓게(14) — 헤더↔사진 10보다 한 단계 위(사용자 확정).
          SizedBox(height: (hasImage ? 14 : 10) - tighten),
          Text(
            item.description!,
            style: SDSTextStyle.regular.copyWith(
              // PC만 15로 키운다(사용자 확정) — 태블릿·모바일은 목업값 14 유지,
              // 폭 패스 때 함께 정리.
              fontSize: context.isDesktop ? 15 : 14,
              color: SDSColor.gray900,
              // 목업 lh 21 / 14.
              height: 1.5,
            ),
          ),
        ],
        // 본문 블록 ↔ 액션 줄 12.
        SizedBox(height: 12 - tighten),
        _buildActions(),
      ],
    );
  }

  Widget _buildHeader() {
    final userInfo = item.userInfo;
    final time = item.uploadTime != null ? GetDatetime().getAgoString(item.uploadTime!) : '';
    // 익명 글은 닉네임·프로필 사진·프로필 이동을 모두 막는다(앱과 같은 규칙).
    final anonymous = item.isAnonymous;
    final name = liveTalkAuthorName(anonymous, userInfo?.displayName);
    final avatarUrl = liveTalkAuthorAvatarUrl(anonymous, userInfo?.profileImageUrl);
    // 실시간현황(스키장이 붙은 글)은 닉네임 아래에 스키장·슬로프 뱃지를 단다.
    final badges = liveTalkPlaceBadges(item.resortName, item.slopeName);

    // 뱃지가 붙어 두 줄이 될 때만 위로 맞춘다. 뱃지가 없는 일반 글은 예전처럼
    // 아바타·이름·시간이 한 줄 가운데 정렬이다.
    final cross = badges != null
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center;

    // [아바타 30 + 10 + 이름 bold13 + 6 + 시간] …… [⋯ 26] (앱 피드와 같은 배치).
    return Row(
      crossAxisAlignment: cross,
      children: [
        WebProfileTap(
          userId: liveTalkAuthorUserId(anonymous, item.userId),
          name: name,
          avatarUrl: avatarUrl,
          child: ClipOval(
            child: (avatarUrl?.isNotEmpty ?? false)
                ? WebNetworkImage(
                    url: avatarUrl,
                    width: 30,
                    height: 30,
                    fallback: _defaultAvatar(),
                  )
                : _defaultAvatar(),
          ),
        ),
        // 아바타 ↔ 이름 10 (목업 12에서 줄임 — 사용자 확정, 세 폭 공통).
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 이름 바로 옆에 시간을 붙이고, 남는 폭은 ⋯ 앞에서 비운다.
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      style: SDSTextStyle.bold
                          .copyWith(fontSize: 13, color: SDSColor.gray900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (time.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(
                      time,
                      style: SDSTextStyle.regular
                          .copyWith(fontSize: 13, color: SDSColor.gray500),
                    ),
                  ],
                ],
              ),
              if (badges != null) ...[
                const SizedBox(height: 3),
                badges,
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        // 아이콘 26 + 히트 여백 1 = 클릭 영역 28 (웹 공통 표준).
        // 시간 텍스트보다 한 톤 연하게 — 주 동작이 아니라 눈에 덜 걸리게.
        WebMoreButton(
          iconSize: 26,
          hitPadding: 1,
          iconColor: SDSColor.gray300,
          actions: moreActions,
          onSelected: onMoreAction,
        ),
      ],
    );
  }

  Widget _buildImage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 열 너비를 꽉 채운다. 폭만 지정하면 원본 비율대로 높이가 잡혀
        // 위아래가 잘리지 않는다(cover/높이상한 제거).
        final imgW = constraints.maxWidth * kLiveTalkFeedImageScale;
        return Align(
          alignment: Alignment.centerLeft,
          child: ClipRRect(
            // 라운드 4 (피그마 80:217065).
            borderRadius: BorderRadius.circular(kLiveTalkFeedImageRadius),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onTapImage,
                // 영상(.mp4/.mov)은 `<video>`로 틀어준다. 실시간현황 촬영이
                // 정방형이라 1:1 상자에 담는다(원본 비율을 미리 알 수 없다).
                child: item.isVideo
                    ? SizedBox(
                        width: imgW,
                        child: AspectRatio(
                          aspectRatio: kLiveTalkFeedImageRatio,
                          child: liveTalkVideoView(
                            url: item.imageUrl!,
                            radius: kLiveTalkFeedImageRadius,
                            // 정사각형 박스를 꽉 채워 위아래를 자른다(앱 피드와 동일).
                            // 영상은 정사각형(720x720)으로 저장되므로 크롭해도 하단
                            // 워터마크가 잘리지 않는다.
                            fit: 'cover',
                          ),
                        ),
                      )
                    : WebNetworkImage(
                        url: item.imageUrl,
                        width: imgW,
                        // 폭에 맞춰 원본 비율 그대로(세로 안 잘림).
                        fit: BoxFit.fitWidth,
                        // 로딩 동안 1:1로 자리를 잡고, 받으면 원본 비율로 바뀐다.
                        placeholderAspectRatio: kLiveTalkFeedImageRatio,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActions() {
    final isLiked = item.isLiked == true;
    final commentCount = item.commentCount ?? 0;
    // 숫자 색은 **아이콘 on/off와 같이 움직인다**(피그마 80:217034 — 좋아요는
    // 내가 눌렀을 때, 댓글은 댓글이 있을 때 검정). on이면 gray900 / off면 gray400.
    return Row(
      children: [
        LiveTalkCountButton(
          // 아이콘은 모바일 앱과 같은 에셋을 그대로 쓴다.
          asset: isLiked ? kLiveTalkLikeOnAsset : kLiveTalkLikeOffAsset,
          textColor: isLiked ? SDSColor.gray900 : SDSColor.gray400,
          count: item.likeCount ?? 0,
          onTap: onTapLike,
        ),
        // 카운트 버튼 사이 8 (피그마 80:217042).
        const SizedBox(width: 8),
        LiveTalkCountButton(
          asset: commentCount > 0 ? kLiveTalkReplyOnAsset : kLiveTalkReplyOffAsset,
          textColor: commentCount > 0 ? SDSColor.gray900 : SDSColor.gray400,
          count: commentCount,
          onTap: onTapComment,
        ),
      ],
    );
  }

  Widget _defaultAvatar() => liveTalkDefaultAvatar(30);
}

/// 좋아요/댓글 수 버튼. 피드와 상세 패널이 공유한다.
/// 아이콘은 모바일 앱과 같은 SVG 에셋을 쓴다(색을 코드에서 입히지 않는다 —
/// 에셋 자체가 on/off 색을 들고 있다).
class LiveTalkCountButton extends StatelessWidget {
  final String asset;
  final Color textColor;
  final int count;

  /// null이면 표시만 하고 탭을 받지 않는다(상세 패널의 댓글 수).
  final VoidCallback? onTap;

  const LiveTalkCountButton({
    super.key,
    required this.asset,
    required this.textColor,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(asset, width: 20, height: 20),
            // 아이콘 ↔ 숫자 2, 숫자 regular 13 (피그마 80:217037).
            const SizedBox(width: 2),
            Text('$count', style: SDSTextStyle.regular.copyWith(fontSize: 13, color: textColor)),
          ],
        ),
      ),
    );
  }
}
