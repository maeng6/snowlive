package com.snowlive

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.content.pm.ServiceInfo
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * [HL-4a 생존 프로토타입] 안드로이드 네이티브 백그라운드 위치 '생존' 검증 전용 포그라운드 서비스.
 *
 * 목적: 라이딩 기록을 네이티브로 옮기기 전, 안드로이드에서 **FG 서비스 + LocationManager 연속 위치가
 * 백그라운드/화면꺼짐/배터리제한/프로세스 종료→재시작(START_STICKY)에서도 끊김 없이 들어오는지**를
 * filesDir/ride_native_probe.log 에 쌓아 증명한다. 세션 판정·커밋 없음(순수 생존 로깅).
 *
 * 기존 LiveActivityService(라이브온 FG)와 별개의 서비스/알림이라 자동 라이브온·라이딩에 무영향.
 * 추가 의존성 없음(LocationManager는 안드로이드 표준). 권한은 Flutter(geolocator)가 이미 확보.
 */
class RideNativeProbeService : Service(), LocationListener {

    companion object {
        const val CHANNEL_ID = "ride_native_probe_channel"
        const val NOTIFICATION_ID = 9971
        const val ACTION_START = "PROBE_START"
        const val ACTION_STOP = "PROBE_STOP"
        private const val LOG_FILE = "ride_native_probe.log"

        private var isRunning = false
        fun isServiceRunning(): Boolean = isRunning

        fun logFile(ctx: Context): File = File(ctx.filesDir, LOG_FILE)
        fun readLog(ctx: Context): String = try { logFile(ctx).readText() } catch (e: Exception) { "" }
        fun clearLog(ctx: Context) { try { logFile(ctx).delete() } catch (_: Exception) {} }
        // 외부(셀프테스트 등)에서 프로브 로그에 한 줄 남긴다 → '어드민 전송'에 함께 실려감.
        fun appendLine(ctx: Context, line: String) {
            try {
                val ts = java.text.SimpleDateFormat("MM-dd HH:mm:ss", java.util.Locale.KOREA)
                    .format(java.util.Date())
                logFile(ctx).appendText("$ts $line\n")
            } catch (_: Exception) {}
        }
    }

