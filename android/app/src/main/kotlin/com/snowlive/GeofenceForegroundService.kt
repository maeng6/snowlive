package com.snowlive

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

/**
 * 지오펜스 ENTER → 자동 라이딩 기록 포그라운드 서비스(Android, 완전종료 포함).
 *
 * 동작(B안, 표준 백그라운드 실행 패턴):
 * 1) 캐시된 리조트 경계 폴리곤으로 "진짜 안인지" 판정(point-in-polygon). 밖이면 그냥 내려간다.
 * 2) 안이면 **백그라운드 FlutterEngine**을 부트하고 Dart 엔트리포인트 "autoRideHeadlessMain"을 실행.
 *    그 isolate가 check-wb → 폴리곤 세션 기록 → commit-ride 까지 직접 수행한다.
 * 3) Dart는 [BG_CHANNEL]로 알림 갱신(updateNotification)·서비스 종료(stopService)를 요청한다.
 *
 * 상시 알림 + foregroundServiceType=location 은 OS 필수 요건(연속 백그라운드 위치).
 * 지오펜스 트리거는 Android 12+ 백그라운드 FGS 시작 예외에 해당한다.
 */
class GeofenceForegroundService : Service() {

    companion object {
        private const val CH_ONGOING = "auto_ride_recording"
        private const val FG_ID = 90231
        private const val BG_CHANNEL = "snowlive/auto_ride_bg"
        private const val ENTRYPOINT = "autoRideHeadlessMain"
        // Dart 기록기가 이 시간 안에 '기록 시작'(confirmRecording)이나 '종료'(stopService)를
        // 보고하지 않으면 bg 엔진이 침묵(크래시/플러그인 미등록)한 것으로 보고 서비스를 강제 종료한다.
        // GPS 1회 획득(최대 20s) + check-wb 네트워크 여유 포함.
        private const val WATCHDOG_MS = 90_000L
    }

    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null

    // ── bg Dart 응답 워치독(알림 불멸 방지) ──
    private val watchdog = Handler(Looper.getMainLooper())
    private var watchdogRunnable: Runnable? = null
    private var recordingConfirmed = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // FGS는 시작 즉시 startForeground 필수(그러지 않으면 ANR/강제종료).
        startForeground(FG_ID, buildNotification("라이딩 자동 기록 중", "스키장 진입 확인 중…"))

        // 이미 기록 엔진이 떠 있으면 중복 부트 금지.
        if (engine != null) {
            FieldNativeLog.w(applicationContext, "service", "onStartCommand — 이미 엔진 구동 중(중복 무시)")
            return START_REDELIVER_INTENT
        }

        val ids = intent?.getStringArrayListExtra("ids") ?: arrayListOf()
        val hasLoc = intent?.getBooleanExtra("hasLoc", false) ?: false
        val lat = intent?.getDoubleExtra("lat", 0.0) ?: 0.0
        val lng = intent?.getDoubleExtra("lng", 0.0) ?: 0.0
        FieldNativeLog.w(applicationContext, "service",
            "onStartCommand ids=$ids hasLoc=$hasLoc lat=$lat lng=$lng")

        // 원 ENTER = 입구 도착. 억제 안 된 '알려진' 리조트가 하나라도 있으면 기록 엔진을 부트한다.
        // (폴리곤 선판정 안 함 — 원이 입구에 걸쳐 있어 ENTER 위치가 폴리곤 밖 슬리버일 수 있음.
        //  실제 폴리곤 판정/기록은 헤드리스가 '신선한 현재위치'로 check-wb 해서 처리.)
        if (!hasActiveResort(ids)) {
            FieldNativeLog.w(applicationContext, "service", "억제/미등록 리조트만 ENTER → 기록 안 하고 종료")
            stopSelfSafe()
            return START_NOT_STICKY
        }

