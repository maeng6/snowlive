package com.snowlive

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent

/**
 * 지오펜스 ENTER 수신. 앱이 완전히 종료돼 있어도 OS가 이 리시버를 깨운다.
 * '도착 라이브 알림' 모델 → ENTER 시 로컬 알림만 띄운다(엔진 부트/백그라운드 기록 없음).
 */
class GeofenceBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) {
            FieldNativeLog.w(context, "geofence", "ENTER 수신 오류 code=${event.errorCode}")
            return
        }
        val transition = event.geofenceTransition
        val ids = event.triggeringGeofences?.mapNotNull { it.requestId } ?: emptyList()

        // EXIT: 리조트 단위 합산 — 이 원을 빠져나가 '리조트의 모든 원 밖(≥1→0)'이 되면 = 진짜 스키장
        // 이탈 → 억제 해제. 아직 다른 원 안(멀티원 갈래 이동)이면 무시(세션 유지).
        if (transition == Geofence.GEOFENCE_TRANSITION_EXIT) {
            if (ids.isEmpty()) return
            val leftRids = mutableListOf<Int>()
            for (gid in ids) {
                val rid = GeofenceStore.resortIdFromGeofenceId(gid) ?: continue
                val idx = GeofenceStore.circleIndexFromGeofenceId(gid)
                if (GeofenceStore.aggExit(context, rid, idx)) leftRids.add(rid)
            }
            if (leftRids.isNotEmpty()) {
                GeofenceStore.removeSuppressed(context, leftRids)
                FieldNativeLog.w(context, "geofence", "리조트 EXIT(모든 원 밖=스키장 이탈) → 억제 해제 rids=$leftRids")
            } else {
                FieldNativeLog.w(context, "geofence", "EXIT(원↔원 이동, 아직 리조트 안) ids=$ids")
            }
            return
        }

        if (transition != Geofence.GEOFENCE_TRANSITION_ENTER) return

        FieldNativeLog.w(context, "geofence", "ENTER 수신 ids=$ids")
        if (ids.isEmpty()) return

        // 리조트 단위 합산: '밖→안(0→≥1)'인 원만 진짜 도착으로 취급(원↔원 이동은 이미 리조트 안이라
        // 무시 → 멀티원 세션 중 중복 기록·수동오프 재점화 방지). 안드로이드는 setInitialTrigger(0)이라
        // 등록 시 가짜 ENTER도 없음. 진짜 도착(재진입)이면 억제를 풀고 기록 시작(폰 방전 복구 포함).
        val arrivalIds = mutableListOf<String>()
        val arrivalRids = mutableListOf<Int>()
        for (gid in ids) {
            val rid = GeofenceStore.resortIdFromGeofenceId(gid) ?: continue
            val idx = GeofenceStore.circleIndexFromGeofenceId(gid)
            if (GeofenceStore.aggEnter(context, rid, idx)) { arrivalIds.add(gid); arrivalRids.add(rid) }
        }
        if (arrivalIds.isEmpty()) {
            FieldNativeLog.w(context, "geofence", "ENTER(원↔원 이동, 이미 리조트 안) → 무시 ids=$ids")
            return
        }
        val toClear = arrivalRids.distinct().filter { GeofenceStore.isSuppressed(context, it) }
        if (toClear.isNotEmpty()) {
            GeofenceStore.removeSuppressed(context, toClear)
            FieldNativeLog.w(context, "geofence", "리조트 ENTER(진짜 재진입) → 억제 해제 rids=$toClear")
        }
        // 반경 도착 → 블루 애로우 없는 '도착 알림'을 띄운다(엔진 부팅/백그라운드 기록 안 함).
        // 사용자가 탭하면 앱이 포그라운드로 열리며 MainActivity→Dart(arrivalTap)→경계 폴리곤 기준 라이브온.
        val rid0 = arrivalRids.first()
        val name0 = GeofenceStore.findById(context, arrivalIds.first())?.optString("name")
            ?.takeIf { it.isNotBlank() } ?: "스키장"
        postArrivalNotification(context, rid0, name0)
        FieldNativeLog.w(context, "geofence", "ENTER → 도착 알림 발송(rid=$rid0, name=$name0)")
    }

    private fun postArrivalNotification(context: Context, rid: Int, name: String) {
        val channelId = "auto_liveon_arrival"
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = android.app.NotificationChannel(
                channelId, "자동 라이브온", android.app.NotificationManager.IMPORTANCE_HIGH
            ).apply { description = "스키장 도착 시 라이브 시작 안내" }
            nm.createNotificationChannel(ch)
        }
        val tapIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra("auto_liveon_rid", rid)
        }
        var piFlags = android.app.PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            piFlags = piFlags or android.app.PendingIntent.FLAG_IMMUTABLE
        }
        val pi = android.app.PendingIntent.getActivity(context, 90001, tapIntent, piFlags)
        val notif = androidx.core.app.NotificationCompat.Builder(context, channelId)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("${name}에 도착했어요.")
            .setContentText("탭해서 바로 라이브온 해보세요!")
            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        nm.notify(90001, notif)
    }
}
