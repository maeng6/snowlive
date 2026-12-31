import UIKit
import Flutter
import ActivityKit
import UserNotifications
import WidgetKit
import CoreLocation  // 자동 라이브온: 네이티브 지오펜스(리전 모니터링)
import NidThirdPartyLogin  // 네이버 로그인 복귀 URL 처리
import MetricKit  // iOS 백그라운드 종료사유 측정(안드로이드 getExitReasons의 iOS짝)

@main
@objc class AppDelegate: FlutterAppDelegate {

  /// Live Activity 인스턴스 보관 (activityId -> Activity<LiveOnActivityAttributes>)
  var liveActivities: [String: Any] = [:]

  /// Live Activity push 토큰 캐시 — Dart 핸들러가 아직 준비 안 됐을 때 유실 방지(준비되면 replay).
  var pendingPtsToken: String? = nil
  var pendingUpdateTokens: [String: String] = [:]
  // ⚠️ 강한 참조 필수: weak면 registerFlutterChannels 반환 후 채널 객체가 해제돼 nil이 되고,
  //   네이티브→Dart invokeMethod가 조용히 무시된다(Dart→네이티브는 messenger 핸들러라 별개로 동작).
  var liveActivityChannelRef: FlutterMethodChannel? = nil

  // MARK: - 자동 라이브온 네이티브 지오펜스
  /// 리전 모니터링용 CLLocationManager. **반드시 didFinishLaunching에서 생성·delegate 연결**해야
  /// iOS가 리전 진입으로 앱을 백그라운드/완전종료에서 깨울 때 이 델리게이트로 이벤트가 온다.
  /// (bg_geo 미사용 — OS 표준 리전 모니터링. 모니터 중인 리전은 앱 재실행에도 유지된다.)
  let geofenceManager = CLLocationManager()
  // ⚠️ 강한 참조 필수(weak면 채널 해제→arrivalTap 등 네이티브→Dart invoke가 무시됨). 도착알림 탭 라이브온 버그 원인.
  var geofenceChannelRef: FlutterMethodChannel? = nil
  // UserDefaults 키
  static let kGeoLive = "snowlive_geo_live"              // 라이브 중이면 true → ENTER 알림 억제
  static let kGeoPendingRid = "snowlive_geo_pending_rid" // 도착 알림 탭한 리조트 id(앱이 소비)
  static let kGeoNames = "snowlive_geo_names"            // regionId → 리조트명
  // 어드민 킬스위치: effective(노출범위 available && 유저 토글)=false면 ENTER 알림 억제.
  // 기본 true(미설정 콜드스타트에서 과거 등록 리전이 즉시 막히지 않게; Dart가 곧 갱신).
  static let kArrivalEnabled = "snowlive_geo_arrival_enabled"
  // rid별 마지막 도착알림 시각(epoch). requestState가 등록마다 inside를 쏘므로 중복 억제용.
  static let kGeoLastNoti = "snowlive_geo_last_noti"
  // MetricKit: 최근 앱 종료사유 요약(Dart가 실행 시 1회 읽어 업로드로그에 남김).
  static let kLastExitSummary = "snowlive_last_exit_summary"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
  ) -> Bool {

    // (GoogleMaps 제거: 미사용 네이티브 SDK였음 — 앱 지도는 카카오맵 webview 사용)

    // ✅ 플러그인 등록
    GeneratedPluginRegistrant.register(with: self)

    // ✅ 알림 델리게이트
    UNUserNotificationCenter.current().delegate = self

    // ✅ 자동 라이브온 지오펜스: CLLocationManager delegate를 여기서 연결한다.
    //    iOS가 리전 진입으로 앱을 백그라운드/완전종료에서 깨우면 didFinishLaunching 직후
    //    이 델리게이트로 didEnterRegion이 온다. 모니터 중인 리전은 앱 재실행에도 유지되므로,
    //    여기서 delegate만 연결해두면 UI(Scene)가 없어도 ENTER를 받아 알림을 쏠 수 있다.
    geofenceManager.delegate = self
    geofenceManager.allowsBackgroundLocationUpdates = false // 연속 위치추적(파란화살표) 아님
    // ★ 핵심: 리전 모니터링만 켜두면 iOS는 백그라운드에서 위치를 거의 안 받아 '밖→안 진입'을
    //   평가할 기회가 없다(= Android는 되는데 iOS만 진입 미발사의 주원인). significant-location-
    //   change를 함께 돌려 ~500m/수분 이동마다 앱을 깨우고, 깰 때 iOS가 모니터 리전을 재평가해
    //   didEnterRegion이 발사되게 한다. SLC는 '항상 허용'이면 종료 상태에서도 앱을 깨운다.
    //   (SLC 자체는 파란 화살표를 띄우지 않는다.)
    startSignificantChangeIfPossible()
    geofenceNativeLog("launch: delegate 연결(monitored=\(geofenceManager.monitoredRegions.count))")

    // [HL-4a 생존 프로브] 위치이벤트로 앱이 (완전종료/jetsam 후) 재실행된 거면 네이티브 기록 프로브 자동재개.
    if launchOptions?[.location] != nil {
      RideNativeProbe.shared.resumeIfWasRunning(reason: "launch.location")
    }

    // ⚠️ iOS 26 UIScene 생명주기에선 이 시점에 window가 아직 없다(Scene 연결 시 생성).
    // 그래서 FlutterViewController가 필요한 채널 등록은 SceneDelegate가 Scene 연결 후
    // registerFlutterChannels(with:)를 호출해 처리한다.

    // ✅ 부팅 시 상태 로그
    debugNotificationSettings()
    if #available(iOS 16.1, *) { debugLiveActivitiesStatus() }

    // ✅ MetricKit 구독 — iOS가 앱을 왜 종료했는지(특히 백그라운드 메모리/워치독 등)
    //    집계 페이로드로 수신해 UserDefaults에 요약 저장한다. 다음 실행 때 Dart가 읽어
    //    업로드로그에 남긴다. 페이로드는 하루 1회(진단은 더 즉시) 전달된다.
    if #available(iOS 13.0, *) { MXMetricManager.shared.add(self) }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // MARK: - Flutter 네이티브 채널 등록
  /// 윈도우/루트VC가 준비된 뒤(Scene 연결 시점) SceneDelegate가 호출한다.
  func registerFlutterChannels(with controller: FlutterViewController) {
    print("✅ registerFlutterChannels, controller ready")

    // ============================
    // 1) 배터리 절약 모드 채널
    // ============================
    let batteryChannel = FlutterMethodChannel(
      name: "detect_battery_saver",
      binaryMessenger: controller.binaryMessenger
    )
    batteryChannel.setMethodCallHandler { (call, result) in
      if call.method == "isBatterySaverOn" {
        result(ProcessInfo.processInfo.isLowPowerModeEnabled)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    print("🔌 battery channel registered")

    // ============================
    // 1-a) iOS 종료사유(MetricKit) 채널 — Dart가 실행 시 최근 종료요약을 읽어 로그로 남긴다.
    // ============================
    let exitChannel = FlutterMethodChannel(
      name: "ios_exit_reasons",
      binaryMessenger: controller.binaryMessenger
    )
    exitChannel.setMethodCallHandler { (call, result) in
      if call.method == "getLastExitSummary" {
        let d = UserDefaults.standard
        let s = d.string(forKey: AppDelegate.kLastExitSummary)
        // 한 번 읽으면 비워 중복 로깅 방지.
        if s != nil { d.removeObject(forKey: AppDelegate.kLastExitSummary) }
        result(s)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    print("🪦 ios_exit_reasons channel registered")

    // ============================
    // 1-c) [HL-4a] 네이티브 라이딩 기록 생존 프로브 채널 (디버그/검증 전용)
    // ============================
    let rideNativeChannel = FlutterMethodChannel(
      name: "snowlive/ride_native",
      binaryMessenger: controller.binaryMessenger
    )
    rideNativeChannel.setMethodCallHandler { (call, result) in
      switch call.method {
      case "startProbe": RideNativeProbe.shared.start(); result(true)
      case "stopProbe": RideNativeProbe.shared.stop(); result(true)
      case "readProbe": result(RideNativeProbe.shared.readLog())
      case "clearProbe": RideNativeProbe.shared.clear(); result(true)
      case "probeRunning": result(RideNativeProbe.shared.running)
      // [HL-4b] 판별 JS 코어 네이티브 self-test: Dart가 넘긴 jsPath(캐시/번들)를 JSCore에 로드→judge.
      case "rideCoreSelfTest":
        let args = call.arguments as? [String: Any]
        let jsPath = (args?["jsPath"] as? String) ?? ""
        let ok = RideCoreJS.shared.loadFile(path: jsPath)
        let msg = ok ? RideCoreJS.shared.selfTest() : "load FAIL: \(RideCoreJS.shared.lastError)"
        // 결과를 프로브 로그에 남겨 '어드민 전송'으로 함께 올라가게.
        RideNativeProbe.shared.logLine("SELFTEST(iOS) \(msg)")
        result(msg)
      // [HL-4c] 공유상태 계약: Dart가 configureFromCheckWb 때마다 user/device/base/slopes/config 저장.
      case "saveRideState":
        let args = call.arguments as? [String: Any]
        let json = (args?["json"] as? String) ?? ""
        result(RideCommit.shared.saveState(json))
      // [HL-6] 현재 LA 상태 스냅샷 저장(네이티브가 눈송이 수만 덮어써 LA 갱신할 때 나머지 보존용).
      case "saveLaSnapshot":
        let args = call.arguments as? [String: Any]
        let json = (args?["json"] as? String) ?? ""
        result(RideCommit.shared.saveLaSnapshot(json))
      // [HL-4c] 밀린 커밋 큐 재전송(네트워크 → 백그라운드 큐에서 대기).
      case "drainCommitQueue":
        DispatchQueue.global(qos: .utility).async {
          let msg = RideCommit.shared.drainQueue()
          RideNativeProbe.shared.logLine("COMMIT(iOS) \(msg)")
          DispatchQueue.main.async { result(msg) }
        }
      // [HL-4c] 공유상태/큐 가시성 self-test(네트워크 없음).
      case "rideCommitStateSelfTest":
        let msg = RideCommit.shared.selfTestState()
        RideNativeProbe.shared.logLine("COMMIT(iOS) \(msg)")
        result(msg)
      case "rideCommitQueueCount":
        result(RideCommit.shared.queueCount())
      case "nativeLiveState":
        // [HL-6] 포어 복귀 시 Dart가 '네이티브 지금 라이딩중?/오늘수' 를 질의 → 즉시 UI 반영.
        var snap = RideCommit.shared.liveSnapshotForDart()
        snap["running"] = RideNativeProbe.shared.running
        if let d = try? JSONSerialization.data(withJSONObject: snap),
           let s = String(data: d, encoding: .utf8) { result(s) } else { result("{}") }
      default: result(FlutterMethodNotImplemented)
      }
    }
    print("🛰 ride_native probe channel registered")

    // ============================
    // 1-b) 자동 라이브온 네이티브 지오펜스 채널
    // ============================
    let geofenceChannel = FlutterMethodChannel(
      name: "snowlive/geofence",
      binaryMessenger: controller.binaryMessenger
    )
    self.geofenceChannelRef = geofenceChannel
    geofenceChannel.setMethodCallHandler { [weak self] (call, result) in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "register":
        // args: { geofences: [ {id, latitude, longitude, radius, name} ] }
        let args = call.arguments as? [String: Any]
        let list = (args?["geofences"] as? [[String: Any]]) ?? []
        self.registerGeofences(list)
        result(true)
      case "remove":
        self.removeAllGeofences()
        result(true)
      case "setLive":
        // args: { live: Bool } — 라이브 중이면 ENTER 알림 억제
        let live = (call.arguments as? [String: Any])?["live"] as? Bool ?? false
        UserDefaults.standard.set(live, forKey: AppDelegate.kGeoLive)
        self.geofenceNativeLog("setLive=\(live)")
        result(true)
      case "setArrivalEnabled":
        // args: { enabled: Bool } — 어드민 노출범위×유저토글의 실효값. false면 ENTER 알림 억제.
        let en = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? true
        UserDefaults.standard.set(en, forKey: AppDelegate.kArrivalEnabled)
        self.geofenceNativeLog("setArrivalEnabled=\(en)")
        result(true)
      case "consumePendingArrival":
        // 도착 알림 탭으로 저장된 rid를 앱이 가져가고 비운다.
        let d = UserDefaults.standard
        let rid = d.integer(forKey: AppDelegate.kGeoPendingRid)
        d.removeObject(forKey: AppDelegate.kGeoPendingRid)
        result(rid > 0 ? rid : nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    print("📍 geofence channel registered")

    // ============================
    // 2) Live Activity 채널
    // ============================
    let liveActivityChannel = FlutterMethodChannel(
      name: "live_activity",
      binaryMessenger: controller.binaryMessenger
    )

    liveActivityChannel.setMethodCallHandler { [weak self] (call, result) in
      guard let self = self else { return }

      switch call.method {

      // ---------- 시작 ----------
      case "start":
        if #available(iOS 16.1, *) {
          print("🟡 [LA] start() called from Flutter")

          guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("⚠️ [LA] Activities disabled by system/user")
            result(FlutterError(code:"NOT_ALLOWED", message:"Activities disabled", details:nil))
            return
          }

          self.ensureNotificationForLiveActivity { ok in
            guard ok else {
              result(FlutterError(code:"NOTIFICATIONS_DISABLED", message:"Notifications/LockScreen disabled", details:nil))
              return
            }

            guard let args = call.arguments as? [String: Any] else {
              print("❌ [LA] INVALID_ARGS (missing)")
              result(FlutterError(code:"INVALID_ARGS", message:"Missing arguments", details:nil)); return
            }

            var startAt: Date?
            if let n = args["liveOnStartAtMs"] {
              if let d = n as? Double { startAt = Date(timeIntervalSince1970: d / 1000.0) }
              else if let i64 = n as? Int64 { startAt = Date(timeIntervalSince1970: TimeInterval(i64) / 1000.0) }
              else if let i = n as? Int { startAt = Date(timeIntervalSince1970: TimeInterval(i) / 1000.0) }
              else if let num = n as? NSNumber { startAt = Date(timeIntervalSince1970: num.doubleValue / 1000.0) }
            }

            let todayRide = (args["todayRideCount"] as? Int) ?? (args["todayRideCount"] as? NSNumber)?.intValue
            let sessionRide = (args["sessionRideCount"] as? Int) ?? (args["sessionRideCount"] as? NSNumber)?.intValue
            let lastSlope = args["lastSlopeName"] as? String
            let resortName = args["resortName"] as? String ?? ""
            let liveFriendCount = (args["liveFriendCount"] as? Int) ?? (args["liveFriendCount"] as? NSNumber)?.intValue ?? 0
            let snowballCount = (args["snowballCount"] as? Int) ?? (args["snowballCount"] as? NSNumber)?.intValue ?? -1

            print("📍 [LA] resortName from Flutter: \(resortName)")

            // lastRideAt 파싱 (optional)
            var lastRideAt: Date? = nil
            if let n = args["lastRideAtMs"] {
              if let d = n as? Double { lastRideAt = Date(timeIntervalSince1970: d / 1000.0) }
              else if let i64 = n as? Int64 { lastRideAt = Date(timeIntervalSince1970: TimeInterval(i64) / 1000.0) }
              else if let i = n as? Int { lastRideAt = Date(timeIntervalSince1970: TimeInterval(i) / 1000.0) }
              else if let num = n as? NSNumber { lastRideAt = Date(timeIntervalSince1970: num.doubleValue / 1000.0) }
            }

            guard let _startAt = startAt,
                  let _today = todayRide,
                  let _session = sessionRide,
                  let _last = lastSlope else {
              print("❌ [LA] INVALID_ARGS (typed fields/date missing)")
              result(FlutterError(code:"INVALID_ARGS", message:"Bad args", details:nil)); return
            }

            let attributes = LiveOnActivityAttributes(liveOnStartAt: _startAt, resortName: resortName)
            let initial = LiveOnActivityAttributes.ContentState(
              todayRideCount: _today,
              sessionRideCount: _session,
              lastSlopeName: _last,
              lastRideAt: lastRideAt,
              liveFriendCount: liveFriendCount,
              snowballCount: snowballCount
            )

            do {
              let activity = try Activity.request(attributes: attributes, contentState: initial)
              self.liveActivities[activity.id] = activity
              print("✅ [LA] Live Activity started id = \(activity.id)")
              result(activity.id)
            } catch {
              print("❌ [LA] START_FAILED:", error.localizedDescription)
              result(FlutterError(code:"START_FAILED", message:error.localizedDescription, details:nil))
            }
          }

        } else {
          result(FlutterError(code:"UNSUPPORTED_IOS", message:"Requires iOS 16.1+", details:nil))
        }

      // ---------- 업데이트 ----------
      case "update":
        if #available(iOS 16.1, *) {
          guard
            let args = call.arguments as? [String: Any],
            let id = args["activityId"] as? String,
            let todayRide = (args["todayRideCount"] as? Int) ?? (args["todayRideCount"] as? NSNumber)?.intValue,
            let sessionRide = (args["sessionRideCount"] as? Int) ?? (args["sessionRideCount"] as? NSNumber)?.intValue,
            let lastSlope = args["lastSlopeName"] as? String,
            let activity = self.liveActivities[id] as? Activity<LiveOnActivityAttributes>
          else {
            print("❌ [LA] update NOT_FOUND/bad args:", String(describing: call.arguments))
            result(FlutterError(code:"NOT_FOUND", message:"Activity not found or bad args", details:nil)); return
          }

          // lastRideAt 파싱 (optional)
          var lastRideAt: Date? = nil
          if let n = args["lastRideAtMs"] {
            if let d = n as? Double { lastRideAt = Date(timeIntervalSince1970: d / 1000.0) }
            else if let i64 = n as? Int64 { lastRideAt = Date(timeIntervalSince1970: TimeInterval(i64) / 1000.0) }
            else if let i = n as? Int { lastRideAt = Date(timeIntervalSince1970: TimeInterval(i) / 1000.0) }
            else if let num = n as? NSNumber { lastRideAt = Date(timeIntervalSince1970: num.doubleValue / 1000.0) }
          }

          // liveFriendCount 파싱
          let liveFriendCount = (args["liveFriendCount"] as? Int) ?? (args["liveFriendCount"] as? NSNumber)?.intValue ?? 0
          let snowballCount = (args["snowballCount"] as? Int) ?? (args["snowballCount"] as? NSNumber)?.intValue ?? -1

          let state = LiveOnActivityAttributes.ContentState(
            todayRideCount: todayRide,
            sessionRideCount: sessionRide,
            lastSlopeName: lastSlope,
            lastRideAt: lastRideAt,
            liveFriendCount: liveFriendCount,
            snowballCount: snowballCount
          )
          Task { await activity.update(using: state) }
          print("🔄 [LA] updated id=\(id), lastSlope=\(lastSlope), liveFriends=\(liveFriendCount)")
          result(nil)
        } else {
          result(FlutterError(code:"UNSUPPORTED_IOS", message:"Requires iOS 16.1+", details:nil))
        }

      // ---------- 종료 ----------
      case "end":
        if #available(iOS 16.1, *) {
          guard
            let args = call.arguments as? [String: Any],
            let id = args["activityId"] as? String,
            let activity = self.liveActivities[id] as? Activity<LiveOnActivityAttributes>
          else {
            print("❌ [LA] end NOT_FOUND/bad args:", String(describing: call.arguments))
            result(FlutterError(code:"NOT_FOUND", message:"Activity not found or bad args", details:nil)); return
          }

          let reason = (args["reason"] as? String) ?? "unspecified"
          print("🛑 [LA] end() called (reason=\(reason)) id=\(id)")

          Task { await activity.end(dismissalPolicy: .immediate) }
          self.liveActivities.removeValue(forKey: id)
          print("✅ [LA] ended id=\(id)")
          result(nil)
        } else {
          result(FlutterError(code:"UNSUPPORTED_IOS", message:"Requires iOS 16.1+", details:nil))
        }

      // ---------- 모두 종료 ----------
      case "endAll":
        if #available(iOS 16.1, *) {
          print("🧹 [LA] endAll() called from Flutter")
          Task {
            for activity in Activity<LiveOnActivityAttributes>.activities {
              await activity.end(dismissalPolicy: .immediate)
              print("🛑 [LA] ended activity id=\(activity.id)")
            }
            self.liveActivities.removeAll()
            print("✅ [LA] endAll completed")
          }
          result(nil)
        } else {
          result(nil)  // iOS 16.1 미만은 무시
        }

      // ---------- Dart 토큰 핸들러 준비됨 → 캐시된 토큰 재전송 ----------
      case "flushPendingTokens":
        if #available(iOS 16.1, *) {
          self.flushPendingLiveActivityTokens()
        }
        result(nil)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
    print("🔌 live_activity channel registered")

    // Live Activity 토큰 관찰(push-to-start / 업데이트) → Dart로 전달 → 백엔드 등록.
    // iOS 17.2+ 완전종료 자동라이브온에서 LA를 '띄우려면' push-to-start 토큰이 백엔드에 있어야 한다.
    self.startLiveActivityTokenObservers(channel: liveActivityChannel)
  }

  // MARK: - Live Activity Push 토큰 관찰
  private func startLiveActivityTokenObservers(channel: FlutterMethodChannel) {
    guard #available(iOS 16.1, *) else { return }
    self.liveActivityChannelRef = channel

    // 1) push-to-start 토큰(iOS 17.2+): 앱 설치당 1개, 간헐 갱신. 완전종료 LA 시작에 필요.
    if #available(iOS 17.2, *) {
      Task {
        for await tokenData in Activity<LiveOnActivityAttributes>.pushToStartTokenUpdates {
          let hex = tokenData.map { String(format: "%02x", $0) }.joined()
          print("🪪 [LA] pushToStart token: \(hex.prefix(12))…")
          await MainActor.run {
            self.pendingPtsToken = hex // Dart 미준비 대비 캐시
            channel.invokeMethod("onPushToStartToken", arguments: hex)
          }
        }
      }
    }

    // 2) 새로 생성되는 모든 LA를 관찰 → 각 LA의 업데이트 토큰을 등록(푸시 콘텐츠 갱신용).
    Task {
      for await activity in Activity<LiveOnActivityAttributes>.activityUpdates {
        let actId = activity.id
        Task {
          for await tokenData in activity.pushTokenUpdates {
            let hex = tokenData.map { String(format: "%02x", $0) }.joined()
            print("🪪 [LA] update token(\(actId)): \(hex.prefix(12))…")
            await MainActor.run {
              self.pendingUpdateTokens[actId] = hex // Dart 미준비 대비 캐시
              channel.invokeMethod("onUpdateToken",
                                   arguments: ["activityId": actId, "token": hex])
            }
          }
        }
      }
    }
  }

  /// Dart가 토큰 핸들러를 등록한 직후 호출 → 이미 받아둔 토큰을 재전송(유실 방지).
  private func flushPendingLiveActivityTokens() {
    guard let channel = self.liveActivityChannelRef else { return }
    if let pts = self.pendingPtsToken {
      channel.invokeMethod("onPushToStartToken", arguments: pts)
    }
    for (actId, tok) in self.pendingUpdateTokens {
      channel.invokeMethod("onUpdateToken", arguments: ["activityId": actId, "token": tok])
    }
  }

  // MARK: - Deep Link (URL Scheme) 처리
  // 레거시(앱 생명주기) 경로 — UIScene에서는 SceneDelegate.scene(_:openURLContexts:)가 처리한다.
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
    // 네이버 로그인 복귀 URL은 네이버 SDK가 처리.
    if NidOAuth.shared.handleURL(url) {
      return true
    }
    if let controller = window?.rootViewController as? FlutterViewController {
      handleDeepLink(url, controller: controller)
    }
    return super.application(app, open: url, options: options)
  }

  // MARK: - 딥링크 전달 (AppDelegate/SceneDelegate 공통)
  func handleDeepLink(_ url: URL, controller: FlutterViewController) {
    print("📱 openURL → Flutter: \(url)")
    let channel = FlutterMethodChannel(name: "deep_link_native", binaryMessenger: controller.binaryMessenger)
    channel.invokeMethod("onDeepLink", arguments: url.absoluteString)
  }

  // MARK: - Debug / Helper methods (⚠️ 반드시 클래스 내부에 위치)

  /// 알림/잠금화면 허용 상태 로깅
  private func debugNotificationSettings() {
    UNUserNotificationCenter.current().getNotificationSettings { s in
      print("""
      🔔 UNNotificationSettings
        authorizationStatus = \(s.authorizationStatus.rawValue)  // 0:notDetermined 1:denied 2:authorized 3:provisional 4:ephemeral 5:scheduledSummary
        alertSetting        = \(s.alertSetting.rawValue)         // 0:notSupported 1:disabled 2:enabled
        lockScreenSetting   = \(s.lockScreenSetting.rawValue)    // 0:notSupported 1:disabled 2:enabled
        notificationCenter  = \(s.notificationCenterSetting.rawValue)
        badgeSetting        = \(s.badgeSetting.rawValue)
        soundSetting        = \(s.soundSetting.rawValue)
        timeSensitive       = \(s.timeSensitiveSetting.rawValue)
      """)
    }
  }

  /// Live Activities 시스템 사용 가능 여부 로깅 (iOS 16.1+)
  @available(iOS 16.1, *)
  private func debugLiveActivitiesStatus() {
    let info = ActivityAuthorizationInfo()
    print("📟 LiveActivities areActivitiesEnabled = \(info.areActivitiesEnabled)")
  }

  /// Live Activity 표시를 위한 알림/잠금화면 권한 보장
  private func ensureNotificationForLiveActivity(completion: @escaping (Bool) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { s in
      // 미결정이면 한 번 요청
      if s.authorizationStatus == .notDetermined {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { ok, err in
          print("🔔 requestAuthorization ok=\(ok) err=\(String(describing: err))")
          DispatchQueue.main.async { completion(ok) }
        }
        return
      }

      // 거절/비활성 → 설정앱 유도 후 false
      guard s.authorizationStatus == .authorized,
            s.lockScreenSetting == .enabled,
            s.alertSetting == .enabled else {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
          if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
          }
        }
        DispatchQueue.main.async { completion(false) }
        return
      }

      // 통과
      DispatchQueue.main.async { completion(true) }
    }
  }
}

