package com.in4up.dictionary

import android.app.ActivityOptions
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.view.Display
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
        private const val LOOKUP_TIMEOUT_MS = 15_000L
        private const val PREFS = "in4up_dictionary_bubble"
        private const val KEY_POS_X = "pos_x"
        private const val KEY_POS_Y = "pos_y"
        // Only the resting position is remembered, never "running": the service
        // never auto-starts (START_NOT_STICKY) and always starts collapsed
        // (handle only), preserving an explicit opt-in/off.
        @Volatile var isRunning = false
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private var localized: Context? = null
    private var engine: FlutterEngine? = null
    private var worker: MethodChannel? = null
    private var ready = false
    // Finite-recovery request state (see DictBubbleLookupGuard): the timeout
    // does not merely hide stale UI — a worker that never calls back is
    // destroyed and recreated, and late callbacks from it are ignored. Do not
    // queue additional work while an earlier request is still outstanding.
    private val lookupGuard = DictBubbleLookupGuard()
    private val lookupInFlight: Boolean
        get() = lookupGuard.inFlight
    private var destroyed = false
    private var bubble: TextView? = null
    private var panel: View? = null
    private var input: EditText? = null
    private var output: TextView? = null
    private var full: Button? = null
    private var expandButton: Button? = null
    private var generation = 0
    private var lastWord: String? = null
    private var prefs: SharedPreferences? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var panelParams: WindowManager.LayoutParams? = null
    private var screenW = 0
    private var screenH = 0
    // "Meaning first, expand later" state (THƯ-50): the panel first shows the
    // headword/phonetic (only when the source provides one) and the first
    // entry's compact meaning, then expands to every entry's full line in
    // source order. Text is rendered verbatim — never re-ranked or merged.
    private data class BubbleEntry(
        val headword: String,
        val phonetic: String?,
        val source: String,
        val compact: String,
        val text: String,
    )
    private var resultEntries: List<BubbleEntry> = emptyList()
    private var resultPrefix: List<String> = emptyList()
    private var resultIncomplete = false
    private var meaningsExpanded = false
    private val windows get() = getSystemService(WINDOW_SERVICE) as WindowManager
    private val displayManager get() = getSystemService(DisplayManager::class.java)
    private fun dp(n: Int) = (n * resources.displayMetrics.density + 0.5f).toInt()
    private fun text(id: Int): String = (localized ?: this).getString(id)
    @Suppress("DEPRECATION")
    private fun overlayType() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        recomputeScreenSize()
        clampBubbleToBounds()
    }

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
            prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            // Recompute screen bounds first so restore/edge-snap uses fresh metrics.
            recomputeScreenSize()
            showNotification()
            addBubble()
            createWorker()
            beginDisplayMonitoring()
            isRunning = true
        } catch (_: Exception) {
            Toast.makeText(this, text(R.string.dict_bubble_error), Toast.LENGTH_LONG).show()
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
        override fun onDisplayChanged(displayId: Int) {
            if (displayId != Display.DEFAULT_DISPLAY) return
            recomputeScreenSize()
            clampBubbleToBounds()
        }
    }

    private fun beginDisplayMonitoring() {
        try { displayManager.registerDisplayListener(displayListener, handler) } catch (_: Exception) {}
    }

    /** Keep the handle inside the screen and clear of system bars after any
     *  rotation, resize, multiwindow change or inset (status/nav bar) update. */
    private fun recomputeScreenSize() {
        val size = android.graphics.Point()
        try {
            val display = displayManager.getDisplay(Display.DEFAULT_DISPLAY)
            display?.getRealSize(size)
        } catch (_: Exception) {
            size.set(resources.displayMetrics.widthPixels, resources.displayMetrics.heightPixels)
        }
        screenW = size.x
        screenH = size.y
        if (screenW <= 0) screenW = resources.displayMetrics.widthPixels
        if (screenH <= 0) screenH = resources.displayMetrics.heightPixels
        clampBubbleToBounds()
    }

    private fun safeTopInset(): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val insets = windows.currentWindowMetrics.windowInsets
                val t = insets.getInsetsIgnoringVisibility(
                    android.view.WindowInsets.Type.statusBars()).top
                return t
            } catch (_: Exception) {}
        }
        return 0
    }

    private fun safeBottomInset(): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val insets = windows.currentWindowMetrics.windowInsets
                val b = insets.getInsetsIgnoringVisibility(
                    android.view.WindowInsets.Type.navigationBars()).bottom
                return b
            } catch (_: Exception) {}
        }
        return 0
    }

    /** [minX, maxX, minY, maxY] for the 56dp handle, recomputed from the
     *  *current* screen size and system-bar insets on every call so rotation,
     *  resize, multiwindow and small screens never reuse stale bounds. */
    private fun bubbleBounds(): IntArray {
        val dim = dp(56)
        val minX = dp(8)
        val maxX = (screenW - dim - dp(8)).coerceAtLeast(minX)
        val minY = (safeTopInset() + dp(8)).coerceAtLeast(dp(8))
        val maxY = (screenH - dim - safeBottomInset() - dp(8)).coerceAtLeast(minY)
        return intArrayOf(minX, maxX, minY, maxY)
    }

    private fun clampBubbleToBounds() {
        val params = bubbleParams
        if (params != null) {
            val b = bubbleBounds()
            params.x = params.x.coerceIn(b[0], b[1])
            params.y = params.y.coerceIn(b[2], b[3])
            try { windows.updateViewLayout(bubble, params) } catch (_: Exception) {}
        }
        fitPanelToBounds()
    }

    /** Keep the centered panel on-screen after rotation/resize on small
     *  screens: shrink (never below a usable minimum) instead of clipping. */
    private fun panelTargetSize(): Pair<Int, Int> {
        val sw = if (screenW > 0) screenW else resources.displayMetrics.widthPixels
        val sh = if (screenH > 0) screenH else resources.displayMetrics.heightPixels
        val width = min(sw - dp(24), dp(420)).coerceIn(dp(160), dp(420))
        val availH = (sh - safeTopInset() - safeBottomInset() - dp(32)).coerceAtLeast(dp(160))
        val height = min(availH, dp(420)).coerceIn(dp(160), dp(420))
        return Pair(width, height)
    }

    private fun fitPanelToBounds() {
        val params = panelParams ?: return
        val view = panel ?: return
        val (w, h) = panelTargetSize()
        if (params.width != w || params.height != h) {
            params.width = w; params.height = h
            try { windows.updateViewLayout(view, params) } catch (_: Exception) {}
        }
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
        val dim = dp(56)
        val minX = dp(8)
        val maxX = (screenW - dim - dp(8)).coerceAtLeast(minX)
        val top = safeTopInset()
        val bottom = safeBottomInset()
        val minY = (top + dp(8)).coerceAtLeast(dp(8))
        val maxY = (screenH - dim - bottom - dp(8)).coerceAtLeast(minY)
        val savedX = (prefs?.getInt(KEY_POS_X, minX) ?: minX).coerceIn(minX, maxX)
        val savedY = (prefs?.getInt(KEY_POS_Y, minY) ?: minY).coerceIn(minY, maxY)
        val label = TextView(localized ?: this).apply {
            text = "Aa"; textSize = 17f; gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            contentDescription = this@DictionaryBubbleService.text(R.string.dict_bubble_title)
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(0xff1769aa.toInt()) }
            // Accessibility (TalkBack) activation path: the touch listener below
            // consumes real touches, while ACTION_CLICK from assistive tech
            // lands here — toggling the panel needs no drag at all.
            isClickable = true
            setOnClickListener {
                if (panel != null) removePanel() else showPanel()
            }
        }
        val params = WindowManager.LayoutParams(dim, dim,
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT).apply {
                gravity = Gravity.TOP or Gravity.START; x = savedX; y = savedY
            }
        bubbleParams = params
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
                        // Fresh bounds every move: rotation/resize mid-drag safe.
                        val b = bubbleBounds()
                        params.x = (startX + dx.toInt()).coerceIn(b[0], b[1])
                        params.y = (startY + dy.toInt()).coerceIn(b[2], b[3])
                        val hoverBottom = event.rawY >= (screenH - dp(96))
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
                    } else if (dragged) {
                        // Snap to the nearest vertical edge for a tidy collapsed
                        // handle, then persist the resting position.
                        val b = bubbleBounds()
                        params.x = if (params.x < (screenW / 2)) b[0] else b[1]
                        params.y = params.y.coerceIn(b[2], b[3])
                        try { windows.updateViewLayout(label, params) } catch (_: Exception) {}
                        prefs?.edit()?.putInt(KEY_POS_X, params.x)?.putInt(KEY_POS_Y, params.y)?.apply()
                    } else {
                        // Tap toggles: open from collapsed, collapse when expanded.
                        if (panel != null) removePanel() else showPanel()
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

    /**
     * Recreates the lookup worker after a timeout. The old engine is destroyed
     * first (killing its isolate, including any SQLite work stuck inside), so
     * workers never accumulate; the guard's generation bump makes every late
     * callback from the old engine stale. If recreation itself fails there is
     * no honest "ready" state to return to, so the service stops and the user
     * can re-enable the bubble cleanly (position is persisted).
     */
    private fun restartWorker() {
        if (destroyed) return
        try { worker?.setMethodCallHandler(null) } catch (_: Exception) {}
        worker = null
        ready = false
        try { engine?.destroy() } catch (_: Exception) {}
        engine = null
        try {
            createWorker()
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun createWorker() {
        if (destroyed || engine != null) return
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
        val message = TextView(context).apply {
            setTextColor(Color.BLACK); textSize = 15f
            // Readable by TalkBack as one result block; the expand button is a
            // real touch target (>= 44dp) so no drag-only access is required.
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        }
        val scroll = ScrollView(context).apply { addView(message) }
        val expand = Button(context).apply {
            text = this@DictionaryBubbleService.text(R.string.dict_bubble_show_more)
            visibility = View.GONE
            minimumHeight = dp(44)
        }
        val row = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
        val search = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_search) }
        val open = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_full); isEnabled = false }
        val close = Button(context).apply { text = this@DictionaryBubbleService.text(R.string.dict_bubble_close) }
        row.addView(search, LinearLayout.LayoutParams(0, -2, 1f))
        row.addView(open, LinearLayout.LayoutParams(0, -2, 1f))
        row.addView(close, LinearLayout.LayoutParams(0, -2, 1f))
        root.addView(field); root.addView(row)
        root.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
        root.addView(expand, LinearLayout.LayoutParams(-1, -2))
        val (panelW, panelH) = panelTargetSize()
        val params = WindowManager.LayoutParams(
            panelW, panelH,
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT).apply {
                gravity = Gravity.CENTER
                softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
            }
        panelParams = params
        field.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                generation++; lastWord = null; open.isEnabled = false; message.text = ""
                clearResultState(); expand.visibility = View.GONE
            }
            override fun afterTextChanged(s: Editable?) {}
        })
        expand.setOnClickListener {
            meaningsExpanded = !meaningsExpanded
            renderResult()
        }
        search.setOnClickListener { lookup(field.text.toString()) }
        field.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_SEARCH) { lookup(field.text.toString()); true } else false
        }
        open.setOnClickListener { lastWord?.let { openFull(it) } }
        close.setOnClickListener { removePanel() }
        try {
            windows.addView(root, params); panel = root; input = field; output = message; full = open
            expandButton = expand
            // Quick lookup: the input is ready as soon as the panel opens.
            try { field.requestFocus() } catch (_: Exception) {}
        } catch (_: Exception) { Toast.makeText(this, text(R.string.dict_bubble_error), Toast.LENGTH_LONG).show() }
    }

    private fun clearResultState() {
        resultEntries = emptyList()
        resultPrefix = emptyList()
        resultIncomplete = false
        meaningsExpanded = false
    }

    /** Renders "meaning first, expand later" from the last lookup snapshot.
     *  Collapsed: headword + source phonetic (only when the source provided
     *  one) and the first entry's compact meaning. Expanded: every entry's
     *  full line with its source label, in the order the sources returned
     *  them — nothing merged, re-ranked or rewritten. */
    private fun renderResult() {
        val view = output ?: return
        val button = expandButton
        val parts = mutableListOf<String>()
        parts.addAll(resultPrefix)
        if (resultEntries.isEmpty()) {
            if (parts.isEmpty()) parts.add(text(R.string.dict_bubble_no_result))
            if (resultIncomplete) parts.add(text(R.string.dict_bubble_incomplete))
            view.text = parts.joinToString("\n\n")
            button?.visibility = View.GONE
            return
        }
        val first = resultEntries.first()
        if (!meaningsExpanded) {
            val header = mutableListOf<String>()
            if (first.headword.isNotBlank()) header.add(first.headword)
            first.phonetic?.takeIf { it.isNotBlank() }?.let { header.add(it) }
            if (header.isNotEmpty()) parts.add(header.joinToString("  "))
            val compact = first.compact.ifBlank { first.text }
            if (compact.isNotBlank()) {
                parts.add(if (first.source.isBlank()) compact else "${first.source}: $compact")
            }
            val hasMore = resultEntries.size > 1 ||
                first.text.isNotBlank() && first.text != first.compact
            if (hasMore) {
                button?.text = text(R.string.dict_bubble_show_more)
                button?.visibility = View.VISIBLE
            } else button?.visibility = View.GONE
        } else {
            for (entry in resultEntries) {
                val body = entry.text.ifBlank { entry.compact }
                if (body.isBlank()) continue
                val head = mutableListOf<String>()
                if (entry.headword.isNotBlank()) head.add(entry.headword)
                entry.phonetic?.takeIf { it.isNotBlank() }?.let { head.add(it) }
                val line = buildString {
                    if (head.isNotEmpty()) { append(head.joinToString("  ")); append("\n") }
                    if (entry.source.isNotBlank()) append("${entry.source}: ")
                    append(body)
                }
                parts.add(line)
            }
            button?.text = text(R.string.dict_bubble_show_less)
            // Keep the toggle visible exactly when collapsed hid something:
            // more entries, or a single entry whose full text differs.
            val hasMore = resultEntries.size > 1 ||
                first.text.isNotBlank() && first.text != first.compact
            button?.visibility = if (hasMore) View.VISIBLE else View.GONE
        }
        if (resultIncomplete) parts.add(text(R.string.dict_bubble_incomplete))
        if (parts.isEmpty()) parts.add(text(R.string.dict_bubble_no_result))
        view.text = parts.joinToString("\n\n")
    }

    private fun parseEntries(raw: Any?): List<BubbleEntry> {
        val list = raw as? List<*> ?: return emptyList()
        val out = mutableListOf<BubbleEntry>()
        for (item in list) {
            val map = item as? Map<*, *> ?: continue
            out.add(BubbleEntry(
                headword = (map["headword"] as? String).orEmpty(),
                phonetic = (map["phonetic"] as? String)?.takeIf { it.isNotBlank() },
                source = (map["source"] as? String).orEmpty(),
                compact = (map["compact"] as? String).orEmpty(),
                text = (map["text"] as? String).orEmpty(),
            ))
        }
        return out
    }

    private fun lookup(word: String) {
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return }
        val resultView = output ?: return
        val trimmed = word.trim()
        lastWord = null; full?.isEnabled = false
        expandButton?.visibility = View.GONE
        clearResultState()
        val seq = ++generation
        if (trimmed.isEmpty() || trimmed.codePointCount(0, trimmed.length) > 64) {
            resultPrefix = listOf(text(R.string.dict_bubble_invalid)); renderResult(); return
        }
        if (!ready || worker == null || lookupInFlight) {
            resultPrefix = listOf(text(R.string.dict_bubble_wait)); renderResult(); return
        }
        val requestId = lookupGuard.begin()
        if (requestId == 0) {
            resultPrefix = listOf(text(R.string.dict_bubble_wait)); renderResult(); return
        }
        val workerGeneration = lookupGuard.currentWorkerGeneration
        resultView.text = text(R.string.dict_bubble_loading)
        handler.postDelayed({
            // Only the still-pending request can time out, exactly once. A
            // worker that never answered is destroyed and recreated so its
            // stuck SQLite work cannot block later lookups forever; the
            // generation bump makes its late callback (if any) stale.
            if (lookupGuard.timeout(requestId, workerGeneration)) {
                restartWorker()
                if (seq == generation && panel != null) {
                    generation++; output?.text = text(R.string.dict_bubble_retry)
                }
            }
        }, LOOKUP_TIMEOUT_MS)
        worker?.invokeMethod("lookup", trimmed, object : MethodChannel.Result {
            override fun success(value: Any?) {
                if (!lookupGuard.complete(requestId, workerGeneration)) return
                if (seq != generation || panel == null) return
                val map = value as? Map<*, *> ?: run {
                    resultPrefix = listOf(text(R.string.dict_bubble_retry)); renderResult(); return
                }
                // Status prefixes keep their exact original wording; entries
                // render meaning-first (see renderResult). Fall back to the
                // flat lines if an older worker sent no structured entries.
                val prefix = mutableListOf<String>()
                if (map["invalidQuery"] == true) prefix.add(text(R.string.dict_bubble_invalid))
                if (map["manifestError"] == true) prefix.add(text(R.string.dict_bubble_retry))
                if (map["noDictionaries"] == true) prefix.add(text(R.string.dict_bubble_no_dict))
                if (map["databaseError"] == true) prefix.add(text(R.string.dict_bubble_db_error))
                var entries = parseEntries(map["entries"])
                if (entries.isEmpty()) {
                    val lines = (map["lines"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                    entries = lines.map { BubbleEntry("", null, "", it, it) }
                }
                resultPrefix = prefix
                resultEntries = entries
                resultIncomplete = map["incomplete"] == true
                meaningsExpanded = false
                renderResult()
                lastWord = trimmed; full?.isEnabled = true
                generation++ // prevent timeout changing a completed result
            }
            override fun error(code: String, message: String?, details: Any?) {
                if (!lookupGuard.complete(requestId, workerGeneration)) return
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
        expandButton = null; panelParams = null; clearResultState()
        panel?.let { try { windows.removeView(it) } catch (_: Exception) {} }
        panel = null
        // Collapsing back to the handle is the resting state; the service
        // never auto-starts, so "off" is always preserved by START_NOT_STICKY.
    }

    override fun onDestroy() {
        destroyed = true
        lookupGuard.reset()
        isRunning = false; ready = false; handler.removeCallbacksAndMessages(null)
        try { displayManager.unregisterDisplayListener(displayListener) } catch (_: Exception) {}
        // Persist the resting position for the next explicit opt-in.
        bubbleParams?.let { params -> prefs?.edit()
            ?.putInt(KEY_POS_X, params.x)?.putInt(KEY_POS_Y, params.y)?.apply() }
        removePanel()
        bubble?.let { try { windows.removeView(it) } catch (_: Exception) {} }
        bubble = null
        bubbleParams = null
        worker?.setMethodCallHandler(null); worker = null
        try { engine?.destroy() } catch (_: Exception) {}
        engine = null
        super.onDestroy()
    }
}
