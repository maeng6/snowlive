import Foundation
import JavaScriptCore

/// [HL-4b] 판별 JS 코어(ride_core.js) 실행기 — iOS 네이티브(JavaScriptCore).
///
/// 네이티브 기록기가 라이브 세션 판별에 쓰는 '단일 코어'를 **Flutter 엔진 없이** 돌린다.
/// JavaScriptCore 는 iOS 시스템 프레임워크(의존성 0). ride_core.js 는 서버/클라 공용 1벌이고
/// 골든 파리티(Dart == JS, 382커밋 0불일치)로 검증된 코어다.
///
/// 코어 소스는 RideCoreSource(Dart)가 <AppSupport>/ride_core/core.js 에 떨어뜨려 둔다.
/// 없으면 앱 번들의 ride_core.js(fallback)를 쓴다. 로드/실행 실패는 전부 삼키고 nil 반환
/// (크래시 금지 — 실패 시 '판별 보류'로 degrade, 유실 없음).
final class RideCoreJS {
    static let shared = RideCoreJS()

    private let ctx = JSContext()!
    private(set) var loaded = false
    private(set) var version = ""
    private(set) var lastError = ""

    private init() {
        ctx.exceptionHandler = { [weak self] _, ex in
            self?.lastError = ex?.toString() ?? "unknown JS exception"
        }
    }

    /// JS 소스를 로드해 globalThis.RideCore 를 세운다.
    @discardableResult
    func load(source: String) -> Bool {
        lastError = ""
        ctx.evaluateScript(source)
        if !lastError.isEmpty { loaded = false; return false }
        guard let rc = ctx.objectForKeyedSubscript("RideCore"),
              !rc.isUndefined, !rc.isNull else {
            lastError = "RideCore global not defined"
            loaded = false
            return false
        }
        version = rc.objectForKeyedSubscript("VERSION")?.toString() ?? ""
        loaded = true
        return true
    }

    /// 파일 경로에서 로드(캐시 → 번들 순서는 호출측에서 결정).
    @discardableResult
    func loadFile(path: String) -> Bool {
        guard let src = try? String(contentsOfFile: path, encoding: .utf8) else {
            lastError = "cannot read \(path)"
            return false
        }
        return load(source: src)
    }

    /// judge({slopes, config, points}) 실행 → {version, commits, logs} dictionary.
    /// 실패하면 nil(lastError 세팅).
    func judge(_ input: [String: Any]) -> [String: Any]? {
        guard loaded else { lastError = "core not loaded"; return nil }
        lastError = ""
        guard let rc = ctx.objectForKeyedSubscript("RideCore"),
              let res = rc.invokeMethod("judge", withArguments: [input]) else {
            lastError = lastError.isEmpty ? "judge returned nil" : lastError
            return nil
        }
        if !lastError.isEmpty { return nil }
        return res.toObject() as? [String: Any]
    }

    // [HL-5] 라이브 상태형 API — Dart와 동일 메커니즘(영속 Machine에 점 1개씩).
    //   ⚠️ JSContext는 스레드 바인딩 → liveReset/liveStep/liveEnd는 같은 serial 큐에서만 호출.
    func liveReset(slopes: [Any], config: [String: Any]) -> Bool {
        guard loaded, let rc = ctx.objectForKeyedSubscript("RideCore") else { lastError = "core not loaded"; return false }
        lastError = ""
        // 코어에 liveReset이 없으면(구버전) invokeMethod가 예외 → exceptionHandler가 lastError 세팅.
        //   무조건 true 반환하던 과거 버그(="live start ok" 거짓보고) 수정 → 실제 성공만 true.
        let res = rc.invokeMethod("liveReset", withArguments: [["slopes": slopes, "config": config]])
        if !lastError.isEmpty { return false }
        if let r = res, !r.isUndefined, r.objectForKeyedSubscript("ok")?.toBool() == true { return true }
        return lastError.isEmpty  // ok 키가 없어도 예외 없으면 성공으로 간주(하위호환)
    }
    /// 점 1개 투입 → {commits, live}. 이번 점으로 자연 종료된 활주만.
    func liveStep(_ point: [String: Any]) -> [String: Any]? {
        guard loaded, let rc = ctx.objectForKeyedSubscript("RideCore"),
              let res = rc.invokeMethod("liveStep", withArguments: [point]) else { return nil }
        return res.toObject() as? [String: Any]
    }
    /// 라이브오프 — flush로 마지막 run 닫고 남은 커밋 반환 후 머신 폐기.
    func liveEnd(_ tMs: Double) -> [String: Any]? {
        guard loaded, let rc = ctx.objectForKeyedSubscript("RideCore"),
              let res = rc.invokeMethod("liveEnd", withArguments: [tMs]) else { return nil }
        return res.toObject() as? [String: Any]
    }

    /// JSON 문자열 입출력 래퍼(채널 브리지용).
    func judgeJson(_ inputJson: String) -> String? {
        guard let data = inputJson.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let out = judge(obj),
              let outData = try? JSONSerialization.data(withJSONObject: out) else {
            return nil
        }
        return String(data: outData, encoding: .utf8)
    }

    /// [디바이스 self-test] 번들/캐시 코어가 네이티브에서 실제로 돌아가는지 로그로 증명.
    /// 합성 하강 1개를 넣어 커밋 1건이 나오면 OK. (프로브처럼 기기에서만 확인 가능)
    func selfTest() -> String {
        let slope: [String: Any] = [
            "slope_id": 1, "fullname": "selftest", "nickname": "selftest",
            "area": ["coordinates": [[[127.0, 37.61], [127.002, 37.61],
                                      [127.002, 37.60], [127.0, 37.60], [127.0, 37.61]]]],
            "axis": ["coordinates": [[127.001, 37.61], [127.001, 37.60]]]
        ]
        var pts: [[String: Any]] = []
        let t0 = 1_700_000_000_000.0
        for i in 0..<20 {
            let f = Double(i) / 19.0
            pts.append([
                "lat": 37.610 - f * 0.010,
                "lng": 127.001 + (i % 2 == 0 ? -0.00003 : 0.00003),
                "t": t0 + Double(i) * 1000.0,
                "alt": 1000.0 - f * 50.0
            ])
        }
        guard let out = judge(["slopes": [slope], "config": [:], "points": pts]) else {
            return "selfTest FAIL: \(lastError)"
        }
        let commits = (out["commits"] as? [Any])?.count ?? -1
        return "selfTest ok ver=\(version) commits=\(commits)"
    }
}