// MARK: - 자동 라이브온 네이티브 지오펜스 (CLLocationManager 리전 모니터링)
//
// 설계: bg_geo 미사용. iOS 표준 리전 모니터링만 쓴다. 등록한 CLCircularRegion은 OS가 관리하며
// 앱이 백그라운드/완전종료여도 경계 '진입' 시 OS가 앱을 깨워 didEnterRegion을 전달한다.
// ENTER → (라이브 중이 아니면) 로컬 알림. 탭하면 rid를 저장하고 앱을 포그라운드로 연다.
extension AppDelegate: CLLocationManagerDelegate {

  private var geoNamesMap: [String: String] {
    get { (UserDefaults.standard.dictionary(forKey: AppDelegate.kGeoNames) as? [String: String]) ?? [:] }
    set { UserDefaults.standard.set(newValue, forKey: AppDelegate.kGeoNames) }
  }

  /// significant-location-change 모니터링 시작(가능하고 '항상 허용'일 때). 리전 모니터링이
  /// 백그라운드에서 실제로 진입을 평가하도록 위치 subsystem을 깨워주는 역할. idempotent.
  func startSignificantChangeIfPossible() {
    guard CLLocationManager.significantLocationChangeMonitoringAvailable() else {
      geofenceNativeLog("SLC 불가(기기 미지원)")
      return
    }
    var authRaw = -1
    if #available(iOS 14.0, *) { authRaw = Int(geofenceManager.authorizationStatus.rawValue) }
    else { authRaw = Int(CLLocationManager.authorizationStatus().rawValue) }
    // 3=authorizedAlways. always가 아니면 백그라운드 깨움이 제한되지만, 켜둬도 해롭지 않다.
    geofenceManager.startMonitoringSignificantLocationChanges()
    geofenceNativeLog("SLC 시작(auth=\(authRaw))")
  }

