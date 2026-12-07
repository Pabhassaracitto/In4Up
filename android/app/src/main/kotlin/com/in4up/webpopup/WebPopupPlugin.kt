package com.in4up.webpopup

// WEB-LOGIN-INAPP-001 — cửa sổ popup THẬT cho khung đọc web (Tab Web), ADR-0094.
//
// Vấn đề: webview_flutter Android không có cửa sổ thứ hai. `window.open(...)`
// bị plugin nạp đè vào CHÍNH khung đọc ⇒ mất `window.opener`. Nút "Đăng nhập
// bằng Google" (Google Identity Services, vd. spage.vn) và Firebase
// `signInWithPopup` mở popup rồi gửi kết quả về trang gọi qua opener — mất opener
// ⇒ hỏng, buộc chuyển sang trình duyệt, mà phiên ở trình duyệt KHÔNG dùng chung
// với khung đọc ⇒ vào lại app vẫn bị hỏi đăng nhập.
//
// Giải pháp: bọc WebChromeClient của plugin (chuyển tiếp MỌI callback) và tự xử
// lý `onCreateWindow`: tạo WebView popup thật qua `WebViewTransport` (giữ
// `window.opener`).
//   • Popup tới trang đăng nhập ⇒ hỏi Dart (sheet "Đăng nhập trong app") rồi
//     hiện trong Dialog toàn màn hình. Cookie/IndexedDB nằm trong kho của app
//     ⇒ khung đọc giữ phiên cho lần sau.
//   • Popup thường (target=_blank, …) ⇒ y hệt hành vi cũ của plugin: hỏi
//     WebViewClient của khung chính rồi nạp vào khung chính.
//
// Chế độ tương thích Google (TÙY CHỌN, mặc định TẮT, người dùng tự bật): Dart
// truyền User-Agent kiểu Chrome; ở đây đặt UA + đổi brand "Android WebView" của
// client hints thành "Google Chrome". Không bật ⇒ không đổi gì.
//
// Danh sách trang đăng nhập phải khớp `WebAuthHandoff.isLoginNavigation` (Dart, có test).
//
// Ràng buộc webview_flutter_android 4.12: `WebViewPlatformView.setWebChromeClient`
// chỉ nhận `SecureWebChromeClient` ⇒ lớp bọc kế thừa lớp đó. Chỉ bọc khi client
// hiện tại đã là `WebChromeClientImpl` (Dart đã gắn xong) — không thì Dart gắn
// sau sẽ ghi đè lớp bọc.

import android.annotation.SuppressLint
import android.app.Activity
import android.app.Dialog
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Message
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.webkit.ConsoleMessage
import android.webkit.CookieManager
import android.webkit.GeolocationPermissions
import android.webkit.JsPromptResult
import android.webkit.JsResult
import android.webkit.PermissionRequest
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout
import android.widget.TextView
import androidx.webkit.UserAgentMetadata
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewFeature
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebChromeClientProxyApi
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

class WebPopupPlugin(private val activity: Activity, private val engine: FlutterEngine) {
    private var channel: MethodChannel? = null

