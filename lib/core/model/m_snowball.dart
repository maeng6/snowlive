class SnowballHomeResponse {
  List<SnowballKindRemain>? summary;   // [{kind, remaining}]
  List<SnowballRecord>? records;       // 눈송이 획득 기록
  List<SnowballSponsor>? sponsor;      // 스폰서 리스트

  SnowballHomeResponse({this.summary, this.records, this.sponsor});

  SnowballHomeResponse.fromJson(Map<String, dynamic> json) {
    summary = (json['summary'] as List?)
        ?.map((v) => SnowballKindRemain.fromJson(v))
        .toList();
    records = (json['records'] as List?)
        ?.map((v) => SnowballRecord.fromJson(v))
        .toList();
    sponsor = (json['sponsor'] as List?)
        ?.map((v) => SnowballSponsor.fromJson(v))
        .toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'summary': summary?.map((e) => e.toJson()).toList(),
      'records': records?.map((e) => e.toJson()).toList(),
      'sponsor': sponsor?.map((e) => e.toJson()).toList(),
    };
  }
}

class SnowballKindRemain {
  String? kind;
  int? remaining;

  SnowballKindRemain({this.kind, this.remaining});

  SnowballKindRemain.fromJson(Map<String, dynamic> json) {
    kind = json['kind'];
    remaining = json['remaining'];
  }

  Map<String, dynamic> toJson() {
    return {
      'kind': kind,
      'remaining': remaining,
    };
  }
}

class SnowballSponsor {
  String? name;
  String? name_eng;
  String? logoUrl;
  String? landingUrl;
  String? badgeUrl;

  SnowballSponsor({this.name, this.logoUrl, this.landingUrl,this.badgeUrl});

  SnowballSponsor.fromJson(Map<String, dynamic> json) {
    name = json['name'];
    name_eng = json['name_eng'];
    logoUrl = json['logo_url'];
    landingUrl = json['landing_url'];
    badgeUrl = json['badge_url'];
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'name_eng': name_eng,
      'logo_url': logoUrl,
      'landing_url': landingUrl,
      'badge_url': badgeUrl,
    };
  }
}

class SnowballShopPagination {
  int? count;
  String? next;
  String? previous;
  List<SnowballShopItem>? results;

  SnowballShopPagination({
    this.count,
    this.next,
    this.previous,
    this.results,
  });

  SnowballShopPagination.fromJson(Map<String, dynamic> json) {
    count = json['count'];
    next = json['next'];
    previous = json['previous'];

    results = (json['results'] as List?)
        ?.map((e) => SnowballShopItem.fromJson(e))
        .toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'count': count,
      'next': next,
      'previous': previous,
      'results': results?.map((e) => e.toJson()).toList(),
    };
  }
}

// -----------------------------
// 상점 응답
// -----------------------------
class SnowballShopResponse {
  List<SnowballKindRemain>? summary;
  SnowballShopPagination? items;      // ❗ Pagination 적용
  List<SnowballShopItem>? brandItems;
  bool? isPremiumUser;

  SnowballShopResponse({
    this.summary,
    this.items,
    this.brandItems,
    this.isPremiumUser,
  });

  SnowballShopResponse.fromJson(Map<String, dynamic> json) {
    summary = (json['summary'] as List?)
        ?.map((e) => SnowballKindRemain.fromJson(e))
        .toList();

    // ❗ items는 Pagination 객체
    if (json['items'] != null && json['items'] is Map<String, dynamic>) {
      items = SnowballShopPagination.fromJson(json['items']);
    }

    // brand_items는 배열 그대로
    brandItems = (json['brand_items'] as List?)
        ?.map((e) => SnowballShopItem.fromJson(e))
        .toList();

    isPremiumUser = json['is_premium_user'];
  }

  Map<String, dynamic> toJson() {
    return {
      'summary': summary?.map((e) => e.toJson()).toList(),
      'items': items?.toJson(),
      'brand_items': brandItems?.map((e) => e.toJson()).toList(),
      'is_premium_user': isPremiumUser,
    };
  }
}


class PriceEntry {
  int? snowballKindId;
  int? snowballCount;

  PriceEntry({this.snowballKindId, this.snowballCount});

