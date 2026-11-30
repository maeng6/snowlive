package com.snowlive

import android.Manifest
import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.content.Intent
import android.os.Build
import androidx.core.content.ContextCompat
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingClient
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import org.json.JSONArray

/**
 * 자동 라이브온: GeofencingClient로 리조트 원형 지오펜스 등록/해제.
 * 등록 정보는 GeofenceStore(네이티브 prefs)에 함께 저장해 부팅 후 재등록한다.
 */
object GeofenceManager {

    private fun client(ctx: Context): GeofencingClient =
        LocationServices.getGeofencingClient(ctx.applicationContext)

    private fun pendingIntent(ctx: Context): PendingIntent {
        val intent = Intent(ctx, GeofenceBroadcastReceiver::class.java)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            flags = flags or PendingIntent.FLAG_MUTABLE
        }
        return PendingIntent.getBroadcast(ctx.applicationContext, 0, intent, flags)
    }

    /** JSONArray(resort 객체: id/latitude/longitude/radius[/boundary])로 등록. */
    @SuppressLint("MissingPermission")
    fun register(ctx: Context, geofences: JSONArray) {
        val list = ArrayList<Geofence>()
        for (i in 0 until geofences.length()) {
            val o = geofences.optJSONObject(i) ?: continue
            val id = o.optString("id")
            val lat = o.optDouble("latitude", 0.0)
            val lng = o.optDouble("longitude", 0.0)
            var radius = o.optDouble("radius", 0.0).toFloat()
            if (id.isEmpty() || radius <= 0f) continue
            if (radius < 100f) radius = 100f // OS 최소 반경 보정
            list.add(
                Geofence.Builder()
                    .setRequestId(id)
                    .setCircularRegion(lat, lng, radius)
                    .setExpirationDuration(Geofence.NEVER_EXPIRE)
                    // ENTER: 자동 라이브온 트리거. EXIT: 수동-오프 억제 해제(진짜 이탈 감지).
                    .setTransitionTypes(
                        Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT
                    )
                    .setNotificationResponsiveness(30_000)
                    .build()
            )
        }
        if (list.isEmpty()) {
            FieldNativeLog.w(ctx, "geofence_reg", "등록 대상 0개(payload 비었거나 radius<=0)")
            return
        }
        // 🔎 등록 전 권한 상태를 로그로 남긴다(백그라운드/완전종료 지오펜스는 '항상 허용' 필수).
        val fine = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val bg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
            ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_BACKGROUND_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        else true
        FieldNativeLog.w(ctx, "geofence_reg",
            "등록 시도 ${list.size}개 (fine=$fine, background=$bg)")
        val request = GeofencingRequest.Builder()
            .setInitialTrigger(0) // 등록 즉시 ENTER 트리거 금지(이미 안이어도 조용)
            .addGeofences(list)
            .build()
        try {
            val pi = pendingIntent(ctx)
            client(ctx).removeGeofences(pi)
            // addGeofences는 비동기 Task — 성공/실패를 반드시 로그로 남겨야 '진짜 무장됐는지' 알 수 있다.
            // (과거: 리스너 없이 성공으로 간주 → OS가 거절해도 Flutter는 "N개 등록"만 찍혀 먹통 원인 은폐.)
            client(ctx).addGeofences(request, pi)
                .addOnSuccessListener {
                    FieldNativeLog.w(ctx, "geofence_reg", "✅ OS 지오펜스 등록 성공 ${list.size}개")
                }
                .addOnFailureListener { e ->
                    FieldNativeLog.w(ctx, "geofence_reg",
                        "❌ OS 지오펜스 등록 실패: ${e.message} (background=$bg) — 대개 '항상 허용' 미부여/위치서비스 OFF")
                }
        } catch (e: SecurityException) {
            // 위치 권한(특히 BACKGROUND) 없으면 여기로. 과거엔 조용히 무시해 먹통 원인이 가려졌다.
            FieldNativeLog.w(ctx, "geofence_reg",
                "❌ SecurityException(권한 부족, 특히 '항상 허용'): ${e.message}")
        }
    }

    fun remove(ctx: Context) {
        try {
            client(ctx).removeGeofences(pendingIntent(ctx))
        } catch (e: Exception) {
        }
        GeofenceStore.clear(ctx)
    }

    /** 부팅/재설치 후 저장된 목록으로 재등록. */
    fun reRegisterFromStore(ctx: Context) {
        val arr = GeofenceStore.geofences(ctx)
        if (arr.length() > 0) register(ctx, arr)
    }
}
