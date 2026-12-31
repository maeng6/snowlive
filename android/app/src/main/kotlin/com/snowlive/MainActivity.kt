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
    private val RIDE_NATIVE_CHANNEL = "snowlive/ride_native"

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
                    "getManufacturer" -> {
                        // 삼성(One UI) 등 제조사별 백그라운드 kill 대응 안내 분기용.
                        result.success(Build.MANUFACTURER ?: "")
                    }
                    "getExitReasons" -> {
                        // 🪦 OS가 '직전 프로세스를 왜 종료했는지' — 저메모리/시그널/OEM강제종료/ANR 등.
                        // Android 11(API 30)+에서만 제공. 백그라운드 kill 원인 진단용.
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            try {
                                val am = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                                val reasons = am.getHistoricalProcessExitReasons(packageName, 0, 6)
                                val list = reasons.map { info ->
                                    mapOf(
                                        "reason" to info.reason,
                                        "reasonText" to exitReasonText(info.reason),
                                        "description" to (info.description ?: ""),
                                        "importance" to info.importance,
                                        "importanceText" to importanceText(info.importance),
                                        "status" to info.status,
                                        "timestamp" to info.timestamp,
                                        "pssKb" to info.pss,
                                        "rssKb" to info.rss
                                    )
                                }
                                result.success(list)
                            } catch (e: Exception) {
                                result.success(emptyList<Any>())
                            }
                        } else {
                            result.success(emptyList<Any>())
                        }
                    }
                    "openAppDetailsSettings" -> {
                        // 앱 상세 설정 화면(→ 배터리 → '제한 없음' 선택 경로).
                        // 삼성 '제한없음'은 공개 API로 직접 조회·설정이 불가해, 이 화면으로 유도만 가능.
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            intent.data = Uri.parse("package:$packageName")
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val intent = Intent(Settings.ACTION_SETTINGS)
                                startActivity(intent)
                                result.success(true)
                            } catch (e2: Exception) {
                                result.success(false)
                            }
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

        // [HL-4a] MethodChannel 설정 - 네이티브 기록 생존 프로브(검증용 FG 위치 로깅)
        // iOS RideNativeProbe와 동일한 리모컨 API. 기록 로직은 RideNativeProbeService(네이티브)에 있다.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RIDE_NATIVE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startProbe" -> {
                        try {
                            val i = Intent(this, RideNativeProbeService::class.java).apply {
                                action = RideNativeProbeService.ACTION_START
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i)
                            else startService(i)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("RIDE_NATIVE_START_ERROR", e.message, null)
                        }
                    }
                    "stopProbe" -> {
                        try {
                            val i = Intent(this, RideNativeProbeService::class.java).apply {
                                action = RideNativeProbeService.ACTION_STOP
                            }
                            startService(i)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("RIDE_NATIVE_STOP_ERROR", e.message, null)
                        }
                    }
                    "probeRunning" -> result.success(RideNativeProbeService.isServiceRunning())
                    "readProbe" -> result.success(RideNativeProbeService.readLog(applicationContext))
                    "clearProbe" -> {
                        RideNativeProbeService.clearLog(applicationContext)
                        result.success(true)
                    }
                    // [HL-4b] 판별 JS 코어 네이티브 self-test: Dart가 넘긴 jsPath(캐시/번들)를 QuickJS에 로드→judge.
                    "rideCoreSelfTest" -> {
                        // ⚠️ Throwable로 잡는다 — QuickJS 네이티브 로드 실패는 UnsatisfiedLinkError/
                        //  NoClassDefFoundError(=Error, Exception 아님)라 catch(Exception)이면 핸들러가
                        //  그대로 터져 채널이 null을 돌려준다(화면=“네이티브 미응답”). 실제 원인을 문자열로.
                        try {
                            val jsPath = call.argument<String>("jsPath") ?: ""
                            val ok = RideCoreJS.loadFile(jsPath)
                            val msg = if (ok) RideCoreJS.selfTest() else "load FAIL: ${RideCoreJS.lastError}"
                            // 결과를 프로브 로그에 남겨 '어드민 전송'으로 함께 올라가게.
                            RideNativeProbeService.appendLine(applicationContext, "SELFTEST(AOS) $msg")
                            result.success(msg ?: "selfTest NULL(msg)")
                        } catch (e: Throwable) {
                            val m = "rideCoreSelfTest EXC: ${e.javaClass.simpleName}: ${e.message}"
                            RideNativeProbeService.appendLine(applicationContext, "SELFTEST(AOS) $m")
                            result.success(m)
                        }
                    }
                    // [HL-4c] 공유상태 계약: Dart가 configureFromCheckWb 때마다 user/device/base/slopes/config를 저장.
                    "saveRideState" -> {
                        val json = call.argument<String>("json") ?: ""
                        result.success(RideCommit.saveState(applicationContext, json))
                    }
                    // [HL-4c] 밀린 커밋 큐 재전송(네트워크 → 워커 스레드). 헤드리스 커밋 유실분 회수.
                    "drainCommitQueue" -> {
                        Thread {
                            val msg = try { RideCommit.drainQueue(applicationContext) }
                                      catch (e: Throwable) { "drain EXC: ${e.javaClass.simpleName}: ${e.message}" }
                            RideNativeProbeService.appendLine(applicationContext, "COMMIT(AOS) $msg")
                            runOnUiThread { result.success(msg) }
                        }.start()
                    }
                    // [HL-4c] 공유상태/큐 가시성 self-test(네트워크 없음 → 동기).
                    "rideCommitStateSelfTest" -> {
                        val msg = RideCommit.selfTestState(applicationContext)
                        RideNativeProbeService.appendLine(applicationContext, "COMMIT(AOS) $msg")
                        result.success(msg)
                    }
                    "rideCommitQueueCount" -> result.success(RideCommit.queueCount(applicationContext))
                    // [HL-6] 포어 복귀 시 Dart가 '네이티브 지금 라이딩중?/오늘수' 를 질의 → 즉시 UI 반영.
                    "nativeLiveState" -> {
                        val snap = RideCommit.liveSnapshotForDart().apply {
                            put("running", RideNativeProbeService.isServiceRunning())
                        }
                        result.success(snap.toString())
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

    // ApplicationExitInfo.reason → 사람이 읽는 텍스트(백그라운드 kill 원인 진단).
    private fun exitReasonText(r: Int): String = when (r) {
        0 -> "UNKNOWN(불명)"
        1 -> "EXIT_SELF(앱 스스로 종료)"
        2 -> "SIGNALED(시그널 강제종료)"          // SIGKILL 등 — OEM/시스템이 죽임
        3 -> "LOW_MEMORY(메모리 부족)"            // OS가 메모리 회수로 죽임
        4 -> "CRASH(앱 예외)"
        5 -> "CRASH_NATIVE(네이티브 크래시)"
        6 -> "ANR(응답없음)"
        7 -> "INIT_FAILURE(초기화 실패)"
        8 -> "PERMISSION_CHANGE(권한변경)"
        9 -> "EXCESSIVE_RESOURCE(과다자원사용)"   // 백그라운드 리소스 초과로 죽임
        10 -> "USER_REQUESTED(사용자 종료)"       // 스와이프로 앱 치움 등
        11 -> "USER_STOPPED(사용자 중지)"
        12 -> "DEPENDENCY_DIED(의존프로세스 종료)"
        13 -> "OTHER(기타—보통 OEM 백그라운드 관리)" // 삼성 등 OEM 강제종료가 흔히 여기
        14 -> "FREEZER(동결)"
        15 -> "PACKAGE_STATE_CHANGE(패키지상태변경)"
        16 -> "PACKAGE_UPDATED(앱 업데이트)"
        else -> "CODE_$r"
    }

    // ApplicationExitInfo.importance(RunningAppProcessInfo) → 죽을 당시 앱 상태.
    private fun importanceText(i: Int): String = when {
        i <= 100 -> "FOREGROUND(화면전면)"
        i <= 125 -> "FOREGROUND_SERVICE(포그라운드서비스)" // 우리 FG서비스 중인데 죽음=OEM공격적
        i <= 200 -> "VISIBLE/PERCEPTIBLE(일부보임)"
        i <= 300 -> "SERVICE(서비스)"
        i <= 400 -> "CACHED/BACKGROUND(백그라운드캐시)"
        else -> "GONE/IMP_$i"
    }
}
