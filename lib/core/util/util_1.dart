import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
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

