import Foundation
import ActivityKit

/// [HL-4c] 네이티브 라이딩 커밋 + 오프라인 큐 + 공유상태 계약 — iOS.
///
/// Android `RideCommit` 와 바이트/의미 동일(Dart PolygonRidingController 와도 동일 계약).
/// Flutter 엔진이 죽은 헤드리스에서도 네이티브가 판별 세션을 commit-ride 에 올리고 실패분을 보존한다.
///
/// 저장 위치: Documents/ride_native_state.json (공유상태), Documents/ride_commit_queue.jsonl (큐).
/// 큐 한 줄 = {"s":세션,"a":재시도,"ts":최초적재ms}. 상한 50건 / 240회 / 14일. 200=제거·4xx=폐기·그외=보존.
///
/// ⚠️ 네트워크는 동기 세마포어로 기다린다 — 반드시 백그라운드 큐에서 호출(메인 스레드 금지).
final class RideCommit {
    static let shared = RideCommit()
    private init() {}

    // [HL-5 온라인] 이번 라이브 세션에서 '이미 커밋한 활주' 키(slope_id|started_at).
    //   누적버퍼를 매 fix마다 다시 judge해도 끝난 활주만 커밋되게 걸러낸다.
    private var sentRuns = Set<String>()
    private let sentLock = NSLock()
    // [HL-5] 영속 Machine이 매 liveFeed마다 돌려준 '지금' 라이딩 상태(라이브위치 전송용).
    private var _lastLive: [String: Any]? = nil
    func lastLiveState() -> [String: Any]? { return _lastLive }
    // [HL-6 서버진실] 커밋 응답에서 받은 '오늘 라이딩 수'(서버 DB 확정값)와 최근 슬로프명.
    //   서버=LA=네이티브 통일의 단일 진실원. 커밋할 때마다 갱신 → LA/홈이 이 값을 따른다.
    private let truthLock = NSLock()
    private var _serverToday: Int = -1
    private var _serverSlope: String = ""
    private var _sessionCommits: Int = 0   // 이번 라이브 세션에서 성공 커밋한 활주 수
    /// [HL-6] 포어 복귀 시 Dart가 읽는 '지금 네이티브 라이브 상태' 스냅샷.
    ///   running은 프로브가 판단(여기선 라이딩상태/서버수치만). Dart가 이걸로 라이딩중 UI·오늘수 동기화.
    func liveSnapshotForDart() -> [String: Any] {
        truthLock.lock(); let today = _serverToday; let slope = _serverSlope; let sess = _sessionCommits; truthLock.unlock()
        let live = _lastLive
        let riding = (live?["is_riding"] as? Bool) ?? false
        let sid = (live?["slope_id"] as? NSNumber)?.intValue ?? -1
        return [
            "is_riding": riding,
            "slope_id": sid,
            "slope_name": slope,
            "today_ride_count": today,     // -1 = 아직 커밋/응답 없음
            "session_ride_count": sess,
        ]
    }
    // [HL-5 눈송이] id별 쿨다운(획득시각까지 ms) + 세션키 + 세션 수집 카운트(LA 표시용).
    private var snowballCooldown = [Int: Double]()
    private var snowballSessionKey = ""
    private var snowballWhiteCount = 0   // 세션 전체 수집(하얀+황금 합) — LA snowballCount
    private var snowballGoldCount = 0    // 세션 황금 수집 — LA goldSnowballCount
    private let snowLock = NSLock()
    func resetLiveSession() {
        sentLock.lock(); sentRuns.removeAll(); sentLock.unlock()
        snowLock.lock(); snowballCooldown.removeAll()
        snowballWhiteCount = 0; snowballGoldCount = 0
        snowballSessionKey = String(Int64(Date().timeIntervalSince1970 * 1000)); snowLock.unlock()
        truthLock.lock(); _serverToday = -1; _serverSlope = ""; _sessionCommits = 0; truthLock.unlock()
    }

