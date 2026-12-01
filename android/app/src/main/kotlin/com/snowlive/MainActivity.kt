package com.snowlive

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "detect_battery_saver"
    private val LIVE_ACTIVITY_CHANNEL = "live_activity"
    private val GEOFENCE_CHANNEL = "snowlive/geofence"

    // 자동 라이브온 '도착 알림' 탭 → Dart로 전달하기 위한 채널/대기 rid.
    private var geofenceChannel: MethodChannel? = null
    private var pendingArrivalRid: Int = -1

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // MethodChannel 설정 - Battery Saver
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isBatterySaverOn" -> {
                        val powerManager = getSystemService(POWER_SERVICE) as PowerManager
                        val isBatterySaverOn = powerManager.isPowerSaveMode
                        result.success(isBatterySaverOn)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        // 배터리 최적화 제외 상태 확인
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
                            val isIgnoring = powerManager.isIgnoringBatteryOptimizations(packageName)
                            result.success(isIgnoring)
                        } else {
                            result.success(true) // API 23 미만은 제한 없음
                        }
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        // 배터리 최적화 제외 요청 (사용자에게 다이얼로그 표시)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                                intent.data = Uri.parse("package:$packageName")
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "openBatteryOptimizationSettings" -> {
                        // 배터리 최적화 설정 화면으로 이동 (직접 요청이 거부된 경우)
                        try {
                            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "openDeveloperOptions" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            // 일부 기기에서 개발자 옵션 직접 이동이 안 될 경우 설정 메인으로
                            try {
                                val intent = Intent(Settings.ACTION_SETTINGS)
                                startActivity(intent)
                                result.success(true)
                            } catch (e2: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // MethodChannel 설정 - Live Activity (라이브온 알림 표시)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIVE_ACTIVITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        try {
                            val liveOnStartAtMs = call.argument<Long>("liveOnStartAtMs") ?: System.currentTimeMillis()
                            val todayRideCount = call.argument<Int>("todayRideCount") ?: 0
                            val sessionRideCount = call.argument<Int>("sessionRideCount") ?: 0
                            val lastSlopeName = call.argument<String>("lastSlopeName") ?: "-"
                            val liveFriendCount = call.argument<Int>("liveFriendCount") ?: 0
                            val snowballCount = call.argument<Int>("snowballCount") ?: -1
                            val goldSnowballCount = call.argument<Int>("goldSnowballCount") ?: -1
                            val lastRideAtMs = call.argument<Long>("lastRideAtMs")
                            val resortName = call.argument<String>("resortName") ?: "-"

                            val intent = Intent(this, LiveActivityService::class.java).apply {
                                action = LiveActivityService.ACTION_START
                                putExtra("liveOnStartAtMs", liveOnStartAtMs)
                                putExtra("todayRideCount", todayRideCount)
                                putExtra("sessionRideCount", sessionRideCount)
                                putExtra("lastSlopeName", lastSlopeName)
                                putExtra("liveFriendCount", liveFriendCount)
                                putExtra("snowballCount", snowballCount)
                                putExtra("goldSnowballCount", goldSnowballCount)
                                putExtra("resortName", resortName)
                                lastRideAtMs?.let { putExtra("lastRideAtMs", it) }
                            }

                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }

                            // Android에서는 고정 ID 반환 (iOS처럼 activity ID 사용)
                            result.success("android_live_activity")
                        } catch (e: Exception) {
                            result.error("START_ERROR", e.message, null)
                        }
                    }
                    "update" -> {
                        try {
                            val todayRideCount = call.argument<Int>("todayRideCount")
                            val sessionRideCount = call.argument<Int>("sessionRideCount")
                            val lastSlopeName = call.argument<String>("lastSlopeName")
                            val liveFriendCount = call.argument<Int>("liveFriendCount")
                            val snowballCount = call.argument<Int>("snowballCount")
                            val goldSnowballCount = call.argument<Int>("goldSnowballCount")
                            val lastRideAtMs = call.argument<Long>("lastRideAtMs")

                            val intent = Intent(this, LiveActivityService::class.java).apply {
                                action = LiveActivityService.ACTION_UPDATE
                                todayRideCount?.let { putExtra("todayRideCount", it) }
                                sessionRideCount?.let { putExtra("sessionRideCount", it) }
                                lastSlopeName?.let { putExtra("lastSlopeName", it) }
                                liveFriendCount?.let { putExtra("liveFriendCount", it) }
                                snowballCount?.let { putExtra("snowballCount", it) }
                                goldSnowballCount?.let { putExtra("goldSnowballCount", it) }
                                lastRideAtMs?.let { putExtra("lastRideAtMs", it) }
                            }

                            startService(intent)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("UPDATE_ERROR", e.message, null)
                        }
                    }
                    "end" -> {
                        try {
                            val intent = Intent(this, LiveActivityService::class.java).apply {
                                action = LiveActivityService.ACTION_STOP
                            }
                            startService(intent)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("END_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // MethodChannel 설정 - Geofence (자동 라이브온: 네이티브 GeofencingClient 등록/해제)
        val geofenceCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GEOFENCE_CHANNEL)
        geofenceChannel = geofenceCh
        geofenceCh
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "register" -> {
                        try {
                            val gfs = call.argument<List<Map<String, Any?>>>("geofences") ?: emptyList()
                            val uid = (call.argument<Number>("user_id"))?.toLong() ?: 0L
                            val url = call.argument<String>("check_wb_url") ?: ""
                            val arr = org.json.JSONArray()
                            for (g in gfs) arr.put(org.json.JSONObject(g))
                            GeofenceStore.save(applicationContext, arr.toString(), uid, url)
                            GeofenceManager.register(applicationContext, arr)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("GEOFENCE_REGISTER_ERROR", e.message, null)
                        }
                    }
                    "remove" -> {
                        try {
                            GeofenceManager.remove(applicationContext)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("GEOFENCE_REMOVE_ERROR", e.message, null)
                        }
                    }
                    "setLive" -> {
                        // 라이브 중이면 네이티브가 진입 알림을 억제하도록 플래그 저장.
                        try {
                            val live = call.argument<Boolean>("live") ?: false
                            GeofenceStore.setLive(applicationContext, live)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("GEOFENCE_SETLIVE_ERROR", e.message, null)
                        }
                    }
                    "setArrivalEnabled" -> {
                        // 어드민 킬스위치: effective(노출범위×유저토글). false면 진입 알림 억제.
                        try {
                            val en = call.argument<Boolean>("enabled") ?: true
                            GeofenceStore.setArrivalEnabled(applicationContext, en)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("GEOFENCE_SETARRIVAL_ERROR", e.message, null)
                        }
                    }
                    "consumePendingArrival" -> {
                        // 콜드스타트 경로: Dart(AutoLiveOnService)가 준비된 뒤 대기 중인 rid를 당겨간다.
                        val rid = pendingArrivalRid
                        pendingArrivalRid = -1
                        result.success(rid)
                    }
                    else -> result.notImplemented()
                }
            }

        // 콜드스타트(알림 탭으로 앱이 열린 경우): rid만 보관해 두고, Dart가 consumePendingArrival로 당겨간다.
        // (여기서 바로 invoke하면 Dart 핸들러가 아직 안 붙어 유실될 수 있어 push하지 않는다.)
        intent?.getIntExtra("auto_liveon_rid", -1)?.let { if (it > 0) pendingArrivalRid = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val rid = intent.getIntExtra("auto_liveon_rid", -1)
        if (rid > 0) {
            pendingArrivalRid = rid
            flushArrival()
        }
    }

    private fun flushArrival() {
        val rid = pendingArrivalRid
        val ch = geofenceChannel
        if (rid > 0 && ch != null) {
            ch.invokeMethod("arrivalTap", mapOf("rid" to rid))
            pendingArrivalRid = -1
        }
    }
}
