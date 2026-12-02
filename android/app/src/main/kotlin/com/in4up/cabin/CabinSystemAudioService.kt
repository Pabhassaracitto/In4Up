package com.in4up.cabin

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import android.widget.LinearLayout
import android.widget.ScrollView
import kotlin.math.abs
import com.in4up.R

/**
 * Foreground playback capture. The caller installs a per-session listener
 * before requesting consent and invalidates it when the engine detaches.
 * PCM and errors may arrive on different threads: a Flutter bridge MUST post
 * events to the main thread. The service never persists projection tokens.
 */
class CabinSystemAudioService : Service() {
    interface Listener {
        fun onStarted()
        fun onPcm(data: ByteArray)
        fun onError(code: String)
        fun onStopped()
    }

    companion object {
        const val ACTION_START = "com.in4up.cabin.START"
        const val ACTION_STOP = "com.in4up.cabin.STOP"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_RESULT_DATA = "resultData"
        const val EXTRA_REQUEST_ID = "requestId"
        const val EXTRA_OVERLAY = "overlay"
        private const val CHANNEL = "in4up_cabin_audio"
        private const val NOTIFICATION = 0x6C12
        @Volatile var listener: Listener? = null
        @Volatile private var requestId = 0L
        @Volatile private var runningService: CabinSystemAudioService? = null

        @Synchronized fun newRequest(): Long { requestId += 1; return requestId }
        @Synchronized fun cancelRequest() { requestId += 1 }
        fun isCurrent(id: Long): Boolean = requestId == id

        /** CABIN-BG-EXIT-001 — capture đang chạy thật (FGS active)? */
        @Synchronized fun isActiveCapture(): Boolean {
            val service = runningService ?: return false
            return service.active
        }

        fun updateCaption(text: String) {
            val service = runningService ?: return
            service.main.post { service.setCaption(text) }
        }
    }

    private val main = Handler(Looper.getMainLooper())
    @Volatile private var stopping = false
    @Volatile private var record: AudioRecord? = null
    private var projection: MediaProjection? = null
    private var worker: Thread? = null
    private var active = false
    private var ownerListener: Listener? = null
    private val overlay = CabinCaptionOverlay(this)
    private val projectionCallback = object : MediaProjection.Callback() {
        override fun onStop() {
            if (!stopping) fail("projection_stopped")
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action != ACTION_START || active) return START_NOT_STICKY
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            fail("unsupported")
            return START_NOT_STICKY
        }
        @Suppress("DEPRECATION")
        val data = intent.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
        val id = intent.getLongExtra(EXTRA_REQUEST_ID, -1)
        if (!isCurrent(id)) { stopSelf(); return START_NOT_STICKY }
        if (data == null || resultCode != Activity.RESULT_OK || listener == null ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            fail("permission_or_consent")
            return START_NOT_STICKY
        }
        ownerListener = listener
        try {
            // Android 14 requires a user-granted token before starting the
            // mediaProjection FGS, and that FGS before getMediaProjection.
            startCaptureForeground()
            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val p = manager.getMediaProjection(resultCode, data)
                ?: throw IllegalStateException("MediaProjection unavailable")
            projection = p
            p.registerCallback(projectionCallback, main)
            val config = AudioPlaybackCaptureConfiguration.Builder(p)
                .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                .addMatchingUsage(AudioAttributes.USAGE_GAME)
                .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                .build()
            val format = AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setSampleRate(16000).setChannelMask(AudioFormat.CHANNEL_IN_MONO).build()
            val minimum = AudioRecord.getMinBufferSize(16000, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT)
            if (minimum <= 0) throw IllegalStateException("AudioRecord unsupported")
            val recorder = AudioRecord.Builder().setAudioFormat(format)
                .setBufferSizeInBytes(maxOf(minimum, 6400))
                .setAudioPlaybackCaptureConfig(config).build()
            record = recorder
            if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                throw IllegalStateException("AudioRecord initialization failed")
            }
            recorder.startRecording()
            if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                throw IllegalStateException("AudioRecord did not start")
            }
            if (intent.getBooleanExtra(EXTRA_OVERLAY, false)) showOverlay()
            active = true
            runningService = this
            ownerListener?.onStarted()
            worker = Thread({ readLoop(recorder) }, "cabin-playback-capture").also { it.start() }
        } catch (_: Exception) {
            fail("capture_failed")
        }
        return START_NOT_STICKY
    }

    private fun readLoop(recorder: AudioRecord) {
        val buffer = ByteArray(3200)
        try {
            while (!stopping) {
                val count = recorder.read(buffer, 0, buffer.size)
                if (count < 0) {
                    if (!stopping) main.post { fail("read_failed") }
                    return
                }
                if (count > 0) {
                    val target = ownerListener
                    if (target == null || listener !== target) {
                        main.post { stopSelf() }
                        return
                    }
                    target.onPcm(buffer.copyOf(count))
                }
            }
        } catch (_: Exception) {
            if (!stopping) main.post { fail("read_failed") }
        }
    }

    private fun fail(code: String) {
        if (stopping) return
        (ownerListener ?: listener)?.onError(code)
        stopSelf()
    }

    private fun startCaptureForeground() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel(CHANNEL,
            getString(R.string.cabin_audio_channel), NotificationManager.IMPORTANCE_LOW))
        val stop = PendingIntent.getService(this, NOTIFICATION,
            Intent(this, CabinSystemAudioService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(getString(R.string.cabin_audio_notification_title))
            .setContentText(getString(R.string.cabin_audio_notification_body))
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, getString(R.string.cabin_audio_stop), stop).build())
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION, notification)
        }
    }

    private fun showOverlay() = overlay.show()
    private fun setCaption(value: String) = overlay.setCaption(value)

    override fun onDestroy() {
        stopping = true
        if (runningService === this) runningService = null
        overlay.hide()
        try { record?.stop() } catch (_: Exception) {}
        try { worker?.join(1000) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
        try { record?.release() } catch (_: Exception) {}
        record = null
        projection?.unregisterCallback(projectionCallback)
        projection?.stop()
        projection = null
        active = false
        ownerListener?.onStopped()
        ownerListener = null
        super.onDestroy()
    }
}

