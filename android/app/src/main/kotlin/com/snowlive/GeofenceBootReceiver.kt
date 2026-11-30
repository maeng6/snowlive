package com.snowlive

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** 재부팅/앱 업데이트 후 저장된 지오펜스를 다시 등록한다(지오펜스는 재부팅 시 사라짐). */
class GeofenceBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON"
        ) {
            // 재부팅/업데이트 = 그간 지오펜스 전환을 못 받았으니 '안쪽 원 집합'을 신뢰할 수 없다.
            // 밖으로 간주(리셋)해, 재방문 ENTER가 '밖→안'으로 잡혀 억제가 자동복구되게 한다.
            GeofenceStore.clearInside(context)
            GeofenceManager.reRegisterFromStore(context)
        }
    }
}
