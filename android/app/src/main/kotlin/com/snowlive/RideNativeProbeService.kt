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
    // [HL-5 온라인] 라이브 중 per-run 커밋용 스로틀/동시성 가드.
    @Volatile private var lastJudgeMs = 0L
    private val judging = java.util.concurrent.atomic.AtomicBoolean(false)
    private val LIVE_JUDGE_MIN_GAP_MS = 2000L  // 매 fix마다 재judge하되 최소 간격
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
                        try { RideCommit.resetLiveSession(); lastJudgeMs = 0L; lastLiveMs = 0L; lastFix = null; synchronized(buf) { buf.clear() } } catch (_: Exception) {}
                    }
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

    override fun onLocationChanged(loc: Location) {
        append(String.format(Locale.US, "FIX %.6f %.6f alt=%.1f spd=%.1f acc=%.1f",
            loc.latitude, loc.longitude, loc.altitude, loc.speed, loc.accuracy))
        // [HL-4d] 구조화 버퍼에도 적재(코어 judge 입력). t=디바이스 epoch ms.
        try {
            buf.add(JSONObject().apply {
                put("lat", loc.latitude)
                put("lng", loc.longitude)
                put("t", loc.time.toDouble())
                if (loc.hasAltitude()) put("alt", loc.altitude)
            })
        } catch (_: Exception) {}
        lastFix = loc
        // [HL-5 온라인] 매 fix마다(스로틀) 누적버퍼를 judge → 새로 끝난 활주 즉시 커밋(Dart 라이브와 동일 거동).
        maybeLiveJudge()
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
        val pts = snapshotBuf()
        Thread {
            try {
                val live = RideCommit.liveState(ctx, pts)
                val riding = live?.optBoolean("is_riding", false) ?: false
                val sid = if (live != null && !live.isNull("slope_id")) live.optInt("slope_id", -1) else -1
                RideCommit.sendLivePosition(ctx, fix.latitude, fix.longitude,
                    if (fix.hasAltitude()) fix.altitude else null,
                    fix.speed.toDouble(), riding, if (sid >= 0) sid else null)
            } catch (_: Throwable) {} finally { postingLive.set(false) }
        }.start()
    }

    private fun snapshotBuf(): JSONArray {
        val pts = JSONArray()
        synchronized(buf) { for (o in buf) pts.put(o) }
        return pts
    }

    /** [HL-5 온라인] 라이브 중 per-run 커밋 — 버퍼를 '비우지 않고' 스냅샷해 judge.
     *  sent-set이 이미 쏜 활주를 걸러 새 활주만 커밋. 최소 2초 간격·동시실행 1개. */
    private fun maybeLiveJudge() {
        val now = System.currentTimeMillis()
        if (now - lastJudgeMs < LIVE_JUDGE_MIN_GAP_MS) return
        if (!judging.compareAndSet(false, true)) return
        lastJudgeMs = now
        val pts = snapshotBuf()
        if (pts.length() < 2) { judging.set(false); return }
        val ctx = applicationContext
        Thread {
            try {
                val msg = RideCommit.judgeAndCommit(ctx, pts)
                if (!msg.startsWith("judge: ") && !msg.startsWith("judge SKIP")) appendLine(ctx, "LIVE(AOS) $msg")
            } catch (e: Throwable) { appendLine(ctx, "LIVE(AOS) EXC ${e.message}") }
            finally { judging.set(false) }
        }.start()
    }

    /** 라이브오프(세션 종료) — 누적버퍼 전체를 마지막으로 judge(미전송 활주 정산) 후 버퍼 비움. */
    private fun flushBufferAndCommit() {
        val pts = snapshotBuf()
        synchronized(buf) { buf.clear() }
        if (pts.length() < 2) return
        val ctx = applicationContext
        Thread {
            val msg = try { RideCommit.judgeAndCommit(ctx, pts) }
                      catch (e: Throwable) { "judgeAndCommit EXC: ${e.javaClass.simpleName}: ${e.message}" }
            appendLine(ctx, "COMMIT(AOS,final) $msg")
        }.start()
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
            val ch = NotificationChannel(CHANNEL_ID, "네이티브 기록 프로브", NotificationManager.IMPORTANCE_LOW).apply {
                description = "백그라운드 위치 생존 검증(개발용)"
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
        // [HL-5 눈송이] 네이티브 단독기록 때 수집 눈송이 수를 알림에 표시(0개면 기본 문구).
        val text = if (snowWhite > 0) {
            val g = if (snowGold > 0) " (황금 $snowGold)" else ""
            "눈송이 ${snowWhite}개 수집$g"
        } else "백그라운드 위치 생존 테스트 중"
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle("네이티브 기록 프로브 (검증용)")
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
        super.onDestroy()
    }
}
