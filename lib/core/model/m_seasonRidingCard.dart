/// 시즌 기록 카드 모델
class SeasonRidingCard {
  int? userId;
  String? displayName;
  String? profileImageUrlUser;
  String? season;
  int? totalSlopeCount;
  double? totalDistance;
  double? topSpeed;
  double? avgSpeed; // 시즌 평균 활강속도(km/h) — 카드 표시용(최고속도 대체)
  double? avgSlope;
  String? createdAt;
  String? updatedAt;

  SeasonRidingCard({
    this.userId,
    this.displayName,
    this.profileImageUrlUser,
    this.season,
    this.totalSlopeCount,
    this.totalDistance,
    this.topSpeed,
    this.avgSpeed,
    this.avgSlope,
    this.createdAt,
    this.updatedAt,
  });

  SeasonRidingCard.fromJson(Map<String, dynamic> json) {
    userId = json['user_id'];
    displayName = json['display_name'];
    profileImageUrlUser = (json['profile_image_url_user_thumb'] ?? json['profile_image_url_user']);
    season = json['season'];
    totalSlopeCount = json['total_slope_count'];
    totalDistance = json['total_distance']?.toDouble();
    topSpeed = json['top_speed']?.toDouble();
    avgSpeed = json['avg_speed']?.toDouble();
    avgSlope = json['avg_slope']?.toDouble();
    createdAt = json['created_at'];
    updatedAt = json['updated_at'];
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'display_name': displayName,
      'profile_image_url_user': profileImageUrlUser,
      'season': season,
      'total_slope_count': totalSlopeCount,
      'total_distance': totalDistance,
      'top_speed': topSpeed,
      'avg_speed': avgSpeed,
      'avg_slope': avgSlope,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
