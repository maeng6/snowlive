package com.snowlive

import com.whl.quickjs.wrapper.QuickJSContext
import com.whl.quickjs.android.QuickJSLoader
import org.json.JSONObject
import org.json.JSONArray
import java.io.File

/**
 * [HL-4b] 판별 JS 코어(ride_core.js) 실행기 — Android 네이티브(QuickJS).
 *
 * 네이티브 기록기(FG 서비스)가 라이브 세션 판별에 쓰는 '단일 코어'를 **Flutter 엔진 없이** 돌린다.
 * QuickJS(wang.harlon.quickjs) JNI. ride_core.js 는 서버/클라 공용 1벌이며 골든 파리티
 * (Dart == JS, 382커밋 0불일치)로 검증된 코어. iOS(JSCore)와 동일 소스.
 *
 * 코어 소스는 RideCoreSource(Dart)가 <filesDir>/ride_core/core.js 에 떨어뜨려 둔다
 * (path_provider getApplicationSupportDirectory == context.filesDir 기반과 동일 경로).
 * 없으면 앱 assets 의 ride_core.js(fallback)를 쓴다. 모든 실패는 삼키고 null 반환(크래시 금지).
 *
 * ⚠️ QuickJSContext 는 스레드 안전하지 않다 — 항상 같은 스레드(FG 서비스 핸들러)에서 호출.
 */
object RideCoreJS {
    private var ctx: QuickJSContext? = null
    @Volatile var loaded = false; private set
    @Volatile var version = ""; private set
    @Volatile var lastError = ""; private set
    @Volatile private var soInited = false

    /** QuickJS 네이티브 .so 1회 초기화 — create() 전에 필수(없으면 "so library must be
     *  initialized" 실패). 멱등. iOS JSCore는 시스템 내장이라 이런 단계가 없다. */
    private fun ensureSo() {
        if (soInited) return
        QuickJSLoader.init()
        soInited = true
    }

    /** JS 소스 로드 → globalThis.RideCore 세움. 재로드 시 기존 컨텍스트 폐기. */
    @Synchronized
    fun load(source: String): Boolean {
        lastError = ""
        try {
            ctx?.destroy()
        } catch (_: Throwable) {}
        ctx = null
        loaded = false
        try {
            ensureSo()
            val c = QuickJSContext.create()
            c.evaluate(source)
            val probe = c.evaluate("(typeof RideCore !== 'undefined' && RideCore && RideCore.VERSION) ? RideCore.VERSION : ''")
            val v = probe?.toString() ?: ""
            if (v.isEmpty()) {
                lastError = "RideCore global not defined"
                try { c.destroy() } catch (_: Throwable) {}
                return false
            }
            ctx = c
            version = v
            loaded = true
            return true
        } catch (e: Throwable) {
            lastError = e.message ?: e.toString()
            return false
        }
    }

    /** 파일에서 로드. */
    @Synchronized
    fun loadFile(path: String): Boolean {
        return try {
            val f = File(path)
            if (!f.exists()) { lastError = "no file $path"; false }
            else load(f.readText(Charsets.UTF_8))
        } catch (e: Throwable) {
            lastError = e.message ?: e.toString(); false
        }
    }

    /**
     * judge(input) 실행. inputJson 은 유효한 JSON(=JS 객체 리터럴)이라 그대로 인자로 넣는다.
     * 반환은 {version, commits, logs} 의 JSON 문자열. 실패 시 null.
     */
    @Synchronized
    fun judgeJson(inputJson: String): String? {
        val c = ctx
        if (!loaded || c == null) { lastError = "core not loaded"; return null }
        lastError = ""
        return try {
            val res = c.evaluate("JSON.stringify(RideCore.judge($inputJson))")
            res?.toString()
        } catch (e: Throwable) {
            lastError = e.message ?: e.toString()
            null
        }
    }

    // ── [HL-5] 라이브 상태형 API — Dart와 동일 메커니즘(영속 Machine에 점 1개씩) ──────
    //   ⚠️ 상태(JS 전역 _live)를 가지므로 liveReset/liveStep/liveEnd 는 반드시 '같은 스레드'에서
    //      순서대로 호출해야 한다(QuickJS 컨텍스트 스레드 바인딩). 호출부(FG 서비스)가 단일
    //      실행자로 직렬화한다. @Synchronized 는 보조 가드.
    @Synchronized
    fun liveReset(slopesJson: String, configJson: String): Boolean {
        val c = ctx
        if (!loaded || c == null) { lastError = "core not loaded"; return false }
        return try {
            c.evaluate("RideCore.liveReset({slopes:$slopesJson, config:$configJson})")
            true
        } catch (e: Throwable) { lastError = e.message ?: e.toString(); false }
    }

    /** 점 1개 투입 → 이번 점으로 '자연 종료된' 활주만 {commits,live} JSON. 없으면 commits:[]. */
    @Synchronized
    fun liveStep(pointJson: String): String? {
        val c = ctx
        if (!loaded || c == null) { lastError = "core not loaded"; return null }
        return try {
            c.evaluate("JSON.stringify(RideCore.liveStep($pointJson))")?.toString()
        } catch (e: Throwable) { lastError = e.message ?: e.toString(); null }
    }

    /** 라이브오프 — flush로 마지막 run 닫고 남은 커밋 반환 후 머신 폐기. */
    @Synchronized
    fun liveEnd(tMs: Double): String? {
        val c = ctx
        if (!loaded || c == null) { lastError = "core not loaded"; return null }
        return try {
            c.evaluate("JSON.stringify(RideCore.liveEnd($tMs))")?.toString()
        } catch (e: Throwable) { lastError = e.message ?: e.toString(); null }
    }

    /** [디바이스 self-test] 합성 하강 1개 → 커밋 1건이면 OK. 기기에서만 확인 가능. */
    fun selfTest(): String {
        val area = JSONObject().put("coordinates", JSONArray().put(
            JSONArray()
                .put(JSONArray().put(127.0).put(37.61))
                .put(JSONArray().put(127.002).put(37.61))
                .put(JSONArray().put(127.002).put(37.60))
                .put(JSONArray().put(127.0).put(37.60))
                .put(JSONArray().put(127.0).put(37.61))
        ))
        val axis = JSONObject().put("coordinates", JSONArray()
            .put(JSONArray().put(127.001).put(37.61))
            .put(JSONArray().put(127.001).put(37.60)))
        val slope = JSONObject()
            .put("slope_id", 1).put("fullname", "selftest").put("nickname", "selftest")
            .put("area", area).put("axis", axis)
        val pts = JSONArray()
        val t0 = 1_700_000_000_000.0
        for (i in 0 until 20) {
            val f = i / 19.0
            pts.put(JSONObject()
                .put("lat", 37.610 - f * 0.010)
                .put("lng", 127.001 + (if (i % 2 == 0) -0.00003 else 0.00003))
                .put("t", t0 + i * 1000.0)
                .put("alt", 1000.0 - f * 50.0))
        }
        val input = JSONObject()
            .put("slopes", JSONArray().put(slope))
            .put("config", JSONObject())
            .put("points", pts)
        val out = judgeJson(input.toString()) ?: return "selfTest FAIL: $lastError"
        return try {
            val n = JSONObject(out).getJSONArray("commits").length()
            "selfTest ok ver=$version commits=$n"
        } catch (e: Throwable) {
            "selfTest parse FAIL: ${e.message} raw=${out.take(120)}"
        }
    }
}
