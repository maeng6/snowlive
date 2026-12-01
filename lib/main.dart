import 'dart:async';
import 'dart:io';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:com.snowlive/firebase_options.dart';
import 'package:com.snowlive/mobile/util/ride_log_recorder.dart';
import 'package:com.snowlive/core/util/pushNoitification.dart';
import 'package:com.snowlive/core/util/snowball_images.dart';
import 'package:com.snowlive/mobile/service/auto_liveon_service.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart'
    as bg;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:com.snowlive/core/viewmodel/friend/vm_friendDetail.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_authcheck.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_notificationController.dart';
import 'package:com.snowlive/mobile/viewmodel/vm_splashController.dart';
import 'package:com.snowlive/mobile/routes/routes.dart';
import 'package:com.snowlive/core/data/snowliveDesignStyle.dart';
import 'package:com.snowlive/core/viewmodel/vm_user.dart';
import 'package:com.snowlive/mobile/service/deep_link_service.dart';
import 'package:extended_image/extended_image.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/mobile/view/v_splashScreen.dart';
import 'package:intl/date_symbol_data_local.dart';

final navigatorKey = GlobalKey<NavigatorState>();

// 반드시 main 함수 외부에 작성합니다. (= 최상위 수준 함수여야 함)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (message.notification != null) {
    print("Notification Received!");
  }
}

// 푸시 알림 메시지와 상호작용을 정의합니다.
Future<void> setupInteractedMessage() async {
  // 앱이 종료된 상태에서 열릴 때 getInitialMessage 호출
  RemoteMessage? initialMessage =
  await FirebaseMessaging.instance.getInitialMessage();

  if (initialMessage != null) {
    _handleMessage(initialMessage);
  }

  // 앱이 백그라운드 상태일 때, 푸시 알림을 탭할 때 RemoteMessage 처리
  FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
}

// FCM에서 전송한 data를 처리합니다. /message 페이지로 이동하면서 해당 데이터를 화면에 보여줍니다.
void _handleMessage(RemoteMessage message) {
  // live_interrupted 타입은 NotificationController에서 처리
  final type = message.data['type'];
  if (type == 'live_interrupted') {
    return;
  }

  Future.delayed(const Duration(seconds: 1), () {
    // navigatorKey가 초기화되지 않은 경우 무시
    if (navigatorKey.currentState == null) {
      print('⚠️ Navigator가 아직 초기화되지 않음');
      return;
    }
    navigatorKey.currentState!.pushNamed("/message", arguments: message);
  });
}

/// iOS 완전종료 상태: bg_geo가 지오펜스 ENTER로 앱을 깨우면 이 헤드리스가 돈다.
/// '도착 라이브 알림' 모델 → 여기선 무거운 기록 대신 로컬 '도착 알림'만 띄운다.
/// 사용자가 알림을 탭하면 앱이 포그라운드로 열리며 경계 폴리곤 기준으로 라이브온(onArrivalTapped).
/// (Android는 네이티브 리시버가 알림을 직접 띄운다 — 이 헤드리스는 iOS 전용.)
@pragma('vm:entry-point')
Future<void> backgroundGeolocationHeadlessTask(bg.HeadlessEvent event) async {
  if (!Platform.isIOS) return;
  try {
    if (event.name != bg.Event.GEOFENCE) return;
    final gf = event.event as bg.GeofenceEvent;
    final rid = GeofenceAggregator.ridOf(gf.identifier);
    if (rid == null) return;
    final idx = GeofenceAggregator.idxOf(gf.identifier);

    // EXIT: 리조트 단위 합산 — 모든 원 밖(≥1→0)이면 진짜 이탈 → 억제 해제. (멀티원 갈래 이동은 무시.)
    if (gf.action == 'EXIT') {
      if (await GeofenceAggregator.onExit(rid, idx)) {
        await GeofenceAggregator.clearSuppressed(rid);
      }
      return;
    }
    if (gf.action != 'ENTER') return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('auto_liveon_arrival_enabled') != true) return; // '도착 라이브 알림' OFF면 무시

    // 원 안 집계는 억제 해제 보조로만(알림 발송과 분리). iOS는 EXIT 유실로 집계가 '원 안'으로
    // 영구 박제될 수 있어, 집계로 알림을 막으면 진짜 ENTER도 '이미 안'으로 무시돼 알림이 영영
    // 안 떴다(필드 확인) → 알림은 아래 rid별 디바운스만으로 판단한다.
    await GeofenceAggregator.onEnter(rid, idx);
    // 완전종료 헤드리스 = 떠났다 돌아온 상태 → 억제됐으면 진짜 재진입이므로 해제하고 진행.
    if (await GeofenceAggregator.isSuppressed(rid)) {
      await GeofenceAggregator.clearSuppressed(rid);
    }
    // 디바운스(집계와 무관, prefs 공유) — 재무장 가짜 ENTER/중복 스팸 억제(rid별 3분).
    if (!await GeofenceAggregator.tryArrivalNotify(rid)) return;
    WidgetsFlutterBinding.ensureInitialized();
    // 완전종료 상태 반경 ENTER → 블루 애로우 없는 '도착 알림'을 띄운다. 사용자가 탭하면
    // 앱이 포그라운드로 열리며 경계 폴리곤 기준으로 라이브온(AutoLiveOnService.onArrivalTapped).
    await AutoLiveOnService.showArrivalNotification(rid);
  } catch (_) {}
}