  func registerGeofences(_ list: [[String: Any]]) {
    // 기존 리전 전부 해제 후 재등록(목록 갱신 대응). iOS 리전 20개 한도 — 리조트 원 19개면 OK.
    startSignificantChangeIfPossible()
    removeAllGeofences()
    var names: [String: String] = [:]
    var count = 0
    for o in list {
      guard let id = o["id"] as? String, !id.isEmpty else { continue }
      let lat = (o["latitude"] as? NSNumber)?.doubleValue ?? (o["latitude"] as? Double) ?? 0
      let lng = (o["longitude"] as? NSNumber)?.doubleValue ?? (o["longitude"] as? Double) ?? 0
      var radius = (o["radius"] as? NSNumber)?.doubleValue ?? (o["radius"] as? Double) ?? 0
      if radius <= 0 { continue }
      if radius < 100 { radius = 100 }                 // OS 최소 반경 보정
      let maxR = geofenceManager.maximumRegionMonitoringDistance
      if maxR > 0 && radius > maxR { radius = maxR }
      let region = CLCircularRegion(
        center: CLLocationCoordinate2D(latitude: lat, longitude: lng),
        radius: radius, identifier: id)
      region.notifyOnEntry = true
      region.notifyOnExit = false                      // 진입만 필요(단순화)
      geofenceManager.startMonitoring(for: region)
      // iOS는 백그라운드에서 '밖→안' 전이(didEnterRegion)를 자주 놓친다. 등록 직후 현재 상태를
      // 직접 물어(requestState) '이미 안'이면 didDetermineState(.inside)에서 도착 처리한다.
      geofenceManager.requestState(for: region)
      if let nm = o["name"] as? String, !nm.isEmpty { names[id] = nm }
      count += 1
    }
    geoNamesMap = names
    // 권한 상태를 함께 남긴다. 백그라운드 ENTER는 '항상 허용'(authorizedAlways=3) 필수 —
    // whenInUse(4)면 등록은 되지만 백그라운드에서 OS가 ENTER를 안 쏜다(= 푸시 안 옴의 유력 원인).
    var authRaw = -1
    if #available(iOS 14.0, *) { authRaw = Int(geofenceManager.authorizationStatus.rawValue) }
    else { authRaw = Int(CLLocationManager.authorizationStatus().rawValue) }
    geofenceNativeLog("register: \(count)개 등록(monitored=\(geofenceManager.monitoredRegions.count), auth=\(authRaw) [0:미결정 2:거부 3:항상 4:사용중만], maxR=\(geofenceManager.maximumRegionMonitoringDistance))")
  }

