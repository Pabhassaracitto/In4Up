package com.in4up.screentranslate

import android.app.ActivityOptions
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.in4up.R
import java.io.File
import kotlin.math.abs
import kotlin.math.roundToInt

// PLAN-065 S3 — Quick Preview: thẻ kính nổi trên app khác (Android overlay).
//
// Khi người dùng mở file PDF/Office bằng In4Up lúc app đang Ở NỀN (app đã chạy,
// intent VIEW/SEND đi đường warm `onNewIntent`), thay vì kéo In4Up lên trước
// rồi vào reader ngay, service này giơ một thẻ kính ở đáy màn hình lên TRÊN app
// nguồn (Gmail, Files, Zalo…) — đúng khuôn bong bóng dịch màn hình:
// TYPE_APPLICATION_OVERLAY + foreground service `specialUse` + tự gỡ khi quyền
// overlay bị thu hồi giữa chừng. Vuốt lên / chạm thẻ = mở đúng reader qua
// MainActivity (ACTION_OPEN → kênh `in4up/files` → PSRC-222 router, không nẻo
// tắt riêng). Vuốt xuống / nút đóng = tắt thẻ, không mở gì.
//
// Luật cứng (INV của lát):
//  - Thiếu quyền SYSTEM_ALERT_WINDOW ⇒ KHÔNG hiện thẻ. Mọi điểm gọi đều rơi về
//    đường mở thẳng hiện nay (MainActivity kiểm quyền trước khi gọi tới đây,
//    service kiểm lại lần hai — quyền có thể bị thu hồi giữa hai lần kiểm).
//  - KHÔNG bao giờ tự xin quyền: không mở Settings, không toast dọa. Thẻ vắng
//    lặng là đúng thiết kế.
//  - Chỉ nhận PDF/Office (pdf, docx, pptx + biến thể) — đúng phạm vi prompt.
//    Danh sách đuôi phải KHỚP `QuickPreviewGate.documentExtensions` phía Dart
//    (có invariant test khoá hai bên).
//  - Xem trước trang đầu chỉ khi lấy ĐƯỢC RẺ: PdfRenderer của Android vẽ trang
//    0 thu nhỏ trong một luồng nền. Lỗi/rỗng/sai định dạng ⇒ thẻ hiện nhãn đuôi
//    tệp thay thumbnail. Office không có renderer rẻ trong framework nên chỉ
//    có nhãn — không dựng engine thứ hai ở đây.
//
// Phần này CHƯA được nghiệm thu trên máy thật trong sandbox (không có thiết bị):
// hành vi overlay trên app khác, PendingIntent mở activity từ nền và PdfRenderer
// trên PDF thật là nợ QA máy thật — xem báo cáo lát PLAN-065-S3.
class QuickPreviewOverlayService : Service() {