    /** Metadata client hints gốc của khung chính (để trả lại khi tắt tương thích). */
    private val originalMetadata = HashMap<Long, UserAgentMetadata>()

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "attach" -> {
                            val id = call.argument<Number>("id")?.toLong()
                            val labels = call.argument<Map<String, String>>("labels") ?: emptyMap()
                            result.success(attachTo(id, labels))
                        }
                        "setMainCompat" -> {
                            val id = call.argument<Number>("id")?.toLong()
                            val ua = call.argument<String>("userAgent")
                            result.success(setMainCompat(id, ua))
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun webViewOf(id: Long?): WebView? =
        if (id == null) null else WebViewFlutterAndroidExternalApi.getWebView(engine, id)

    /** Bọc WebChromeClient của khung đọc [id]. `false` ⇒ Dart giữ luồng cũ. */
    private fun attachTo(id: Long?, labels: Map<String, String>): Boolean {
        // `WebView.getWebChromeClient()` của framework cần API 26.
        if (id == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val main = webViewOf(id) ?: return false
        val current = main.webChromeClient
        if (current is PopupChromeClient) {
            current.labels = labels
            return true
        }
        if (current !is WebChromeClientProxyApi.WebChromeClientImpl) return false
        // Iframe hỗ trợ đăng nhập (GSI button, Firebase `/__/auth/iframe`) cần
        // cookie của nhà cung cấp danh tính.
        CookieManager.getInstance().setAcceptThirdPartyCookies(main, true)
        main.webChromeClient = PopupChromeClient(current, main, id, labels)
        return true
    }

    private fun setMainCompat(id: Long?, userAgent: String?): Boolean {
        val main = webViewOf(id) ?: return false
        applyCompat(main, id!!, userAgent)
        return true
    }

    /** Đặt / gỡ User-Agent tương thích + brand client hints cho [view]. */
    private fun applyCompat(view: WebView, key: Long?, userAgent: String?) {
        val settings = view.settings
        val metaSupported = WebViewFeature.isFeatureSupported(WebViewFeature.USER_AGENT_METADATA)
        if (userAgent.isNullOrBlank()) {
            settings.userAgentString = null
            if (metaSupported && key != null) {
                originalMetadata.remove(key)?.let {
                    try {
                        WebSettingsCompat.setUserAgentMetadata(settings, it)
                    } catch (_: Exception) {
                    }
                }
            }
            return
        }
        var meta: UserAgentMetadata? = null
        if (metaSupported) {
            try {
                meta = WebSettingsCompat.getUserAgentMetadata(settings)
                if (key != null && !originalMetadata.containsKey(key)) originalMetadata[key] = meta
            } catch (_: Exception) {
            }
        }
        settings.userAgentString = userAgent
        if (meta != null) {
            try {
                val brands = meta.brandVersionList.map { b ->
                    if (b.brand.contains("WebView", ignoreCase = true)) {
                        UserAgentMetadata.BrandVersion.Builder(b).setBrand("Google Chrome").build()
                    } else {
                        b
                    }
                }
                WebSettingsCompat.setUserAgentMetadata(
                    settings,
                    UserAgentMetadata.Builder(meta).setBrandVersionList(brands).build(),
                )
            } catch (_: Exception) {
            }
        }
    }

    /** Chuyển tiếp mọi callback mà webview_flutter_android dùng; chỉ thêm popup. */
    private inner class PopupChromeClient(
        private val delegate: WebChromeClientProxyApi.WebChromeClientImpl,
        private val main: WebView,
        private val id: Long,
        var labels: Map<String, String>,
    ) : WebChromeClientProxyApi.SecureWebChromeClient() {
        /** WebViewClient của khung chính (plugin gắn qua `setWebViewClient`). */
        var mainClient: WebViewClient? = null

        override fun setWebViewClient(webViewClient: WebViewClient) {
            super.setWebViewClient(webViewClient)
            delegate.setWebViewClient(webViewClient)
            mainClient = webViewClient
        }

        override fun onCreateWindow(
            view: WebView,
            isDialog: Boolean,
            isUserGesture: Boolean,
            resultMsg: Message,
        ): Boolean {
            val transport = resultMsg.obj as? WebView.WebViewTransport ?: return false
            val session = PopupSession(main, id, labels) { mainClient }
            transport.webView = session.webView
            resultMsg.sendToTarget()
            return true
        }

        // Chỉ chuyển tiếp các callback mà `WebChromeClientImpl` 4.12 override
        // (phần còn lại là mặc định của framework — giữ nguyên).
        override fun onProgressChanged(view: WebView, newProgress: Int) =
            delegate.onProgressChanged(view, newProgress)
        override fun onShowCustomView(view: View?, callback: CustomViewCallback?) =
            delegate.onShowCustomView(view, callback)
        override fun onHideCustomView() = delegate.onHideCustomView()
        override fun onGeolocationPermissionsShowPrompt(
            origin: String,
            callback: GeolocationPermissions.Callback,
        ) = delegate.onGeolocationPermissionsShowPrompt(origin, callback)
        override fun onGeolocationPermissionsHidePrompt() =
            delegate.onGeolocationPermissionsHidePrompt()
        override fun onShowFileChooser(
            webView: WebView,
            filePathCallback: ValueCallback<Array<Uri>>,
            fileChooserParams: FileChooserParams,
        ): Boolean = delegate.onShowFileChooser(webView, filePathCallback, fileChooserParams)
        override fun onPermissionRequest(request: PermissionRequest) =
            delegate.onPermissionRequest(request)
        override fun onConsoleMessage(consoleMessage: ConsoleMessage?): Boolean =
            delegate.onConsoleMessage(consoleMessage)
        override fun onJsAlert(view: WebView?, url: String?, message: String?, result: JsResult?): Boolean =
            delegate.onJsAlert(view, url, message, result)
        override fun onJsConfirm(view: WebView?, url: String?, message: String?, result: JsResult?): Boolean =
            delegate.onJsConfirm(view, url, message, result)
        override fun onJsPrompt(
            view: WebView?,
            url: String?,
            message: String?,
            defaultValue: String?,
            result: JsPromptResult?,
        ): Boolean = delegate.onJsPrompt(view, url, message, defaultValue, result)
    }

    /**
     * Một popup: WebView thật (giữ `window.opener`). Lần điều hướng đầu quyết
     * định số phận: trang đăng nhập ⇒ hỏi Dart rồi hiện Dialog; trang thường ⇒
     * chuyển về khung chính như plugin gốc.
     */
    private inner class PopupSession(
        private val main: WebView,
        private val id: Long,
        private val labels: Map<String, String>,
        private val mainClient: () -> WebViewClient?,
    ) {
        @SuppressLint("SetJavaScriptEnabled")
        val webView: WebView = WebView(activity).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.javaScriptCanOpenWindowsAutomatically = true
            // Popup lồng popup ⇒ nạp ngay trong popup này (đủ cho luồng đăng nhập).
            settings.setSupportMultipleWindows(false)
            settings.mediaPlaybackRequiresUserGesture = false
            setBackgroundColor(Color.WHITE)
            CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
            webViewClient = PopupClient()
            webChromeClient = object : WebChromeClient() {
                override fun onCloseWindow(window: WebView?) = close()
                override fun onReceivedTitle(view: WebView?, title: String?) {
                    titleView?.text = hostOf(view?.url)
                }
            }
        }

        /** Đã quyết lần điều hướng đầu (đăng nhập ⇒ popup, thường ⇒ khung chính). */
        private var decided = false
        private var closed = false
        private var dialog: Dialog? = null
        private var titleView: TextView? = null

        private inner class PopupClient : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame) return false
                return route(request.url.toString(), request)
            }