  PriceEntry.fromJson(Map<String, dynamic> json) {
    snowballKindId = json['snowball_kind_id'];
    snowballCount = json['snowball_count'];
  }

  Map<String, dynamic> toJson() {
    return {
      'snowball_kind_id': snowballKindId,
      'snowball_count': snowballCount,
    };
  }
}

class SnowballShopItem {
  String? name;
  String? description;
  int? itemCount; // 남은 수량 (혹은 null=무제한)
  String? imageUrl;
  int? snowballItemId;
  List<PriceEntry>? price; // [{snowball_kind_id, snowball_count}]
  bool? active;            // 내가 이미 구매했으면 false
  String? landingUrl;
  bool? isTierOnly;
  bool? isForMission;
  bool? isFieldGame;

  SnowballShopItem({
    this.name,
    this.description,
    this.itemCount,
    this.imageUrl,
    this.snowballItemId,
    this.price,
    this.active,
    this.landingUrl,
    this.isTierOnly,
    this.isForMission,
    this.isFieldGame,
  });

  SnowballShopItem.fromJson(Map<String, dynamic> json) {
    name = json['name'];
    description = json['description'];
    itemCount = json['item_count'];
    imageUrl = json['image_url'];
    snowballItemId = json['snowball_item_id'];
    price = (json['price'] as List?)
        ?.map((e) => PriceEntry.fromJson(e))
        .toList();
    active = json['active'];
    landingUrl = json['landing_url'];
    isTierOnly = json['is_tier_only'];
    isForMission = json['is_for_mission'];
    isFieldGame = json['is_field_game'];
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'item_count': itemCount,
      'image_url': imageUrl,
      'snowball_item_id': snowballItemId,
      'price': price?.map((e) => e.toJson()).toList(),
      'active': active,
      'landing_url': landingUrl,
      'is_tier_only': isTierOnly,
      'is_for_mission': isForMission,
      'is_field_game': isFieldGame,
    };
  }
}

/// 눈송이 상점 화면용 헬퍼. 가격은 [하얀, 황금] 순서로 내려온다(summary와 같은 순서).
extension SnowballShopItemX on SnowballShopItem {
  /// 현장 게임(눈송이 페이로 결제하고 참여) 여부. null이면 경품으로 본다.
  bool get isGame => isFieldGame == true;
  int get whitePrice =>
      (price != null && price!.isNotEmpty) ? (price![0].snowballCount ?? 0) : 0;
  int get goldPrice =>
      (price != null && price!.length > 1) ? (price![1].snowballCount ?? 0) : 0;
  /// 하얀·황금 눈송이가 모두 0개면 가격 줄을 숨긴다.
  bool get hasPrice => whitePrice > 0 || goldPrice > 0;
}

// -----------------------------
// 구매 기록
// -----------------------------
class SnowballBuyRecord {
  int? recordId;
  String? itemName;
  String? imageUrl;
  List<PriceEntry>? price;
  String? uploadTime;  // ISO 문자열
  bool? isFieldGame;   // 현장게임 여부
  bool? isReceived;    // 수령 처리 여부

  SnowballBuyRecord({
    this.recordId,
    this.itemName,
    this.imageUrl,
    this.price,
    this.uploadTime,
    this.isFieldGame,
    this.isReceived,
  });

  SnowballBuyRecord.fromJson(Map<String, dynamic> json) {
    recordId = json['record_id'];
    itemName = json['item_name'];
    imageUrl = json['image_url'];
    price = (json['price'] as List?)
        ?.map((e) => PriceEntry.fromJson(e))
        .toList();
    uploadTime = json['upload_time'];
    isFieldGame = json['is_field_game'];
    isReceived = json['is_received'];
  }

  Map<String, dynamic> toJson() {
    return {
      'record_id': recordId,
      'item_name': itemName,
      'image_url': imageUrl,
      'price': price?.map((e) => e.toJson()).toList(),
      'upload_time': uploadTime,
      'is_field_game': isFieldGame,
      'is_received': isReceived,
    };
  }
}

// -----------------------------
// 눈송이 기록(개별 기록 객체)
// -----------------------------
class SnowballRecord {
  int? snowballRecordId;
  int? userId;
  String? passTime;
  String? coordinates; // 서버가 문자열/Geo JSON을 문자열 형태로 제공한다고 가정
  bool? active;
  String? color;
  String? slopeName;

