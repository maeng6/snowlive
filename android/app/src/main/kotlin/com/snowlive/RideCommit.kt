package com.snowlive

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * [HL-4c] 네이티브 라이딩 커밋 + 오프라인 큐 + 공유상태 계약 — Android.
 *
 * 목적: Flutter 엔진이 죽은 헤드리스 상황에서도 네이티브 기록기가 판별한 라이딩 세션을
 *       **네이티브 단독으로** 서버(commit-ride)에 올리고, 실패 시 유실 없이 재전송한다.
 *       Dart PolygonRidingController._handleCommit / drainQueue 와 바이트/의미가 동일하다.
 *
 * ── 공유상태 계약(shared_state.json) ──
 *   Dart가 configureFromCheckWb 때마다 아래를 <filesDir>/ride_core/shared_state.json 에 쓴다.
 *   네이티브는 이 스냅샷만으로 judge(슬로프/노브) + commit(user/device/base_url) 가능.
 *     { user_id, device_id, base_url, slopes:[GeoJSON...], config:{...},
 *       write_polygon, polygon_version, updated_at }
 *
 * ── 커밋 세션 포맷 ──
 *   코어 RideCore.judge(...).commits 의 각 원소가 그대로 commit-ride 의 sessions[] 1건이다
 *   (slope_id, started_at, ended_at, entry/exit_progress, coverage, distance, avg/max_speed,
 *    track:[[lng,lat]], samples). 서버는 .get 으로 읽어 여분 키(name/coverage_m/points/reason)는 무시.
 *
 * ── 오프라인 큐(commit_queue.jsonl) ──
 *   한 줄당 JSON {"s":세션,"a":재시도횟수,"ts":최초적재ms}. Dart SharedPreferences 큐와 동일 규칙:
 *   최대 50건(초과 시 오래된 것부터 폐기), 재시도 240회/14일 초과 폐기, 200=제거·4xx=폐기·5xx/네트워크=보존.
 *
 * ⚠️ 네트워크/Thread.sleep 을 쓰므로 반드시 워커 스레드에서 호출(메인/UI 스레드 금지).
 */
object RideCommit {
    private const val DIR = "ride_core"
    private const val STATE_FILE = "shared_state.json"
    private const val QUEUE_FILE = "commit_queue.jsonl"
    private const val Q_MAX = 50
    private const val Q_MAX_ATTEMPTS = 240
    private const val Q_MAX_AGE_MS = 14L * 24 * 60 * 60 * 1000
    // Dart RankingAPI.baseUrl 과 동일(공유상태에 base_url 없을 때의 폴백).
    private const val DEFAULT_BASE = "https://snowlive-api-c617725e2b78.herokuapp.com/api/ranking"

    enum class Outcome { OK, REJECTED, TRANSIENT }

    // [HL-5 온라인] 이번 라이브 세션에서 '이미 커밋한 활주' 키(slope_id|started_at) 집합.
    //   judge를 매 fix마다 누적버퍼로 다시 돌려도, 끝난(=commits[]에 뜬) 활주는 불변이므로
    //   이 집합으로 걸러 '새로 끝난 활주'만 즉시 커밋 → Dart처럼 라이브 중 per-run 커밋.
    private val _sentRuns = java.util.Collections.synchronizedSet(HashSet<String>())
    // [HL-5 눈송이] id별 쿨다운(획득시각까지 ms) + 세션키 + 세션 수집 카운트(FG 알림 표시용).
    private val _snowballCooldown = java.util.Collections.synchronizedMap(HashMap<Int, Long>())
    @Volatile private var _snowballSessionKey: String = ""
    @Volatile private var _snowballWhiteCount = 0   // 세션 전체 수집(하얀+황금)
    @Volatile private var _snowballGoldCount = 0    // 세션 황금 수집
    fun snowballWhiteCount(): Int = _snowballWhiteCount
    fun snowballGoldCount(): Int = _snowballGoldCount
    // [HL-5] 영속 Machine이 매 liveFeed마다 돌려준 '지금' 라이딩 상태(is_riding/slope_id).
    //   라이브위치 전송(maybeLiveSend)이 이 값을 읽는다(코어 재judge 없이 = 동시접근 방지).
    @Volatile private var _lastLive: JSONObject? = null
    fun lastLiveState(): JSONObject? = _lastLive
    // [HL-6 서버진실] 커밋 응답에서 받은 '오늘 라이딩 수'(서버 DB 확정값)와 최근 슬로프명.
    //   서버=LA=네이티브 통일의 단일 진실원. 커밋마다 갱신 → FG알림/Dart가 이 값을 따른다.
    @Volatile private var _serverToday: Int = -1
    @Volatile private var _serverSlope: String = ""
    @Volatile private var _sessionCommits: Int = 0   // 이번 라이브 세션 성공 커밋 활주 수
    fun serverToday(): Int = _serverToday
    fun serverSlope(): String = _serverSlope
    fun sessionCommits(): Int = _sessionCommits
    /** [HL-6] 포어 복귀 시 Dart가 읽는 '지금 네이티브 라이브 상태' 스냅샷(JSON). */
    fun liveSnapshotForDart(): JSONObject {
        val live = _lastLive
        val riding = live?.optBoolean("is_riding", false) ?: false
        val sid = if (live != null && !live.isNull("slope_id")) live.optInt("slope_id", -1) else -1
        return JSONObject().apply {
            put("is_riding", riding)
            put("slope_id", sid)
            put("slope_name", _serverSlope)
            put("today_ride_count", _serverToday)   // -1 = 아직 커밋/응답 없음
            put("session_ride_count", _sessionCommits)
        }
    }