            override fun onPageStarted(view: WebView, url: String, favicon: Bitmap?) {
                // Lần nạp đầu của popup không phải lúc nào cũng qua shouldOverride.
                if (!decided && route(url, null)) view.stopLoading()
                titleView?.text = hostOf(url)
            }
        }

        /** `true` ⇒ chặn nạp trong popup (đã xử lý chỗ khác / chờ Dart). */
        private fun route(url: String, request: WebResourceRequest?): Boolean {
            if (closed) return true
            val uri = Uri.parse(url)
            val scheme = (uri.scheme ?: "").lowercase()
            if (scheme == "about" || scheme == "javascript" || scheme == "data" || scheme == "blob") {
                return false
            }
            if (scheme != "http" && scheme != "https") {
                openExternal(url)
                if (!decided) close()
                return true
            }
            if (decided) return false
            decided = true
            if (isPopupAuthUrl(uri)) {
                askDart(url)
                return true
            }
            // Popup thường ⇒ y hệt plugin gốc: hỏi WebViewClient của khung chính
            // (đi qua `onNavigationRequest` của Dart), được thì nạp vào khung chính.
            val client = mainClient()
            val handled = when {
                client == null -> false
                request != null -> client.shouldOverrideUrlLoading(main, request)
                else -> @Suppress("DEPRECATION") client.shouldOverrideUrlLoading(main, url)
            }
            if (!handled) main.loadUrl(url)
            close()
            return true
        }

        private fun askDart(url: String) {
            val ch = channel
            if (ch == null) {
                close()
                return
            }
            ch.invokeMethod(
                "authPopup",
                mapOf("id" to id, "url" to url),
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        val map = result as? Map<*, *>
                        when (map?.get("mode") as? String) {
                            "plain" -> start(url, null)
                            "compat" -> start(url, map["userAgent"] as? String)
                            else -> close() // browser (Dart tự mở) / cancel
                        }
                    }

                    override fun error(code: String, message: String?, details: Any?) = close()
                    override fun notImplemented() = close()
                },
            )
        }

        private fun start(url: String, compatUserAgent: String?) {
            if (closed) return
            if (compatUserAgent.isNullOrBlank()) {
                webView.settings.userAgentString = main.settings.userAgentString
            } else {
                applyCompat(webView, null, compatUserAgent)
            }
            show()
            webView.loadUrl(url)
        }

        private fun openExternal(url: String) {
            try {
                val intent = if (url.startsWith("intent:")) {
                    Intent.parseUri(url, Intent.URI_INTENT_SCHEME).apply {
                        addCategory(Intent.CATEGORY_BROWSABLE)
                        component = null
                        selector = null
                    }
                } else {
                    Intent(Intent.ACTION_VIEW, Uri.parse(url))
                }
                activity.startActivity(intent)
            } catch (_: Exception) {
                // Không có app xử lý — bỏ qua, không làm treo popup.
            }
        }

        private fun dp(v: Int): Int = TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), activity.resources.displayMetrics,
        ).toInt()

        private fun show() {
            if (dialog != null || closed || activity.isFinishing) return
            val bar = LinearLayout(activity).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setBackgroundColor(Color.parseColor("#151B26"))
                setPadding(dp(4), dp(4), dp(4), dp(4))
            }
            fun action(text: String, onClick: () -> Unit) = TextView(activity).apply {
                this.text = text
                setTextColor(Color.parseColor("#7FD3C4"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                gravity = Gravity.CENTER
                minWidth = dp(48)
                minHeight = dp(48)
                setPadding(dp(12), 0, dp(12), 0)
                isClickable = true
                isFocusable = true
                setOnClickListener { onClick() }
            }
            bar.addView(action(labels["close"] ?: "✕") { close() })
            titleView = TextView(activity).apply {
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                text = hostOf(webView.url)
            }
            bar.addView(titleView, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
            bar.addView(action(labels["openInBrowser"] ?: "Browser") {
                channel?.invokeMethod("popupFallback", mapOf("id" to id, "url" to (webView.url ?: "")))
                close()
            })
            val root = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                setBackgroundColor(Color.WHITE)
                fitsSystemWindows = true
                addView(
                    bar,
                    LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
                )
                (webView.parent as? ViewGroup)?.removeView(webView)
                addView(webView, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
            }
            dialog = Dialog(activity, android.R.style.Theme_DeviceDefault_NoActionBar).apply {
                requestWindowFeature(Window.FEATURE_NO_TITLE)
                setContentView(root)
                window?.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                setOnKeyListener { _, keyCode, event ->
                    if (keyCode != KeyEvent.KEYCODE_BACK) return@setOnKeyListener false
                    if (event.action == KeyEvent.ACTION_UP) {
                        if (webView.canGoBack()) webView.goBack() else close()
                    }
                    true
                }
                setOnDismissListener { close() }
                show()
            }
        }

        fun close() {
            if (closed) return
            closed = true
            activity.runOnUiThread {
                dialog?.setOnDismissListener(null)
                dialog?.dismiss()
                dialog = null
                (webView.parent as? ViewGroup)?.removeView(webView)
                webView.stopLoading()
                webView.destroy()
            }
        }
    }

    companion object {
        const val CHANNEL = "in4up/web_popup"

        fun hostOf(url: String?): String = try {
            Uri.parse(url ?: "").host ?: ""
        } catch (_: Exception) {
            ""
        }

        /** Khớp `WebAuthHandoff.isLoginNavigation` (Dart, có test). */
        fun isPopupAuthUrl(uri: Uri): Boolean {
            val scheme = (uri.scheme ?: "").lowercase()
            if (scheme != "https" && scheme != "http") return false
            val host = (uri.host ?: "").lowercase()
            val path = (uri.path ?: "").lowercase()
            if (path.startsWith("/__/auth/handler")) return true
            return when (host) {
                "accounts.google.com" -> !path.startsWith("/gsi/client")
                "appleid.apple.com" -> path.startsWith("/auth")
                "login.microsoftonline.com", "login.live.com" -> true
                "www.facebook.com", "facebook.com", "m.facebook.com" -> path.contains("/dialog/oauth")
                else -> false
            }
        }
    }
}