  SnowballRecord({
    this.snowballRecordId,
    this.userId,
    this.passTime,
    this.coordinates,
    this.active,
    this.color,
    this.slopeName,
  });

  SnowballRecord.fromJson(Map<String, dynamic> json) {
    snowballRecordId = json['snowball_record_id'];
    userId = json['user_id'];
    passTime = json['pass_time'];
    coordinates = json['coordinates'];
    active = json['active'];
    color = json['snowball_kind'];
    slopeName = json['slope_name'];
  }

  Map<String, dynamic> toJson() {
    return {
      'snowball_record_id': snowballRecordId,
      'user_id': userId,
      'pass_time': passTime,
      'coordinates': coordinates,
      'active': active,
      'color': color,
      'slope_name': slopeName,
    };
  }
}

// -----------------------------
// 미션 상태
// -----------------------------
class MissionPiece {
  String? title;
  bool? complete;

  MissionPiece({this.title, this.complete});

  MissionPiece.fromJson(Map<String, dynamic> json) {
    title = json['title'];
    complete = json['complete'];
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'complete': complete,
    };
  }
}

class MissionStatus {
  Map<String, MissionPiece>? missionStatus;
  bool? completeTotal;
  List<BrandItemPremium>? brandItemPremium;
  List<BrandItemBasic>? brandItemBasic;
  bool? isApplied;
  String? badgeUrl;
  int? snowballSponsorId;
  String? sponsorEngName;
  SnowballCount? snowballCount;
  int? missionApplyId;
  int? snowballItemBrandId;

  MissionStatus({
    this.missionStatus,
    this.completeTotal,
    this.brandItemPremium,
    this.brandItemBasic,
    this.isApplied,
    this.badgeUrl,
    this.snowballSponsorId,
    this.sponsorEngName,
    this.snowballCount,
    this.missionApplyId,
    this.snowballItemBrandId,
  });