    private let laSnapFile = "ride_la_snapshot.json"
    private var laSnapURL: URL { docURL(laSnapFile) }
    @discardableResult
    func saveLaSnapshot(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data)) != nil else { return false }
        do { try data.write(to: laSnapURL); return true } catch { return false }
    }
    private func readLaSnapshot() -> [String: Any]? {
        guard let data = try? Data(contentsOf: laSnapURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return obj
    }
    /// 네이티브가 모은 눈송이 수로 LA를 갱신(라이딩/친구/슬로프는 스냅샷 보존).
    /// 스냅샷/ activity_id 없으면 조용히 스킵(절대 다른 값 안 지움).
    private func updateLiveActivitySnowball() {
        guard let snap = readLaSnapshot(), let aid = snap["activity_id"] as? String, !aid.isEmpty else { return }
        snowLock.lock(); let white = snowballWhiteCount; let gold = snowballGoldCount; snowLock.unlock()
        func i(_ k: String) -> Int { (snap[k] as? NSNumber)?.intValue ?? 0 }
        let slope = (snap["last_slope_name"] as? String) ?? "—"
        if #available(iOS 16.1, *) {
            // LiveActivityManager.swift 는 Runner 타깃에 포함되지 않는다(LA 는 AppDelegate 가 직접 관리).
            // → ActivityKit 에서 id 로 직접 찾아 갱신. 마지막 라이딩 시각은 현재 상태값을 유지한다.
            guard let activity = Activity<LiveOnActivityAttributes>.activities.first(where: { $0.id == aid }) else { return }
            let current: LiveOnActivityAttributes.ContentState
            if #available(iOS 16.2, *) { current = activity.content.state } else { current = activity.contentState }
            let state = LiveOnActivityAttributes.ContentState(
                todayRideCount: i("today_ride_count"),
                sessionRideCount: i("session_ride_count"),
                lastSlopeName: slope.isEmpty ? "—" : slope,
                lastRideAt: current.lastRideAt,
                liveFriendCount: i("live_friend_count"),
                snowballCount: white,
                goldSnowballCount: gold)
            Task { await activity.update(using: state) }
        }
    }
    /// [HL-6 서버진실] 커밋 응답의 오늘수·최근슬로프를 LA 스냅샷에 머지 후 LA를 갱신.
    ///   스냅샷/ activity 없으면 조용히 스킵(헤드리스에서 LA가 아직 없을 수 있음 — 안전).
    private func applyServerTruthToLA() {
        truthLock.lock(); let today = _serverToday; let slope = _serverSlope; let sess = _sessionCommits; truthLock.unlock()
        var snap = readLaSnapshot() ?? [:]
        if today >= 0 { snap["today_ride_count"] = today }
        if !slope.isEmpty { snap["last_slope_name"] = slope }
        snap["session_ride_count"] = sess
        if let d = try? JSONSerialization.data(withJSONObject: snap),
           let s = String(data: d, encoding: .utf8) { _ = saveLaSnapshot(s) }
        updateLiveActivitySnowball()   // 스냅샷(갱신된 오늘수/슬로프) + 네이티브 눈송이로 LA 푸시
    }
    private func runKey(_ c: [String: Any]) -> String {
        let sid = (c["slope_id"] as? NSNumber)?.intValue ?? -1
        let st = (c["started_at"] as? String) ?? ""
        return "\(sid)|\(st)"
    }

    private let stateFileName = "ride_native_state.json"
    private let queueFileName = "ride_commit_queue.jsonl"
    private let qMax = 50
    private let qMaxAttempts = 240
    private let qMaxAgeMs: Int64 = 14 * 24 * 60 * 60 * 1000
    // Dart RankingAPI.baseUrl 과 동일(공유상태에 base_url 없을 때 폴백).
    private let defaultBase = "https://snowlive-api-c617725e2b78.herokuapp.com/api/ranking"

    enum Outcome { case ok, rejected, transient }

    private func docURL(_ name: String) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(name)
    }
    private var stateURL: URL { docURL(stateFileName) }
    private var queueURL: URL { docURL(queueFileName) }

    private func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    // MARK: 공유상태 계약
    @discardableResult
    func saveState(_ json: String) -> Bool {
        // 유효 JSON인지 검증 후 저장.
        guard let data = json.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data)) != nil else { return false }
        do { try data.write(to: stateURL); return true } catch { return false }
    }

    func readState() -> [String: Any]? {
        guard let data = try? Data(contentsOf: stateURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return obj
    }

    private func baseURL(_ st: [String: Any]?) -> String {
        if let b = st?["base_url"] as? String, !b.isEmpty { return b }
        return defaultBase
    }

    // MARK: 전송
    /// 세션 배열 1회 전송. 200=ok(+data), 4xx=rejected, 그외/오류=transient.
    private func postOnce(_ base: String, _ body: [String: Any]) -> (Outcome, [String: Any]?) {
        guard let url = URL(string: "\(base)/commit-ride/"),
              let payload = try? JSONSerialization.data(withJSONObject: body) else {
            return (.transient, nil)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = payload
        req.timeoutInterval = 20

        var outcome: Outcome = .transient
        var outData: [String: Any]? = nil
        let sem = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: req) { data, resp, _ in
            defer { sem.signal() }
            guard let http = resp as? HTTPURLResponse else { outcome = .transient; return }
            if http.statusCode == 200 {
                outcome = .ok
                if let d = data, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                    outData = obj
                } else { outData = [:] }
            } else if (400..<500).contains(http.statusCode) {
                outcome = .rejected
            } else {
                outcome = .transient
            }
        }
        task.resume()
        sem.wait()
        return (outcome, outData)
    }

    /// 백오프(0/2/5s) 재시도 전송.
    private func sendSessions(_ base: String, _ userId: Int64, _ deviceId: String?,
                              _ sessions: [[String: Any]]) -> (Outcome, [String: Any]?) {
        let delays: [UInt32] = [0, 2, 5]
        for (i, d) in delays.enumerated() {
            if d > 0 { sleep(d) }
            var body: [String: Any] = ["user_id": userId, "sessions": sessions, "recorder": "native"]
            if let dev = deviceId, !dev.isEmpty { body["device_id"] = dev }
            let (oc, data) = postOnce(base, body)
            switch oc {
            case .ok: return (.ok, data)
            case .rejected: return (.rejected, nil)
            case .transient: _ = i // 남은 백오프로 재시도
            }
        }
        return (.transient, nil)
    }

    // MARK: 오프라인 큐
    private func readQueue() -> [[String: Any]] {
        guard let text = try? String(contentsOf: queueURL, encoding: .utf8) else { return [] }
        var out: [[String: Any]] = []
        for line in text.split(separator: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty { continue }
            if let d = t.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                out.append(obj)
            }
        }
        return out
    }

    private func writeQueue(_ items: [[String: Any]]) {
        let trimmed = items.count > qMax ? Array(items.suffix(qMax)) : items
        var sb = ""
        for o in trimmed {
            if let d = try? JSONSerialization.data(withJSONObject: o),
               let s = String(data: d, encoding: .utf8) {
                sb += s; sb += "\n"
            }
        }
        try? sb.data(using: .utf8)?.write(to: queueURL)
    }

    private func enqueue(_ session: [String: Any]) {
        var list = readQueue()
        list.append(["s": session, "a": 0, "ts": nowMs()])
        writeQueue(list)
    }

    /// 판별된 커밋 세션들을 전송(Dart _handleCommit 경로). 반환: "commit sent=N queued=M dropped=K".
    @discardableResult
    func commitCommits(_ commits: [[String: Any]]) -> String {
        let st = readState()
        let userId = (st?["user_id"] as? NSNumber)?.int64Value ?? Int64(st?["user_id"] as? Int ?? 0)
        if userId <= 0 { return "commit SKIP: no user_id in shared_state" }
        let deviceId = (st?["device_id"] as? String)?.isEmpty == false ? (st?["device_id"] as? String) : nil
        let base = baseURL(st)
        var sent = 0, queued = 0, dropped = 0, anyOk = false
        var lastData: [String: Any]? = nil
        for session in commits {
            let (oc, data) = sendSessions(base, userId, deviceId, [session])
            switch oc {
            case .ok: sent += 1; anyOk = true; if data != nil { lastData = data }
            case .rejected: dropped += 1
            case .transient: enqueue(session); queued += 1
            }
        }
        // [HL-6 서버진실] 커밋 응답의 today_ride_count·latest_slope_fullname → LA/네이티브상태 단일 진실원.
        //   서버 DB에 확정된 값을 그대로 LA에 반영 → 서버=LA=네이티브 통일(헤드리스에서도).
        if let d = lastData {
            let today = (d["today_ride_count"] as? NSNumber)?.intValue ?? -1
            let slope = (d["latest_slope_fullname"] as? String) ?? ""
            truthLock.lock()
            if today >= 0 { _serverToday = today }
            if !slope.isEmpty { _serverSlope = slope }
            _sessionCommits += sent
            truthLock.unlock()
            applyServerTruthToLA()
        }
        if anyOk { _ = drainQueue() }
        return "commit sent=\(sent) queued=\(queued) dropped=\(dropped)"
    }

    /// 밀린 큐 재전송. 200=제거, 4xx=폐기, 일시오류=attempts+1 보존, 상한(240회/14일) 초과=폐기.
    @discardableResult
    func drainQueue() -> String {
        let st = readState()
        let userId = (st?["user_id"] as? NSNumber)?.int64Value ?? Int64(st?["user_id"] as? Int ?? 0)
        if userId <= 0 { return "drain SKIP: no user_id" }
        let deviceId = (st?["device_id"] as? String)?.isEmpty == false ? (st?["device_id"] as? String) : nil
        let base = baseURL(st)
        let list = readQueue()
        if list.isEmpty { return "drain ok=0 drop=0 left=0" }
        let now = nowMs()
        var remaining: [[String: Any]] = []
        var ok = 0, drop = 0
        for entry in list {
            let session: [String: Any]
            var attempts: Int
            let ts: Int64
            if let s = entry["s"] as? [String: Any] {
                session = s
                attempts = (entry["a"] as? NSNumber)?.intValue ?? 0
                ts = (entry["ts"] as? NSNumber)?.int64Value ?? now
            } else {
                session = entry      // 레거시(bare 세션)
                attempts = 0
                ts = now
            }
            if attempts >= qMaxAttempts || (now - ts) >= qMaxAgeMs { drop += 1; continue }
            let (oc, _) = sendSessions(base, userId, deviceId, [session])
            switch oc {
            case .ok: ok += 1
            case .rejected: drop += 1
            case .transient: remaining.append(["s": session, "a": attempts + 1, "ts": ts])
            }
        }
        writeQueue(remaining)
        return "drain ok=\(ok) drop=\(drop) left=\(remaining.count)"
    }

    func queueCount() -> Int { readQueue().count }

    /// 코어 캐시 경로 — RideCoreSource(Dart)가 쓰는 <AppSupport>/ride_core/core.js 와 동일.
    private func coreJsPath() -> String {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("ride_core/core.js").path
    }

    // MARK: [HL-5] 라이브 상태형 기록 — Dart와 '동일 메커니즘'(영속 Machine에 점 1개씩)
    //   liveStart(세션시작) → 매 fix liveFeed(점1개) → liveFinish(라이브오프).
    //   ⚠️ 코어 컨텍스트가 상태를 들고 있으므로 호출부(프로브)가 단일 serial 큐로 순서대로 호출.
    //   loadFile은 컨텍스트를 새로 만들어 머신을 날리므로 liveStart에서만 로드.

    @discardableResult
    func liveStart() -> String {
        guard let st = readState() else { return "live SKIP: no shared_state" }
        if (st["native_recorder"] as? Bool) != true { return "live SKIP: native_recorder off" }
        let slopes = (st["slopes"] as? [Any]) ?? []
        if slopes.isEmpty { return "live SKIP: no slopes" }
        let config = (st["config"] as? [String: Any]) ?? [:]
        if !RideCoreJS.shared.loadFile(path: coreJsPath()) {
            return "live FAIL core load: \(RideCoreJS.shared.lastError)"
        }
        sentLock.lock(); sentRuns.removeAll(); sentLock.unlock()
        _lastLive = nil
        return RideCoreJS.shared.liveReset(slopes: slopes, config: config) ? "live start ok" : "live FAIL reset"
    }

    /// 점 1개 투입 → 자연 종료된 활주만 즉시 커밋(Dart onCommit과 동일).
    @discardableResult
    func liveFeed(_ point: [String: Any]) -> String {
        guard let st = readState() else { return "live SKIP: no shared_state" }
        if (st["native_recorder"] as? Bool) != true { return "live SKIP: native_recorder off" }
        guard let out = RideCoreJS.shared.liveStep(point) else { return "live step FAIL: \(RideCoreJS.shared.lastError)" }
        _lastLive = out["live"] as? [String: Any]
        guard let commits = out["commits"] as? [[String: Any]], !commits.isEmpty else { return "live: 0" }
        return "live new=\(commits.count) → \(commitCommits(commits))"
    }

    /// 라이브오프 — flush로 마지막 run 닫고 남은 커밋 전송 후 머신 폐기.
    @discardableResult
    func liveFinish(_ tMs: Double) -> String {
        guard let st = readState() else { return "live SKIP: no shared_state" }
        if (st["native_recorder"] as? Bool) != true { return "live SKIP: native_recorder off" }
        guard let out = RideCoreJS.shared.liveEnd(tMs) else { return "live end FAIL: \(RideCoreJS.shared.lastError)" }
        guard let commits = out["commits"] as? [[String: Any]], !commits.isEmpty else { return "live end: 0" }
        return "live end new=\(commits.count) → \(commitCommits(commits))"
    }

    /// [HL-4d] 네이티브 기록 '발사' — 버퍼 좌표를 코어로 판별해 commit-ride로 올린다.
    /// 프로브(CLLocationManager)가 라이브오프 때 쌓아둔 점을 넘긴다.
    /// ⚠️ 이중커밋 방지: 공유상태 native_recorder=true 일 때만 실제 발사(기본 false → 조용히 패스).
    /// ⚠️ 네트워크(세마포어) 포함 → 백그라운드 큐에서 호출.
    /// points = [{lat,lng,t(ms),alt}].
    @discardableResult
    func judgeAndCommit(points: [[String: Any]], live: Bool = false) -> String {
        guard let st = readState() else { return "judge SKIP: no shared_state" }
        if (st["native_recorder"] as? Bool) != true { return "judge SKIP: native_recorder off" }
        guard points.count >= 2 else { return "judge SKIP: points=\(points.count)" }
        let slopes = (st["slopes"] as? [Any]) ?? []
        if slopes.isEmpty { return "judge SKIP: no slopes in shared_state" }
        let config = (st["config"] as? [String: Any]) ?? [:]
        if !RideCoreJS.shared.loaded {
            if !RideCoreJS.shared.loadFile(path: coreJsPath()) {
                return "judge FAIL core load: \(RideCoreJS.shared.lastError)"
            }
        }
        // live=true(라이브 중 반복 judge): 코어가 진행 중 활주를 flush(강제종료)하지 않도록 → 자연 종료된
        //   활주만 커밋(부분조각 커밋 방지). live=false(라이브오프)에선 flush로 마지막 run까지 닫는다.
        var input: [String: Any] = ["slopes": slopes, "config": config, "points": points]
        if live { input["live"] = true }
        guard let out = RideCoreJS.shared.judge(input) else {
            return "judge FAIL: \(RideCoreJS.shared.lastError)"
        }
        guard let commits = out["commits"] as? [[String: Any]], !commits.isEmpty else {
            return "judge: 0 commits (points=\(points.count))"
        }
        // [HL-5 온라인] 이미 쏜 활주 제외하고 '새로 끝난 활주'만 커밋(라이브 중 반복 judge 중복방지).
        var fresh: [[String: Any]] = []
        sentLock.lock()
        for c in commits {
            let k = runKey(c)
            if sentRuns.contains(k) { continue }
            sentRuns.insert(k); fresh.append(c)
        }
        sentLock.unlock()
        if fresh.isEmpty { return "judge: \(commits.count)활주(모두 기전송)" }
        return "judge new=\(fresh.count)/\(commits.count) → \(commitCommits(fresh))"
    }

    // MARK: [HL-5] 라이브 위치(현재위치 전송)
    //   Dart vm_resortHome._sendLiveLog → error-log-bulk 경로를 네이티브로 1:1 이관.
    //   게이트: native_recorder && !dart_parallel (단독기록 전환 시에만). 섀도우엔 Dart가 계속 전송.

    /// 네이티브가 현재위치를 보낼 조건인지(단독기록 전환).
    func liveEnabled() -> Bool {
        guard let st = readState() else { return false }
        return (st["native_recorder"] as? Bool == true) && (st["dart_parallel"] as? Bool != true)
    }

    private func isoNowUtc() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        return f.string(from: Date())
    }

    /// 누적버퍼를 코어로 돌려 '지금'의 라이딩 상태(is_riding/slope_id)만 얻는다(커밋 안 함).
    func liveState(points: [[String: Any]]) -> [String: Any]? {
        guard let st = readState() else { return nil }
        let slopes = (st["slopes"] as? [Any]) ?? []
        if slopes.isEmpty || points.isEmpty { return nil }
        let config = (st["config"] as? [String: Any]) ?? [:]
        if !RideCoreJS.shared.loaded {
            if !RideCoreJS.shared.loadFile(path: coreJsPath()) { return nil }
        }
        guard let out = RideCoreJS.shared.judge(["slopes": slopes, "config": config, "points": points]) else {
            return nil
        }
        return out["live"] as? [String: Any]
    }

    /// error-log-bulk 로 현재위치 1건 전송(2xx=OK). Dart logEntry 와 동일 필드. speed=m/s.
    @discardableResult
    func sendLivePosition(lat: Double, lng: Double, alt: Double?, speed: Double?,
                          isRiding: Bool, slopeId: Int?) -> String {
        guard let st = readState() else { return "live SKIP: no shared_state" }
        let userId = (st["user_id"] as? NSNumber)?.int64Value ?? Int64(st["user_id"] as? Int ?? 0)
        if userId <= 0 { return "live SKIP: no user_id" }
        let base = baseURL(st)
        var log: [String: Any] = [
            "user_id": userId,
            "coordinates": "POINT(\(lng) \(lat))",
            "request_type": "fg_position_stream",
            "created_at": isoNowUtc(),
            "location_type": "native",
            "is_riding": isRiding,
        ]
        if let sp = speed { log["speed"] = sp }
        if let a = alt { log["altitude"] = a }
        if let sid = slopeId, sid >= 0 { log["slope_id"] = sid }
        let body: [String: Any] = ["logs": [log]]
        guard let url = URL(string: "\(base)/error-log-bulk/"),
              let payload = try? JSONSerialization.data(withJSONObject: body) else {
            return "live SKIP: bad url/body"
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = payload
        req.timeoutInterval = 20
        var result = "live transient"
        let sem = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: req) { _, resp, _ in
            defer { sem.signal() }
            if let http = resp as? HTTPURLResponse {
                result = (200..<300).contains(http.statusCode) ? "live ok (\(http.statusCode))" : "live http \(http.statusCode)"
            }
        }
        task.resume()
        sem.wait()
        return result
    }

    // MARK: [HL-5] 눈송이 수집(네이티브 단독기록 때)
    //   Dart _snowballAreas/createSnowballRecord 이관. 게이트=liveEnabled. 반경/쿨다운 네이티브,
    //   이벤트창·중복·최종지급 서버. set_num>=91=황금(당일), 그 외 하얀(5분).
    private func parsePoint(_ s: String) -> (lng: Double, lat: Double)? {
        guard let i = s.range(of: "POINT"),
              let lp = s.range(of: "(", range: i.upperBound..<s.endIndex),
              let rp = s.range(of: ")", range: lp.upperBound..<s.endIndex) else { return nil }
        let inner = s[lp.upperBound..<rp.lowerBound].trimmingCharacters(in: .whitespaces)
        let parts = inner.split(whereSeparator: { $0 == " " })
        guard parts.count >= 2, let lng = Double(parts[0]), let lat = Double(parts[1]) else { return nil }
        return (lng, lat)
    }
    private func haversine(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let R = 6371000.0, dLat = (lat2 - lat1) * .pi / 180, dLng = (lng2 - lng1) * .pi / 180
        let a = sin(dLat/2)*sin(dLat/2) + cos(lat1 * .pi/180)*cos(lat2 * .pi/180)*sin(dLng/2)*sin(dLng/2)
        return R * 2 * atan2(sqrt(a), sqrt(1-a))
    }
    private func snowballCooldownEnd(_ now: Double, gold: Bool) -> Double {
        if !gold { return now + 5 * 60 * 1000 }
        var cal = Calendar.current
        cal.timeZone = TimeZone.current
        let nextDay = cal.date(byAdding: .day, value: 1, to: Date(timeIntervalSince1970: now/1000))!
        let midnight = cal.startOfDay(for: nextDay)
        return midnight.timeIntervalSince1970 * 1000
    }
    private func postSnowballOnce(_ base: String, _ body: [String: Any]) -> Bool {
        guard let url = URL(string: "\(base)/snowball-record/"),
              let payload = try? JSONSerialization.data(withJSONObject: body) else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = payload
        req.timeoutInterval = 20
        var ok = false
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            if let http = resp as? HTTPURLResponse { ok = (200..<300).contains(http.statusCode) }
            sem.signal()
        }.resume()
        sem.wait()
        return ok
    }

    /// 현재 좌표에서 반경 안 눈송이 수집(쿨다운 통과분만 POST). 백그라운드 큐에서 호출.
    func collectSnowballs(lat: Double, lng: Double) {
        guard liveEnabled(), let st = readState() else { return }
        if (st["snowball_enabled"] as? Bool) != true { return }
        guard let arr = st["snowball_info"] as? [[String: Any]], !arr.isEmpty else { return }
        let userId = (st["user_id"] as? NSNumber)?.int64Value ?? Int64(st["user_id"] as? Int ?? 0)
        if userId <= 0 { return }
        let base = baseURL(st)
        let deviceId = (st["device_id"] as? String)?.isEmpty == false ? (st["device_id"] as? String) : nil
        let now = Date().timeIntervalSince1970 * 1000
        for sb in arr {
            let sid = (sb["snowball_id"] as? NSNumber)?.intValue ?? Int(sb["snowball_id"] as? Int ?? -1)
            if sid < 0 { continue }
            let radius = (sb["radius"] as? NSNumber)?.doubleValue ?? -1
            if radius <= 0 { continue }
            guard let pt = parsePoint((sb["coordinates"] as? String) ?? "") else { continue }
            if haversine(lat, lng, pt.lat, pt.lng) > radius { continue }
            snowLock.lock()
            let until = snowballCooldown[sid] ?? 0
            if now < until { snowLock.unlock(); continue }
            let gold = ((sb["set_num"] as? NSNumber)?.intValue ?? 0) >= 91
            snowballCooldown[sid] = snowballCooldownEnd(now, gold: gold)  // 선점
            let sessionKey = snowballSessionKey
            snowLock.unlock()
            var body: [String: Any] = [
                "user_id": userId, "snowball_id": sid,
                "coordinates": "POINT (\(lng) \(lat))",
            ]
            if !sessionKey.isEmpty { body["session_key"] = sessionKey }
            if let dev = deviceId { body["device_id"] = dev }
            if !postSnowballOnce(base, body) {
                snowLock.lock(); snowballCooldown[sid] = now + 20000; snowLock.unlock()  // 실패→20초 뒤
            } else {
                snowLock.lock(); snowballWhiteCount += 1; if gold { snowballGoldCount += 1 }; snowLock.unlock()
                updateLiveActivitySnowball()  // 네이티브 수집분으로 LA 눈송이 수 갱신
            }
        }
    }

    /// [self-test] 공유상태 계약이 네이티브에서 읽히는지 + 큐 상태 한 줄 보고.
    func selfTestState() -> String {
        guard let st = readState() else {
            return "state self-test: NO shared_state yet (queue=\(queueCount()))"
        }
        let slopes = (st["slopes"] as? [Any])?.count ?? 0
        let userId = (st["user_id"] as? NSNumber)?.int64Value ?? Int64(st["user_id"] as? Int ?? 0)
        let baseSet = !((st["base_url"] as? String) ?? "").isEmpty
        let pv = (st["polygon_version"] as? NSNumber)?.intValue ?? 0
        return "state self-test OK: user=\(userId) slopes=\(slopes) base=\(baseSet ? "set" : "default") pv=\(pv) queue=\(queueCount())"
    }
}
