package com.in4up.dictionary

import android.app.ActivityOptions
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.text.Editable
import android.text.InputFilter
import android.text.TextWatcher
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.in4up.MainActivity
import com.in4up.R
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import kotlin.math.abs
import kotlin.math.min

/** User-enabled overlay. The worker is read-only; no screen capture or clipboard. */
class DictionaryBubbleService : Service() {
    companion object {
        const val START = "com.in4up.dictionary.bubble.START"
        private const val STOP = "com.in4up.dictionary.bubble.STOP"
        private const val CHANNEL = "in4up_dictionary_bubble"
        private const val ID = 0x5D31
        @Volatile var isRunning = false
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private var localized: Context? = null
    private var engine: FlutterEngine? = null
    private var worker: MethodChannel? = null
    private var ready = false
    // The timeout hides stale UI, but does not cancel SQLite I/O. Do not queue
    // additional work while an earlier request is still outstanding.
    private var lookupInFlight = false
    private var bubble: TextView? = null
    private var panel: View? = null
    private var input: EditText? = null
    private var output: TextView? = null
    private var full: Button? = null
    private var generation = 0
    private var lastWord: String? = null
    private val windows get() = getSystemService(WINDOW_SERVICE) as WindowManager
    private fun dp(n: Int) = (n * resources.displayMetrics.density + 0.5f).toInt()
    private fun text(id: Int): String = (localized ?: this).getString(id)
    @Suppress("DEPRECATION")
    private fun overlayType() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) { stopSelf(); return START_NOT_STICKY }
        if (intent?.action != START || !Settings.canDrawOverlays(this)) {
            stopSelf(); return START_NOT_STICKY
        }
        if (isRunning) return START_NOT_STICKY
        try {
            val locale = Locale.forLanguageTag(intent.getStringExtra("locale") ?: "en")
            val config = Configuration(resources.configuration).apply { setLocale(locale) }
            localized = createConfigurationContext(config)
            showNotification()
            addBubble()
            createWorker()
            isRunning = true
        } catch (_: Exception) {
            Toast.makeText(this, text(R.string.dict_bubble_error), Toast.LENGTH_LONG).show()
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun showNotification() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL,
                text(R.string.dict_bubble_title), NotificationManager.IMPORTANCE_LOW))
        }
        val stop = PendingIntent.getService(this, 0, Intent(this, DictionaryBubbleService::class.java)
            .setAction(STOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(this, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(this)
        val notification = builder.setSmallIcon(android.R.drawable.ic_menu_search)
            .setContentTitle(text(R.string.dict_bubble_title))
            .setContentText(text(R.string.dict_bubble_notification))
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, text(R.string.dict_bubble_stop), stop).build())
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else startForeground(ID, notification)
    }

    private fun addBubble() {
        val label = TextView(localized ?: this).apply {
            text = "Aa"; textSize = 17f; gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            contentDescription = this@DictionaryBubbleService.text(R.string.dict_bubble_title)
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(0xff1769aa.toInt()) }
        }
        val params = WindowManager.LayoutParams(dp(56), dp(56),
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT).apply { gravity = Gravity.TOP or Gravity.START; x = dp(8); y = dp(140) }
        var downX = 0f; var downY = 0f; var startX = 0; var startY = 0; var dragged = false
        var inDismissZone = false
        label.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX; downY = event.rawY; startX = params.x; startY = params.y; dragged = false; inDismissZone = false; true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX; val dy = event.rawY - downY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) dragged = true
                    if (dragged) {
                        val metrics = resources.displayMetrics
                        params.x = (startX + dx.toInt()).coerceIn(0, (metrics.widthPixels - dp(56)).coerceAtLeast(0))
                        params.y = (startY + dy.toInt()).coerceIn(0, (metrics.heightPixels - dp(56)).coerceAtLeast(0))
                        val hoverBottom = event.rawY >= (metrics.heightPixels - dp(96))
                        if (hoverBottom != inDismissZone) {
                            inDismissZone = hoverBottom
                            label.text = if (inDismissZone) "✕" else "Aa"
                            label.background = GradientDrawable().apply {
                                shape = GradientDrawable.OVAL
                                setColor(if (inDismissZone) 0xffd32f2f.toInt() else 0xff1769aa.toInt())
                            }
                        }
                        try { windows.updateViewLayout(label, params) } catch (_: Exception) { stopSelf() }
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (dragged && inDismissZone) {
                        stopSelf()
                    } else if (!dragged) {
                        showPanel()
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    if (inDismissZone) {
                        inDismissZone = false
                        label.text = "Aa"
                        label.background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(0xff1769aa.toInt()) }
                    }
                    true
                }
                else -> false
            }
        }
        windows.addView(label, params)
        bubble = label
    }

    private fun createWorker() {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        val entry = DartExecutor.DartEntrypoint(loader.findAppBundlePath(),
            "package:in4up/features/dictionary/services/dict_bubble_entrypoint.dart", "dictionaryBubbleMain")
        val created = FlutterEngineGroup(applicationContext).createAndRunEngine(applicationContext, entry)
        engine = created
        worker = MethodChannel(created.dartExecutor.binaryMessenger, "in4up/dictionary_bubble/worker").also { channel ->
            channel.setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
                if (call.method == "ready") { ready = true; result.success(null) }
                else result.notImplemented()
            }
        }
    }

    private fun showPanel() {
        if (panel != null) return
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return }
        val context = localized ?: this
        val root = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable().apply { setColor(Color.WHITE); cornerRadius = dp(16).toFloat() }
        }
        val field = EditText(context).apply {
            hint = this@DictionaryBubbleService.text(R.string.dict_bubble_hint); isSingleLine = true
            filters = arrayOf(InputFilter.LengthFilter(128)); imeOptions = EditorInfo.IME_ACTION_SEARCH
        }
        val message = TextView(context).apply { setTextColor(Color.BLACK); textSize = 15f }
        val scroll = ScrollView(context).apply { addView(message) }
        val row = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
        val search = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_search) }
        val open = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_full); isEnabled = false }
        val close = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_close) }
        row.addView(search, LinearLayout.LayoutParams(0, -2, 1f))
        row.addView(open, LinearLayout.LayoutParams(0, -2, 1f))
        row.addView(close, LinearLayout.LayoutParams(0, -2, 1f))
        root.addView(field); root.addView(row); root.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
        val params = WindowManager.LayoutParams(
            min(resources.displayMetrics.widthPixels - dp(24), dp(420)),
            min(resources.displayMetrics.heightPixels - dp(80), dp(420)),
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT).apply {
                gravity = Gravity.CENTER
                softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
            }
        field.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                generation++; lastWord = null; open.isEnabled = false; message.text = ""
            }
            override fun afterTextChanged(s: Editable?) {}
        })
        search.setOnClickListener { lookup(field.text.toString()) }
        field.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_SEARCH) { lookup(field.text.toString()); true } else false
        }
        open.setOnClickListener { lastWord?.let { openFull(it) } }
        close.setOnClickListener { removePanel() }
        try {
            windows.addView(root, params); panel = root; input = field; output = message; full = open
        } catch (_: Exception) { Toast.makeText(this, text(R.string.dict_bubble_error), Toast.LENGTH_LONG).show() }
    }

    private fun lookup(word: String) {
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return }
        val resultView = output ?: return
        val trimmed = word.trim()
        lastWord = null; full?.isEnabled = false
        val seq = ++generation
        if (trimmed.isEmpty() || trimmed.codePointCount(0, trimmed.length) > 64) {
            resultView.text = text(R.string.dict_bubble_invalid); return
        }
        if (!ready || worker == null || lookupInFlight) { resultView.text = text(R.string.dict_bubble_wait); return }
        lookupInFlight = true
        resultView.text = text(R.string.dict_bubble_loading)
        handler.postDelayed({
            if (seq == generation && panel != null) {
                generation++; output?.text = text(R.string.dict_bubble_retry)
            }
        }, 15000)
        worker?.invokeMethod("lookup", trimmed, object : MethodChannel.Result {
            override fun success(value: Any?) {
                lookupInFlight = false
                if (seq != generation || panel == null) return
                val map = value as? Map<*, *> ?: run { resultView.text = text(R.string.dict_bubble_retry); return }
                val lines = (map["lines"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                val parts = mutableListOf<String>()
                if (map["invalidQuery"] == true) parts.add(text(R.string.dict_bubble_invalid))
                if (map["manifestError"] == true) parts.add(text(R.string.dict_bubble_retry))
                if (map["noDictionaries"] == true) parts.add(text(R.string.dict_bubble_no_dict))
                if (map["databaseError"] == true) parts.add(text(R.string.dict_bubble_db_error))
                parts.addAll(lines)
                if (map["incomplete"] == true) parts.add(text(R.string.dict_bubble_incomplete))
                if (parts.isEmpty()) parts.add(text(R.string.dict_bubble_no_result))
                resultView.text = parts.joinToString("\n\n")
                lastWord = trimmed; full?.isEnabled = true
                generation++ // prevent timeout changing a completed result
            }
            override fun error(code: String, message: String?, details: Any?) {
                lookupInFlight = false
                if (seq == generation && panel != null) { generation++; resultView.text = text(R.string.dict_bubble_retry) }
            }
            override fun notImplemented() { error("unavailable", null, null) }
        })
    }

    private fun openFull(word: String) {
        try {
            val uri = Uri.Builder().scheme("in4up").authority("dict").appendQueryParameter("w", word).build()
            val intent = Intent(this, MainActivity::class.java).setAction(Intent.ACTION_VIEW).setData(uri)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val options = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
                ActivityOptions.makeBasic().setPendingIntentBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED).toBundle() else null
            val pending = PendingIntent.getActivity(this, 1, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE, options)
            pending.send(this, 0, null, null, null, null, options)
        } catch (_: Exception) {
            Toast.makeText(this, text(R.string.dict_bubble_open_failed), Toast.LENGTH_LONG).show()
        }
    }

    private fun removePanel() {
        generation++; lastWord = null; input = null; output = null; full = null
        panel?.let { try { windows.removeView(it) } catch (_: Exception) {} }
        panel = null
    }

    override fun onDestroy() {
        isRunning = false; ready = false; handler.removeCallbacksAndMessages(null)
        removePanel()
        bubble?.let { try { windows.removeView(it) } catch (_: Exception) {} }
        bubble = null
        worker?.setMethodCallHandler(null); worker = null
        try { engine?.destroy() } catch (_: Exception) {}
        engine = null
        super.onDestroy()
    }
}
