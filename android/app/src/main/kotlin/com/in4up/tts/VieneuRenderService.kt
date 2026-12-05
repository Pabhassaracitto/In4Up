package com.in4up.tts

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/**
 * PSRC-VIENEU-RENDER · ADR-0083 — giữ tiến trình sống khi "Tạo bản đọc"
 * VieNeu chạy lâu (vài phút tới hàng chục phút với bài dài).
 *
 * Service KHÔNG tự tổng hợp gì: việc tạo giọng vẫn chạy trong engine Flutter
 * của app (cùng tiến trình). Service chỉ (1) nâng tiến trình lên foreground
 * để Android không giết/bóp CPU khi người dùng rời app, (2) hiện thông báo
 * tiến độ, (3) cho huỷ từ thông báo.
 *
 * Chuỗi hiển thị do Dart gửi sang (đã dịch theo ngôn ngữ app) ⇒ không cần
 * thêm string resource cho 8 locale.
 *
 * Kiểu FGS: Android 15+ `mediaProcessing` (đúng mục đích: chuyển mã/tạo
 * media); Android 10–14 `dataSync`. Cả hai bị Android 15 giới hạn 6 giờ —
 * [onTimeout] huỷ êm (các đoạn đã tạo vẫn được giữ để lần sau chạy tiếp).
 */
class VieneuRenderService : Service() {
    companion object {
        const val START = "com.in4up.tts.VIENEU_RENDER_START"
        const val UPDATE = "com.in4up.tts.VIENEU_RENDER_UPDATE"
        const val CANCEL = "com.in4up.tts.VIENEU_RENDER_CANCEL"
        private const val CHANNEL = "vieneu_render"
        private const val ID = 0x5645 // 'VE'

        @Volatile
        var isRunning: Boolean = false
            private set

        /** Plugin đăng ký để chuyển yêu cầu huỷ (từ thông báo) về Dart. */
        @Volatile
        var cancelListener: (() -> Unit)? = null
    }

    private var title: String = "VieNeu-TTS"
    private var cancelLabel: String = "Cancel"

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            // Android khởi động lại service sau khi giết tiến trình: không có
            // job nào đang chạy trong Flutter nữa ⇒ không giữ foreground.
            if (!isRunning) stopSelf()
            return START_NOT_STICKY
        }
        when (intent.action) {
            START -> {
                title = intent.getStringExtra("title") ?: title
                cancelLabel = intent.getStringExtra("cancelLabel") ?: cancelLabel
                try {
                    val notification = build(intent.getStringExtra("text") ?: "", 0, 0)
                    goForeground(notification)
                    isRunning = true
                } catch (_: Exception) {
                    // Không lên được foreground (vd. bị chặn khởi động nền):
                    // việc tạo vẫn chạy khi app mở — chỉ mất lớp bảo vệ.
                    stopSelf()
                }
            }
            UPDATE -> if (isRunning) {
                val notification = build(
                    intent.getStringExtra("text") ?: "",
                    intent.getIntExtra("done", 0),
                    intent.getIntExtra("total", 0),
                )
                getSystemService(NotificationManager::class.java)?.notify(ID, notification)
            }
            CANCEL -> requestCancel()
            else -> if (!isRunning) stopSelf()
        }
        return START_NOT_STICKY
    }

    /** Android 15+: hết hạn mức thời gian FGS ⇒ huỷ êm, dừng trong vài giây. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        requestCancel()
        stopSelf()
    }

    override fun onDestroy() {
        isRunning = false
        super.onDestroy()
    }

    private fun requestCancel() {
        val listener = cancelListener ?: return
        Handler(Looper.getMainLooper()).post { listener() }
    }

    private fun goForeground(notification: Notification) {
        when {
            Build.VERSION.SDK_INT >= 35 ->
                startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
                startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            else -> startForeground(ID, notification)
        }
    }

    private fun build(text: String, done: Int, total: Int): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager?.createNotificationChannel(
                NotificationChannel(CHANNEL, title, NotificationManager.IMPORTANCE_LOW)
            )
        }
        val cancel = PendingIntent.getService(
            this, 0,
            Intent(this, VieneuRenderService::class.java).setAction(CANCEL),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val open = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(
                this, 1, it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        builder.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(total.coerceAtLeast(0), done.coerceIn(0, total.coerceAtLeast(0)), total <= 0)
            .addAction(Notification.Action.Builder(null, cancelLabel, cancel).build())
        if (open != null) builder.setContentIntent(open)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }
}
