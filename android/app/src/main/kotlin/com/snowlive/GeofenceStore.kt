package com.snowlive

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * 자동 라이브온 지오펜스용 네이티브 전용 저장소(앱 전용 SharedPreferences).
 * Flutter SharedPreferences를 교차로 읽지 않고, register() 시 Dart가 넘긴 값을 여기에 보관한다.
 * 리시버/부팅 리시버/포그라운드 서비스가 모두 이 저장소만 읽는다.
 */
object GeofenceStore {
    private const val PREFS = "snowlive_geofence"
    private const val KEY_GEOFENCES = "geofences_json"   // JSONArray of resort objs
    private const val KEY_UID = "user_id"
    private const val KEY_URL = "check_wb_url"
    // 수동 라이브오프 억제 세트: 사용자가 자동 라이브온을 수동으로 끈 리조트 id들.
    // 해당 리조트를 '진짜 벗어났다 재진입'(지오펜스 EXIT)하기 전까지는 자동 재점화 금지.
    private const val KEY_SUPPRESSED = "suppressed_resort_ids" // JSONArray of int
    // 리조트 단위 합산: 리조트별 '지금 안에 있는 원 index 집합'. {"rid":[idx,...]}.
    // 멀티 지오펜스 원에서 원↔원 이동(세션 중)을 리조트 레벨 ENTER/EXIT와 구분하기 위함.
    private const val KEY_INSIDE = "inside_circles_json"
    private const val KEY_LAST_EVENT = "last_geofence_event_ms"
    // 지오펜스 이벤트 공백이 이 시간 초과면(폰 방전/종료 뒤 재방문) 안쪽 집합을 신선도 상실로 리셋.
    private const val STALE_MS = 3L * 60 * 60 * 1000 // 3h

    private fun prefs(ctx: Context) =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(ctx: Context, geofencesJson: String, uid: Long, url: String) {
        prefs(ctx).edit()
            .putString(KEY_GEOFENCES, geofencesJson)
            .putLong(KEY_UID, uid)
            .putString(KEY_URL, url)
            .apply()
    }

    fun clear(ctx: Context) {
        // 지오펜스 해제(토글 OFF 등) 시 억제 세트·안쪽 집합도 함께 초기화(재-opt-in이면 깨끗한 상태로).
        prefs(ctx).edit()
            .remove(KEY_GEOFENCES).remove(KEY_SUPPRESSED)
            .remove(KEY_INSIDE).remove(KEY_LAST_EVENT)
            .apply()
    }

    // ── 억제 세트 ───────────────────────────────────────────────
    fun suppressedIds(ctx: Context): MutableSet<Int> {
        val raw = prefs(ctx).getString(KEY_SUPPRESSED, "") ?: ""
        val set = mutableSetOf<Int>()
        if (raw.isNotEmpty()) {
            try {
                val a = JSONArray(raw)
                for (i in 0 until a.length()) set.add(a.optInt(i))
            } catch (e: Exception) {}
        }
        return set
    }

    fun setSuppressed(ctx: Context, ids: Collection<Int>) {
        prefs(ctx).edit().putString(KEY_SUPPRESSED, JSONArray(ids.toList()).toString()).apply()
    }

    fun addSuppressed(ctx: Context, ids: Collection<Int>) {
        val s = suppressedIds(ctx); s.addAll(ids); setSuppressed(ctx, s)
    }

    fun removeSuppressed(ctx: Context, ids: Collection<Int>) {
        val s = suppressedIds(ctx); s.removeAll(ids.toSet()); setSuppressed(ctx, s)
    }

    fun isSuppressed(ctx: Context, resortId: Int): Boolean =
        suppressedIds(ctx).contains(resortId)

    /** 지오펜스 id('resort_<rid>' 또는 'resort_<rid>_<i>')에서 리조트 id 추출. */
    fun resortIdFromGeofenceId(id: String): Int? {
        val parts = id.split("_")
        return if (parts.size >= 2) parts[1].toIntOrNull() else null
    }