        FieldNativeLog.w(applicationContext, "service", "원 ENTER 신뢰 → FlutterEngine 부트 시도")
        startFlutterRecorder()
        // 프로세스가 중간에 죽으면 원래 ENTER 인텐트를 재전달해 기록을 재개한다.
        return START_REDELIVER_INTENT
    }

    /** 억제 안 된 '알려진' 리조트 ENTER가 하나라도 있으면 true(원 ENTER 신뢰, 폴리곤 선판정 안 함). */
    private fun hasActiveResort(ids: List<String>): Boolean {
        val ctx = applicationContext
        for (id in ids) {
            // 수동-오프 억제 중인 리조트는 건너뛴다(억제는 원 EXIT=스키장 이탈로 풀린다).
            val rid = GeofenceStore.resortIdFromGeofenceId(id)
            if (rid != null && GeofenceStore.isSuppressed(ctx, rid)) continue
            if (GeofenceStore.findById(ctx, id) != null) return true
        }
        return false
    }

    /** 백그라운드 FlutterEngine을 부트하고 Dart 기록 엔트리포인트를 실행 + 채널 연결. */
    private fun startFlutterRecorder() {
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)

            // 자동 플러그인 등록을 끄고(false) 아래에서 명시 등록한다.
            // 네이티브 부트 엔진에서는 생성자 리플렉션 자동등록이 R8/AOT로 조용히 실패하거나,
            // Dart쪽 DartPluginRegistrant.ensureInitialized()가 예외를 던져 헤드리스 엔트리포인트가
            // start() 첫 줄 전에 죽는 사례가 있다(필드로그: 엔진부트 OK인데 [bg] 로그 0). 명시 등록으로 확정.
            val eng = FlutterEngine(applicationContext, null, false)

            // ⚠️ 채널 핸들러는 반드시 executeDartEntrypoint "전에" 등록한다.
            //    헤드리스 Dart가 시작 직후(owner=='ui' 중복가드 등) stopService/updateNotification을
            //    부를 수 있는데, 엔트리포인트 실행 뒤에 핸들러를 달면 그 초기 호출이 유실되어
            //    FG서비스가 안 내려가고 "스키장 진입 확인 중…" 알림이 영구 잔류한다.
            val ch = MethodChannel(eng.dartExecutor.binaryMessenger, BG_CHANNEL)
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateNotification" -> {
                        val title = call.argument<String>("title") ?: "라이딩 자동 기록 중"
                        val text = call.argument<String>("text") ?: ""
                        updateNotification(title, text)
                        result.success(true)
                    }
                    "stopService" -> {
                        result.success(true)
                        FieldNativeLog.w(applicationContext, "service", "Dart 요청으로 FG서비스 종료")
                        stopSelfSafe()
                    }
                    // Dart 기록기가 실제 기록을 시작했음을 보고 → 워치독 취소(정상 세션은 계속 유지).
                    "confirmRecording" -> {
                        recordingConfirmed = true
                        cancelWatchdog()
                        FieldNativeLog.w(applicationContext, "service", "Dart 기록 시작 확인 → 워치독 해제")
                        result.success(true)
                    }
                    // bg isolate가 path_provider 없이도 네이티브 로그를 남길 수 있는 창구
                    // (bg Dart가 침묵하는지 vs 실제로 도는지 필드로그로 확정하기 위함).
                    "nativeLog" -> {
                        val tag = call.argument<String>("tag") ?: "bg"
                        val msg = call.argument<String>("msg") ?: ""
                        FieldNativeLog.w(applicationContext, tag, msg)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
            engine = eng
            channel = ch

            // 플러그인을 이 엔진에 명시 등록(geolocator/shared_preferences/http 등 헤드리스에서 사용).
            try {
                GeneratedPluginRegistrant.registerWith(eng)
                FieldNativeLog.w(applicationContext, "engine", "GeneratedPluginRegistrant 등록 완료")
            } catch (e: Exception) {
                FieldNativeLog.w(applicationContext, "engine", "플러그인 등록 경고: ${e.message}")
            }

            val entrypoint = DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT)
            eng.dartExecutor.executeDartEntrypoint(entrypoint)
            FieldNativeLog.w(applicationContext, "engine", "FlutterEngine 부트 성공 → autoRideHeadlessMain 실행")
            armWatchdog()
        } catch (e: Exception) {
            FieldNativeLog.w(applicationContext, "engine", "FlutterEngine 부트 실패: ${e.message}")
            stopSelfSafe()
        }
    }

    /** bg Dart가 WATCHDOG_MS 안에 아무 보고도 안 하면(침묵) 서비스를 강제 종료해 알림 불멸을 막는다. */
    private fun armWatchdog() {
        cancelWatchdog()
        val r = Runnable {
            if (!recordingConfirmed) {
                FieldNativeLog.w(applicationContext, "service",
                    "bg Dart 무응답(${WATCHDOG_MS / 1000}s) → FG서비스 강제 종료(알림 불멸 방지)")
                stopSelfSafe()
            }
        }
        watchdogRunnable = r
        watchdog.postDelayed(r, WATCHDOG_MS)
    }

    private fun cancelWatchdog() {
        watchdogRunnable?.let { watchdog.removeCallbacks(it) }
        watchdogRunnable = null
    }

    private fun buildNotification(title: String, text: String): Notification {
        ensureChannel()
        val launch = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        var piFlags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            piFlags = piFlags or PendingIntent.FLAG_IMMUTABLE
        }
        val pi = if (launch != null)
            PendingIntent.getActivity(this, 1, launch, piFlags) else null
        val b = NotificationCompat.Builder(this, CH_ONGOING)
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
        if (pi != null) b.setContentIntent(pi)
        return b.build()
    }

    private fun updateNotification(title: String, text: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(FG_ID, buildNotification(title, text))
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CH_ONGOING) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        CH_ONGOING, "자동 라이딩 기록",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply { description = "스키장에서 자동으로 라이딩을 기록할 때 표시됩니다." }
                )
            }
        }
    }

    private fun stopSelfSafe() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (e: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        cancelWatchdog()
        try { channel?.setMethodCallHandler(null) } catch (e: Exception) {}
        try { engine?.destroy() } catch (e: Exception) {}
        engine = null
        channel = null
        super.onDestroy()
    }
}
