class FriendDetailModel {
  late FriendUserInfo friendUserInfo;
  late SeasonRankingInfo seasonRankingInfo;
  late List<CalendarInfo> calendarInfo;

  // 기본 생성자
  FriendDetailModel() {
    friendUserInfo = FriendUserInfo();
    seasonRankingInfo = SeasonRankingInfo();
    calendarInfo = [];
  }

  // fromJson 생성자
  FriendDetailModel.fromJson(Map<String, dynamic> json) {
    friendUserInfo = FriendUserInfo.fromJson(json['friend_user_info']);
    seasonRankingInfo = SeasonRankingInfo.fromJson(json['season_ranking_info']);
    calendarInfo = (json['calender_info'] as List)
        .map((e) => CalendarInfo.fromJson(e))
        .toList();
  }
}

class FriendUserInfo {
  late int userId;
  late String displayName;
  late String? profileImageUrlUser;
  // 아바타는 썸네일(profileImageUrlUser)로 빠르게 그리되, 확대보기는 원본을 쓴다.
  late String? profileImageUrlUserOriginal;
  late String? crewName;
  late int? crewId;
  late String? stateMsg;
  late String favoriteResort;
  late int? favoriteResortId;
  late bool withinBoundary;
  late bool revealWb;
  late bool hideProfile;
  late bool areWeFriend;
  late bool bestFriend;
  late String? skiorboard;
  late String? sex;

  // 기본 생성자
  FriendUserInfo() {
    userId = 0;
    displayName = '';
    profileImageUrlUser = '';
    profileImageUrlUserOriginal = '';
    crewName = '';
    crewId = 0;
    stateMsg = null;
    favoriteResort = '';
    favoriteResortId = null;
    withinBoundary = false;
    revealWb = false;
    hideProfile = false;
    areWeFriend = false;
    bestFriend = false;
    skiorboard = '';
    sex = '';
  }

  // fromJson 생성자
  FriendUserInfo.fromJson(Map<String, dynamic> json) {
    userId = json['user_id'];
    displayName = json['display_name'];
    profileImageUrlUser = (json['profile_image_url_user_thumb'] ?? json['profile_image_url_user']);
    // 확대보기용 원본(원본 → 썸네일소스 → 썸네일 순).
    profileImageUrlUserOriginal = (json['profile_image_url_user'] ??
        json['profile_image_url_user_thumb_src'] ??
        json['profile_image_url_user_thumb']);
    crewName = json['crew_name'];
    crewId = json['crew_id'];
    stateMsg = json['state_msg'];
    favoriteResort = json['favorite_resort'];
    favoriteResortId = json['favorite_resort_id'];
    withinBoundary = json['within_boundary'];
    revealWb = json['reveal_wb'];
    hideProfile = json['hide_profile'];
    areWeFriend = json['are_we_friend'];
    bestFriend = json['best_friend'];
    skiorboard = json['skiorboard'];
    sex = json['sex'];
  }

  void setBestFriend(bool value) {
    bestFriend = value;
  }
}

class SeasonRankingInfo {
  late List<SlopeCountInfo> countInfo;
  late Map<String, dynamic> timeInfo;
  late double overallTotalScore;
  late int overallTotalCount;
  late int overallRank;
  late int timeInfo_maxCount;
  late double overallRankPercentage;
  late String overallTierIconUrl;
  late String primaryColor; // 기존 필드
  late String secondaryColor; // 기존 필드
  late String tierNameKor; // 기존 필드
  late String tierNameEng; // 새로 추가된 필드

  // 기본 생성자
  SeasonRankingInfo() {
    countInfo = [];
    timeInfo = {};
    timeInfo_maxCount = 0;
    overallTotalScore = 0.0;
    overallTotalCount = 0;
    overallRank = 0;
    overallRankPercentage = 0.0;
    overallTierIconUrl = '';
    primaryColor = '3D83ED';
    secondaryColor = 'F0F6FF';
    tierNameKor = '';
    tierNameEng = ''; // 기본값 추가
  }

  // fromJson 생성자
  SeasonRankingInfo.fromJson(Map<String, dynamic> json) {
    countInfo = (json['count_info'] as List)
        .map((e) => SlopeCountInfo.fromJson(e))
        .toList();
    timeInfo = {
      "00-08": json['time_info'][0],
      "08-10": json['time_info'][1],
      "10-12": json['time_info'][2],
      "12-14": json['time_info'][3],
      "14-16": json['time_info'][4],
      "16-18": json['time_info'][5],
      "18-20": json['time_info'][6],
      "20-22": json['time_info'][7],
      "22-00": json['time_info'][8],
    };
    timeInfo_maxCount = timeInfo.values.reduce((a, b) => a > b ? a : b);
    overallTotalScore = json['overall_total_score'];
    overallTotalCount = json['overall_total_count'];
    overallRank = json['overall_rank'];
    overallRankPercentage = json['overall_rank_percentage'];
    overallTierIconUrl = json['overall_tier_icon_url'] ?? '';
    primaryColor = json['primary_color'] ?? '3D83ED';
    secondaryColor = json['secondary_color'] ?? 'F0F6FF';
    tierNameKor = json['tier_name_kor'] ?? '';
    tierNameEng = json['tier_name_eng']?.toUpperCase() ?? ''; // 대문자로 변환하여 저장
  }
}


class CalendarInfo {
  late String date;
  late List<SlopeCountInfo> dailyInfo;
  late Map<String, dynamic> timeInfo;
  late int daily_total_count;
  late int timeInfo_maxCount;

  // 기본 생성자
  CalendarInfo() {
    date = '';
    dailyInfo = [];
    timeInfo = {};
    daily_total_count = 0;
    timeInfo_maxCount=0;
  }

  // fromJson 생성자
  CalendarInfo.fromJson(Map<String, dynamic> json) {
    date = json['date'];
    daily_total_count = json['daily_total_count'];
    dailyInfo = (json['daily_info'] as List)
        .map((e) => SlopeCountInfo.fromJson(e))
        .toList();
    timeInfo = {
      "00-08": json['time_info'][0],
      "08-10": json['time_info'][1],
      "10-12": json['time_info'][2],
      "12-14": json['time_info'][3],
      "14-16": json['time_info'][4],
      "16-18": json['time_info'][5],
      "18-20": json['time_info'][6],
      "20-22": json['time_info'][7],
      "22-00": json['time_info'][8],
    };
    timeInfo_maxCount = timeInfo.values.reduce((a, b) => a > b ? a : b);
  }
}

class SlopeCountInfo {
  late String slope;
  late int count;
  late double ratio;

  // 기본 생성자
  SlopeCountInfo() {
    slope = '';
    count = 0;
    ratio = 0.0;
  }

  // fromJson 생성자
  SlopeCountInfo.fromJson(Map<String, dynamic> json) {
    slope = json['slope'];
    count = json['count'];
    ratio = json['ratio'];
  }
}