    /** 라이브온(세션 시작) 때 호출 — 지난 세션 흔적 제거. */
    fun resetLiveSession() {
        _sentRuns.clear()
        _snowballCooldown.clear()
        _snowballWhiteCount = 0
        _snowballGoldCount = 0
        _snowballSessionKey = System.currentTimeMillis().toString()
        _serverToday = -1
        _serverSlope = ""
        _sessionCommits = 0
    }
    private fun runKey(c: JSONObject): String =
        "${c.optInt("slope_id", -1)}|${c.optString("started_at", "")}"

    private fun dir(ctx: Context): File {
        val d = File(ctx.filesDir, DIR)
        if (!d.exists()) d.mkdirs()
        return d
    }
    private fun stateFile(ctx: Context) = File(dir(ctx), STATE_FILE)
    private fun queueFile(ctx: Context) = File(dir(ctx), QUEUE_FILE)

    // ── 공유상태 계약 ─────────────────────────────────────────────────────────
    @Synchronized
    fun saveState(ctx: Context, json: String): Boolean {
        return try {
            // 유효 JSON인지 최소 검증 후 저장(깨진 스냅샷 방지).
            JSONObject(json)
            stateFile(ctx).writeText(json, Charsets.UTF_8)
            true
        } catch (e: Throwable) { false }
    }

    @Synchronized
    fun readState(ctx: Context): JSONObject? {
        return try {
            val f = stateFile(ctx)
            if (!f.exists()) null else JSONObject(f.readText(Charsets.UTF_8))
        } catch (e: Throwable) { null }
    }

    private fun baseUrl(st: JSONObject?): String {
        val b = st?.optString("base_url", "") ?: ""
        return if (b.isNotEmpty()) b else DEFAULT_BASE
    }

