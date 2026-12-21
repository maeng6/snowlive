import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/model/m_liveTalk.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/core/util/util_1.dart';
import 'package:com.snowlive/mobile/view/liveTalk/v_liveTalk_imageScreen.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendDetail.dart';
import 'package:com.snowlive/core/viewmodel/liveTalk/vm_liveTalk.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

class LiveTalkFeedItem extends StatelessWidget {
  final FriendDetailViewModel _friendDetailViewModel =
      Get.find<FriendDetailViewModel>();
  final UserViewModel _userViewModel = Get.find<UserViewModel>();
  final LiveTalkViewModel _liveTalkViewModel = Get.find<LiveTalkViewModel>();
  final LiveTalk liveTalk;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onMore;
  final bool isLast;

  /// 첫 글은 위 여백을 줄인다 — 바로 위 필터 줄과 너무 떨어져 보여서.
  final bool isFirst;

  LiveTalkFeedItem({
    Key? key,
    required this.liveTalk,
    required this.onLike,
    required this.onComment,
    required this.onMore,
    this.isLast = false,
    this.isFirst = false,
  }) : super(key: key);

  double get _headerTop => isFirst ? 8 : 20;

  /// 익명 글은 서버 값과 무관하게 '익명'으로 고정한다.
  String get _displayName => liveTalk.isAnonymous == true
      ? '익명'
      : (liveTalk.userInfo?.displayName ?? '익명');

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: SDSColor.snowliveWhite,
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: SDSColor.gray50, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 상단 헤더.
          //  - 실시간현황(스키장 있음): 스키장·슬로프 → 날짜·시간 → 작성자(작게) 순으로 강조.
          //  - 일반 글: 기존처럼 작성자 + 시간.
          if (liveTalk.resortName != null && liveTalk.resortName!.isNotEmpty)
            _buildRealtimeHeader()
          else
            _buildHeader(),

          // 중간: 미디어 (있는 경우) — 영상이면 재생 위젯, 아니면 이미지
          if (liveTalk.imageUrl != null && liveTalk.imageUrl!.isNotEmpty)
            (liveTalk.isVideo ? _buildVideo(context) : _buildImage(context)),

          // 미디어 아래: 텍스트 본문 (있는 경우) — 인스타처럼 사진/영상 아래 캡션.
          if (liveTalk.description != null && liveTalk.description!.isNotEmpty)
            _buildContent(),

