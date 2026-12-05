package com.in4up.tts

import android.app.Activity
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * PSRC-VIENEU-RENDER · ADR-0083 — kênh `in4up/vieneu_render`:
 *   start(title, text, cancelLabel) · update(text, done, total) · stop()
 * và chiều ngược `cancelRequested` khi người dùng bấm Huỷ trên thông báo.
 */
class VieneuRenderPlugin(private val activity: Activity) {
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        val ch = MethodChannel(messenger, "in4up/vieneu_render")
        channel = ch
        VieneuRenderService.cancelListener = {
            channel?.invokeMethod("cancelRequested", null)
        }
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "start" -> {
                        val intent = Intent(activity, VieneuRenderService::class.java).apply {
                            action = VieneuRenderService.START
                            putExtra("title", call.argument<String>("title"))
                            putExtra("text", call.argument<String>("text"))
                            putExtra("cancelLabel", call.argument<String>("cancelLabel"))
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            activity.startForegroundService(intent)
                        } else {
                            activity.startService(intent)
                        }
                        result.success(true)
                    }
                    "update" -> {
                        if (VieneuRenderService.isRunning) {
                            activity.startService(
                                Intent(activity, VieneuRenderService::class.java).apply {
                                    action = VieneuRenderService.UPDATE
                                    putExtra("text", call.argument<String>("text"))
                                    putExtra("done", call.argument<Int>("done") ?: 0)
                                    putExtra("total", call.argument<Int>("total") ?: 0)
                                }
                            )
                        }
                        result.success(VieneuRenderService.isRunning)
                    }
                    "stop" -> {
                        activity.stopService(Intent(activity, VieneuRenderService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                // Không có lớp bảo vệ foreground vẫn tạo được khi app mở.
                result.success(false)
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        VieneuRenderService.cancelListener = null
    }
}