  MissionStatus.fromJson(Map<String, dynamic> json) {
    final ms = json['mission_status'];
    if (ms is Map) {
      missionStatus = {};
      ms.forEach((k, v) {
        missionStatus![k.toString()] = MissionPiece.fromJson(Map<String, dynamic>.from(v));
      });
    }
    completeTotal = json['complete_total'];
    brandItemPremium = (json['brand_item_premium'] as List?)
        ?.map((e) => BrandItemPremium.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    brandItemBasic = (json['brand_item_basic'] as List?)
        ?.map((e) => BrandItemBasic.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    isApplied = json['is_applied'];
    badgeUrl = json['badge_url'];
    sponsorEngName = json['sponsor_name_eng'];
    snowballSponsorId = json['snowball_sponsor_id'];
    missionApplyId = json['snowball_mission_apply_list_id'];
    snowballItemBrandId = json['snowball_item_brand_id'];

    final sc = json['snowball_count'];
    if (sc is Map) {
      snowballCount = SnowballCount.fromJson(Map<String, dynamic>.from(sc));
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'mission_status': missionStatus?.map((k, v) => MapEntry(k, v.toJson())),
      'complete_total': completeTotal,
      'brand_item_premium': brandItemPremium?.map((e) => e.toJson()).toList(),
      'brand_item_basic': brandItemBasic?.map((e) => e.toJson()).toList(),
      'is_applied': isApplied,
      'snowball_sponsor_id': snowballSponsorId,
      'badge_url': badgeUrl,
      'snowball_mission_apply_list_id': missionApplyId,
      'sponsor_name_eng': sponsorEngName,
      'snowball_count': snowballCount?.toJson(),
      'snowball_item_brand_id': snowballItemBrandId,
    };
  }

  // === 👇 여기부터 추가 (title/complete만) ===

  /// 정렬된 미션 엔트리 (mission_1, mission_2 ... 순)
  List<MapEntry<String, MissionPiece>> get entriesSorted {
    final m = missionStatus ?? const {};
    final list = m.entries.toList();
    list.sort((a, b) => a.key.compareTo(b.key));
    return list;
  }

  /// 특정 미션 id의 title
  String titleOf(String id) => missionStatus?[id]?.title ?? '-';

  /// 특정 미션 id 완료 여부
  bool isComplete(String id) => missionStatus?[id]?.complete ?? false;
}


class SnowballCount {
  int? white;
  int? gold;
  int? white_on_slope;

  SnowballCount({this.white, this.gold, this.white_on_slope});

  SnowballCount.fromJson(Map<String, dynamic> json) {
    white = json['white'];
    gold = json['gold'];
    white_on_slope = json['white_on_slope'];
  }

  Map<String, dynamic> toJson() {
    return {
      'white': white,
      'gold': gold,
      'white_on_slope': white_on_slope,
    };
  }
}


class BrandItemPremium {
  int? snowballItemBrandId;
  String? name;
  String? description;
  String? imageUrl;
  String? image_url_bg;
  int? itemCount;
  String? landingUrl;
  int? eventDate;
  SponsorInfo? sponsor; // ✅ 추가된 필드

  BrandItemPremium({
    this.snowballItemBrandId,
    this.name,
    this.description,
    this.imageUrl,
    this.image_url_bg,
    this.itemCount,
    this.landingUrl,
    this.eventDate,
    this.sponsor,
  });

  BrandItemPremium.fromJson(Map<String, dynamic> json) {
    snowballItemBrandId = json['snowball_item_brand_id'];
    name = json['name'];
    description = json['description'];
    imageUrl = json['image_url'];
    image_url_bg = json['image_url_bg'];
    itemCount = json['item_count'];
    landingUrl = json['landing_url'];
    eventDate = json['event_date'];

    // ✅ sponsor가 존재하면 파싱
    if (json['sponsor'] != null) {
      sponsor = SponsorInfo.fromJson(Map<String, dynamic>.from(json['sponsor']));
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'snowball_item_brand_id': snowballItemBrandId,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'image_url_bg': image_url_bg,
      'item_count': itemCount,
      'landing_url': landingUrl,
      'event_date': eventDate,
      if (sponsor != null) 'sponsor': sponsor!.toJson(), // ✅ sponsor 직렬화
    };
  }
}

/// ✅ 새로 추가된 스폰서 서브모델
class SponsorInfo {
  int? snowballSponsorId;
  String? name;
  String? nameEng;
  String? logoUrl;

  SponsorInfo({
    this.snowballSponsorId,
    this.name,
    this.nameEng,
    this.logoUrl,
  });

  SponsorInfo.fromJson(Map<String, dynamic> json) {
    snowballSponsorId = json['snowball_sponsor_id'];
    name = json['name'];
    nameEng = json['name_eng'];
    logoUrl = json['logo_url'];
  }

  Map<String, dynamic> toJson() {
    return {
      'snowball_sponsor_id': snowballSponsorId,
      'name': name,
      'name_eng': nameEng,
      'logo_url': logoUrl,
    };
  }
}

class BrandItemBasic {
  int? snowballItemId;
  String? name;
  String? description;
  String? imageUrl;
  List<PriceEntry>? price;
  String? landingUrl;
  int? eventDate;
  bool? isFieldGame;
  bool? isTierOnly;
  bool? isForMission;

  BrandItemBasic({
    this.snowballItemId,
    this.name,
    this.description,
    this.imageUrl,
    this.price,
    this.landingUrl,
    this.eventDate,
    this.isFieldGame,
    this.isTierOnly,
    this.isForMission,
  });

  BrandItemBasic.fromJson(Map<String, dynamic> json) {
    snowballItemId = json['snowball_item_id'];
    name = json['name'];
    description = json['description'];
    imageUrl = json['image_url'];
    price = (json['price'] as List?)
        ?.map((e) => PriceEntry.fromJson(e))
        .toList();
    landingUrl = json['landing_url'];
    eventDate = json['event_date'];
    isFieldGame = json['is_field_game'];
    isTierOnly = json['is_tier_only'];
    isForMission = json['is_for_mission'];
  }

  Map<String, dynamic> toJson() {
    return {
      'snowball_item_id': snowballItemId,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'price': price?.map((e) => e.toJson()).toList(),
      'landing_url': landingUrl,
      'event_date': eventDate,
      'is_field_game': isFieldGame,
      'is_tier_only': isTierOnly,
      'is_for_mission': isForMission,
    };
  }
}