void main() {
  // [임시] 라이브온 이후 모든 로그를 파일로 남기려고 앱 전체를 Zone으로 감싼다.
  // ZoneSpecification.print 후킹으로 모든 print/debugPrint가 RideLogRecorder로 전달된다.
  runZonedGuarded<Future<void>>(() async {
  WidgetsFlutterBinding.ensureInitialized();

  // iOS 완전종료 지오펜스 깨움용 헤드리스 태스크 등록(enableHeadless:true와 함께 동작).
  if (Platform.isIOS) {
    try {
      bg.BackgroundGeolocation.registerHeadlessTask(
          backgroundGeolocationHeadlessTask);
    } catch (_) {}
  }

  // [임시] Flutter 프레임워크 에러도 로그 파일에 남긴다.
  final prevOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    RideLogRecorder.instance
        .log('FLUTTER ERROR: ${details.exceptionAsString()}\n${details.stack}');
    prevOnError?.call(details);
  };

  // 🛡️ 메모리 누수 방지: 이미지 캐시 크기 제한
  // - maximumSize: 최대 30개 이미지
  // - maximumSizeBytes: 최대 20MB
  // (백그라운드 전환 시 메모리 경고 감소)
  PaintingBinding.instance.imageCache.maximumSize = 30;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 20 * 1024 * 1024; // 20MB

  await initializeDateFormatting('ko', null);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // 카카오 로그인 SDK 초기화(네이티브 앱 키). 네이티브 앱 키는 클라이언트용이라 포함 가능.
  KakaoSdk.init(nativeAppKey: 'fdf31779d822436a2a29a68b19619e45');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  Get.put(UserViewModel(), permanent: true);
  Get.put(DeepLinkService(), permanent: true);
  Get.put(AuthCheckViewModel(), permanent: true);
  // 눈송이 상점 이미지 오버라이드(어드민 변경분)를 구독. 기본은 비어 있어 번들 에셋만 쓴다.
  Get.put(SnowballImages(), permanent: true);
  // 자동 라이브온(지오펜스) 서비스. 로컬 토글만 먼저 로드하고, 서버 설정/지오펜스 등록은
  // 로그인·홈 진입 후 refreshFromServer()에서 수행한다.
  Get.put(AutoLiveOnService(), permanent: true);

  HttpOverrides.global = MyHttpOverrides();

  // DI + splashUrl preload
  await Get.putAsync(() async {
    final controller = SplashController();
    await controller.loadLocalSplashUrl();
    return controller;
  }, permanent: true);

  Get.put(FriendDetailViewModel());

  // 푸시 알림 초기화 (순서대로 await하여 권한 요청 오버레이 충돌 방지)
  await PushNotification.init();

  // NotificationController를 먼저 초기화
  final notificationController = Get.put(NotificationController(), permanent: true);

  // 로컬 알림 초기화 (탭 콜백 연결)
  await PushNotification.localNotiInit(
    onNotificationTap: (payload) {
      notificationController.handleLocalNotificationPayload(payload);
    },
  );

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  setupInteractedMessage();

  runApp(MyApp());
  }, (error, stack) {
    // [임시] Zone에서 못 잡힌 비동기 에러도 로그에 남긴다.
    RideLogRecorder.instance.log('UNCAUGHT: $error\n$stack');
  }, zoneSpecification: ZoneSpecification(
    print: (self, parent, zone, line) {
      RideLogRecorder.instance.log(line);
      parent.print(zone, line); // 콘솔 출력도 그대로 유지
    },
  ));
}

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 앱 라이프사이클 변경 감지
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 🛡️ 백그라운드 진입 시 캐시 클리어 제거
    // iOS에서 포그라운드 복귀 시 이미지가 보라색으로 깨지는 문제 해결
    // 메모리가 필요하면 didHaveMemoryPressure에서 시스템이 알려줌
  }

  /// 시스템 메모리 경고 시 공격적인 캐시 정리 (iOS/Android 모두 호출됨)
  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    print('⚠️ 메모리 경고 - 캐시 전체 정리');
    _clearImageCaches();

    // 메모리 경고 시 캐시 크기 임시 축소
    PaintingBinding.instance.imageCache.maximumSize = 30;
    PaintingBinding.instance.imageCache.maximumSizeBytes = 20 << 20; // 20MB
  }

  /// 이미지 캐시 정리 (공통)
  void _clearImageCaches() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    clearMemoryImageCache(); // ExtendedImage 캐시
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      getPages: AppRoutes.pages,
      unknownRoute: GetPage(
        name: '/notfound',
        page: () => const SplashScreenWrapper(),
      ),
      navigatorObservers: [
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance)
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ko', 'KR'),
        Locale('en', 'US'),
      ],
      locale: const Locale('ko', 'KR'),
      theme: ThemeData(
        primaryColor: SDSColor.snowliveBlue,
        fontFamily: 'Pretendard',
      ),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.0)),
          child: child!,
        );
      },
      home: const SplashScreenWrapper(), // ⬅️ 핵심 진입점
    );
  }
}

class MyHttpOverrides extends HttpOverrides{
  @override
  HttpClient createHttpClient(SecurityContext? context){
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port)=> true;
  }
}

//TODO : 네이티브 Splah 생성/삭제 커맨드
//flutter pub run flutter_native_splash:create
//flutter pub run flutter_native_splash:remove