          // 하단: 좋아요 + 댓글
          _buildActions(),
        ],
      ),
    );
  }

  void _navigateToProfile() async {
    // 익명 글은 작성자 프로필로 이동 금지(프로필/닉네임 탭해도 무반응).
    if (liveTalk.isAnonymous == true) return;
    final userId = liveTalk.userId;
    if (userId == null) return;

    Get.toNamed(AppRoutes.friendDetail);
    await _friendDetailViewModel.fetchFriendDetailInfo(
      userId: _userViewModel.user.user_id,
      friendUserId: userId,
      season: _friendDetailViewModel.seasonDate,
    );
  }

  /// 실시간현황 헤더 — 일반 글과 **같은 자리**(좌측 아바타+닉네임)를 쓰고,
  /// 닉네임 아래 한 줄로 스키장·슬로프를 붙인다. 피드에 두 유형이 섞여도
  /// 닉네임을 찾는 위치가 바뀌지 않게 하려는 것.
  Widget _buildRealtimeHeader() {
    final resort = liveTalk.resortName ?? '';
    final slope = liveTalk.slopeName;
    // 시간 표기는 일반 라이브톡 글과 같은 '○○ 전' 형식으로 맞춘다.
    final rawTime = liveTalk.capturedAt ?? liveTalk.uploadTime;
    final timeStr = (rawTime != null && rawTime.isNotEmpty)
        ? GetDatetime().getAgoString(rawTime)
        : '';

    return Padding(
      padding: EdgeInsets.only(top: _headerTop, left: 16, right: 16, bottom: 6),
      child: Row(
        // 프사는 닉네임 줄에 맞춰 위로 붙인다.
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(onTap: _navigateToProfile, child: _buildAvatar()),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 첫 줄: 닉네임 + 시간
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: _navigateToProfile,
                        child: Text(
                          _displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SDSTextStyle.bold.copyWith(
                            fontSize: 13,
                            color: SDSColor.snowliveBlack,
                          ),
                        ),
                      ),
                    ),
                    if (timeStr.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        timeStr,
                        style: SDSTextStyle.regular.copyWith(
                          fontSize: 13,
                          color: SDSColor.gray400,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                // 둘째 줄: 스키장 · 슬로프를 각각 작은 뱃지로.
                Row(
                  children: [
                    Flexible(child: _placeBadge(resort)),
                    if (slope != null && slope.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Flexible(child: _placeBadge(slope)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onMore,
            child: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.more_horiz, color: SDSColor.gray200, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  /// 장소 뱃지 — 작게, 여백도 좁게. 이 글의 핵심이라 연한 블루로 묶는다.
  Widget _placeBadge(String text) {
    return Container(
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
  }

  /// 작성자 프로필 사진 — 두 헤더가 같이 쓴다(닉네임 x좌표를 맞추려고 같은 크기).
  /// 익명 글은 서버가 프로필 사진까지는 지워주지 않아서 여기서 기본 이미지로 막는다.
  static const double _kAvatar = 28;

  Widget _buildAvatar() {
    final userInfo = liveTalk.userInfo;
    final anonymous = liveTalk.isAnonymous == true;
    return Container(
      width: _kAvatar,
      height: _kAvatar,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: SDSColor.gray100,
      ),
      child: ClipOval(
        child:
            !anonymous &&
                userInfo?.profileImageUrl != null &&
                userInfo!.profileImageUrl!.isNotEmpty
            ? ExtendedImage.network(
                userInfo.profileImageUrl!,
                fit: BoxFit.cover,
                cache: true,
                cacheWidth: 84,
                cacheHeight: 84,
                loadStateChanged: (state) {
                  switch (state.extendedImageLoadState) {
                    case LoadState.loading:
                      return Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: Container(
                          width: _kAvatar,
                          height: _kAvatar,
                          color: Colors.white,
                        ),
                      );
                    case LoadState.failed:
                      return _buildDefaultAvatar();
                    case LoadState.completed:
                      return null;
                  }
                },
              )
            : _buildDefaultAvatar(),
      ),
    );
  }

  Widget _buildHeader() {
    final uploadTime = liveTalk.uploadTime;

    return Padding(
      padding: EdgeInsets.only(top: _headerTop, left: 16, right: 16, bottom: 6),
      child: Row(
        children: [
          // 프로필 이미지
          GestureDetector(onTap: _navigateToProfile, child: _buildAvatar()),
          const SizedBox(width: 6),

          // 닉네임 + 시간(바로 옆에 붙인다) — 남는 폭은 ⋯ 앞에서 비운다.
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: GestureDetector(
                    onTap: _navigateToProfile,
                    child: Text(
                      _displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SDSTextStyle.bold.copyWith(
                        fontSize: 13,
                        color: SDSColor.snowliveBlack,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  uploadTime != null
                      ? GetDatetime().getAgoString(uploadTime)
                      : '',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 13,
                    color: SDSColor.gray400,
                  ),
                ),
              ],
            ),
          ),

          // 더보기 버튼
          GestureDetector(
            onTap: onMore,
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Icon(Icons.more_horiz, color: SDSColor.gray200, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  /// 앱 공통 기본 프로필 이미지(스노우라이브 로고 원형).
  Widget _buildDefaultAvatar() {
    return Image.asset(
      'assets/imgs/profile/img_profile_default_circle.png',
      fit: BoxFit.cover,
    );
  }

  /// 영상(.mp4) — 정방형 박스 안에서 탭하면 재생/일시정지, 루프.
  Widget _buildVideo(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 16, right: 16, bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 1,
          child: _LiveTalkVideoPlayer(url: liveTalk.imageUrl!),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    const double maxHeight = 400;
    final imageUrl = liveTalk.imageUrl!;

    // 캐시된 크기가 있는지 확인
    final cachedSize = _liveTalkViewModel.getCachedImageSize(imageUrl);

    return GestureDetector(
      onTap: () {
        // ⌨️ 키보드(입력폼)가 올라와 있으면 첫 탭은 키보드만 내리고 확대보기는 열지 않는다.
        //    (키보드 내리려 이미지를 눌렀는데 뷰어까지 뜨는 오동작 방지)
        final primary = FocusManager.instance.primaryFocus;
        if (primary != null && primary.hasFocus) {
          primary.unfocus();
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                LiveTalkImageScreen(imageUrls: [imageUrl], initialIndex: 0),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(top: 4, left: 16, right: 16, bottom: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;

            // 캐시된 크기로 placeholder 높이 결정
            double placeholderHeight = 240;
            if (cachedSize != null) {
              placeholderHeight = cachedSize.height;
            }

            return ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ExtendedImage.network(
                imageUrl,
                cache: true,
                cacheHeight: 1600,
                loadStateChanged: (state) {
                  switch (state.extendedImageLoadState) {
                    case LoadState.loading:
                      return Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        period: const Duration(milliseconds: 1000),
                        child: Container(
                          width: maxWidth,
                          height: placeholderHeight,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      );
                    case LoadState.failed:
                      return Container(
                        width: maxWidth,
                        height: placeholderHeight,
                        decoration: BoxDecoration(
                          color: SDSColor.gray100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: SDSColor.gray400,
                            size: 48,
                          ),
                        ),
                      );
                    case LoadState.completed:
                      final rawImage = state.extendedImageInfo?.image;
                      if (rawImage == null) return null;

                      final originalWidth = rawImage.width.toDouble();
                      final originalHeight = rawImage.height.toDouble();
                      final aspectRatio = originalWidth / originalHeight;

                      // 너비 기준으로 계산한 높이
                      final heightByWidth = maxWidth / aspectRatio;

                      double finalWidth;
                      double finalHeight;

                      if (heightByWidth > maxHeight) {
                        // 높이가 400을 넘으면 높이 400 기준으로 너비 계산
                        finalHeight = maxHeight;
                        finalWidth = maxHeight * aspectRatio;
                      } else {
                        // 높이가 400 이하면 너비 꽉 차게
                        finalWidth = maxWidth;
                        finalHeight = heightByWidth;
                      }

                      // 크기를 캐시에 저장 (다음 스크롤 시 사용)
                      _liveTalkViewModel.cacheImageSize(
                        imageUrl,
                        finalWidth,
                        finalHeight,
                      );

                      return Center(
                        child: SizedBox(
                          width: finalWidth,
                          height: finalHeight,
                          child: ExtendedRawImage(
                            image: rawImage,
                            fit: BoxFit.cover,
                          ),
                        ),
                      );
                  }
                },
              ),
            );
          },
        ),
      ),
    );
  }

  /// 실시간현황 캡션: "{스키장}{ · 슬로프} · {yyyy-MM-dd HH:mm}" (회색)
  Widget _buildRealtimeCaption() {
    final resort = liveTalk.resortName ?? '';
    final slope = liveTalk.slopeName;
    final timeStr = _formatCaptionTime(
      liveTalk.capturedAt ?? liveTalk.uploadTime,
    );

    final buf = StringBuffer(resort);
    if (slope != null && slope.isNotEmpty) buf.write(' · $slope');
    if (timeStr.isNotEmpty) buf.write(' · $timeStr');

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 6),
      child: Text(
        buf.toString(),
        style: SDSTextStyle.regular.copyWith(
          fontSize: 12,
          color: SDSColor.gray400,
        ),
      ),
    );
  }

  /// ISO8601/서버 시간 문자열 → "yyyy-MM-dd HH:mm" (파싱 실패 시 앞 16자 폴백)
  String _formatCaptionTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) {
      return raw.length >= 16
          ? raw.substring(0, 16).replaceFirst('T', ' ')
          : raw;
    }
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }

  Widget _buildContent() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 6),
      child: Text(
        liveTalk.description!,
        style: SDSTextStyle.regular.copyWith(
          fontSize: 15,
          color: SDSColor.snowliveBlack,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildActions() {
    final isLiked = liveTalk.isLiked ?? false;
    final likeCount = liveTalk.likeCount ?? 0;
    final commentCount = liveTalk.commentCount ?? 0;

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 4, bottom: 6),
      child: Row(
        children: [
          // 좋아요 버튼
          GestureDetector(
            onTap: onLike,
            child: Row(
              children: [
                SvgPicture.asset(
                  isLiked
                      ? 'assets/imgs/icons/icon_livetalk_like_on.svg'
                      : 'assets/imgs/icons/icon_livetalk_like_off.svg',
                  width: 20,
                  height: 20,
                ),
                const SizedBox(width: 2),
                Text(
                  likeCount > 0 ? '$likeCount' : '좋아요',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 13,
                    color: isLiked ? SDSColor.snowliveBlack : SDSColor.gray500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // 댓글 버튼
          GestureDetector(
            onTap: onComment,
            child: Row(
              children: [
                SvgPicture.asset(
                  commentCount > 0
                      ? 'assets/imgs/icons/icon_livetalk_reply_on.svg'
                      : 'assets/imgs/icons/icon_livetalk_reply_off.svg',
                  width: 20,
                  height: 20,
                ),
                const SizedBox(width: 2),
                Text(
                  commentCount > 0 ? '$commentCount' : '댓글',
                  style: SDSTextStyle.regular.copyWith(
                    fontSize: 13,
                    color: SDSColor.gray500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 실시간현황 피드 영상 플레이어.
/// 음소거 루프로 자동재생, 탭하면 일시정지/재생 토글. 로딩 중 셔머.
class _LiveTalkVideoPlayer extends StatefulWidget {
  final String url;

  const _LiveTalkVideoPlayer({Key? key, required this.url}) : super(key: key);

  @override
  State<_LiveTalkVideoPlayer> createState() => _LiveTalkVideoPlayerState();
}

class _LiveTalkVideoPlayerState extends State<_LiveTalkVideoPlayer>
    with AutomaticKeepAliveClientMixin {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _loading = false;
  bool _failed = false;

  // 피드에서 '화면에 보이면' 자동으로 로드·재생한다(음소거·반복). 60% 이상 보이면 재생,
  // 거의 안 보이면(20% 미만) 일시정지해 리스트를 스크롤해도 한 번에 한 영상만 재생된다.
  // 🔒 캐싱: 한 번 로드하면 AutomaticKeepAliveClientMixin으로 이 위젯을 리스트에서
  //    살려둔다 → 스크롤로 벗어났다 돌아와도 컨트롤러가 그대로라 재다운로드·재초기화 없이
  //    즉시 재생된다. (networkUrl 기반 — ExoPlayer가 캐시 파일 포맷을 못 읽어 영상이
  //    안 뜨던 file 캐시 방식은 폐기)
  // 탭하면 소리 on/off 토글.
  bool _muted = true;
  bool _disposed = false;

  @override
  bool get wantKeepAlive => _initialized; // 로드된 영상만 리스트에서 살려둔다

  Future<void> _ensureInitAndPlay() async {
    if (_disposed || _failed) return;
    if (_initialized) {
      final c = _controller;
      if (c != null && !c.value.isPlaying) c.play();
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
      );
      await controller.initialize();
      controller.setLooping(true);
      controller.setVolume(_muted ? 0 : 1);
      if (_disposed || !mounted) {
        controller.dispose();
        if (mounted) setState(() => _loading = false);
        return;
      }
      controller.play();
      setState(() {
        _controller = controller;
        _initialized = true;
        _loading = false;
      });
      updateKeepAlive(); // 로드 완료 → 리스트에서 살려두기 시작
    } catch (e) {
      print('LiveTalk video init error: $e');
      if (mounted)
        setState(() {
          _failed = true;
          _loading = false;
        });
    }
  }

  void _pause() {
    final c = _controller;
    if (c != null && c.value.isPlaying) c.pause();
  }

  // 화면 노출 비율 변화 → 자동 재생/정지.
  void _onVisibility(VisibilityInfo info) {
    if (_disposed) return;
    final frac = info.visibleFraction;
    if (frac >= 0.6) {
      _ensureInitAndPlay();
    } else if (frac < 0.2) {
      _pause();
    }
  }

  // 탭: 소리 on/off 토글(영상은 계속 재생).
  void _toggleSound() {
    final c = _controller;
    if (c == null || !_initialized) {
      // 아직 로드 전이면 탭으로 즉시 재생 시작.
      _ensureInitAndPlay();
      return;
    }
    setState(() {
      _muted = !_muted;
      c.setVolume(_muted ? 0 : 1);
      if (!c.value.isPlaying) c.play();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // AutomaticKeepAliveClientMixin 필수
    if (_failed) {
      return Container(
        color: SDSColor.gray100,
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: SDSColor.gray400,
            size: 48,
          ),
        ),
      );
    }
    final c = _controller;
    final ready = _initialized && c != null;
    return VisibilityDetector(
      key: Key('ltvid_${widget.url}'),
      onVisibilityChanged: _onVisibility,
      child: GestureDetector(
        onTap: _toggleSound,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 로드 전/중에는 스켈레톤 쉬머(검정화면 대신), 로드 후 영상(cover).
            if (ready)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: c.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              )
            else
              Shimmer.fromColors(
                baseColor: SDSColor.gray200,
                highlightColor: SDSColor.gray100,
                child: Container(color: SDSColor.gray200),
              ),
            // 음소거 상태 표시(우하단) — 탭하면 소리 켜짐 안내
            if (ready)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _muted ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
