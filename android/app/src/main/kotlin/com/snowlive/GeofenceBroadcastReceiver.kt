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

        // 단순 모델: ENTER만 처리한다(EXIT·억제·합산 전부 제거).
        if (transition != Geofence.GEOFENCE_TRANSITION_ENTER) return

        val arrivalEnabled = GeofenceStore.isArrivalEnabled(context)
        FieldNativeLog.w(context, "geofence",
            "ENTER 수신 ids=$ids (live=${GeofenceStore.isLive(context)}, enabled=$arrivalEnabled)")
        if (ids.isEmpty()) return

        // 어드민 킬스위치: 노출범위 OFF거나 유저 토글 OFF면 알림 억제(OS에 지오펜스가 남아 있어도).
        if (!arrivalEnabled) {
            FieldNativeLog.w(context, "geofence", "도착알림 비활성(어드민/토글 OFF) → 생략 ids=$ids")
            return
        }

        // 라이브 중이면 알림을 주지 않는다(사용자 요구).
        if (GeofenceStore.isLive(context)) {
            FieldNativeLog.w(context, "geofence", "라이브 중 → 도착 알림 생략 ids=$ids")
            return
        }

        // 첫 지오펜스의 리조트로 알림(멀티원이어도 리조트 1개면 충분). rid별 3분 디바운스로 중복 억제.
        val gid = ids.first()
        val rid = GeofenceStore.resortIdFromGeofenceId(gid) ?: return
        if (!GeofenceStore.tryArrivalNotify(context, rid)) {
            FieldNativeLog.w(context, "geofence", "도착 알림 디바운스 스킵 rid=$rid")
            return
        }
        val name = GeofenceStore.findById(context, gid)?.optString("name")
            ?.takeIf { it.isNotBlank() } ?: "스키장"
        postArrivalNotification(context, rid, name)
        FieldNativeLog.w(context, "geofence", "ENTER → 도착 알림 발송(rid=$rid, name=$name)")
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
        // ★ 완전종료(killed) 상태에서도 탭하면 앱이 확실히 콜드스타트되도록 런처 인텐트를 쓴다.
        //   (바로 MainActivity를 가리키는 인텐트는 일부 기기에서 죽은 프로세스를 못 깨우는 경우가 있어
        //    ACTION_MAIN/CATEGORY_LAUNCHER가 붙은 런처 인텐트로 앱 기본 태스크를 띄운다.)
        val tapIntent = (context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK
                    or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    or Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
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