  func removeAllGeofences() {
    for r in geofenceManager.monitoredRegions { geofenceManager.stopMonitoring(for: r) }
    UserDefaults.standard.removeObject(forKey: AppDelegate.kGeoNames)
  }

  private func ridFromIdentifier(_ id: String) -> Int {
    // "resort_<rid>_<idx>" → rid
    let parts = id.split(separator: "_")
    if parts.count >= 2, let rid = Int(parts[1]) { return rid }
    return -1
  }

  func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
    let rid = ridFromIdentifier(region.identifier)
    let live = UserDefaults.standard.bool(forKey: AppDelegate.kGeoLive)
    // 어드민 킬스위치: 미설정이면 기본 허용(true). 꺼져 있으면(effective=false) 알림 억제.
    let d = UserDefaults.standard
    let arrivalEnabled = (d.object(forKey: AppDelegate.kArrivalEnabled) == nil)
        ? true : d.bool(forKey: AppDelegate.kArrivalEnabled)
    geofenceNativeLog("ENTER 수신 id=\(region.identifier) rid=\(rid) live=\(live) enabled=\(arrivalEnabled)")
    if rid <= 0 { return }
    if !arrivalEnabled {
      geofenceNativeLog("도착알림 비활성(어드민 OFF/토글 OFF) → 생략(rid=\(rid))")
      return
    }
    if live {
      geofenceNativeLog("라이브 중 → 도착 알림 생략(rid=\(rid))")
      return
    }
    if !arrivalDebounceOk(rid) {
      geofenceNativeLog("도착 알림 디바운스 스킵(rid=\(rid))")
      return
    }
    let name = geoNamesMap[region.identifier] ?? "스키장"
    postArrivalNotification(rid: rid, name: name)
  }

  /// 등록 직후 requestState의 응답. '이미 안(inside)'이면 도착으로 처리(백그라운드 enter 누락 보완).
  func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
    guard state == .inside else { return }
    let rid = ridFromIdentifier(region.identifier)
    if rid <= 0 { return }
    let d = UserDefaults.standard
    let arrivalEnabled = (d.object(forKey: AppDelegate.kArrivalEnabled) == nil)
        ? true : d.bool(forKey: AppDelegate.kArrivalEnabled)
    let live = d.bool(forKey: AppDelegate.kGeoLive)
    geofenceNativeLog("STATE inside id=\(region.identifier) rid=\(rid) live=\(live) enabled=\(arrivalEnabled)")
    if !arrivalEnabled || live { return }
    if !arrivalDebounceOk(rid) {
      geofenceNativeLog("STATE inside 디바운스 스킵(rid=\(rid))")
      return
    }
    let name = geoNamesMap[region.identifier] ?? "스키장"
    postArrivalNotification(rid: rid, name: name)
  }

  /// rid별 중복 억제: 마지막 알림 후 windowSec(기본 60분) 이내면 false. requestState가 등록마다
  /// inside를 쏘므로(리조트에서 앱 자주 열면 반복) 창을 길게 둔다. 라이브온 가면 어차피 live로 억제.
  private func arrivalDebounceOk(_ rid: Int, windowSec: Double = 3600) -> Bool {
    let d = UserDefaults.standard
    var map = (d.dictionary(forKey: AppDelegate.kGeoLastNoti) as? [String: Double]) ?? [:]
    let now = Date().timeIntervalSince1970
    if let last = map[String(rid)], now - last < windowSec { return false }
    map[String(rid)] = now
    d.set(map, forKey: AppDelegate.kGeoLastNoti)
    return true
  }

  func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
    geofenceNativeLog("monitoringDidFail id=\(region?.identifier ?? "?") err=\(error.localizedDescription)")
  }

  func locationManager(_ manager: CLLocationManager, didStartMonitoringFor region: CLRegion) {
    geofenceNativeLog("didStartMonitoring id=\(region.identifier)")
  }

  private func postArrivalNotification(rid: Int, name: String) {
    let content = UNMutableNotificationContent()
    content.title = "\(name)에 도착했어요."
    content.body = "탭해서 바로 라이브온 해보세요!"
    content.sound = .default
    content.userInfo = ["snowlive_arrival_rid": rid]
    content.categoryIdentifier = "SNOWLIVE_ARRIVAL"
    let req = UNNotificationRequest(
      identifier: "snowlive_arrival",
      content: content,
      trigger: nil) // 즉시
    UNUserNotificationCenter.current().add(req) { [weak self] err in
      if let err = err {
        self?.geofenceNativeLog("알림 발송 실패 rid=\(rid): \(err.localizedDescription)")
      } else {
        self?.geofenceNativeLog("ENTER → 도착 알림 발송(rid=\(rid), name=\(name))")
      }
    }
  }

  /// 네이티브 지오펜스 이벤트를 필드로그 파일(field_native.log)에 ISO8601로 남긴다.
  /// Dart FieldLog.buildCombined()가 이 파일을 시간순 병합하므로, 테스터가 로그만 보내면
  /// iOS가 백그라운드/종료 상태에서 ENTER를 실제로 받았는지 바로 확인할 수 있다.
  func geofenceNativeLog(_ msg: String) {
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let line = "\(fmt.string(from: Date())) [native][geofence] \(msg)\n"
    print("📍[geofence] \(msg)")
    guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
    let url = dir.appendingPathComponent("field_native.log")
    do {
      if !FileManager.default.fileExists(atPath: dir.path) {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      }
      if let data = line.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: url.path) {
          let fh = try FileHandle(forWritingTo: url)
          fh.seekToEndOfFile(); fh.write(data); fh.closeFile()
        } else {
          try data.write(to: url)
        }
      }
    } catch { /* 로그 실패는 무시 */ }
  }
}

