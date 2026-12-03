package com.in4up.cabin

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/** UI-engine bridge. Every capture gets fresh consent and a bounded event queue. */
class CabinSystemAudioPlugin(private val activity: Activity) {
    private val main = Handler(Looper.getMainLooper())
    private var methods: MethodChannel? = null
    private var events: EventChannel? = null
    private var sink: EventChannel.EventSink? = null
    private var busy = false
    private var generation = 0L
    private var micOverlay: CabinCaptionOverlay? = null

    companion object {
        // CABIN-BG-EXIT-001 — marker "phiên thu bị dừng vì THOÁT app": plugin
        // ghi khi engine bị huỷ (vuốt tắt app khỏi đa nhiệm) trong khi capture
        // vẫn active. Dart đọc+xoá marker lúc mở lại để giải thích tử tế thay
        // vì báo lỗi "Không thu được âm thanh hệ thống" gây hiểu sai.
        private const val PREFS = "in4up_cabin_state"
        private const val KEY_BG_EXIT_AT = "bg_exit_at"
    }

    fun attach(messenger: BinaryMessenger) {
        methods = MethodChannel(messenger, "in4up/cabin_system_audio").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                    "hasOverlayPermission" -> result.success(Settings.canDrawOverlays(activity))
                    "requestOverlayPermission" -> {
                        try {
                            activity.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:${activity.packageName}")))
                            result.success(true)
                        } catch (_: Exception) { result.success(false) }
                    }
                    "start" -> {
                        val showOverlay = call.argument<Boolean>("overlay") ?: false
                        if (busy || sink == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
                            (showOverlay && !Settings.canDrawOverlays(activity))) {
                            result.success(false)
                        } else {
                            val id = CabinSystemAudioService.newRequest()
                            generation = id
                            busy = true
                            CabinSystemAudioService.listener = newListener(id)
                            try {
                                activity.startActivity(CabinCaptureRequestActivity.newIntent(activity, id, showOverlay))
                                result.success(true)
                            } catch (_: Exception) {
                                stop()
                                result.success(false)
                            }
                        }
                    }
                    "updateCaption" -> {
                        val text = call.argument<String>("text") ?: ""
                        micOverlay?.setCaption(text)
                        CabinSystemAudioService.updateCaption(text)
                        result.success(null)
                    }
                    "showMicOverlay" -> {
                        if (busy || !Settings.canDrawOverlays(activity)) {
                            result.success(false)
                        } else {
                            try {
                                val overlay = micOverlay ?: CabinCaptionOverlay(activity.applicationContext)
                                overlay.show()
                                micOverlay = overlay
                                result.success(true)
                            } catch (_: Exception) { result.success(false) }
                        }
                    }
                    "hideMicOverlay" -> {
                        micOverlay?.hide()
                        micOverlay = null
                        result.success(null)
                    }
                    "stop" -> { stop(); result.success(null) }
                    "consumeBackgroundExitMarker" -> {
                        val at = try {
                            activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                                .getLong(KEY_BG_EXIT_AT, -1L)
                        } catch (_: Exception) { -1L }
                        if (at > 0) {
                            try {
                                activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                                    .edit().remove(KEY_BG_EXIT_AT).apply()
                            } catch (_: Exception) {}
                        }
                        result.success(if (at > 0) at else null)
                    }
                    "takeBackgroundResumeWav" -> {
                        // CABIN-BG-RESUME-001 — file WAV thu ngầm mới nhất (nếu có):
                        // Dart quyết định phục hồi phiên (import WAV → STT).
                        result.success(CabinSystemAudioService.takeBackgroundResumeWav(activity))
                    }
                    "clearBackgroundResumeWav" -> {
                        CabinSystemAudioService.clearBackgroundResumeWav(activity)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        events = EventChannel(messenger, "in4up/cabin_system_audio_events").also { channel ->
            channel.setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink) {
                    sink = eventSink
                    eventSink.success("ready")
                }
                override fun onCancel(arguments: Any?) { stop(); sink = null }
            })
        }
    }

    private fun newListener(id: Long): CabinSystemAudioService.Listener {
        val queued = AtomicInteger(0)
        val failed = AtomicBoolean(false)
        fun emitError(code: String) {
            if (!failed.compareAndSet(false, true)) return
            main.post {
                if (generation == id && busy) {
                    sink?.error(code, code, null)
                    stop()
                }
            }
        }
        return object : CabinSystemAudioService.Listener {
            override fun onStarted() {
                main.post { if (generation == id && busy) sink?.success("started") }
            }
            override fun onPcm(data: ByteArray) {
                if (failed.get()) return
                if (queued.incrementAndGet() > 30) {
                    queued.decrementAndGet()
                    emitError("event_overflow")
                    return
                }
                main.post {
                    queued.decrementAndGet()
                    if (generation == id && busy && !failed.get()) sink?.success(data)
                }
            }
            override fun onError(code: String) = emitError(code)
            override fun onStopped() {
                main.post {
                    if (generation == id && busy && !failed.get()) stop()
                }
            }
        }
    }

    private fun stop() {
        // Invalidate a still-visible consent dialog; a late result must never
        // start a capture that the user already cancelled.
        CabinSystemAudioService.cancelRequest()
        generation = 0
        busy = false
        CabinSystemAudioService.listener = null
        try { activity.stopService(Intent(activity, CabinSystemAudioService::class.java)) }
        catch (_: Exception) {}
        sink?.endOfStream()
        sink = null
    }

    fun detach() {
        micOverlay?.hide()
        micOverlay = null
        // CABIN-BG-EXIT-001 — engine bị huỷ (vuốt tắt app / phá hủy Activity)
        // trong khi capture vẫn active: STT (Dart) đã chết nên phiên không thể
        // tiếp tục, nhưng phải ghi marker để lần mở app sau giải thích rõ
        // "phiên dừng vì thoát app, bản ghi đã lưu" thay vì lỗi mơ hồ.
        if (CabinSystemAudioService.isActiveCapture()) {
            try {
                activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putLong(KEY_BG_EXIT_AT, System.currentTimeMillis())
                    .apply()
            } catch (_: Exception) {}
            // CABIN-BG-RESUME-001 — KHÔNG stopService: chuyển service sang
            // trạng thái hồi sinh (ACTION_IDLE ⇒ dừng capture, PCM→WAV ngầm,
            // thông báo «Chạm để tiếp tục thu»). Service START_STICKY tự sống
            // lại nếu tiến trình bị giết sau đó.
            try {
                activity.startService(
                    Intent(activity, CabinSystemAudioService::class.java)
                        .setAction(CabinSystemAudioService.ACTION_IDLE))
            } catch (_: Exception) {}
        } else if (!CabinSystemAudioService.isIdleResume) {
            // Không có capture thật và không ở trạng thái hồi sinh — hành vi
            // cũ: dừng service nếu còn (consent dialog mồ côi v.v.).
            try {
                activity.stopService(Intent(activity, CabinSystemAudioService::class.java))
            } catch (_: Exception) {}
        }
        CabinSystemAudioService.cancelRequest()
        generation = 0
        busy = false
        CabinSystemAudioService.listener = null
        sink?.endOfStream()
        sink = null
        methods?.setMethodCallHandler(null)
        events?.setStreamHandler(null)
        methods = null
        events = null
    }
}