    companion object {
        const val ACTION_SHOW = "com.in4up.quickpreview.SHOW"
        const val ACTION_DISMISS = "com.in4up.quickpreview.DISMISS"

        /**
         * Thẻ bấm/vuốt lên ⇒ mở MainActivity bằng action này (khác hẳn
         * ACTION_VIEW của hệ thống để MainActivity phân biệt với intent tệp
         * từ ngoài: đường này đi thẳng vào PSRC-222 router bằng payload đã
         * bền hoá sẵn ở `in4up_incoming`, không chép lại từ content://).
         */
        const val ACTION_OPEN = "com.in4up.quickpreview.OPEN"

        const val EXTRA_LOCAL_PATH = "localPath"
        const val EXTRA_DISPLAY_NAME = "displayName"
        const val EXTRA_MIME_TYPE = "mimeType"
        const val EXTRA_ORIGINAL_URI = "originalUri"

        /**
         * Đuôi tệp được giơ thẻ: PDF + Office đọc được qua PSRC-222 router
         * (.docx → textDocument, .pptx và biến thể → slides). PHẢI khớp danh
         * sách phía Dart trong `QuickPreviewGate.documentExtensions`.
         */
        val DOCUMENT_EXTENSIONS: Set<String> = setOf(
            "pdf", "docx", "pptx", "pptm", "ppsx", "potx", "potm",
        )

        private const val CHANNEL_ID = "in4up_quick_preview"
        private const val NOTIFICATION_ID = 0x5C31
        private const val REQ_OPEN = 0x5C32

        private const val MAIN_ACTIVITY_CLASS = "com.in4up.MainActivity"

        /** Ngưỡng vuốt (px tĩnh theo dp ở dưới) coi là ra lệnh mở/tắt thẻ. */
        private const val SWIPE_THRESHOLD_DP = 64

        /** Dịch chuyển tối đa coi như "chạm" (mở thẻ) thay vì vuốt dở dang. */
        private const val TAP_SLOP_DP = 12

        @Volatile
        var isShowing: Boolean = false
            private set

        /** Quyền overlay — cùng một nguồn với bong bóng dịch
         *  (`ScreenTranslateService.hasOverlayPermission`). */
        fun hasOverlayPermission(context: Context): Boolean =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                Settings.canDrawOverlays(context)

        fun isDocumentDisplayName(displayName: String): Boolean {
            val ext = displayName.substringAfterLast('.', "")
                .lowercase()
                .takeIf { it.isNotEmpty() } ?: return false
            return ext in DOCUMENT_EXTENSIONS
        }

        /**
         * Giơ thẻ từ một Activity đang foreground (MainActivity lúc nhận intent
         * warm, hoặc plugin khi Dart gọi) — khởi động foreground service từ
         * foreground là hợp lệ trên mọi API. Trả false ⇒ nơi gọi MỞ THẲNG như
         * hiện nay (đúng INV: thiếu quyền thì tính năng tự ẩn).
         */
        fun startFromActivity(
            context: Context,
            localPath: String,
            displayName: String,
            mimeType: String?,
            originalUri: String?,
        ): Boolean {
            if (localPath.isBlank() || displayName.isBlank()) return false
            if (!isDocumentDisplayName(displayName)) return false
            if (!hasOverlayPermission(context)) return false
            val intent = Intent(context, QuickPreviewOverlayService::class.java).apply {
                action = ACTION_SHOW
                putExtra(EXTRA_LOCAL_PATH, localPath)
                putExtra(EXTRA_DISPLAY_NAME, displayName)
                putExtra(EXTRA_MIME_TYPE, mimeType)
                putExtra(EXTRA_ORIGINAL_URI, originalUri)
            }
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (e: Exception) {
                // Android 12+ chặn startForegroundService từ nền khi activity
                // không còn foreground thật (race hiếm) — rơi về mở thẳng.
                e.printStackTrace()
                false
            }
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())

    private var windowManager: WindowManager? = null
    private var cardView: View? = null
    private var cardParams: WindowManager.LayoutParams? = null
    private var thumbImage: ImageView? = null

    private var localPath: String = ""
    private var displayName: String = ""
    private var mimeType: String? = null
    private var originalUri: String? = null

    private var gestureConsumed = false
    private var removingCard = false

    // Trạng thái vuốt của thẻ đang giơ (chỉ một thẻ tồn tại tại một thời điểm).
    private var gestureDownY = 0f
    private var gestureBaseY = 0

    // ── Tự gỡ thẻ khi quyền overlay bị thu hồi giữa phiên ─────────────
    // Khuôn của overlayDetachListener trong ScreenTranslateService: hệ thống
    // gỡ view khỏi cửa sổ; ở đây chỉ kết luận "thu hồi quyền" khi
    // canDrawOverlays đã là false thật. Mọi đường tự gỡ của service đều đặt
    // `removingCard` trước để listener không tự kích hoạt lại.
    private val cardDetachListener = object : View.OnAttachStateChangeListener {
        override fun onViewAttachedToWindow(v: View) = Unit

        override fun onViewDetachedFromWindow(v: View) {
            if (removingCard) return
            if (hasOverlayPermission(this@QuickPreviewOverlayService)) {
                // Bị gỡ vì lý do khác (đổi cấu hình, ROM dọn cửa sổ) — không
                // kết luận thu hồi quyền; chỉ dọn tham chiếu chết.
                cardView = null
                cardParams = null
                thumbImage = null
                return
            }
            android.util.Log.w(
                "In4UpQuickPreview",
                "card detaches + mất quyền overlay ⇒ tự gỡ thẻ, dừng service",
            )
            mainHandler.post { teardownSelf() }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_SHOW -> {
                val path = intent.getStringExtra(EXTRA_LOCAL_PATH).orEmpty()
                val name = intent.getStringExtra(EXTRA_DISPLAY_NAME).orEmpty()
                if (path.isBlank() || name.isBlank() ||
                    !hasOverlayPermission(this)
                ) {
                    // Thiếu quyền giữa hai lần kiểm (hoặc payload rỗng):
                    // không hiện gì, không xin quyền — dừng lặng.
                    stopSelf()
                    return START_NOT_STICKY
                }
                localPath = path
                displayName = name
                mimeType = intent.getStringExtra(EXTRA_MIME_TYPE)
                originalUri = intent.getStringExtra(EXTRA_ORIGINAL_URI)
                createNotificationChannel()
                startForegroundCompat()
                showCard()
                loadThumbnailAsync()
                isShowing = true
                return START_STICKY
            }

            ACTION_DISMISS -> {
                teardownSelf()
                return START_NOT_STICKY
            }

            else -> {
                // Hệ thống hồi sinh service với intent null/rỗng: không còn dữ
                // liệu tệp nào để giơ thẻ ⇒ dừng, đừng hiện thẻ rỗng.
                stopSelf()
                return START_NOT_STICKY
            }
        }
    }

    override fun onDestroy() {
        removeCardView()
        isShowing = false
        super.onDestroy()
    }

    // ── thẻ kính ────────────────────────────────────────────────────────

    private fun showCard() {
        if (!hasOverlayPermission(this)) {
            teardownSelf()
            return
        }
        // Thẻ cũ (tệp thứ hai tới khi thẻ đầu chưa tắt): gỡ trước, dựng mới.
        removeCardView()
        removingCard = false

        val wm = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            ?: return stopSelfQuietly()
        windowManager = wm

        val card = buildCardView()
        val horizontalMargin = dp(16)
        val widthPx = (resources.displayMetrics.widthPixels - horizontalMargin * 2)
            .coerceAtLeast(dp(240))
        val params = WindowManager.LayoutParams(
            widthPx,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(20)
        }

        card.setOnTouchListener { view, event -> onCardTouch(view, params, event) }
        card.addOnAttachStateChangeListener(cardDetachListener)

        try {
            wm.addView(card, params)
            cardView = card
            cardParams = params
            updateNotification(displayName)
        } catch (e: Exception) {
            // Mất quyền giữa chừng hoặc ROM chặn TYPE_APPLICATION_OVERLAY:
            // không vỡ luồng mở file — service tự dừng, MainActivity đã lùi
            // về mở thẳng trước khi gọi tới đây không còn nữa nên ở đây chỉ
            // dừng lặng (file vẫn chờ ở in4up_incoming để người dùng mở lại).
            e.printStackTrace()
            cardView = null
            cardParams = null
            stopSelf()
        }
    }

    private fun buildCardView(): LinearLayout {
        val padding = dp(14)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(padding, dp(12), dp(8), dp(12))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(22).toFloat()
                // Kính tối bán trong suốt: đọc được chữ trên mọi app nguồn mà
                // vẫn thấy app phía dưới — tương đương thị giác với glass token
                // phía Dart, nhưng cửa sổ overlay từ service không chứa được
                // widget Flutter của engine UI nên màu khai tại chỗ ở đây.
                setColor(Color.argb(228, 16, 22, 30))
                setStroke(dp(1), Color.argb(96, 255, 255, 255))
            }
            elevation = dp(8).toFloat()
        }

