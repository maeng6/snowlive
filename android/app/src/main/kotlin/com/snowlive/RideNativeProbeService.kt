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
    }

    private var lm: LocationManager? = null
    private val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)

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
                try { ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE) } catch (_: Exception) {}
                stopSelf()
            }
            else -> {
                // START (또는 START_STICKY로 OS가 null intent 재시작 → 종료 후 자동재개)
                // ⚠️ startForeground가 OEM/안드로이드14 FGS 규칙으로 던질 수 있어 반드시 try/catch.
                //    실패하면 앱을 죽이지 말고(=유실 원인), 사유를 로그에 남기고 조용히 종료한다.
                try {
                    isRunning = true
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
            try { lm?.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, this) } catch (e: Exception) { append("ERR gps ${e.message}") }
            try { lm?.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 1000L, 0f, this) } catch (_: Exception) {}
        } catch (e: Exception) { append("ERR start ${e.message}") }
    }

    private fun stopUpdates() { try { lm?.removeUpdates(this) } catch (_: Exception) {} }

    override fun onLocationChanged(loc: Location) {
        append(String.format(Locale.US, "FIX %.6f %.6f alt=%.1f spd=%.1f acc=%.1f",
            loc.latitude, loc.longitude, loc.altitude, loc.speed, loc.accuracy))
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

    private fun buildNotification(): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        val pi = PendingIntent.getActivity(
            this, 0, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle("네이티브 기록 프로브 (검증용)")
            .setContentText("백그라운드 위치 생존 테스트 중")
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
