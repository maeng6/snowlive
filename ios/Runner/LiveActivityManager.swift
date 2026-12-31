import Foundation
import ActivityKit

// iOS 16.1+ 에서만 동작
@available(iOS 16.1, *)
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private init() {}

    // 여러 개를 동시에 켜는 상황까지 대비 (id -> Activity)
    private var activities: [String: Activity<LiveOnActivityAttributes>] = [:]

    // 시작
    func start(liveOnStartAtMs: Int64,
               todayRideCount: Int,
               sessionRideCount: Int,
               lastSlopeName: String,
               resortName: String,
               liveFriendCount: Int = 0,
               snowballCount: Int = -1,
               goldSnowballCount: Int = -1) async throws -> String {

        // 시스템이 Live Activities를 허용하는지 확인
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw NSError(domain: "LiveActivity", code: -1, userInfo: [NSLocalizedDescriptionKey: "Live Activities Disabled"])
        }

        let startDate = Date(timeIntervalSince1970: TimeInterval(liveOnStartAtMs) / 1000.0)

        // 가변 상태
        let state = LiveOnActivityAttributes.ContentState(
            todayRideCount: todayRideCount,
            sessionRideCount: sessionRideCount,
            lastSlopeName: lastSlopeName,
            liveFriendCount: liveFriendCount,
            snowballCount: snowballCount,
            goldSnowballCount: goldSnowballCount
        )

        // [LA 중복방지] 라이브 액티비티는 '한 번에 하나'만. 이미 떠 있는 게 있으면 새로 만들지 않고
        //   그걸 갱신해 재사용하고, 2개 이상 떠 있으면(과거 버그로 쌓인 것) 첫 개만 남기고 종료한다.
        //   Dart live-on 재호출 / push-to-start / 핫스왑 등으로 start가 여러 번 불려도 3개씩 뜨지 않게.
        let existing = Activity<LiveOnActivityAttributes>.activities
        if let keep = existing.first {
            for extra in existing.dropFirst() {
                await extra.end(dismissalPolicy: .immediate)
                activities.removeValue(forKey: extra.id)
            }
            try await keep.update(using: state)
            activities[keep.id] = keep
            return keep.id
        }

        // 고정 속성 — 떠 있는 LA가 없을 때만 신규 생성.
        let attributes = LiveOnActivityAttributes(liveOnStartAt: startDate, resortName: resortName)
        let activity = try Activity.request(attributes: attributes, contentState: state)

        let id = activity.id
        activities[id] = activity
        return id
    }

    // 업데이트
    func update(activityId: String,
                todayRideCount: Int,
                sessionRideCount: Int,
                lastSlopeName: String,
                liveFriendCount: Int = 0,
                snowballCount: Int = -1,
                goldSnowballCount: Int = -1) async throws {
        guard let activity = activities[activityId] ?? Activity<LiveOnActivityAttributes>.activities.first(where: { $0.id == activityId }) else {
            throw NSError(domain: "LiveActivity", code: -2, userInfo: [NSLocalizedDescriptionKey: "Activity not found"])
        }

        let state = LiveOnActivityAttributes.ContentState(
            todayRideCount: todayRideCount,
            sessionRideCount: sessionRideCount,
            lastSlopeName: lastSlopeName,
            liveFriendCount: liveFriendCount,
            snowballCount: snowballCount,
            goldSnowballCount: goldSnowballCount
        )
        await activity.update(using: state)
        activities[activityId] = activity
    }

    // 종료
    func end(activityId: String) async throws {
        guard let activity = activities[activityId] ?? Activity<LiveOnActivityAttributes>.activities.first(where: { $0.id == activityId }) else {
            throw NSError(domain: "LiveActivity", code: -3, userInfo: [NSLocalizedDescriptionKey: "Activity not found"])
        }
        await activity.end(dismissalPolicy: .immediate)
        activities.removeValue(forKey: activityId)
    }

    // 모든 라이브 액티비티 종료 (앱 강제 종료 후 재시작 시 정리용)
    func endAll() async {
        // 1. 메모리에 캐시된 액티비티 종료
        for (id, activity) in activities {
            await activity.end(dismissalPolicy: .immediate)
            print("[LiveActivityManager] Ended cached activity: \(id)")
        }
        activities.removeAll()

        // 2. 시스템에 남아있는 액티비티도 모두 종료 (강제 종료로 캐시가 없는 경우)
        for activity in Activity<LiveOnActivityAttributes>.activities {
            await activity.end(dismissalPolicy: .immediate)
            print("[LiveActivityManager] Ended orphan activity: \(activity.id)")
        }
    }
}
