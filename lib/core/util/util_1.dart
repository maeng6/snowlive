import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:com.snowlive/core/api/api_login.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class TimeStamp{

  late String agoTime;

  String yyyymmddFormat(Timestamp timestamp) {
    final DateFormat formatter = DateFormat('yyyy.MM.dd');
    final dateTime = timestamp.toDate();
    final formattedDateTime = formatter.format(dateTime);
    return formattedDateTime;
  }


  String getAgo(DateTime dateTime) {
    DateTime now = DateTime.now();
    Duration difference = now.difference(dateTime);

    if (difference.inDays >= 365) {
      int years = difference.inDays ~/ 365;
      return '$years년 전'; // 1년 이상인 경우 년으로 표현
    } else if (difference.inDays >= 30) {
      int months = difference.inDays ~/ 30;
      return '$months개월 전'; // 1개월 이상인 경우 개월로 표현
    } else if (difference.inDays >= 1) {
      return '${difference.inDays}일 전'; // 1일 이상인 경우 일로 표현
    } else if (difference.inHours >= 1) {
      return '${difference.inHours}시간 전'; // 1시간 이상인 경우 시간으로 표현
    } else if (difference.inMinutes >= 1) {
      return '${difference.inMinutes}분 전'; // 1분 이상인 경우 분으로 표현
    } else {
      return '방금 전'; // 그 외의 경우 방금 전으로 반환
    }
  }


}

class GetDatetime{

  late String agoTime;

  String yyyymmddFormat(DateTime dateTime) {
    final DateFormat formatter = DateFormat('yyyy.MM.dd');
    final formattedDateTime = formatter.format(dateTime);
    return formattedDateTime;
  }

  String yyyymmddFormatFromString(String dateString) {
    // 포매터는 절대 build를 죽이면 안 된다 — 예외를 던지지 않고 안전 폴백한다.
    // (비-ISO/빈 문자열이 들어오면 예전엔 FormatException이 build로 전파돼
    //  위젯 리빌드 크래시 루프가 났다. tryParse로 바꾸고 원본을 그대로 돌려준다.)
    final dateTime = DateTime.tryParse(dateString.trim());
    if (dateTime == null) return dateString;
    return DateFormat('yyyy.MM.dd').format(dateTime);
  }


  String getAgoString(String time) {
    DateTime dateTime = DateTime.parse(time); // 문자열을 DateTime으로 변환
    DateTime now = DateTime.now();
    Duration difference = now.difference(dateTime);

    if (difference.inDays >= 365) {
      int years = difference.inDays ~/ 365;
      return '$years년 전';
    } else if (difference.inDays >= 30) {
      int months = difference.inDays ~/ 30;
      return '$months개월 전';
    } else if (difference.inDays >= 1) {
      return '${difference.inDays}일 전'; // 1일 이상이면 날짜 형식으로 반환
    } else if (difference.inHours >= 1) {
      return '${difference.inHours}시간 전'; // 1시간 이상이면 시간 형식으로 반환
    } else if (difference.inMinutes >= 1) {
      return '${difference.inMinutes}분 전'; // 1분 이상이면 분 형식으로 반환
    } else {
      return '방금 전'; // 그 외의 경우 방금 전으로 반환
    }
  }




  String getDateTime(){
    var now = DateTime.now();
    return DateFormat('yyyy.MM.dd (E)', 'ko').format(now);
  }

}

Future<void> otherShare({required String contents}) async {
  // 스라웹(snowlive.kr / *.web.app)으로 열 때는 inapp=1을 붙여, 웹의 '앱으로 보기'
  // 유도 바텀시트를 띄우지 않게 한다(앱에서 이미 들어온 유저에게 중복 안내 방지).
  Uri url = Uri.parse(contents);
  try {
    final h = url.host.toLowerCase();
    final isSlWeb = h.contains('snowlive.kr') || h.endsWith('.web.app');
    if (isSlWeb && url.queryParameters['inapp'] != '1') {
      url = url.replace(queryParameters: {...url.queryParameters, 'inapp': '1'});
    }
  } catch (_) {}

  if (!await launchUrl(url)) {
    throw "Could not launch $contents";
  }
}

/// 배너 탭 랜딩 — 어드민 배너의 `authLogin`(snowlive.kr 체크박스)에 따라 갈린다.
///
/// authLogin=false(기본): 기존 흐름대로 [otherShare]로 연다.
/// authLogin=true(A안): 앱의 Firebase 세션으로 **커스텀 토큰**을 발급받아 landingUrl
/// 에 `?token=`으로 붙여 **외부 브라우저**로 로그인된 채 연다. 웹(vm_authcheck)이
/// 실제 쿼리/프래그먼트 쿼리 양쪽에서 token을 읽어 signInWithCustomToken 하므로
/// 같은 계정으로 바로 로그인된다(라이브로그 출시 홍보 배너 → 로그인된 웹 결제).
/// 토큰 발급에 실패해도 landingUrl은 외부 브라우저로 열어준다(웹 로그인 폴백).
Future<void> openBannerLanding({
  required String landingUrl,
  bool authLogin = false,
}) async {
  if (landingUrl.isEmpty) return;
  if (!authLogin) {
    await otherShare(contents: landingUrl);
    return;
  }
  Uri url = Uri.parse(landingUrl);
  // fromapp=1 — 웹이 '앱으로 보기' 유도 시트를 띄우지 않게 하는 마커. inapp=1과 달리
  // 웹 크롬·결제 UI는 그대로 둔다(외부 브라우저에서 결제를 받아야 하므로).
  final Map<String, String> q = {...url.queryParameters, 'fromapp': '1'};
  try {
    final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (idToken != null && idToken.isNotEmpty) {
      final res = await LoginAPI().webviewToken({'id_token': idToken});
      final token = (res.success && res.data is Map)
          ? res.data['custom_token'] as String?
          : null;
      if (token != null && token.isNotEmpty) {
        q['token'] = token;
      }
    }
  } catch (_) {}
  url = url.replace(queryParameters: q);
  // 외부 브라우저로 — 인앱 웹뷰가 아니라 OS 기본 브라우저에서 로그인된 채 결제까지.
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
    throw "Could not launch $landingUrl";
  }
}

Future<void> deleteFolder(String ref, String id) async {
  final storageRef = FirebaseStorage.instance.ref().child('$ref/#$id/');

  // 폴더 내의 모든 파일 가져오기
  final listResult = await storageRef.listAll();

  // 병렬로 파일 삭제 작업 수행
  await Future.wait(listResult.items.map((item) => item.delete()));
  print('파이어베이스 스토리지 이미지 삭제 완료');

  // 폴더 삭제 (비어있는 경우)
  try {
    await storageRef.delete();
    print('빈 폴더 삭제 완료');
  } catch (e) {
    print('빈 폴더 없음: $e');
  }
}

