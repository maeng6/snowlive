package com.snowlive

import android.content.Context
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 자동 라이브온 **필드테스트 전용** 네이티브 로그.
 * Dart FieldLog와 같은 폴더(filesDir = getApplicationSupportDirectory)에 적어
 * 공유 시 하나로 병합된다. 지오펜스가 실제로 ENTER를 받았는지/엔진 부트가 됐는지
 * (앱 완전종료 상태의 최대 난관)를 사후 분석하기 위한 것.
 */
object FieldNativeLog {
    private val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US)

    fun w(ctx: Context, tag: String, msg: String) {
        try {
            val f = File(ctx.applicationContext.filesDir, "field_native.log")
            f.appendText("${fmt.format(Date())} [native][$tag] $msg\n")
        } catch (e: Exception) {
        }
    }
}