    /** 지오펜스 id에서 원 index 추출(없으면 0). */
    fun circleIndexFromGeofenceId(id: String): Int {
        val parts = id.split("_")
        return if (parts.size >= 3) (parts[2].toIntOrNull() ?: 0) else 0
    }

    // ── 리조트 단위 합산(안쪽 원 집합) ──────────────────────────
    private fun loadInside(ctx: Context): MutableMap<Int, MutableSet<Int>> {
        val out = mutableMapOf<Int, MutableSet<Int>>()
        val raw = prefs(ctx).getString(KEY_INSIDE, "") ?: ""
        if (raw.isNotEmpty()) {
            try {
                val o = JSONObject(raw)
                val keys = o.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    val rid = k.toIntOrNull() ?: continue
                    val arr = o.optJSONArray(k) ?: continue
                    val s = mutableSetOf<Int>()
                    for (i in 0 until arr.length()) s.add(arr.optInt(i))
                    out[rid] = s
                }
            } catch (e: Exception) {}
        }
        return out
    }

    private fun saveInside(ctx: Context, m: Map<Int, MutableSet<Int>>) {
        val o = JSONObject()
        for ((rid, s) in m) o.put(rid.toString(), JSONArray(s.toList()))
        prefs(ctx).edit().putString(KEY_INSIDE, o.toString()).apply()
    }

    private fun dropIfStale(ctx: Context, m: MutableMap<Int, MutableSet<Int>>) {
        val last = prefs(ctx).getLong(KEY_LAST_EVENT, 0L)
        val now = System.currentTimeMillis()
        if (last > 0 && now - last > STALE_MS) m.clear()
    }

    private fun touchEvent(ctx: Context) {
        prefs(ctx).edit().putLong(KEY_LAST_EVENT, System.currentTimeMillis()).apply()
    }

    /** ENTER 합산. **리조트 레벨 '밖→안(0→≥1)' 전이면 true**(= 진짜 도착). 원↔원 이동이면 false. */
    fun aggEnter(ctx: Context, rid: Int, idx: Int): Boolean {
        val m = loadInside(ctx)
        dropIfStale(ctx, m)
        val s = m.getOrPut(rid) { mutableSetOf() }
        val wasEmpty = s.isEmpty()
        s.add(idx)
        saveInside(ctx, m)
        touchEvent(ctx)
        return wasEmpty
    }

    /** EXIT 합산. **리조트 레벨 '안→밖(≥1→0)' 전이면 true**(= 진짜 이탈). 아직 다른 원 안이면 false. */
    fun aggExit(ctx: Context, rid: Int, idx: Int): Boolean {
        val m = loadInside(ctx)
        touchEvent(ctx)
        val s = m[rid] ?: return false
        if (s.isEmpty()) return false
        s.remove(idx)
        val nowEmpty = s.isEmpty()
        if (nowEmpty) m.remove(rid)
        saveInside(ctx, m)
        return nowEmpty
    }

    /** 콜드부팅/토글 등에서 안쪽 집합 전체 리셋(밖으로 간주). */
    fun clearInside(ctx: Context) {
        prefs(ctx).edit().remove(KEY_INSIDE).remove(KEY_LAST_EVENT).apply()
    }

    fun userId(ctx: Context): Long = prefs(ctx).getLong(KEY_UID, 0L)
    fun checkWbUrl(ctx: Context): String = prefs(ctx).getString(KEY_URL, "") ?: ""

    // ── 라이브 플래그 ──────────────────────────────────────────
    // 라이브 중이면 지오펜스 진입 알림을 억제한다(사용자 요구: 라이브 중엔 푸시 X).
    private const val KEY_LIVE = "is_live_now"
    fun setLive(ctx: Context, live: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_LIVE, live).apply()
    }
    fun isLive(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_LIVE, false)

    // ── 어드민 킬스위치(작동 허용) ──────────────────────────────
    // effective = 어드민 노출범위(available) && 유저 토글(arrivalNotify). false면 진입 알림 억제.
    // 기본 true: 미설정 상태에서 과거 등록 지오펜스가 즉시 막히지 않게(Dart가 곧 갱신).
    private const val KEY_ARRIVAL_ENABLED = "arrival_enabled"
    fun setArrivalEnabled(ctx: Context, enabled: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_ARRIVAL_ENABLED, enabled).apply()
    }
    fun isArrivalEnabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_ARRIVAL_ENABLED, true)

    // ── 도착 알림 디바운스(rid별) ──────────────────────────────
    // 재무장 직후/경계 깜빡임으로 인한 중복 알림 방지. windowMs 이내 재알림이면 false.
    private const val KEY_LAST_NOTI = "last_arrival_noti_json" // {"rid":ms}
    // 60분: initialTrigger=ENTER로 재등록마다 ENTER가 와도(리조트에서 앱 자주 열면) 중복 억제.
    // iOS requestState 디바운스(3600s)와 동일. 라이브온 가면 어차피 isLive로 억제됨.
    fun tryArrivalNotify(ctx: Context, rid: Int, windowMs: Long = 60L * 60 * 1000): Boolean {
        return try {
            val raw = prefs(ctx).getString(KEY_LAST_NOTI, "") ?: ""
            val o = if (raw.isEmpty()) JSONObject() else JSONObject(raw)
            val now = System.currentTimeMillis()
            val last = o.optLong(rid.toString(), 0L)
            if (last > 0 && now - last < windowMs) return false
            o.put(rid.toString(), now)
            prefs(ctx).edit().putString(KEY_LAST_NOTI, o.toString()).apply()
            true
        } catch (e: Exception) {
            true
        }
    }

    fun geofences(ctx: Context): JSONArray {
        val raw = prefs(ctx).getString(KEY_GEOFENCES, "") ?: ""
        return if (raw.isEmpty()) JSONArray() else try { JSONArray(raw) } catch (e: Exception) { JSONArray() }
    }

    /** id(resort_<n>)로 리조트 객체 찾기. */
    fun findById(ctx: Context, id: String): JSONObject? {
        val arr = geofences(ctx)
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            if (o.optString("id") == id) return o
        }
        return null
    }

    /**
     * 점이 리조트 경계 안인지 판정.
     * boundary(폴리곤, [[lng,lat],...])가 있으면 ray-casting, 없으면 중심+반경 원(하버사인).
     */
    fun isInside(resort: JSONObject, lat: Double, lng: Double): Boolean {
        val boundary = resort.optJSONArray("boundary")
        if (boundary != null && boundary.length() >= 3) {
            return pointInPolygon(lat, lng, boundary)
        }
        val clat = resort.optDouble("latitude", 0.0)
        val clng = resort.optDouble("longitude", 0.0)
        val radius = resort.optDouble("radius", 0.0)
        if (radius <= 0) return true
        return haversine(lat, lng, clat, clng) <= radius
    }

    private fun pointInPolygon(lat: Double, lng: Double, ring: JSONArray): Boolean {
        var inside = false
        val n = ring.length()
        var j = n - 1
        for (i in 0 until n) {
            val pi = ring.optJSONArray(i) ?: continue
            val pj = ring.optJSONArray(j) ?: continue
            val xi = pi.optDouble(0); val yi = pi.optDouble(1)
            val xj = pj.optDouble(0); val yj = pj.optDouble(1)
            val denom = if ((yj - yi) == 0.0) 1e-12 else (yj - yi)
            val intersect = ((yi > lat) != (yj > lat)) &&
                (lng < (xj - xi) * (lat - yi) / denom + xi)
            if (intersect) inside = !inside
            j = i
        }
        return inside
    }

    private fun haversine(lat1: Double, lng1: Double, lat2: Double, lng2: Double): Double {
        val earth = 6371000.0
        fun rad(d: Double) = d * Math.PI / 180.0
        val dLat = rad(lat2 - lat1)
        val dLng = rad(lng2 - lng1)
        val a = (1 - Math.cos(dLat)) / 2 +
            Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * (1 - Math.cos(dLng)) / 2
        return 2 * earth * Math.asin(Math.min(1.0, Math.sqrt(a)))
    }
}