// MARK: - 도착 알림 탭 처리 (UNUserNotificationCenterDelegate)
extension AppDelegate {
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    // 포그라운드에서도 도착 알림은 배너로 보여준다.
    if notification.request.content.categoryIdentifier == "SNOWLIVE_ARRIVAL" {
      completionHandler([.banner, .sound])
      return
    }
    super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let info = response.notification.request.content.userInfo
    if let rid = info["snowlive_arrival_rid"] as? Int, rid > 0 {
      // 앱이 포그라운드로 오는 중/이미 떠 있으면 Flutter에 즉시 전달, 아니면 저장했다가 앱이 소비.
      UserDefaults.standard.set(rid, forKey: AppDelegate.kGeoPendingRid)
      geofenceNativeLog("도착 알림 탭 → rid=\(rid) 저장 + arrivalTap 전달 시도")
      geofenceChannelRef?.invokeMethod("arrivalTap", arguments: ["rid": rid])
      completionHandler()
      return
    }
    super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
  }
}

// MARK: - UIScene 생명주기 (iOS 26 요구사항)

/// iOS 26 UIScene 생명주기 채택용 Scene 델리게이트.
///
/// Flutter 기본 [FlutterSceneDelegate]를 상속해 윈도우/루트VC 생성·플러그인 생명주기
/// 연동은 그대로 두고, **윈도우가 준비된 뒤**에 AppDelegate의 네이티브 채널 등록과
/// 딥링크 처리를 호출한다(채널·Live Activity 상태는 AppDelegate가 계속 소유).
///
/// Info.plist의 UIApplicationSceneManifest → UISceneDelegateClassName = "SceneDelegate"
/// 가 이 클래스를 가리킨다(@objc 이름 고정). 별도 파일 대신 이 파일에 둔 이유는
/// Xcode 프로젝트(pbxproj)에 새 파일을 등록하지 않아도 되게 하기 위함.
@objc(SceneDelegate)
class SceneDelegate: FlutterSceneDelegate {

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    // 먼저 Flutter가 윈도우 + FlutterViewController를 구성하게 한다.
    super.scene(scene, willConnectTo: session, options: connectionOptions)