        // Cột thumbnail: ảnh trang đầu (PDF) hoặc nhãn đuôi tệp.
        val thumbBox = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(54), dp(68))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(10).toFloat()
                setColor(Color.argb(38, 255, 255, 255))
            }
        }
        val extLabel = TextView(this).apply {
            text = displayName.substringAfterLast('.', "").uppercase().take(5)
            setTextColor(Color.WHITE)
            textSize = 13f
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        }
        val image = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        }
        thumbImage = image
        thumbBox.addView(extLabel)
        thumbBox.addView(image)

        val texts = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f,
            ).apply { marginStart = dp(14) }
        }
        val title = TextView(this).apply {
            text = displayName
            setTextColor(Color.WHITE)
            textSize = 15f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            maxLines = 2
            ellipsize = TextUtils.TruncateAt.END
        }
        val hint = TextView(this).apply {
            text = getString(R.string.quick_preview_open_hint)
            setTextColor(Color.argb(205, 255, 255, 255))
            textSize = 12f
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        texts.addView(title)
        texts.addView(hint)

        val close = TextView(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            textSize = 17f
            gravity = Gravity.CENTER
            contentDescription = getString(R.string.quick_preview_close)
            layoutParams = LinearLayout.LayoutParams(dp(48), dp(48))
            setOnClickListener { dismissCard() }
        }

        root.addView(thumbBox)
        root.addView(texts)
        root.addView(close)
        return root
    }

    /**
     * Vuốt lên = mở reader (đúng cử chỉ Quick Preview), vuốt xuống = tắt thẻ,
     * chạm = mở. Ngưỡng theo dp; thả tay giữa chừng thì thẻ trượt về vị trí cũ.
     */
    private fun onCardTouch(
        view: View,
        params: WindowManager.LayoutParams,
        event: MotionEvent,
    ): Boolean {
        val wm = windowManager ?: return false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                gestureConsumed = false
                gestureDownY = event.rawY
                gestureBaseY = params.y
                return true
            }

            MotionEvent.ACTION_MOVE -> {
                if (gestureConsumed) return true
                val dy = event.rawY - gestureDownY
                val threshold = dp(SWIPE_THRESHOLD_DP).toFloat()
                when {
                    dy <= -threshold -> {
                        gestureConsumed = true
                        openReaderFromCard()
                    }

                    dy >= threshold -> {
                        gestureConsumed = true
                        dismissCard()
                    }

                    else -> {
                        // Đi theo ngón tay: vuốt lên thì thẻ lên (gravity
                        // BOTTOM nên y lớn hơn = gần đỉnh màn hình hơn).
                        params.y = (gestureBaseY - dy).roundToInt()
                            .coerceIn(dp(8), resources.displayMetrics.heightPixels)
                        try {
                            wm.updateViewLayout(view, params)
                        } catch (e: Exception) {
                            e.printStackTrace()
                        }
                    }
                }
                return true
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                if (gestureConsumed) return true
                val dy = event.rawY - gestureDownY
                if (event.actionMasked == MotionEvent.ACTION_UP &&
                    abs(dy) <= dp(TAP_SLOP_DP)
                ) {
                    openReaderFromCard()
                    return true
                }
                params.y = gestureBaseY
                try {
                    wm.updateViewLayout(view, params)
                } catch (e: Exception) {
                    e.printStackTrace()
                }
                return true
            }
        }
        return true
    }

    // ── mở reader / tắt thẻ ─────────────────────────────────────────────

    /**
     * Intent mở MainActivity bằng TÊN LỚP thay vì `MainActivity::class.java`:
     * lane biên dịch Kotlin của screentranslate (android-screen-translate-
     * compile.yml) chỉ biên dịch thư mục này với stub Flutter/R — tham chiếu
     * cứng tới MainActivity sẽ vỡ lane đó. Tên lớp là hợp đồng ổn định của
     * activity duy nhất trong manifest (đã có invariant test khoá).
     */
    private fun mainActivityIntent(): Intent =
        Intent().setClassName(packageName, MAIN_ACTIVITY_CLASS)

    private fun dismissCard() {
        teardownSelf()
    }

    private fun openReaderFromCard() {
        val intent = mainActivityIntent().apply {
            action = ACTION_OPEN
            putExtra(EXTRA_LOCAL_PATH, localPath)
            putExtra(EXTRA_DISPLAY_NAME, displayName)
            putExtra(EXTRA_MIME_TYPE, mimeType)
            putExtra(EXTRA_ORIGINAL_URI, originalUri)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }
        // Android 10+ chặn startActivity từ nền. Thẻ do người dùng chạm là
        // tín hiệu của user nhưng KHÔNG tự được miễn chặn nên đi đường
        // PendingIntent + opt-in BAL ở API 34+ — đúng helper của bong bóng
        // dịch màn hình (gồm cả bài học FLAG_MUTABLE ở API 34).
        var sent = false
        try {
            backgroundActivityPendingIntent(intent).send()
            sent = true
        } catch (e: Exception) {
            e.printStackTrace()
        }
        if (!sent) {
            try {
                startActivity(intent)
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
        teardownSelf()
    }

    private fun backgroundActivityOptions(): android.os.Bundle? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ActivityOptions.makeBasic()
                .setPendingIntentBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                )
                .toBundle()
        } else {
            null
        }

    private fun backgroundActivityPendingIntent(intent: Intent): PendingIntent =
        PendingIntent.getActivity(
            this,
            REQ_OPEN,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
            backgroundActivityOptions(),
        )

    // ── thumbnail trang đầu (PDF, chỉ khi rẻ) ───────────────────────────

    private fun loadThumbnailAsync() {
        val path = localPath
        val ext = path.substringAfterLast('.', "").lowercase()
        if (ext != "pdf") return
        Thread {
            val bitmap = renderFirstPageThumbnail(path)
            if (bitmap != null) {
                mainHandler.post {
                    // Thẻ có thể đã bị thay bằng tệp khác trong lúc render.
                    if (isShowing && localPath == path) {
                        thumbImage?.setImageBitmap(bitmap)
                    } else {
                        bitmap.recycle()
                    }
                }
            }
        }.start()
    }

    private fun renderFirstPageThumbnail(path: String): Bitmap? {
        var pfd: ParcelFileDescriptor? = null
        var renderer: PdfRenderer? = null
        var page: PdfRenderer.Page? = null
        return try {
            val file = File(path)
            if (!file.canRead()) return null
            pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            renderer = PdfRenderer(pfd)
            if (renderer.pageCount < 1) return null
            page = renderer.openPage(0)
            val targetWidthPx = dp(160)
            val scale = targetWidthPx.toFloat() / page.width.coerceAtLeast(1)
            val widthPx = targetWidthPx.coerceAtLeast(1)
            val heightPx = (page.height * scale).roundToInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
            bitmap.eraseColor(Color.WHITE)
            val matrix = Matrix().apply { setScale(scale, scale) }
            page.render(bitmap, Rect(0, 0, widthPx, heightPx), matrix, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            bitmap
        } catch (e: Throwable) {
            // PDF hỏng/mã hoá/quá lạ: không có thumbnail thì hiện nhãn đuôi —
            // không phải lỗi của luồng mở file.
            e.printStackTrace()
            null
        } finally {
            try {
                page?.close()
            } catch (_: Throwable) {
            }
            try {
                renderer?.close()
            } catch (_: Throwable) {
            }
            try {
                pfd?.close()
            } catch (_: Throwable) {
            }
        }
    }

    // ── vòng đời / gỡ thẻ ───────────────────────────────────────────────

    private fun removeCardView() {
        val view = cardView ?: return
        removingCard = true
        try {
            view.removeOnAttachStateChangeListener(cardDetachListener)
        } catch (_: Throwable) {
        }
        try {
            windowManager?.removeView(view)
        } catch (_: Throwable) {
        }
        cardView = null
        cardParams = null
        thumbImage = null
        removingCard = false
    }

    private fun teardownSelf() {
        isShowing = false
        removeCardView()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun stopSelfQuietly() {
        isShowing = false
        stopSelf()
    }

    private fun overlayWindowType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    // ── thông báo foreground ────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.quick_preview_channel),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            setShowBadge(false)
            enableVibration(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(text: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val openIntent = mainActivityIntent().apply {
            action = ACTION_OPEN
            putExtra(EXTRA_LOCAL_PATH, localPath)
            putExtra(EXTRA_DISPLAY_NAME, displayName)
            putExtra(EXTRA_MIME_TYPE, mimeType)
            putExtra(EXTRA_ORIGINAL_URI, originalUri)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }
        try {
            builder.setContentIntent(backgroundActivityPendingIntent(openIntent))
        } catch (e: Exception) {
            e.printStackTrace()
        }
        return builder
            .setContentTitle(getString(R.string.quick_preview_title))
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setOngoing(true)
            .setAutoCancel(false)
            .build()
    }

    private fun startForegroundCompat() {
        val notification = buildNotification(displayName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            } else {
                0
            }
            if (type == 0) {
                startForeground(NOTIFICATION_ID, notification)
            } else {
                startForeground(NOTIFICATION_ID, notification, type)
            }
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification(text: String) {
        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify(NOTIFICATION_ID, buildNotification(text))
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()
}