/** A short caption wraps naturally; a long one scrolls within the height cap. */
private class CaptionScrollView(context: Context, private val heightCap: Int) : ScrollView(context) {
    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val parentMode = View.MeasureSpec.getMode(heightMeasureSpec)
        val parentSize = View.MeasureSpec.getSize(heightMeasureSpec)
        val limit = if (parentMode == View.MeasureSpec.UNSPECIFIED) {
            heightCap
        } else {
            minOf(heightCap, parentSize)
        }
        super.onMeasure(widthMeasureSpec, View.MeasureSpec.makeMeasureSpec(limit, View.MeasureSpec.AT_MOST))
    }
}

/** Independent caption window shared by playback capture and microphone mode.
 * All calls must occur on the main thread. */
internal class CabinCaptionOverlay(private val context: Context) {
    private var root: LinearLayout? = null
    private var source: TextView? = null
    private var target: TextView? = null
    private var expanded = true
    private var caption = "…\n…"

    fun show() {
        if (root != null) return
        if (!Settings.canDrawOverlays(context)) throw SecurityException("Overlay permission denied")
        val wm = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val density = context.resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()
        fun line(color: Int) = TextView(context).apply {
            setTextColor(color)
            textSize = 15f
        }
        val first = line(Color.rgb(182, 210, 255))
        val second = line(Color.rgb(141, 187, 255))
        val content = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(first)
            addView(second)
        }
        // The header owns drag/collapse; caption gestures belong to ScrollView.
        // A fixed 160dp height made even a one-line caption cover other apps.
        val scroll = CaptionScrollView(context, dp(160)).apply {
            addView(content)
            isFillViewport = false
        }
        val header = TextView(context).apply {
            setTextColor(Color.rgb(182, 210, 255))
            textSize = 15f
            gravity = Gravity.CENTER_VERTICAL
            minHeight = dp(44)
        }
        val window = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), 0, dp(12), dp(8))
            addView(header, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
            addView(scroll, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
            background = GradientDrawable().apply {
                setColor(Color.rgb(30, 37, 65))
                cornerRadius = dp(16).toFloat()
                setStroke(dp(1), Color.rgb(141, 187, 255))
            }
        }
        val params = WindowManager.LayoutParams(
            dp(260), WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.START; x = dp(20); y = dp(160) }
        var startX = 0
        var startY = 0
        var downX = 0f
        var downY = 0f
        var moved = false
        fun applyExpanded() {
            params.width = dp(if (expanded) 260 else 100)
            scroll.visibility = if (expanded) View.VISIBLE else View.GONE
            header.text = if (expanded) "In4Up  ▴" else "In4Up  ▾"
            header.contentDescription = context.getString(
                if (expanded) R.string.cabin_caption_collapse else R.string.cabin_caption_expand
            )
            render()
        }
        header.setOnClickListener {
            expanded = !expanded
            applyExpanded()
            try { wm.updateViewLayout(window, params) } catch (_: Exception) {}
        }
        header.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x; startY = params.y
                    downX = event.rawX; downY = event.rawY; moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX; val dy = event.rawY - downY
                    if (abs(dx) + abs(dy) > dp(8)) moved = true
                    if (moved) {
                        params.x = startX + dx.toInt(); params.y = startY + dy.toInt()
                        try { wm.updateViewLayout(window, params) } catch (_: Exception) {}
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) header.performClick()
                    true
                }
                else -> false
            }
        }
        root = window
        source = first
        target = second
        applyExpanded()
        try {
            wm.addView(window, params)
        } catch (error: Exception) {
            root = null
            source = null
            target = null
            throw error
        }
    }

    fun setCaption(value: String) {
        caption = value
        render()
    }

    private fun render() {
        val parts = caption.split('\n', limit = 2)
        source?.text = if (expanded) parts[0].ifBlank { "…" } else "In4Up"
        target?.visibility = if (expanded) android.view.View.VISIBLE else android.view.View.GONE
        target?.text = parts.getOrNull(1)?.ifBlank { "…" } ?: "…"
    }

    fun hide() {
        root?.let {
            try { (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeView(it) }
            catch (_: Exception) {}
        }
        root = null
        source = null
        target = null
    }
}