    private var lm: LocationManager? = null
    private val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)

    // [HL-4d] 세션 구조화 버퍼 — 라이브오프 때 코어 judge로 넘길 {lat,lng,t(ms),alt} 점들.
    // 생존 로그(FIX 텍스트)와 별개. 라이브오프 flush에서 비운다.
    private val buf = java.util.Collections.synchronizedList(ArrayList<JSONObject>())
    // [HL-5] 코어(QuickJS) 영속 Machine은 상태가 있고 스레드 바인딩 → 모든 코어 호출을 '단일 스레드'로
    //   직렬화한다(liveStart→liveFeed*→liveFinish 순서·동시성 보장). 라이브위치/눈송이 등 다른 코어
    //   접근도 이 실행자를 거친다(동시 접근=컨텍스트 손상).
    private val coreExec = java.util.concurrent.Executors.newSingleThreadExecutor()
    // [HL-5 입력게이트] 코어에 '채택'된 직전 점(거리·시간 점프 필터용). Dart _validatePosition 패리티.
    private var lastAcceptLat: Double? = null
    private var lastAcceptLng: Double? = null
    private var lastAcceptMs = 0L
    // [HL-5 라이브위치] 현재위치(error-log-bulk) 주기 전송 스로틀/가드 + 최근 raw fix.
    @Volatile private var lastLiveMs = 0L
    private val LIVE_POST_MIN_GAP_MS = 15000L
    private val postingLive = java.util.concurrent.atomic.AtomicBoolean(false)
    @Volatile private var lastFix: Location? = null
    // [HL-5 눈송이] 매 fix 수집(중복실행 가드). 반경/쿨다운이 네트워크 스팸을 막음.
    private val collectingSnow = java.util.concurrent.atomic.AtomicBoolean(false)

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopUpdates()
                isRunning = false
                append("STOP")
                // [HL-4d] 라이브오프 = 세션 종료 → 버퍼를 코어 judge로 판별해 commit-ride 발사(워커 스레드).
                //   공유상태 native_recorder=false면 RideCommit이 조용히 패스(Dart가 여전히 유일 기록자).
                flushBufferAndCommit()
                try { ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE) } catch (_: Exception) {}
                stopSelf()
            }
            else -> {
                // START (또는 START_STICKY로 OS가 null intent 재시작 → 종료 후 자동재개)
                // ⚠️ startForeground가 OEM/안드로이드14 FGS 규칙으로 던질 수 있어 반드시 try/catch.
                //    실패하면 앱을 죽이지 말고(=유실 원인), 사유를 로그에 남기고 조용히 종료한다.
                try {
                    isRunning = true
                    // [HL-5 온라인] 새 라이브 세션 시작 → 지난 세션 'sent-set' 초기화(STICKY 재개는 보존 위해 ACTION_START만).
                    if (intent?.action == ACTION_START) {
                        try { RideCommit.resetLiveSession(); lastLiveMs = 0L; lastFix = null; lastAcceptLat = null; lastAcceptLng = null; lastAcceptMs = 0L; synchronized(buf) { buf.clear() } } catch (_: Exception) {}
                    }
                    // [HL-5] 세션 시작 → 코어 영속 Machine 리셋(단일 실행자). native_recorder off면 내부 패스.
                    val appCtx = applicationContext
                    coreExec.execute { try { appendLine(appCtx, "LIVE(AOS) ${RideCommit.liveStart(appCtx)}") } catch (_: Throwable) {} }
                    ServiceCompat.startForeground(
                        this,
                        NOTIFICATION_ID,
                        buildNotification(),
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION else 0
                    )
                    append(if (intent?.action == ACTION_START) "START pid=${android.os.Process.myPid()}"
                           else "RESUME(sticky) pid=${android.os.Process.myPid()}")
                    startUpdates()
                } catch (e: Exception) {
                    isRunning = false
                    append("ERR foreground ${e.javaClass.simpleName}: ${e.message}")
                    try { stopSelf() } catch (_: Exception) {}
                }
            }
        }
        return START_STICKY
    }

    private fun startUpdates() {
        try {
            lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            // [HL-5 궤적 패리티] minDistance 0f→2f: Dart 라이브(2m distanceFilter)와 동일 입력 밀도.
            //   0f면 정지 중 지터까지 전부 쌓여 거리 뻥튀기·삐죽삐죽 궤적. 코어 2m thinning과 이중 방어.
            try { lm?.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 2f, this) } catch (e: Exception) { append("ERR gps ${e.message}") }
            try { lm?.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 1000L, 2f, this) } catch (_: Exception) {}
        } catch (e: Exception) { append("ERR start ${e.message}") }
    }

    private fun stopUpdates() { try { lm?.removeUpdates(this) } catch (_: Exception) {} }

    /** 🚨 [HL-5 입력게이트] Dart `_validatePosition`(+stale 캐시가드·mock) 동일 기준. 거부사유 문자열 / 통과 null.
     *   ① 정확도>50m  ② mock  ③ stale>10s  ④ 보고속도>120km/h  ⑤ 직전 채택점 대비 거리·시간속도>120km/h */
    private fun gateReject(loc: Location): String? {
        if (loc.hasAccuracy() && loc.accuracy > 50f) return "low_acc ${loc.accuracy.toInt()}m"
        try { if (loc.isFromMockProvider) return "mock" } catch (_: Throwable) {}
        val ageMs = System.currentTimeMillis() - loc.time
        if (ageMs > 10000) return "stale ${ageMs / 1000}s"
        if (loc.hasSpeed() && loc.speed * 3.6f > 120f) return "spd ${(loc.speed * 3.6f).toInt()}"
        val plat = lastAcceptLat; val plng = lastAcceptLng
        if (plat != null && plng != null && lastAcceptMs > 0) {
            val dt = (loc.time - lastAcceptMs) / 1000.0
            if (dt > 0.5 && dt < 30) {
                val out = FloatArray(1)
                Location.distanceBetween(plat, plng, loc.latitude, loc.longitude, out)
                if ((out[0] / dt) * 3.6 > 120) return "jump ${((out[0] / dt) * 3.6).toInt()}"
            }
        }
        return null
    }

    override fun onLocationChanged(loc: Location) {
        append(String.format(Locale.US, "FIX %.6f %.6f alt=%.1f spd=%.1f acc=%.1f",
            loc.latitude, loc.longitude, loc.altitude, loc.speed, loc.accuracy))
        // 🚨 [HL-5 입력게이트] Dart _validatePosition과 '동일 기준'으로 거른 뒤에만 코어에 투입.
        //   코어로 가는 점엔 accuracy가 없어 코어가 정확도 필터를 못 함 → 반드시 여기서 거른다.
        //   (거부한 점은 FIX 브레드크럼엔 남기되 버퍼/머신엔 넣지 않아 궤적 오염 차단 = Dart와 동일)
        val reject = gateReject(loc)
        if (reject != null) { append("SKIP $reject"); lastFix = loc; return }
        lastAcceptLat = loc.latitude; lastAcceptLng = loc.longitude; lastAcceptMs = loc.time
        // [HL-4d] 구조화 버퍼에도 적재(코어 judge 입력). t=디바이스 epoch ms.
        val pt = JSONObject().apply {
            put("lat", loc.latitude)
            put("lng", loc.longitude)
            put("t", loc.time.toDouble())
            if (loc.hasAltitude()) put("alt", loc.altitude)
        }
        try { buf.add(pt) } catch (_: Exception) {}
        lastFix = loc
        // [HL-5] Dart와 동일: 영속 Machine에 '점 1개' 투입 → 자연 종료된 활주만 즉시 커밋(단일 실행자 직렬).
        val appCtx = applicationContext
        coreExec.execute {
            try {
                val msg = RideCommit.liveFeed(appCtx, pt)
                if (!msg.startsWith("live: 0") && !msg.startsWith("live SKIP")) appendLine(appCtx, "LIVE(AOS) $msg")
                // [HL-6] 커밋이 일어났으면(서버 응답으로 오늘수 갱신됨) FG 알림을 서버값으로 갱신.
                if (msg.contains("sent=")) {
                    try {
                        getSystemService(NotificationManager::class.java)
                            ?.notify(NOTIFICATION_ID, buildNotification(RideCommit.snowballWhiteCount(), RideCommit.snowballGoldCount()))
                    } catch (_: Throwable) {}
                }
            } catch (e: Throwable) { appendLine(appCtx, "LIVE(AOS) feed EXC ${e.message}") }
        }
        // [HL-5 라이브위치] 현재위치(is_riding/slope_id)를 주기 전송(단독기록 전환 시에만).
        maybeLiveSend()
        // [HL-5 눈송이] 반경 안 눈송이 수집(단독기록 전환 시에만, 쿨다운은 네이티브·최종판정은 서버).
        maybeCollectSnow(loc.latitude, loc.longitude)
    }

    /** [HL-5 눈송이] 현재 좌표로 반경 수집 시도(워커 스레드, 중복실행 1개). */
    private fun maybeCollectSnow(lat: Double, lng: Double) {
        val ctx = applicationContext
        if (!RideCommit.liveEnabled(ctx)) return
        if (!collectingSnow.compareAndSet(false, true)) return
        Thread {
            try {
                val before = RideCommit.snowballWhiteCount()
                RideCommit.collectSnowballs(ctx, lat, lng)
                val after = RideCommit.snowballWhiteCount()
                if (after != before && after > 0) {
                    // 네이티브 단독기록 때 Dart가 못 갱신하므로 FG 알림에 눈송이 수를 직접 반영.
                    try {
                        getSystemService(NotificationManager::class.java)
                            ?.notify(NOTIFICATION_ID, buildNotification(after, RideCommit.snowballGoldCount()))
                    } catch (_: Throwable) {}
                }
            } catch (_: Throwable) {} finally { collectingSnow.set(false) }
        }.start()
    }

    /** [HL-5 라이브위치] 최근 raw fix + 코어 판정 상태를 error-log-bulk 로 주기 전송. */
    private fun maybeLiveSend() {
        val ctx = applicationContext
        if (!RideCommit.liveEnabled(ctx)) return
        val now = System.currentTimeMillis()
        if (now - lastLiveMs < LIVE_POST_MIN_GAP_MS) return
        if (!postingLive.compareAndSet(false, true)) return
        lastLiveMs = now
        val fix = lastFix
        if (fix == null) { postingLive.set(false); return }
        // [HL-5] 라이브 상태는 영속 Machine이 매 fix(liveFeed)마다 갱신한 값을 쓴다(별도 재judge로
        //   코어 동시접근하지 않도록 — 코어는 coreExec 단일 스레드 전용).
        Thread {
            try {
                val live = RideCommit.lastLiveState()
                val riding = live?.optBoolean("is_riding", false) ?: false
                val sid = if (live != null && !live.isNull("slope_id")) live.optInt("slope_id", -1) else -1
                RideCommit.sendLivePosition(ctx, fix.latitude, fix.longitude,
                    if (fix.hasAltitude()) fix.altitude else null,
                    fix.speed.toDouble(), riding, if (sid >= 0) sid else null)
            } catch (_: Throwable) {} finally { postingLive.set(false) }
        }.start()
    }

    /** 라이브오프(세션 종료) — 코어 flush로 마지막 run 닫고 커밋(단일 실행자). */
    private fun flushBufferAndCommit() {
        synchronized(buf) { buf.clear() }
        val ctx = applicationContext
        val tMs = (lastFix?.time ?: System.currentTimeMillis()).toDouble()
        coreExec.execute {
            val msg = try { RideCommit.liveFinish(ctx, tMs) }
                      catch (e: Throwable) { "liveFinish EXC: ${e.javaClass.simpleName}: ${e.message}" }
            appendLine(ctx, "COMMIT(AOS,final) $msg")
        }
    }

    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}
    @Deprecated("deprecated in API 29")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    private fun append(line: String) {
        try { logFile(this).appendText("${fmt.format(Date())} $line\n") } catch (_: Exception) {}
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL_ID, "라이브 기록", NotificationManager.IMPORTANCE_LOW).apply {
                description = "라이딩 중 백그라운드 위치 기록"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(ch)
        }
    }

    private fun buildNotification(snowWhite: Int = -1, snowGold: Int = -1): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        val pi = PendingIntent.getActivity(
            this, 0, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // [HL-6 서버진실] 네이티브 단독기록 때 Dart가 못 도는 헤드리스에서도 FG 알림(=안드로이드 LA)이
        //   서버 DB 확정 '오늘 라이딩 수'와 최근 슬로프를 그대로 보여준다 → 서버 = 알림 = 네이티브 통일.
        val today = RideCommit.serverToday()
        val slope = RideCommit.serverSlope()
        val rideStr = if (today >= 0) "오늘 ${today}런" + (if (slope.isNotEmpty()) " · $slope" else "") else null
        val snowStr = if (snowWhite > 0) {
            val g = if (snowGold > 0) " (황금 $snowGold)" else ""
            "눈송이 ${snowWhite}개$g"
        } else null
        val text = when {
            rideStr != null && snowStr != null -> "$rideStr · $snowStr"
            rideStr != null -> rideStr
            snowStr != null -> snowStr
            else -> "라이딩을 기록하고 있어요"
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle("스노우라이브 라이브")
            .setContentText(text)
            .setOngoing(true)
            .setContentIntent(pi)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    override fun onDestroy() {
        isRunning = false
        stopUpdates()
        try { coreExec.shutdown() } catch (_: Throwable) {}
        super.onDestroy()
    }
}