    // ── 전송 ──────────────────────────────────────────────────────────────────
    /** 세션 배열 1회 전송. 200=OK(+data), 4xx=REJECTED(영구거부), 그 외/예외=TRANSIENT. */
    private fun postOnce(base: String, body: JSONObject): Pair<Outcome, JSONObject?> {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("$base/commit-ride/")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 15000
                readTimeout = 20000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
            }
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            val code = conn.responseCode
            when {
                code == 200 -> {
                    val txt = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                    val data = try { JSONObject(txt) } catch (_: Throwable) { JSONObject() }
                    Outcome.OK to data
                }
                code in 400..499 -> Outcome.REJECTED to null
                else -> Outcome.TRANSIENT to null
            }
        } catch (e: Throwable) {
            Outcome.TRANSIENT to null
        } finally {
            try { conn?.disconnect() } catch (_: Throwable) {}
        }
    }

    /** 백오프(0/2/5s) 재시도 포함 전송. Dart _sendSessions 와 동일 분류. */
    private fun sendSessions(base: String, userId: Long, deviceId: String?,
                             sessions: JSONArray): Pair<Outcome, JSONObject?> {
        val delays = longArrayOf(0L, 2000L, 5000L)
        for (i in delays.indices) {
            if (delays[i] > 0) try { Thread.sleep(delays[i]) } catch (_: InterruptedException) {}
            val body = JSONObject().apply {
                put("user_id", userId)
                if (!deviceId.isNullOrEmpty()) put("device_id", deviceId)
                put("sessions", sessions)
                put("recorder", "native")
            }
            val (oc, data) = postOnce(base, body)
            when (oc) {
                Outcome.OK -> return Outcome.OK to data
                Outcome.REJECTED -> return Outcome.REJECTED to null
                Outcome.TRANSIENT -> { /* 남은 백오프로 더 재시도 */ }
            }
        }
        return Outcome.TRANSIENT to null
    }

    private fun singleton(session: JSONObject): JSONArray = JSONArray().apply { put(session) }

    // ── 오프라인 큐 ─────────────────────────────────────────────────────────────
    @Synchronized
    private fun readQueue(ctx: Context): MutableList<JSONObject> {
        val out = mutableListOf<JSONObject>()
        try {
            val f = queueFile(ctx)
            if (!f.exists()) return out
            f.readLines(Charsets.UTF_8).forEach { line ->
                val t = line.trim()
                if (t.isNotEmpty()) {
                    try { out.add(JSONObject(t)) } catch (_: Throwable) {}
                }
            }
        } catch (_: Throwable) {}
        return out
    }

    @Synchronized
    private fun writeQueue(ctx: Context, items: List<JSONObject>) {
        try {
            // 상한: 가장 최근 것 우선 보존.
            val trimmed = if (items.size > Q_MAX) items.subList(items.size - Q_MAX, items.size) else items
            val sb = StringBuilder()
            for (o in trimmed) { sb.append(o.toString()); sb.append('\n') }
            queueFile(ctx).writeText(sb.toString(), Charsets.UTF_8)
        } catch (_: Throwable) {}
    }

    @Synchronized
    private fun enqueue(ctx: Context, session: JSONObject) {
        val list = readQueue(ctx)
        list.add(JSONObject().apply {
            put("s", session)
            put("a", 0)
            put("ts", System.currentTimeMillis())
        })
        writeQueue(ctx, list)
    }

    /**
     * 판별된 커밋 세션 배열을 전송한다(Dart _handleCommit 경로).
     *   · 200 성공      → 그냥 통과(이번에 네트워크 살아있음 → 큐도 비움)
     *   · 4xx 영구거부   → 폐기(큐 적재 안 함)
     *   · 일시오류       → 큐에 적재(다음 기회에 drain)
     * 반환: "sent=N queued=M dropped=K" 요약.
     */
    fun commitCommits(ctx: Context, commits: JSONArray): String {
        val st = readState(ctx)
        val userId = st?.optLong("user_id", 0L) ?: 0L
        if (userId <= 0L) return "commit SKIP: no user_id in shared_state"
        val deviceId = st?.optString("device_id", "")?.ifEmpty { null }
        val base = baseUrl(st)
        var sent = 0; var queued = 0; var dropped = 0
        var anyOk = false
        var lastData: JSONObject? = null
        for (i in 0 until commits.length()) {
            val session = commits.optJSONObject(i) ?: continue
            val (oc, data) = sendSessions(base, userId, deviceId, singleton(session))
            when (oc) {
                Outcome.OK -> { sent++; anyOk = true; if (data != null) lastData = data }
                Outcome.REJECTED -> dropped++
                Outcome.TRANSIENT -> { enqueue(ctx, session); queued++ }
            }
        }
        // [HL-6 서버진실] 커밋 응답의 today_ride_count·latest_slope_fullname → 서버=LA=네이티브 통일.
        lastData?.let { d ->
            val today = if (d.isNull("today_ride_count")) -1 else d.optInt("today_ride_count", -1)
            val slope = d.optString("latest_slope_fullname", "") ?: ""
            if (today >= 0) _serverToday = today
            if (slope.isNotEmpty()) _serverSlope = slope
            _sessionCommits += sent
        }
        // 이번에 하나라도 성공 = 네트워크 생존 → 밀린 큐도 비운다.
        if (anyOk) {
            try { drainQueue(ctx) } catch (_: Throwable) {}
        }
        return "commit sent=$sent queued=$queued dropped=$dropped"
    }

    /**
     * 밀린 큐 재전송. 200=제거, 4xx=폐기, 일시오류=attempts+1 보존,
     * 안전상한(240회/14일) 초과=폐기. Dart drainQueue 와 동일.
     * 반환: "drain ok=N drop=M left=K".
     */
    fun drainQueue(ctx: Context): String {
        val st = readState(ctx)
        val userId = st?.optLong("user_id", 0L) ?: 0L
        if (userId <= 0L) return "drain SKIP: no user_id"
        val deviceId = st?.optString("device_id", "")?.ifEmpty { null }
        val base = baseUrl(st)
        val list = readQueue(ctx)
        if (list.isEmpty()) return "drain ok=0 drop=0 left=0"
        val nowMs = System.currentTimeMillis()
        val remaining = mutableListOf<JSONObject>()
        var ok = 0; var drop = 0
        for (entry in list) {
            val session: JSONObject
            var attempts: Int
            val ts: Long
            val s = entry.opt("s")
            if (s is JSONObject) {
                session = s
                attempts = entry.optInt("a", 0)
                ts = entry.optLong("ts", nowMs)
            } else {
                // 레거시(bare 세션) 수용.
                session = entry
                attempts = 0
                ts = nowMs
            }
            if (attempts >= Q_MAX_ATTEMPTS || (nowMs - ts) >= Q_MAX_AGE_MS) { drop++; continue }
            val (oc, _) = sendSessions(base, userId, deviceId, singleton(session))
            when (oc) {
                Outcome.OK -> ok++
                Outcome.REJECTED -> drop++
                Outcome.TRANSIENT -> remaining.add(JSONObject().apply {
                    put("s", session); put("a", attempts + 1); put("ts", ts)
                })
            }
        }
        writeQueue(ctx, remaining)
        return "drain ok=$ok drop=$drop left=${remaining.size}"
    }

    fun queueCount(ctx: Context): Int = readQueue(ctx).size

    private fun coreFile(ctx: Context): File = File(ctx.filesDir, "ride_core/core.js")

    /**
     * [HL-4d] 네이티브 기록 경로의 '발사' 단계 — 버퍼 좌표를 코어로 판별해 commit-ride로 올린다.
     * 프로브(FG서비스/CLLocationManager)가 라이브오프 때 쌓아둔 점을 넘긴다.
     *
     * ⚠️ 이중커밋 방지: 공유상태 `native_recorder`=true 일 때만 실제 발사한다(기본 false).
     *    false면 Dart 라이브 세션머신이 여전히 유일 기록자 → 네이티브는 조용히 패스(유실 0).
     * ⚠️ QuickJS 는 호출 스레드에 묶이므로 반드시 이 워커 스레드에서 load+judge+commit을 한 번에.
     * points = [{lat,lng,t(ms),alt}] (JSONArray).
     */
    // ── [HL-5] 라이브 상태형 기록 — Dart와 '동일 메커니즘'(영속 Machine에 점 1개씩) ──────
    //   liveStart(세션시작) → 매 fix liveFeed(점1개) → liveFinish(라이브오프).
    //   judgeAndCommit(전체버퍼 재judge)를 대체한다. ⚠️ 코어 컨텍스트가 상태를 들고 있으므로
    //   호출부(FG 서비스)가 '단일 스레드'로 순서대로 호출해야 한다(loadFile은 컨텍스트를 새로
    //   만들어 머신을 날리므로 liveStart에서만 로드).

    /** 세션 시작 — 코어 로드(필요시) + 영속 Machine 리셋. shared_state의 slopes/config 사용. */
    fun liveStart(ctx: Context): String {
        val st = readState(ctx) ?: return "live SKIP: no shared_state"
        if (!st.optBoolean("native_recorder", false)) return "live SKIP: native_recorder off"
        val slopes = st.optJSONArray("slopes") ?: JSONArray()
        if (slopes.length() == 0) return "live SKIP: no slopes"
        val config = st.optJSONObject("config") ?: JSONObject()
        return try {
            val cf = coreFile(ctx)
            val ok = if (cf.exists()) RideCoreJS.loadFile(cf.absolutePath) else false
            if (!ok) return "live FAIL core load: ${RideCoreJS.lastError}"
            _sentRuns.clear(); _lastLive = null
            if (RideCoreJS.liveReset(slopes.toString(), config.toString())) "live start ok"
            else "live FAIL reset: ${RideCoreJS.lastError}"
        } catch (e: Throwable) { "liveStart EXC: ${e.message}" }
    }

    /** 점 1개 투입 → 이번 점으로 자연 종료된 활주만 즉시 커밋(Dart onCommit과 동일). */
    fun liveFeed(ctx: Context, point: JSONObject): String {
        val st = readState(ctx) ?: return "live SKIP: no shared_state"
        if (!st.optBoolean("native_recorder", false)) return "live SKIP: native_recorder off"
        return try {
            val out = RideCoreJS.liveStep(point.toString()) ?: return "live step FAIL: ${RideCoreJS.lastError}"
            val outObj = JSONObject(out)
            _lastLive = outObj.optJSONObject("live")   // 라이브위치용 '지금' 상태 갱신
            val commits = outObj.optJSONArray("commits") ?: JSONArray()
            if (commits.length() == 0) return "live: 0"
            "live new=${commits.length()} → ${commitCommits(ctx, commits)}"
        } catch (e: Throwable) { "liveFeed EXC: ${e.message}" }
    }

    /** 라이브오프 — flush로 마지막 run 닫고 남은 커밋 전송 후 머신 폐기. */
    fun liveFinish(ctx: Context, tMs: Double): String {
        val st = readState(ctx) ?: return "live SKIP: no shared_state"
        if (!st.optBoolean("native_recorder", false)) return "live SKIP: native_recorder off"
        return try {
            val out = RideCoreJS.liveEnd(tMs) ?: return "live end FAIL: ${RideCoreJS.lastError}"
            val commits = JSONObject(out).optJSONArray("commits") ?: JSONArray()
            if (commits.length() == 0) return "live end: 0"
            "live end new=${commits.length()} → ${commitCommits(ctx, commits)}"
        } catch (e: Throwable) { "liveFinish EXC: ${e.message}" }
    }

    fun judgeAndCommit(ctx: Context, points: JSONArray, live: Boolean = false): String {
        val st = readState(ctx) ?: return "judge SKIP: no shared_state"
        if (!st.optBoolean("native_recorder", false)) return "judge SKIP: native_recorder off"
        if (points.length() < 2) return "judge SKIP: points=${points.length()}"
        val slopes = st.optJSONArray("slopes") ?: JSONArray()
        if (slopes.length() == 0) return "judge SKIP: no slopes in shared_state"
        val config = st.optJSONObject("config") ?: JSONObject()
        return try {
            val cf = coreFile(ctx)
            val ok = if (cf.exists()) RideCoreJS.loadFile(cf.absolutePath) else false
            if (!ok) return "judge FAIL core load: ${RideCoreJS.lastError}"
            // live=true(라이브 중 반복 judge): 코어가 진행 중 활주를 flush(강제종료)하지 않도록 지시.
            //   → 자연 종료된 활주만 커밋. live=false(라이브오프)에선 flush로 마지막 run까지 닫는다.
            val input = JSONObject().apply {
                put("slopes", slopes); put("config", config); put("points", points)
                if (live) put("live", true)
            }
            val out = RideCoreJS.judgeJson(input.toString())
                ?: return "judge FAIL: ${RideCoreJS.lastError}"
            val commits = JSONObject(out).optJSONArray("commits") ?: JSONArray()
            if (commits.length() == 0) return "judge: 0 commits (points=${points.length()})"
            // [HL-5 온라인] 이미 쏜 활주는 제외하고 '새로 끝난 활주'만 커밋(라이브 중 반복 judge 중복방지).
            val fresh = JSONArray()
            for (i in 0 until commits.length()) {
                val c = commits.optJSONObject(i) ?: continue
                val k = runKey(c)
                if (_sentRuns.contains(k)) continue
                _sentRuns.add(k); fresh.put(c)
            }
            if (fresh.length() == 0) return "judge: ${commits.length()}활주(모두 기전송)"
            "judge new=${fresh.length()}/${commits.length()} → ${commitCommits(ctx, fresh)}"
        } catch (e: Throwable) {
            "judgeAndCommit EXC: ${e.javaClass.simpleName}: ${e.message}"
        }
    }

    // ── [HL-5] 라이브 위치(현재위치 전송) ───────────────────────────────────────
    //   Dart vm_resortHome._sendLiveLog → error-log-bulk 경로를 네이티브로 1:1 이관.
    //   서버는 유저별 '마지막 좌표 로그'의 is_riding/slope_id 로 User_live_position 을 upsert →
    //   어드민 라이브유저 '라이딩중/대기' + 친구 파란불 + 실시간 위치지도.
    //   ⚠️ 게이트: native_recorder && !dart_parallel (= 네이티브 단독기록 전환 시에만).
    //      섀도우(dart_parallel)에선 Dart 가 여전히 현재위치를 보내므로 네이티브는 보내지 않는다
    //      (User_live_position 은 is_test 격리가 없는 단일 레코드 → 이중 전송 시 깜빡임·충돌).

    /** 네이티브가 현재위치를 보낼 조건인지(단독기록 전환). */
    fun liveEnabled(ctx: Context): Boolean {
        val st = readState(ctx) ?: return false
        return st.optBoolean("native_recorder", false) && !st.optBoolean("dart_parallel", false)
    }

    private fun isoNowUtc(): String {
        val f = java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", java.util.Locale.US)
        f.timeZone = java.util.TimeZone.getTimeZone("UTC")
        return f.format(java.util.Date())
    }

    /** 누적버퍼를 코어로 돌려 '지금'의 라이딩 상태(is_riding/slope_id)만 얻는다(커밋 안 함). */
    fun liveState(ctx: Context, points: JSONArray): JSONObject? {
        val st = readState(ctx) ?: return null
        val slopes = st.optJSONArray("slopes") ?: return null
        if (slopes.length() == 0 || points.length() < 1) return null
        val config = st.optJSONObject("config") ?: JSONObject()
        return try {
            val cf = coreFile(ctx)
            if (!cf.exists() || !RideCoreJS.loadFile(cf.absolutePath)) return null
            val input = JSONObject().apply {
                put("slopes", slopes); put("config", config); put("points", points)
            }
            val out = RideCoreJS.judgeJson(input.toString()) ?: return null
            JSONObject(out).optJSONObject("live")
        } catch (e: Throwable) { null }
    }

    /** error-log-bulk 로 현재위치 1건 전송(201=OK). Dart logEntry 와 동일 필드. */
    private fun postLiveOnce(base: String, body: JSONObject): String {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("$base/error-log-bulk/")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"; connectTimeout = 15000; readTimeout = 20000
                doOutput = true; setRequestProperty("Content-Type", "application/json")
            }
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            val code = conn.responseCode
            if (code in 200..299) "live ok ($code)" else "live http $code"
        } catch (e: Throwable) {
            "live EXC: ${e.javaClass.simpleName}"
        } finally { try { conn?.disconnect() } catch (_: Throwable) {} }
    }

    /** 현재위치 1건을 error-log-bulk 로 전송. speed=m/s(geolocator 동일), slopeId<0이면 생략. */
    fun sendLivePosition(ctx: Context, lat: Double, lng: Double, alt: Double?, speed: Double?,
                         isRiding: Boolean, slopeId: Int?): String {
        val st = readState(ctx) ?: return "live SKIP: no shared_state"
        val userId = st.optLong("user_id", 0L)
        if (userId <= 0L) return "live SKIP: no user_id"
        val base = baseUrl(st)
        val log = JSONObject().apply {
            put("user_id", userId)
            put("coordinates", "POINT($lng $lat)")
            put("request_type", "fg_position_stream")
            put("created_at", isoNowUtc())
            if (speed != null) put("speed", speed)
            if (alt != null) put("altitude", alt)
            put("location_type", "native")
            put("is_riding", isRiding)
            if (slopeId != null && slopeId >= 0) put("slope_id", slopeId)
        }
        val body = JSONObject().apply { put("logs", JSONArray().apply { put(log) }) }
        return postLiveOnce(base, body)
    }

    // ── [HL-5] 눈송이 수집(네이티브 단독기록 때) ──────────────────────────────────
    //   Dart vm_resortHome 의 _snowballAreas/createSnowballRecord 를 네이티브로 이관.
    //   게이트=liveEnabled(native_recorder && !dart_parallel). 반경판정+쿨다운(하얀5분/황금당일,
    //   set_num>=91=황금)은 네이티브가, 이벤트 시간창·중복·최종지급은 서버가 통제(event_date 불필요).
    //   ⚠️ 네트워크 포함 → 워커 스레드에서 호출.
    private fun parsePoint(s: String): DoubleArray? {
        val i = s.indexOf("POINT"); if (i < 0) return null
        val lp = s.indexOf('(', i); val rp = s.indexOf(')', lp); if (lp < 0 || rp < 0) return null
        val parts = s.substring(lp + 1, rp).trim().split(Regex("\\s+"))
        if (parts.size < 2) return null
        val lng = parts[0].toDoubleOrNull() ?: return null
        val lat = parts[1].toDoubleOrNull() ?: return null
        return doubleArrayOf(lng, lat)
    }
    private fun haversine(lat1: Double, lng1: Double, lat2: Double, lng2: Double): Double {
        val R = 6371000.0; val dLat = Math.toRadians(lat2 - lat1); val dLng = Math.toRadians(lng2 - lng1)
        val a = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
                Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2)) *
                Math.sin(dLng / 2) * Math.sin(dLng / 2)
        return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
    }
    private fun snowballCooldownEnd(now: Long, gold: Boolean): Long {
        if (!gold) return now + 5 * 60 * 1000L
        val c = java.util.Calendar.getInstance()
        c.timeInMillis = now
        c.add(java.util.Calendar.DAY_OF_YEAR, 1)
        c.set(java.util.Calendar.HOUR_OF_DAY, 0); c.set(java.util.Calendar.MINUTE, 0)
        c.set(java.util.Calendar.SECOND, 0); c.set(java.util.Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }
    private fun postSnowballOnce(base: String, body: JSONObject): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("$base/snowball-record/")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"; connectTimeout = 15000; readTimeout = 20000
                doOutput = true; setRequestProperty("Content-Type", "application/json")
            }
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            conn.responseCode in 200..299
        } catch (e: Throwable) { false } finally { try { conn?.disconnect() } catch (_: Throwable) {} }
    }

    /** 현재 좌표에서 반경 안에 든 눈송이를 수집(쿨다운 통과분만 POST). 워커 스레드에서 호출. */
    fun collectSnowballs(ctx: Context, lat: Double, lng: Double) {
        if (!liveEnabled(ctx)) return
        val st = readState(ctx) ?: return
        if (!st.optBoolean("snowball_enabled", false)) return
        val arr = st.optJSONArray("snowball_info") ?: return
        if (arr.length() == 0) return
        val userId = st.optLong("user_id", 0L); if (userId <= 0L) return
        val base = baseUrl(st)
        val deviceId = st.optString("device_id", "").ifEmpty { null }
        val now = System.currentTimeMillis()
        for (i in 0 until arr.length()) {
            val sb = arr.optJSONObject(i) ?: continue
            val sid = sb.optInt("snowball_id", -1); if (sid < 0) continue
            val radius = sb.optDouble("radius", -1.0); if (radius <= 0) continue
            val pt = parsePoint(sb.optString("coordinates", "")) ?: continue  // [lng,lat]
            if (haversine(lat, lng, pt[1], pt[0]) > radius) continue
            val until = _snowballCooldown[sid] ?: 0L
            if (now < until) continue
            val gold = sb.optInt("set_num", 0) >= 91
            _snowballCooldown[sid] = snowballCooldownEnd(now, gold)  // 선점(중복 틱 방지)
            val body = JSONObject().apply {
                put("user_id", userId)
                put("snowball_id", sid)
                put("coordinates", "POINT ($lng $lat)")
                if (_snowballSessionKey.isNotEmpty()) put("session_key", _snowballSessionKey)
                if (!deviceId.isNullOrEmpty()) put("device_id", deviceId)
            }
            if (!postSnowballOnce(base, body)) {
                _snowballCooldown[sid] = now + 20000  // 일시 실패 → 20초 뒤 재시도
            } else {
                _snowballWhiteCount++; if (gold) _snowballGoldCount++
            }
        }
    }

    /**
     * [디바이스 self-test] 공유상태 계약이 네이티브에서 읽히는지 + 큐 상태를 한 줄로 보고한다.
     * (판별→전송 실벡터는 기기 버퍼가 붙는 #459에서 라이브로 확인 — 여기선 계약/큐 가시성만.)
     */
    fun selfTestState(ctx: Context): String {
        return try {
            val st = readState(ctx)
            if (st == null) {
                "state self-test: NO shared_state yet (queue=${queueCount(ctx)})"
            } else {
                val slopes = st.optJSONArray("slopes")
                "state self-test OK: user=${st.optLong("user_id", 0L)} " +
                    "slopes=${slopes?.length() ?: 0} base=${if (st.optString("base_url","").isNotEmpty()) "set" else "default"} " +
                    "pv=${st.optInt("polygon_version", 0)} queue=${queueCount(ctx)}"
            }
        } catch (e: Throwable) {
            "state self-test EXC: ${e.javaClass.simpleName}: ${e.message}"
        }
    }
}