    guard
      let controller = window?.rootViewController as? FlutterViewController,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate
    else {
      print("❌ SceneDelegate: FlutterViewController/AppDelegate 준비 실패")
      return
    }

    // 윈도우가 생긴 지금 네이티브 채널(배터리/라이브액티비티)을 등록한다.
    appDelegate.registerFlutterChannels(with: controller)

    // 콜드 스타트 딥링크(앱이 URL로 처음 실행된 경우).
    if let url = connectionOptions.urlContexts.first?.url {
      appDelegate.handleDeepLink(url, controller: controller)
    }
  }

  // iOS가 백그라운드 전환 시 요구하는 "상태복원 NSUserActivity"를 만들지 않는다.
  // FlutterSceneDelegate 기본 구현이 타입 없는 NSUserActivity를 돌려주는데, Info.plist에
  // NSUserActivityTypes가 없어 iOS 26에서 백그라운드 갈 때마다 크래시가 난다
  // ('Caller did not provide an activityType…'). 이 앱은 iOS 상태복원을 쓰지 않으므로
  // nil을 돌려 비활성화한다(홈버튼·앱전환·외부URL 열기 등 모든 백그라운드 전환 보호).
  override func stateRestorationActivity(for scene: UIScene) -> NSUserActivity? {
    return nil
  }

  // 앱 실행 중 URL 스킴으로 열릴 때(UIScene 경로).
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    guard let url = URLContexts.first?.url else { return }
    // 네이버 로그인 복귀 URL은 네이버 SDK가 처리.
    if NidOAuth.shared.handleURL(url) {
      return
    }
    guard
      let controller = window?.rootViewController as? FlutterViewController,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate
    else { return }
    appDelegate.handleDeepLink(url, controller: controller)
  }
}

