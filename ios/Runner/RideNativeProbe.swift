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

    // [HL-4d] 세션 구조화 버퍼 — 라이브오프 때 코어 judge로 넘길 {lat,lng,t(ms),alt}.
    private var buf: [[String: Any]] = []
    private let bufLock = NSLock()
    // [HL-5 온라인] 라이브 중 per-run 커밋용 스로틀/동시성 가드.
    private var lastJudgeMs: Int64 = 0
    private var judging = false
    private let judgeLock = NSLock()
    private let liveJudgeGapMs: Int64 = 2000
    // [HL-5 라이브위치] 현재위치(error-log-bulk) 주기 전송 스로틀/가드 + 최근 raw fix.
    private var lastLiveMs: Int64 = 0
    private let liveGapMs: Int64 = 15000
    private var postingLive = false
    private let liveLock = NSLock()
    private var lastFix: CLLocation?
    // [HL-5 눈송이] 매 fix 수집(중복실행 가드).
    private var collectingSnow = false
    private let snowGuard = NSLock()

    private override init() {
        super.init()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        // [HL-5 궤적 패리티] Dart 라이브(ACTIVE 프로파일)와 동일한 2m 최소간격.
        //   None이면 정지 중 서브미터 지터까지 버퍼에 쌓여 거리 뻥튀기·삐죽삐죽 궤적(네이티브 170m vs Dart 112m).
        //   코어의 2m thinning과 더불어 소스단에서도 입력 밀도를 Dart와 맞춘다.
        mgr.distanceFilter = 2.0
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
        // [HL-5 온라인] 새 라이브 세션 → sent-set·버퍼 초기화(지난 세션 흔적 제거).
        RideCommit.shared.resetLiveSession()
        bufLock.lock(); buf.removeAll(); bufLock.unlock()
        lastJudgeMs = 0
        lastLiveMs = 0; lastFix = nil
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
        // [HL-4d] 라이브오프 = 세션 종료 → 버퍼를 코어 judge로 판별해 commit-ride 발사(백그라운드 큐).
        //   공유상태 native_recorder=false면 RideCommit이 조용히 패스(Dart가 여전히 유일 기록자).
        flushBufferAndCommit()
    }

    private func snapshotBuf() -> [[String: Any]] {
        bufLock.lock(); let pts = buf; bufLock.unlock(); return pts
    }

    /// [HL-5 온라인] 라이브 중 per-run 커밋 — 버퍼를 '비우지 않고' 스냅샷해 judge.
    ///  sent-set이 이미 쏜 활주를 걸러 새 활주만 커밋. 최소 2초 간격·동시실행 1개.
    private func maybeLiveJudge() {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        judgeLock.lock()
        if now - lastJudgeMs < liveJudgeGapMs || judging { judgeLock.unlock(); return }
        judging = true; lastJudgeMs = now
        judgeLock.unlock()
        let pts = snapshotBuf()
        if pts.count < 2 { judgeLock.lock(); judging = false; judgeLock.unlock(); return }
        DispatchQueue.global(qos: .utility).async {
            let msg = RideCommit.shared.judgeAndCommit(points: pts)
            if !msg.hasPrefix("judge: ") && !msg.hasPrefix("judge SKIP") {
                RideNativeProbe.shared.logLine("LIVE(iOS) \(msg)")
            }
            self.judgeLock.lock(); self.judging = false; self.judgeLock.unlock()
        }
    }

    /// 라이브오프(세션 종료) — 누적버퍼 전체를 마지막으로 judge(미전송 활주 정산) 후 비움.
    private func flushBufferAndCommit() {
        bufLock.lock()
        let pts = buf
        buf.removeAll()
        bufLock.unlock()
        guard pts.count >= 2 else { return }
        DispatchQueue.global(qos: .utility).async {
            let msg = RideCommit.shared.judgeAndCommit(points: pts)
            RideNativeProbe.shared.logLine("COMMIT(iOS) \(msg)")
        }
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

    /// 외부(셀프테스트 등)에서 프로브 로그에 한 줄 남긴다 → '어드민 전송'에 함께 실려감.
    /// (running 플래그는 건드리지 않는다 — 순수 로그 기록.)
    func logLine(_ line: String) {
        let s = "\(iso.string(from: Date())) \(line)\n"
        guard let data = s.data(using: .utf8) else { return }
        let url = logURL()
        if FileManager.default.fileExists(atPath: url.path), let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(data); try? h.close()
        } else {
            try? data.write(to: url)
        }
    }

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
            // [HL-4d] 구조화 버퍼에도 적재(코어 judge 입력). t=디바이스 epoch ms,
            //   alt는 수직정확도 유효(≥0)일 때만(Android hasAltitude 대응).
            var pt: [String: Any] = [
                "lat": l.coordinate.latitude,
                "lng": l.coordinate.longitude,
                "t": l.timestamp.timeIntervalSince1970 * 1000.0,
            ]
            if l.verticalAccuracy >= 0 { pt["alt"] = l.altitude }
            bufLock.lock(); buf.append(pt); bufLock.unlock()
        }
        if let last = locs.last { lastFix = last }
        // [HL-5 온라인] 매 fix마다(스로틀) 누적버퍼 judge → 새로 끝난 활주 즉시 커밋(Dart와 동일 거동).
        maybeLiveJudge()
        // [HL-5 라이브위치] 현재위치(is_riding/slope_id)를 주기 전송(단독기록 전환 시에만).
        maybeLiveSend()
        // [HL-5 눈송이] 반경 안 눈송이 수집(단독기록 전환 시에만, 쿨다운 네이티브·최종판정 서버).
        if let fix = lastFix { maybeCollectSnow(lat: fix.coordinate.latitude, lng: fix.coordinate.longitude) }
    }

    /// [HL-5 눈송이] 현재 좌표로 반경 수집 시도(백그라운드 큐, 중복실행 1개).
    private func maybeCollectSnow(lat: Double, lng: Double) {
        if !RideCommit.shared.liveEnabled() { return }
        snowGuard.lock()
        if collectingSnow { snowGuard.unlock(); return }
        collectingSnow = true
        snowGuard.unlock()
        DispatchQueue.global(qos: .utility).async {
            RideCommit.shared.collectSnowballs(lat: lat, lng: lng)
            self.snowGuard.lock(); self.collectingSnow = false; self.snowGuard.unlock()
        }
    }

    /// [HL-5 라이브위치] 최근 raw fix + 코어 판정 상태를 error-log-bulk 로 주기 전송.
    private func maybeLiveSend() {
        if !RideCommit.shared.liveEnabled() { return }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        liveLock.lock()
        if now - lastLiveMs < liveGapMs || postingLive { liveLock.unlock(); return }
        postingLive = true; lastLiveMs = now
        liveLock.unlock()
        guard let fix = lastFix else { liveLock.lock(); postingLive = false; liveLock.unlock(); return }
        let pts = snapshotBuf()
        DispatchQueue.global(qos: .utility).async {
            let live = RideCommit.shared.liveState(points: pts)
            let riding = (live?["is_riding"] as? Bool) ?? false
            var sid: Int? = nil
            if let s = live?["slope_id"] as? NSNumber { sid = s.intValue }
            let alt = fix.verticalAccuracy >= 0 ? fix.altitude : nil
            let spd = fix.speed >= 0 ? fix.speed : nil
            _ = RideCommit.shared.sendLivePosition(lat: fix.coordinate.latitude,
                lng: fix.coordinate.longitude, alt: alt, speed: spd,
                isRiding: riding, slopeId: sid)
            self.liveLock.lock(); self.postingLive = false; self.liveLock.unlock()
        }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        append("ERR \(error.localizedDescription)")
    }
}
