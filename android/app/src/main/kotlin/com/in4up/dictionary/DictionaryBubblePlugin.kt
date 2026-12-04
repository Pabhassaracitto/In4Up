package com.in4up.dictionary

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Only the foreground activity can request permission or start this service. */
class DictionaryBubblePlugin(private val activity: Activity) {
    private var channel: MethodChannel? = null
    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "in4up/dictionary_bubble").also { ch ->
            ch.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "status" -> result.success(mapOf(
                            "permission" to Settings.canDrawOverlays(activity),
                            "running" to DictionaryBubbleService.isRunning,
                        ))
                        "permission" -> {
                            activity.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:${activity.packageName}")))
                            result.success(true)
                        }
                        "start" -> {
                            if (!Settings.canDrawOverlays(activity)) {
                                result.success(false)
                            } else {
                                val intent = Intent(activity, DictionaryBubbleService::class.java).apply {
                                    action = DictionaryBubbleService.START
                                    putExtra("locale", call.argument<String>("locale") ?: "en")
                                }
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    activity.startForegroundService(intent)
                                } else activity.startService(intent)
                                result.success(true)
                            }
                        }
                        "stop" -> {
                            activity.stopService(Intent(activity, DictionaryBubbleService::class.java))
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        }
    }
    fun detach() { channel?.setMethodCallHandler(null); channel = null }
}