// MARK: - MetricKit (iOS 백그라운드 종료사유 측정)
// 안드로이드 getHistoricalProcessExitReasons의 iOS짝. iOS가 앱을 왜 종료했는지
// (특히 백그라운드 메모리 자원한도 초과·메모리압박·워치독·백그라운드태스크 타임아웃 등)를
// 집계 페이로드로 받아 요약 문자열을 UserDefaults에 저장한다. Dart가 다음 실행 때 읽어
// 업로드로그에 '🪦 [iOS종료]'로 남긴다. 페이로드는 하루 1회(진단은 iOS 15+에서 더 즉시) 전달.
@available(iOS 13.0, *)
extension AppDelegate: MXMetricManagerSubscriber {
  func didReceive(_ payloads: [MXMetricPayload]) {
    guard #available(iOS 14.0, *) else { return } // MXAppExitMetric은 iOS 14+
    for p in payloads {
      guard let exit = p.applicationExitMetrics else { continue }
      let bg = exit.backgroundExitData
      let fg = exit.foregroundExitData
      // 백그라운드 종료 중 '비정상'만 뽑는다(정상종료 cumulativeNormalAppExitCount 제외).
      var parts: [String] = []
      func add(_ label: String, _ n: Int) { if n > 0 { parts.append("\(label)=\(n)") } }
      add("mem한도", bg.cumulativeMemoryResourceLimitExitCount)       // jetsam: 메모리 한도 초과(핵심)
      add("mem압박", bg.cumulativeMemoryPressureExitCount)            // 시스템 메모리 압박으로 종료(핵심)
      add("워치독", bg.cumulativeAppWatchdogExitCount)                 // 응답없음(행) 강제종료
      add("bg태스크초과", bg.cumulativeBackgroundTaskAssertionTimeoutExitCount) // 백그라운드 태스크 시간초과
      add("badAccess", bg.cumulativeBadAccessExitCount)
      add("abnormal", bg.cumulativeAbnormalExitCount)
      add("illegal", bg.cumulativeIllegalInstructionExitCount)
      add("cpu한도", bg.cumulativeCPUResourceLimitExitCount)
      add("잠금파일", bg.cumulativeSuspendedWithLockedFileExitCount)
      let fgAbn = fg.cumulativeBadAccessExitCount + fg.cumulativeAbnormalExitCount
        + fg.cumulativeAppWatchdogExitCount + fg.cumulativeIllegalInstructionExitCount
      if fgAbn > 0 { parts.append("fg비정상=\(fgAbn)") }
      if parts.isEmpty { continue }
      let summary = "bg[" + parts.joined(separator: ",") + "] @\(p.timeStampEnd)"
      UserDefaults.standard.set(summary, forKey: AppDelegate.kLastExitSummary)
      print("🪦 [MetricKit] \(summary)")
    }
  }

  @available(iOS 14.0, *)
  func didReceive(_ payloads: [MXDiagnosticPayload]) {
    for p in payloads {
      guard let crashes = p.crashDiagnostics, !crashes.isEmpty else { continue }
      let c = crashes[0]
      let reason = c.terminationReason ?? "?"
      let sig = c.signal?.intValue ?? -1
      let summary = "crash[reason=\(reason),signal=\(sig)] @\(p.timeStampEnd)"
      UserDefaults.standard.set(summary, forKey: AppDelegate.kLastExitSummary)
      print("🪦 [MetricKit-crash] \(summary)")
    }
  }
}
