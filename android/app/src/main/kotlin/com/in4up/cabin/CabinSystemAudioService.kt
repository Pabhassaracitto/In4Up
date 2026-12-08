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
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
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

        // CABIN-BG-RESUME-001 P1-lite — Flutter engine chết giữa phiên (vuốt
        // tắt app) NHƯNG tiến trình còn sống (FGS giữ): plugin gửi ACTION_ORPHAN
        // ⇒ capture VẪN CHẠY, PCM ghi WAV + STT NATIVE (CabinHeadlessAsr) cập
        // nhật bong bóng — dùng được khi ẩn app như bong bóng dịch. Consent
        // projection còn hiệu lực trong tiến trình ⇒ KHÔNG cần xin lại.
        const val ACTION_ORPHAN = "com.in4up.cabin.ORPHAN"

        /** Dart yêu cầu dừng capture ngầm (đã đồng bộ đóng WAV + journal). */
        const val ACTION_END_ORPHAN = "com.in4up.cabin.END_ORPHAN"

        /** Thu ngầm (headless): không có Flutter listener — PCM ghi WAV. */
        const val EXTRA_HEADLESS = "headless"

        /** Dart bắt đầu phiên mới ⇒ chiếm quyền từ capture headless đang chạy. */
        const val EXTRA_TAKEOVER = "takeover"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_RESULT_DATA = "resultData"
        const val EXTRA_REQUEST_ID = "requestId"
        const val EXTRA_OVERLAY = "overlay"
        private const val CHANNEL = "in4up_cabin_audio"
        private const val NOTIFICATION = 0x6C12
        private const val PREFS_BG = "in4up_cabin_bg"
        private const val KEY_LAST_ACTIVE_AT = "last_active_at"

        /** Trần dung lượng thu ngầm (~90 phút @16kHz mono 16-bit). */
        private const val HEADLESS_MAX_BYTES = 172_800_000L

        /** Thư mục file WAV thu ngầm chờ Dart nhận (app filesDir). */
        const val BG_RESUME_DIR = "cabin_bg_resume"

        /** Cửa sổ coi phiên còn "mới" để hiện thông báo hồi sinh (sticky restart). */
        private const val RESUME_WINDOW_MS = 30 * 60_000L

        @Volatile var listener: Listener? = null
        @Volatile private var requestId = 0L
        @Volatile private var runningService: CabinSystemAudioService? = null

        /**
         * CABIN-BG-RESUME-001 — service đang ở TRẠNG THÁI HỒI SINH (không
         * capture, chỉ chờ user bấm «Tiếp tục thu âm»). Plugin detach KHÔNG
         * được stopService khi cờ này bật — thông báo hồi sinh là đường hồi
         * sinh duy nhất của user.
         */
        @Volatile var isIdleResume: Boolean = false
            private set

        /**
         * CABIN-BG-RESUME-001 P1-lite — capture đang chạy NGẦM (không có
         * Dart listener): PCM→WAV + STT native. Dart tra qua
         * `isOrphanCaptureRunning` để quyết định stop+revive khi mở lại app.
         */
        @Volatile var isHeadlessCapture: Boolean = false
            private set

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

        private fun bgPrefs(context: Context) =
            context.getSharedPreferences(PREFS_BG, Context.MODE_PRIVATE)

        /** Đánh dấu "vừa có phiên thu" — sticky restart tra để hiện hồi sinh. */
        fun markActive(context: Context) {
            try {
                bgPrefs(context).edit()
                    .putLong(KEY_LAST_ACTIVE_AT, System.currentTimeMillis())
                    .apply()
            } catch (_: Exception) {}
        }

        private fun recentlyActive(context: Context): Boolean = try {
            System.currentTimeMillis() - bgPrefs(context)
                .getLong(KEY_LAST_ACTIVE_AT, 0L) < RESUME_WINDOW_MS
        } catch (_: Exception) { false }

        /**
         * CABIN-BG-RESUME-001 — metadata file WAV thu ngầm mới nhất (Phase A).
         * null khi capture đang chạy (chưa đóng file) hoặc không có file.
         * Dart nhận xong phải gọi [clearBackgroundResumeWav].
         */
        @Synchronized fun takeBackgroundResumeWav(context: Context): Map<String, Any?>? {
            if (isActiveCapture()) return null
            val dir = File(context.filesDir, BG_RESUME_DIR)
            val files = dir.listFiles { f -> f.name.endsWith(".wav") } ?: return null
            val newest = files.filter { it.length() > 44 }.maxByOrNull { it.lastModified() }
                ?: return null
            // P1-lite — journal JSONL ghép cặp với WAV (cùng timestamp gốc):
            // Dart revive nhập thành transcript của phiên hồi sinh.
            val journal = File(dir, newest.nameWithoutExtension + ".jsonl")
            return mapOf(
                "path" to newest.absolutePath,
                // WAV 16kHz mono 16-bit: data = tổng file - 44 header.
                "bytes" to (newest.length() - 44),
                "startedAtMs" to newest.lastModified(),
                "journal" to (if (journal.isFile && journal.length() > 0) journal.absolutePath else null),
            )
        }

        /** Dart đã nhận xong — dọn thư mục thu ngầm. */
        @Synchronized fun clearBackgroundResumeWav(context: Context) {
            try { File(context.filesDir, BG_RESUME_DIR).deleteRecursively() } catch (_: Exception) {}
        }
    }


    private val main = Handler(Looper.getMainLooper())
    @Volatile private var stopping = false
    @Volatile private var record: AudioRecord? = null
    private var projection: MediaProjection? = null
    private var worker: Thread? = null
    private var active = false
    private var ownerListener: Listener? = null

    /** CABIN-BG-RESUME-001 — sink WAV khi thu ngầm (Dart đã chết). */
    @Volatile private var headlessSink: HeadlessWavSink? = null

    /** Mốc byte gần nhất đã markActive (giữ cửa sổ hồi sinh luôn mới). */
    private var headlessMarkBytes = 0L

    /**
     * CABIN-BG-RESUME-001 P1-lite — STT native khi thu ngầm. Nạp model trên
     * worker thread (1–3s); null/đang nạp ⇒ PCM vẫn ghi WAV bình thường.
     */
    @Volatile private var headlessAsr: CabinHeadlessAsr? = null
    @Volatile private var headlessAsrLoading = false

    /** Bong bóng caption có đang bật trước khi Dart chết không. */
    private var overlayVisible = false

    /** P3 — TTS native đọc bản dịch; null khi tắt dubbing hoặc không có giọng. */
    @Volatile private var headlessTts: CabinNativeTts? = null

    /** P3 — TTS đang đọc ⇒ service ghi IM LẶNG vào WAV + bỏ qua ASR (feedback). */
    @Volatile private var headlessTtsSpeaking = false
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
        // CABIN-BG-RESUME-001 — sticky restart sau khi tiến trình bị giết giữa
        // phiên (vuốt tắt app): hiện thông báo hồi sinh thay vì im lặng chết.
        if (intent == null) {
            if (!recentlyActive(this)) { stopSelf(); return START_NOT_STICKY }
            startResumeForeground()
            return START_STICKY
        }
        if (intent.action == ACTION_ORPHAN) {
            // P1-lite — Dart chết nhưng tiến trình sống (FGS giữ): capture
            // TIẾP TỤC chạy ngầm + STT native cập nhật bong bóng — dùng được
            // khi ẩn app như bong bóng dịch; consent projection còn hiệu lực.
            if (active) {
                enterHeadlessMode()
            } else {
                // Capture chưa thật sự chạy (consent dialog còn treo) — không
                // giữ được gì: chuyển thông báo hồi sinh cho lần mở sau.
                startResumeForeground()
            }
            return START_STICKY
        }
        if (intent.action == ACTION_END_ORPHAN) {
            // Dart mở lại app yêu cầu dừng ngầm (đồng bộ: WAV + journal đóng
            // xong mới trả control cho Dart revive).
            teardownCapture()
            stopSelf()
            return START_NOT_STICKY
        }
        // CABIN-BG-RESUME-001 — Dart mở lại app và bắt đầu phiên mới khi
        // capture headless còn chạy: chiếm quyền (teardown nhưng GIỮ file WAV
        // đã thu cho reviveBackgroundSession) rồi chạy phiên mới bình thường.
        val takeover = intent.action == ACTION_START && active &&
            intent.getBooleanExtra(EXTRA_TAKEOVER, false)
        if (intent.action != ACTION_START || (active && !takeover)) return START_NOT_STICKY
        if (intent.action == ACTION_START) stopping = false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            fail("unsupported")
            return START_NOT_STICKY
        }
        @Suppress("DEPRECATION")
        val data = intent.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
        val id = intent.getLongExtra(EXTRA_REQUEST_ID, -1)
        if (!isCurrent(id)) { stopSelf(); return START_NOT_STICKY }
        val headless = intent.getBooleanExtra(EXTRA_HEADLESS, false)
        // Headless không có Flutter listener (Dart đã chết) — chỉ cần consent
        // mới + quyền RECORD_AUDIO (bắt buộc cho AudioPlaybackCapture).
        if (data == null || resultCode != Activity.RESULT_OK ||
            (!headless && listener == null) ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            fail("permission_or_consent")
            return START_NOT_STICKY
        }
        ownerListener = listener
        if (headless) {
            // P1-lite — consent từ thông báo hồi sinh (listener null ⇒ headless):
            // sink WAV + STT native như trạng thái orphan sau ACTION_ORPHAN.
            enterHeadlessMode()
        }
        markActive(this)
        try {
            // Android 14 requires a user-granted token before starting the
            // mediaProjection FGS, and that FGS before getMediaProjection.
            startCaptureForeground(headless)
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
            if (ownerListener != null) ownerListener?.onStarted()
            worker = Thread({ readLoop(recorder) }, "cabin-playback-capture").also { it.start() }
        } catch (_: Exception) {
            fail("capture_failed")
        }
        return START_STICKY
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
                    val sink = headlessSink
                    if (target == null) {
                        // CABIN-BG-RESUME-001 — thu ngầm: PCM ghi WAV; hết Flutter
                        // listener là bình thường trong trạng thái headless.
                        if (sink == null) {
                            main.post { stopSelf() }
                            return
                        }
                        if (headlessTtsSpeaking) {
                            // P3 — app đang TTS native: ghi IM LẶNG vào WAV
                            // (giữ nguyên độ dài/offset khớp journal) + KHÔNG
                            // feed ASR — chống feedback tiếng app tự đọc,
                            // khớp gateCabinSystemPcm(mute:) của đường live.
                            sink.write(ByteArray(count), count)
                        } else {
                            sink.write(buffer, count)
                            // P1-lite — STT native trên luồng đọc (worker):
                            // decode nhanh hơn realtime ⇒ không cần thread riêng.
                            try { headlessAsr?.feed(buffer, count) } catch (_: Exception) {}
                        }
                        // Cửa sổ hồi sinh phải luôn "mới" khi thu ngầm dài:
                        // đánh dấu lại mỗi ~30 giây audio (960 kB @32 kB/s).
                        if (sink.dataBytes > headlessMarkBytes) {
                            headlessMarkBytes = sink.dataBytes + 960_000L
                            markActive(applicationContext)
                        }
                        if (sink.dataBytes > HEADLESS_MAX_BYTES) {
                            main.post {
                                teardownCapture()
                                startResumeForeground()
                                stopSelf()
                            }
                            return
                        }
                    } else if (listener !== target) {
                        main.post { stopSelf() }
                        return
                    } else {
                        target.onPcm(buffer.copyOf(count))
                    }
                }
            }
        } catch (_: Exception) {
            if (!stopping) main.post { fail("read_failed") }
        }
    }

    private fun fail(code: String) {
        if (stopping) return
        (ownerListener ?: listener)?.onError(code)
        if (ownerListener == null && listener == null) {
            // Thu ngầm lỗi (consent chết, projection bị thu hồi) — chuyển sang
            // thông báo hồi sinh thay vì nhảy thông báo lỗi lên người dùng.
            try { teardownCapture() } catch (_: Exception) {}
            try { startResumeForeground() } catch (_: Exception) {}
        }
        stopSelf()
    }

    private fun startCaptureForeground(headless: Boolean = false) {
        CabinSystemAudioService.isIdleResume = false
        CabinSystemAudioService.isHeadlessCapture = headless
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel(CHANNEL,
            getString(R.string.cabin_audio_channel), NotificationManager.IMPORTANCE_LOW))
        val stop = PendingIntent.getService(this, NOTIFICATION,
            Intent(this, CabinSystemAudioService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val body = getString(if (headless) R.string.cabin_audio_headless_body
            else R.string.cabin_audio_notification_body)
        val notification = Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(getString(R.string.cabin_audio_notification_title))
            .setContentText(body)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, getString(R.string.cabin_audio_stop), stop).build())
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION, notification)
        }
    }

    /**
     * CABIN-BG-RESUME-001 — thông báo «Chạm để tiếp tục thu»: ném lên khi
     * Flutter chết giữa phiên hoặc sticky restart. Bấm vào nở
     * CabinCaptureRequestActivity xin consent MỚI mà không cần mở app.
     *
     * Android 14+ từ chối startForeground(type mediaProjection) khi không có
     * consent MỚI trong tiến trình này — trạng thái hồi sinh dùng specialUse
     * (manifest khai báo cả hai type, xem AndroidManifest).
     */
    private fun startResumeForeground() {
        CabinSystemAudioService.isIdleResume = true
        CabinSystemAudioService.isHeadlessCapture = false
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel(CHANNEL,
            getString(R.string.cabin_audio_channel), NotificationManager.IMPORTANCE_LOW))
        val resume = PendingIntent.getActivity(this, NOTIFICATION,
            Intent(this, CabinCaptureRequestActivity::class.java)
                // CABIN-BG-RESUME-001 — request ID MỚI để consent là hợp lệ
                // (isCurrent) sau khi tiến trình chết đã huỷ request cũ.
                .putExtra(EXTRA_REQUEST_ID, CabinSystemAudioService.newRequest())
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val dismiss = PendingIntent.getService(this, NOTIFICATION + 1,
            Intent(this, CabinSystemAudioService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(getString(R.string.cabin_audio_notification_title))
            .setContentText(getString(R.string.cabin_audio_resume_action))
            .setOngoing(true)
            .setContentIntent(resume)
            .addAction(Notification.Action.Builder(null,
                getString(R.string.cabin_audio_resume_action), resume).build())
            .addAction(Notification.Action.Builder(null,
                getString(R.string.cabin_audio_stop), dismiss).build())
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION, notification)
        }
    }

    /** Dừng capture + đóng WAV ngầm nhưng KHÔNG stopSelf (cho trạng thái IDLE). */
    private fun teardownCapture() {
        CabinSystemAudioService.isHeadlessCapture = false
        // Ngắt luồng đọc TRƯỚC khi thả AudioRecord: blocking read trả lỗi,
        // và `stopping` chặn fail() của vòng lặp cũ đè lên listener MỚI
        // (takeover từ Dart). Join có trần 500 ms — read đã được giải phóng.
        stopping = true
        val w = worker
        worker = null
        try { record?.stop() } catch (_: Exception) {}
        try { record?.release() } catch (_: Exception) {}
        record = null
        try { headlessAsr?.close() } catch (_: Exception) {}
        headlessAsr = null
        headlessAsrLoading = false
        try { headlessTts?.shutdown() } catch (_: Exception) {}
        headlessTts = null
        headlessTtsSpeaking = false
        try { headlessSink?.close() } catch (_: Exception) {}
        headlessSink = null
        try { overlay.hide() } catch (_: Exception) {}
        overlayVisible = false
        try { projection?.unregisterCallback(projectionCallback) } catch (_: Exception) {}
        try { projection?.stop() } catch (_: Exception) {}
        projection = null
        ownerListener = null
        active = false
        if (runningService === this) runningService = null
        try { w?.join(500) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
    }

    /**
     * P1-lite — chuyển sang thu ngầm: PCM→WAV (sink) + STT native (journal +
     * bong bóng caption). Capture KHÔNG dừng — consent projection còn hiệu
     * lực trong tiến trình, audio không bị đứt quãng.
     */
    private fun enterHeadlessMode() {
        ownerListener = null
        if (headlessSink == null) {
            headlessSink = HeadlessWavSink(File(filesDir, BG_RESUME_DIR))
            headlessMarkBytes = 0L
        }
        ensureHeadlessAsr()
        CabinSystemAudioService.isHeadlessCapture = true
        updateOrphanNotification()
    }

    private fun ensureHeadlessAsr() {
        if (headlessAsr != null || headlessAsrLoading) return
        val sink = headlessSink ?: return
        val journal = File(File(filesDir, BG_RESUME_DIR),
            sink.file.nameWithoutExtension + ".jsonl")
        headlessAsrLoading = true
        Thread({
            // P2 — dịch native ML Kit (nguồn→đích theo config); null = trùng
            // ngôn ngữ / thiếu GMS / không hỗ trợ ⇒ caption chỉ nguồn.
            val config = CabinHeadlessAsr.readHeadlessConfig(filesDir)
            val sourceLang = config?.optString("language", "vi") ?: "vi"
            val targetLang = config?.optString("targetLang", "en") ?: "en"
            val translator = CabinNativeTranslate.create(sourceLang, targetLang)
            translator?.ensureModel()
            // P3 — TTS native CHỈ khi user bật dubbing (đọc bản dịch). Khởi
            // tạo trên MAIN thread (TextToSpeech bind vào Looper) qua latch.
            val wantTts = config?.optBoolean("tts", false) ?: false
            val tts = if (wantTts) awaitNativeTts(targetLang) else null
            headlessTts = tts
            val asr = CabinHeadlessAsr.fromConfigFile(
                filesDir, journal,
                onPartial = { text ->
                    main.post { if (overlayVisible) overlay.setCaption(text) }
                },
                onPair = { source, target ->
                    main.post {
                        if (overlayVisible) {
                            overlay.setCaption(
                                if (target.isBlank()) source else "$source\n$target")
                        }
                    }
                },
                translator = translator,
                tts = tts,
            )
            if (asr == null) {
                // Không có model STT: dịch/TTS cũng không có đầu vào — dọn.
                translator?.close()
                tts?.shutdown()
                headlessTts = null
            }
            headlessAsr = asr
            headlessAsrLoading = false
        }, "cabin-headless-asr-init").start()
    }

    /** P3 — khởi tạo TextToSpeech trên main thread, worker chờ tối đa 2s. */
    private fun awaitNativeTts(languageTag: String): CabinNativeTts? {
        val holder = arrayOfNulls<CabinNativeTts>(1)
        val latch = java.util.concurrent.CountDownLatch(1)
        main.post {
            holder[0] = try {
                CabinNativeTts(this, languageTag) { speaking ->
                    headlessTtsSpeaking = speaking
                }
            } catch (_: Throwable) { null }
            latch.countDown()
        }
        try { latch.await(2, java.util.concurrent.TimeUnit.SECONDS) } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
        }
        return holder[0]
    }

    /**
     * P1-lite — cập nhật thông báo sang trạng thái «đang thu ngầm»: tap mở
     * lại app (không xin consent lại — capture vẫn chạy), action Dừng kết thúc.
     */
    private fun updateOrphanNotification() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel(CHANNEL,
            getString(R.string.cabin_audio_channel), NotificationManager.IMPORTANCE_LOW))
        val openApp = PendingIntent.getActivity(this, NOTIFICATION + 2,
            packageManager.getLaunchIntentForPackage(packageName)?.setFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK) ?: Intent(),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, NOTIFICATION,
            Intent(this, CabinSystemAudioService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(getString(R.string.cabin_audio_notification_title))
            .setContentText(getString(R.string.cabin_audio_headless_body))
            .setOngoing(true)
            .setContentIntent(openApp)
            .addAction(Notification.Action.Builder(null,
                getString(R.string.cabin_audio_open_app), openApp).build())
            .addAction(Notification.Action.Builder(null,
                getString(R.string.cabin_audio_stop), stop).build())
            .build()
        // Service đã nở FGS type mediaProjection từ startCaptureForeground —
        // chỉ cập nhật nội dung thông báo, KHÔNG startForeground lại.
        manager.notify(NOTIFICATION, notification)
    }


    private fun showOverlay() {
        overlayVisible = true
        overlay.show()
    }
    private fun setCaption(value: String) = overlay.setCaption(value)

    override fun onDestroy() {
        stopping = true
        CabinSystemAudioService.isIdleResume = false
        CabinSystemAudioService.isHeadlessCapture = false
        if (runningService === this) runningService = null
        overlay.hide()
        try { headlessAsr?.close() } catch (_: Exception) {}
        headlessAsr = null
        try { headlessTts?.shutdown() } catch (_: Exception) {}
        headlessTts = null
        headlessTtsSpeaking = false
        try { record?.stop() } catch (_: Exception) {}
        try { worker?.join(1000) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
        try { record?.release() } catch (_: Exception) {}
        record = null
        try { headlessSink?.close() } catch (_: Exception) {}
        headlessSink = null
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

/**
 * CABIN-BG-RESUME-001 — sink WAV cho thu ngầm (Dart đã chết): PCM 16 kHz mono
 * 16-bit ghi thẳng vào file. Header ghi TRƯỚC với data=0 (giữ chỗ 44 byte) —
 * Dart tự sửa header theo chiều dài thật trên đĩa khi nhận
 * (CabinWavWriter.repairHeader), nên tiến trình chết ở bất kỳ đâu cũng để lại
 * một file WAV chữa được thay vì vứt sạch âm thanh đã thu.
 */
class HeadlessWavSink(dir: File) {
    // CABIN-BG-RESUME-001 — tên riêng theo thời điểm bắt đầu: nhiều lần thu
    // ngầm KHÔNG đè mất bản ngầm trước đó chưa kịp import (Dart lấy file mới
    // nhất theo lastModified).
    val file = File(dir, "cabin_headless_" + System.currentTimeMillis() + ".wav")
    private val out: RandomAccessFile
    var dataBytes = 0L
        private set

    init {
        dir.mkdirs()
        // Dọn bản ngầm cũ hơn 7 ngày — quá lâu thì không còn phiên để gắn lại.
        val cutoff = System.currentTimeMillis() - 7L * 24 * 60 * 60 * 1000
        dir.listFiles()?.forEach { old ->
            if (old.isFile && old.lastModified() < cutoff) old.delete()
        }
        out = RandomAccessFile(file, "rw")
        out.setLength(0)
        out.write(header(0))
    }

    fun write(data: ByteArray, count: Int) {
        out.write(data, 0, count)
        dataBytes += count
    }

    fun close() {
        try {
            // Byte lẻ cuối bị cắt bớt rồi mới chốt header (PCM 16-bit).
            var bytes = dataBytes
            if (bytes % 2 != 0L) bytes -= 1
            out.setLength(44 + bytes)
            out.seek(0)
            out.write(header(bytes))
        } catch (_: Exception) {} finally {
            try { out.close() } catch (_: Exception) {}
        }
    }

    private fun header(dataBytes: Long): ByteArray {
        val h = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        fun ascii(offset: Int, s: String) {
            for (i in s.indices) h.put(offset + i, s[i].code.toByte())
        }
        ascii(0, "RIFF")
        h.putInt(4, (36 + dataBytes).toInt())
        ascii(8, "WAVE")
        ascii(12, "fmt ")
        h.putInt(16, 16)        // chunk fmt = 16
        h.putShort(20, 1)       // PCM
        h.putShort(22, 1)       // mono
        h.putInt(24, 16000)     // sample rate
        h.putInt(28, 32000)     // byte rate = 16000 * 1 * 16 / 8
        h.putShort(32, 2)       // block align
        h.putShort(34, 16)      // bits per sample
        ascii(36, "data")
        h.putInt(40, dataBytes.toInt())
        return h.array()
    }
}
