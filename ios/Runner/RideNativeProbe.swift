import Foundation
import CoreLocation
import UIKit

/// [HL-4a 생존 프로토타입] 네이티브 단독 백그라운드 위치 기록기 '생존' 검증 전용.
///
/// 목적: 라이딩 기록을 네이티브로 옮기기 전, iOS에서 **전용 CLLocationManager 연속 위치가
/// 백그라운드/화면꺼짐/메모리압박 종료→재실행 상황에서도 끊김 없이 계속 들어오는지**를
/// 디스크 로그로 증명한다. 지금 Flutter 세션머신은 그 상황에서 죽어 유실이 난다 — 이 프로브가
/// 같은 상황에서 살아 로그가 계속 늘어나면 '네이티브 기록기 생존' 토대가 입증된다.
///
/// 범위: 순수 위치 로깅만. 슬로프 판정·세션·커밋 없음(그건 HL-4b 이후). 기존 지오펜스
/// (AppDelegate.geofenceManager)와 **완전 분리된 별도 매니저**라 기존 자동 라이브온에 무영향.
/// 디버그 토글(Dart `snowlive/ride_native` 채널)로 start 했을 때만 동작 — 평상시 영향 0.
///
/// ⚠️ 연속 위치(파란 화살표)라 배터리를 쓴다. 검증용으로만 켠다. allowsBackgroundLocationUpdates
///    = true 는 Info.plist UIBackgroundModes 에 "location" 이 있어야 하고(이미 있음),
///    "항상 허용" 권한이어야 백그라운드에서 지속된다(앱이 이미 요청함).
final class RideNativeProbe: NSObject, CLLocationManagerDelegate {
    static let shared = RideNativeProbe()

    private let mgr = CLLocationManager()
    private(set) var running = false
    private let fileName = "ride_native_probe.log"
    private let iso = ISO8601DateFormatter()

    private override init() {
        super.init()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        mgr.distanceFilter = kCLDistanceFilterNone
        mgr.pausesLocationUpdatesAutomatically = false   // iOS 자동 일시정지 금지(활강 중 유실 방지)
        mgr.activityType = .fitness
        mgr.allowsBackgroundLocationUpdates = true        // 백그라운드 연속 위치
        if #available(iOS 11.0, *) { mgr.showsBackgroundLocationIndicator = true }
    }

    private func logURL() -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(fileName)
    }

    func start() {
        guard !running else { return }
        running = true
        // SLC도 함께 — 완전종료(스와이프/jetsam) 후 iOS가 앱을 깨우면 재시작 훅이 걸리게.
        mgr.startMonitoringSignificantLocationChanges()
        mgr.startUpdatingLocation()
        append("START pid=\(ProcessInfo.processInfo.processIdentifier) auth=\(CLLocationManager.authorizationStatus().rawValue)")
    }

    func stop() {
        guard running else { return }
        mgr.stopUpdatingLocation()
        mgr.stopMonitoringSignificantLocationChanges()
        append("STOP")
        running = false
    }

    /// 앱이 위치이벤트로 재실행됐을 때(완전종료 복귀) 업데이트를 자동 재개한다.
    /// AppDelegate.didFinishLaunching 에서 launchOptions 에 location 키가 있으면 호출.
    func resumeIfWasRunning(reason: String) {
        let d = UserDefaults.standard
        guard d.bool(forKey: "ride_native_probe_running") else { return }
        running = false
        start()
        append("RESUME(\(reason))")
    }

    func readLog() -> String { (try? String(contentsOf: logURL(), encoding: .utf8)) ?? "" }
    func clear() { try? FileManager.default.removeItem(at: logURL()) }

    private func append(_ line: String) {
        // 재실행 자동재개 판단용 플래그 영속화
        UserDefaults.standard.set(running, forKey: "ride_native_probe_running")
        let s = "\(iso.string(from: Date())) \(line)\n"
        guard let data = s.data(using: .utf8) else { return }
        let url = logURL()
        if FileManager.default.fileExists(atPath: url.path), let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(data); try? h.close()
        } else {
            try? data.write(to: url)
        }
    }

    // MARK: CLLocationManagerDelegate
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        let bg = UIApplication.shared.applicationState == .background ? "BG" : "FG"
        for l in locs {
            append(String(format: "FIX[%@] %.6f %.6f alt=%.1f spd=%.1f hacc=%.1f",
                          bg, l.coordinate.latitude, l.coordinate.longitude,
                          l.altitude, l.speed, l.horizontalAccuracy))
        }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        append("ERR \(error.localizedDescription)")
    }
}
