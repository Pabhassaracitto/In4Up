package com.in4up

import android.app.Activity
import android.app.ActivityManager
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.res.AssetFileDescriptor
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.util.Log
import com.in4up.cabin.CabinSystemAudioPlugin
import com.in4up.dictionary.DictionaryBubblePlugin
import com.in4up.screentranslate.ScreenTranslatePlugin
import com.in4up.tts.VieneuRenderPlugin
import com.in4up.webpopup.WebPopupPlugin
import com.in4up.widgets.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * MainActivity — đăng ký MethodChannel cho các thư viện thiết bị.
 *
 * "in4up/audiolib" (Thư viện âm thanh, P1):
 *  - scanMediaStore(): quét MediaStore.Audio (Android) → trả List<Map>:
 *      { id, uri (content://media/external/audio/media/<id>), title, displayName,
 *        artist, durationMs, sizeBytes, dateAddedSec }
 *    Dùng content URI (không dùng DATA — bị chặn trên scoped storage API 29+).
 *  - copyContentToCache(contentUri): copy content:// sang cache dir → trả path
 *    (VAD/waveform/ffmpeg dùng File-based, không đọc được content://).
 *
 * "in4up/textlib" (Thư viện đọc — quét thư mục trên máy):
 *  - pickFolder(): mở SAF Picker (ACTION_OPEN_DOCUMENT_TREE) TRỰC TIẾP từ
 *    native → trả CONTENT:// tree URI THẬT + đã takePersistableUriPermission
 *    ngay trong onActivityResult. null = user hủy.
 *    ⚠️ KHÔNG dùng FilePicker.getDirectoryPath(): plugin này trả RAW FILE
 *    PATH (/storage/3033-3963/...) chứ không phải SAF URI → DocumentsContract
 *    .getTreeDocumentId throw "Invalid URI" và takePersistableUriPermission
 *    throw SecurityException → quét ra rỗng dù thư mục có file.
 *  - normalizeTreeUri(raw): chuẩn hoá về SAF tree URI — legacy raw path
 *    (/storage/emulated/0/... → primary:..., /storage/<uuid>/... → <uuid>:...)
 *    → content://com.android.externalstorage.documents/tree/<docId>.
 *    content:// sẵn → giữ nguyên. Không đổi được → null.
 *  - scanTree(treeUri): quét ĐỆ QUY một tree URI (SAF) → trả List<Map>:
 *      { uri (content URI document), name, sizeBytes, dateModifiedMs, ext }
 *    Tự normalize raw path legacy → SAF URI trước khi quét. Báo lỗi qua
 *    PlatformException: PERMISSION_LOST (mất quyền — cần chọn lại thư mục),
 *    BAD_URI (đường dẫn không hợp lệ) — KHÔNG nuốt lặng thành list rỗng
 *    (tránh UI tưởng nhầm "thư mục trống").
 *  - keepTreePermission(treeUri): giữ persistable permission (tự normalize
 *    raw path → grant thật của tree URI tương ứng mới persist được).
 *  - copyContentToCache(contentUri): giống audiolib (đọc file text/PDF).
 *
 * Runtime permission (READ_MEDIA_AUDIO / READ_EXTERNAL_STORAGE) do phía Dart
 * xử lý qua permission_handler (đã có sẵn) — native chỉ query/copy.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "in4up/audiolib"
    private val audioCacheExecutor = Executors.newSingleThreadExecutor()
    private val textScanExecutor = Executors.newFixedThreadPool(2)
    private val cancelledScanIds = ConcurrentHashMap.newKeySet<String>()
    private val audioCacheResolver by lazy { AudioContentCacheResolver(applicationContext) }
    private val mainHandler = Handler(Looper.getMainLooper())
    private val textChannelName = "in4up/textlib"
    private var textChannel: MethodChannel? = null
    private val dictionaryChannelName = "in4up/dictionary"
    private val filesChannelName = "in4up/files"
    private var filesChannel: MethodChannel? = null
    private val incomingFileExecutor = Executors.newSingleThreadExecutor()
    private var pendingIncomingFile: Map<String, Any?>? = null
    private var incomingFileListenerReady = false
    private var initialIncomingInFlight = false
    private val waitingInitialIncomingResults = ArrayList<MethodChannel.Result>()

    // ADR-0018 P1 — deep link từ điển (`in4up://dict?w=…`, `in4up://open?path=…`).
    // Native CHỈ chuyển tiếp URL thô; toàn bộ kiểm tra an toàn (độ dài từ, đuôi
    // tệp, `..`) nằm ở Dart: features/dictionary/services/dict_deep_link.dart.
    // Link lúc app chưa chạy được giữ ở `pendingDeepLink` cho tới khi Dart hỏi
    // `getInitialLink` (Dart gọi ngay sau runApp).
    private val deepLinkChannelName = "in4up/deeplink"
    private var deepLinkChannel: MethodChannel? = null
    private var pendingDeepLink: String? = null
    private var deepLinkListenerReady = false

    // ADR-0018 P2 — chữ bôi chọn từ app khác (`ACTION_PROCESS_TEXT`).
    // Native CHỈ lấy `EXTRA_PROCESS_TEXT` rồi chuyển tiếp chuỗi thô; smart
    // split (một từ → Từ điển, cụm/câu → sheet dịch) nằm ở Dart:
    // features/dictionary/services/process_text_router.dart.
    private val processTextChannelName = "in4up/process_text"
    private var processTextChannel: MethodChannel? = null
    private var pendingProcessText: String? = null
    private var processTextListenerReady = false

    // PSRC-222 §6 (owner 2026-11-24) — "Chia sẻ tới In4Up" MỘT ĐOẠN VĂN BẢN
    // thuần (`ACTION_SEND` + `EXTRA_TEXT`).
    //
    // Vì sao cần: manifest đã khai `ACTION_SEND text/*` từ lâu, nhưng
    // `IncomingFileResolver` chỉ đọc `EXTRA_STREAM`/`clipData` ⇒ chia sẻ một
    // câu/đoạn văn (từ Zalo, trình duyệt, ghi chú…) mở app ra mà KHÔNG có gì
    // xảy ra. Nay phần văn bản đi đường riêng (kênh `process_text`) và được
    // bọc như một lần "bôi chọn" ⇒ dùng lại smart split sẵn có: một từ → Từ
    // điển, cụm/câu → bảng dịch. Không thêm luồng UI nào.

    // BATTERY-OPT-001 — mở ĐÚNG màn "Tối ưu pin" của HỆ THỐNG cho app này.
    //
    // Vì sao cần native thay vì chỉ `permission_handler`:
    //   * `Permission.ignoreBatteryOptimizations.request()` trên nhiều ROM
    //     (MIUI/OneUI/EMUI…) trả `denied` NGAY mà KHÔNG mở màn nào ⇒ user bấm
    //     mà không thấy gì xảy ra.
    //   * Yêu cầu của chủ dự án (2026-11-09): "bấm vô là vào chỗ mở pin".
    //     ⇒ dùng `ACTION_IGNORE_BATTERY_OPTIMIZATIONS` với `package:` của app:
    //     Android mở thẳng hộp thoại/màn cho phép In4Up, chỉ 1 bước.
    //   * Không có màn đó (một số máy ẩn) ⇒ lùi về danh sách tối ưu pin
    //     (`ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`), rồi tới
    //     `ACTION_BATTERY_SAVER_SETTINGS`, cuối cùng là Settings chung.
    private val platformChannelName = "in4up/platform"

    // XLAT-SCR-002 — channel điều khiển "Dịch màn hình toàn hệ thống".
    // Service + capture + overlay nằm ở package screentranslate; activity này
    // chỉ là nơi đăng ký channel (createScreenCaptureIntent cần Activity nên
    // có activity trong suốt riêng — xem ScreenCaptureRequestActivity).
    private var screenTranslatePlugin: ScreenTranslatePlugin? = null
    private var dictionaryBubblePlugin: DictionaryBubblePlugin? = null
    private var cabinSystemAudioPlugin: CabinSystemAudioPlugin? = null
    private var homeWidgetPlugin: HomeWidgetPlugin? = null
    private var vieneuRenderPlugin: VieneuRenderPlugin? = null
    private var webPopupPlugin: WebPopupPlugin? = null

    // Request code riêng cho SAF folder picker (tránh đụng file_picker...).
    private val reqOpenTextTree = 0x2A11
    private val reqOpenDictionaryDocuments = 0x2A12
    private val reqOpenExportTree = 0x2A13
    private val maxDictionaryReadBytes = 64 * 1024

    // Result của MethodChannel đang chờ picker SAF (chỉ một picker modal tại
    // một thời điểm).
    private var pendingFolderPicker: MethodChannel.Result? = null
    private var pendingDictionaryDocumentsPicker: MethodChannel.Result? = null
    private var pendingExportFolderPicker: MethodChannel.Result? = null

    private data class OpenDictionaryDocument(
        val descriptor: AssetFileDescriptor,
        val startOffset: Long,
        val length: Long,
    )

    // PFD được giữ mở giữa các lệnh đọc offset; mỗi lệnh native seek/read có
    // synchronized trên handle để không làm lệch vị trí giữa các request.
    private val openDictionaryDocuments = ConcurrentHashMap<String, OpenDictionaryDocument>()

    // Định dạng đọc hỗ trợ bởi tab Thiết bị của Thư viện đọc.
    private val textExtensions = setOf(
        "txt", "lrc", "srt", "md", "markdown", "json", "docx", "pdf",
    )

    // -------------------------------------------------------------------------
    // OCR-SCAN-CRASH-001 — lớp an toàn cho lane "Quét ảnh ▸ Chụp & quét tài liệu".
    //
    // Vì sao phải ở native: plugin `google_mlkit_document_scanner` 0.5.0 (đọc
    // tại đúng commit release `f29f844`) gọi GmsDocumentScanning.getClient() /
    // getStartScanIntent() thẳng trên luồng platform mà KHÔNG bọc try/catch.
    // Máy thiếu/tắt Google Play services, hoặc RAM dưới 1,7 GB (ngưỡng Google
    // ghi trong tài liệu Document Scanner: trả MlKitException mã UNSUPPORTED)
    // ⇒ lỗi ném thẳng ra luồng chính → tiến trình chết, không toast/dialog kịp
    // hiện — đúng hiện tượng owner báo ở bản 0.10.3 ("app tắt ngay").
    //
    // Ba việc ở đây:
    //   1. `probeCapabilities` — trả dữ liệu thô (GMS cài/bật/versionCode,
    //      SDK_INT, tổng RAM) để `OcrPrecheck.decide()` quyết định TRƯỚC khi mở
    //      máy quét (lib/features/ocr/ocr_precheck.dart).
    //   2. `beginScanSession` / `endScanSession` + onSaveInstanceState — nhớ
    //      "đang có phiên quét" để instance mới biết phiên đã bị hệ thống cắt
    //      ngang (mất activity result — giả thuyết 2), thay vì treo im lặng.
    //   3. Crash shield — CHỈ với exception có dấu vết ML Kit/GMS scanner: ghi
    //      vết ra tệp chẩn đoán + báo Dart rồi GIỮ APP SỐNG để UI nói cho
    //      người dùng. Mọi exception khác vẫn đi đường cũ (không che bug ngoài
    //      lane này).
    // -------------------------------------------------------------------------

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        appContext = applicationContext
        if (savedInstanceState?.getBoolean(STATE_OCR_SCAN_IN_FLIGHT) == true) {
            interruptedScanPending = true
        }
        installOcrCrashShield()
        if (savedInstanceState == null && IncomingFileResolver.isIncomingFileIntent(intent)) {
            captureIncomingFileIntent(intent, isInitialLaunch = true)
        }
        // PLAN-065 S3 — thẻ Quick Preview vừa dựng lại sau khi process chết:
        // giữ payload chờ Dart (`getInitialIncomingFile` xả qua
        // pendingIncomingFile như mọi intent lạnh khác), xoá intent để xoay
        // màn hình không mở lại tệp.
        val quickPreviewPayload = quickPreviewOpenPayload(intent)
        if (quickPreviewPayload != null) {
            pendingIncomingFile = quickPreviewPayload
            setIntent(Intent(Intent.ACTION_MAIN))
        }
        // Keep an unconsumed selection across activity recreation, but never
        // replay a selection that Dart already consumed.
        // §6 — `selectedProcessText` giờ nhận CẢ `ACTION_SEND` văn bản thuần.
        pendingProcessText = if (savedInstanceState != null) {
            savedInstanceState.getString(STATE_PENDING_PROCESS_TEXT)
        } else {
            selectedProcessText(intent)
        }
        if (intent.action == Intent.ACTION_PROCESS_TEXT) {
            intent.removeExtra(Intent.EXTRA_PROCESS_TEXT)
            setIntent(Intent(Intent.ACTION_MAIN))
        }
        // §6 — văn bản chia sẻ cũng phải xoá sau khi đã chuyển cho Dart, để
        // activity dựng lại (xoay màn/process restore) không xử lý lần hai.
        if (intent.action == Intent.ACTION_SEND && pendingProcessText != null) {
            intent.removeExtra(Intent.EXTRA_TEXT)
            setIntent(Intent(Intent.ACTION_MAIN))
        }
    }

    /**
     * ADR-0018 P1 & PSRC-222 — app ĐANG CHẠY (`singleTop`) và người dùng chọn
     * "Mở bằng In4Up" / "Chia sẻ tới In4Up" hoặc bấm một link `in4up://…`.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // PLAN-065 S3 — người dùng vuốt lên/chạm thẻ Quick Preview đang nổi
        // trên app khác: mở đúng reader qua PSRC-222 router bằng payload đã
        // bền hoá ở in4up_incoming (không chép lại từ content:// đã hết hạn).
        val quickPreviewPayload = quickPreviewOpenPayload(intent)
        if (quickPreviewPayload != null) {
            setIntent(Intent(Intent.ACTION_MAIN))
            deliverIncomingPayload(quickPreviewPayload)
            return
        }
        if (IncomingFileResolver.isIncomingFileIntent(intent)) {
            captureIncomingFileIntent(intent, isInitialLaunch = false)
            return
        }
        // PROCESS_TEXT (và từ §6: ACTION_SEND văn bản thuần) đi qua smart
        // split, không đi qua kênh deep link — giữ nguyên "link ready guard"
        // của nhánh gốc cho mọi trường hợp còn lại.
        if (intent.action == Intent.ACTION_PROCESS_TEXT ||
            (intent.action == Intent.ACTION_SEND && sharedPlainText(intent) != null)
        ) {
            val text = selectedProcessText(intent)
            intent.removeExtra(Intent.EXTRA_PROCESS_TEXT)
            intent.removeExtra(Intent.EXTRA_TEXT)
            setIntent(Intent(Intent.ACTION_MAIN))
            if (text != null) {
                val processChannel = processTextChannel
                if (processChannel == null || !processTextListenerReady) {
                    pendingProcessText = text
                } else {
                    processChannel.invokeMethod("onProcessText", text)
                }
            }
            return
        }
        val link = intent.dataString
        if (link.isNullOrEmpty()) return
        // Xóa intent đã nhận để xoay màn hình không chạy lại hành động cũ.
        setIntent(Intent(Intent.ACTION_MAIN))
        val channel = deepLinkChannel
        if (channel == null || !deepLinkListenerReady) {
            // Engine chưa sẵn (rất hiếm) ⇒ để Dart lấy qua getInitialLink.
            pendingDeepLink = link
            return
        }
        channel.invokeMethod("onLink", link)
    }

    private fun captureIncomingFileIntent(
        incoming: Intent,
        isInitialLaunch: Boolean,
    ) {
        val snapshot = Intent(incoming)
        // Xoa intent da nhan de xoay man hinh khong mo lai tep cu.
        setIntent(Intent(Intent.ACTION_MAIN))
        if (isInitialLaunch) {
            initialIncomingInFlight = true
        }
        val ctx = applicationContext
        incomingFileExecutor.execute {
            val payload = try {
                IncomingFileResolver.materializeIncomingIntent(ctx, snapshot)
            } catch (e: Throwable) {
                e.printStackTrace()
                null
            }
            mainHandler.post {
                if (isInitialLaunch) {
                    initialIncomingInFlight = false
                    if (waitingInitialIncomingResults.isNotEmpty()) {
                        val waiters = ArrayList(waitingInitialIncomingResults)
                        waitingInitialIncomingResults.clear()
                        waiters.first().success(payload)
                        for (i in 1 until waiters.size) {
                            waiters[i].success(null)
                        }
                        return@post
                    }
                }
                if (payload == null) return@post
                // PLAN-065 S3 — Quick Preview: intent WARM (app đang chạy nền,
                // người dùng vừa chọn "Mở bằng In4Up" trong app khác) + đủ
                // quyền overlay + tệp PDF/Office ⇒ giơ thẻ kính trên app nguồn
                // và trả task về nền, CHƯA giao cho Dart router. Vuốt lên/chạm
                // thẻ mới vào reader qua ACTION_OPEN ở trên. Cold start giữ
                // nguyên đường mở thẳng (engine còn đang dựng, thẻ chưa có gì
                // để nổi lên trên). Mọi điều kiện hụt đều rơi xuống đường cũ
                // ngay dưới đây — INV của lát: thiếu quyền thì tự ẩn, mở thẳng.
                if (!isInitialLaunch && tryShowQuickPreview(payload)) {
                    moveTaskToBack(true)
                    return@post
                }
                val ch = filesChannel
                if (ch != null && incomingFileListenerReady) {
                    ch.invokeMethod("onIncomingFile", payload)
                } else {
                    pendingIncomingFile = payload
                }
            }
        }
    }

    /**
     * PLAN-065 S3 — thử giơ thẻ Quick Preview cho một payload tệp đã bền hoá.
     *
     * Điều kiện nằm gọn trong [QuickPreviewOverlayService.startFromActivity]:
     * đủ quyền overlay + đuôi PDF/Office + khởi động service thành công.
     * Bất kỳ hụt nào (kể cả exception do ROM) cũng trả false để nơi gọi rơi về
     * đường mở thẳng PSRC-222 — tuyệt đối không vỡ luồng mở file vì thẻ.
     */
    private fun tryShowQuickPreview(payload: Map<String, Any?>): Boolean {
        val displayName = payload["displayName"] as? String ?: return false
        val localPath = payload["localPath"] as? String ?: return false
        if (localPath.isBlank() || displayName.isBlank()) return false
        return try {
            QuickPreviewOverlayService.startFromActivity(
                context = applicationContext,
                localPath = localPath,
                displayName = displayName,
                mimeType = payload["mimeType"] as? String,
                originalUri = payload["originalUri"] as? String,
            )
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    /**
     * PLAN-065 S3 — dựng payload PSRC-222 từ intent mở thẻ của chính app
     * (ACTION_OPEN do QuickPreviewOverlayService phát). Chỉ nhận khi có
     * [QuickPreviewOverlayService.EXTRA_LOCAL_PATH] không rỗng — intent lạ
     * đội action này không có extra thì bị bỏ qua, không mở tuỳ ý đường dẫn.
     */
    private fun quickPreviewOpenPayload(incoming: Intent?): Map<String, Any?>? {
        if (incoming?.action != QuickPreviewOverlayService.ACTION_OPEN) return null
        val localPath = incoming
            .getStringExtra(QuickPreviewOverlayService.EXTRA_LOCAL_PATH)
            ?.takeIf { it.isNotBlank() } ?: return null
        val displayName = incoming
            .getStringExtra(QuickPreviewOverlayService.EXTRA_DISPLAY_NAME)
            ?.takeIf { it.isNotBlank() }
            ?: File(localPath).name
        return mapOf(
            "localPath" to localPath,
            "displayName" to displayName.take(512),
            "mimeType" to incoming.getStringExtra(
                QuickPreviewOverlayService.EXTRA_MIME_TYPE,
            ),
            "originalUri" to incoming.getStringExtra(
                QuickPreviewOverlayService.EXTRA_ORIGINAL_URI,
            ),
            "source" to "quick_preview_open",
        )
    }

    /** PLAN-065 S3 — giao payload tệp cho Dart ngay nếu listener sẵn sàng,
     *  ngược lại giữ ở pendingIncomingFile (khuôn cũ của intent lạnh). */
    private fun deliverIncomingPayload(payload: Map<String, Any?>) {
        val ch = filesChannel
        if (ch != null && incomingFileListenerReady) {
            ch.invokeMethod("onIncomingFile", payload)
        } else {
            pendingIncomingFile = payload
        }
    }

    /**
     * URL của intent khởi động, CHỈ khi đúng scheme/host của app.
     *
     * Kiểm tra ở đây để intent `VIEW audio/<mime>` (tính năng có sẵn) không bị
     * hiểu nhầm thành link từ điển.
     *
     * ⚠ ĐỪNG viết liền "slash rồi dấu sao" trong BẤT KỲ comment nào của file
     * này (ví dụ mime dạng audio + '/' + '*'): Kotlin cho phép block comment
     * LỒNG NHAU, nên cặp "slash-sao" nằm trong comment sẽ MỞ thêm một tầng
     * comment, còn comment doc chỉ đóng 1 tầng ⇒ toàn bộ code phía sau bị coi
     * là comment cho tới cặp "sao-slash" kế tiếp (rơi vào mime SAF picker) ⇒
     * CI đỏ với "Expecting member declaration" ở dòng KHÔNG liên quan (đã xảy
     * ra: run 40628219927 / 40629835587 / 40631471443 / 40633324522).
     */
    // Handle Spannable/CharSequence selections too, and bound untrusted input.
    private fun selectedProcessText(incoming: Intent?): String? {
        if (incoming?.action == Intent.ACTION_PROCESS_TEXT) {
            return selectedProcessTextBody(incoming)
        }
        // §6 — chia sẻ văn bản thuần: không có `EXTRA_TEXT` thì rơi về null và
        // `IncomingFileResolver` cũ vẫn là bên quyết định nếu có `EXTRA_STREAM`.
        if (incoming?.action == Intent.ACTION_SEND) {
            return sharedPlainText(incoming)
        }
        return null
    }

    private fun selectedProcessTextBody(incoming: Intent): String? {
        if (incoming.type != "text/plain") return null
        val text = try { incoming.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString() }
            catch (_: RuntimeException) { null } ?: return null
        return text.takeIf { it.isNotBlank() && it.length <= 32768 }
    }

    /**
     * §6 — `EXTRA_TEXT` của một lần "Chia sẻ tới In4Up" văn bản thuần.
     *
     * Chỉ nhận khi `ACTION_SEND` không kèm tệp: intent có `EXTRA_STREAM` là
     * chia sẻ TỆP và phải đi đường `IncomingFileResolver` như cũ, không được
     * biến thành một lần tra từ điển vô nghĩa.
     *
     * Giới hạn 32 768 ký tự giống `EXTRA_PROCESS_TEXT`: cùng lý do — dữ liệu
     * lạ từ ứng dụng khác, không được để một chuỗi khổng lồ làm nghẽn kênh.
     */
    private fun sharedPlainText(incoming: Intent): String? {
        val hasStream = try { incoming.hasExtra(Intent.EXTRA_STREAM) }
            catch (_: RuntimeException) { false }
        if (hasStream) return null
        val clipCount = try { incoming.clipData?.itemCount ?: 0 }
            catch (_: RuntimeException) { 0 }
        if (clipCount > 0) return null
        val type = incoming.type?.lowercase() ?: ""
        if (type.isNotEmpty() && !type.startsWith("text/")) return null
        val text = try { incoming.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString() }
            catch (_: RuntimeException) { null } ?: return null
        return text.takeIf { it.isNotBlank() && it.length <= 32768 }
    }

    private fun consumeInitialDeepLink(): String? {
        val queued = pendingDeepLink
        pendingDeepLink = null
        if (queued != null) return queued
        val data = intent?.data ?: return null
        val scheme = data.scheme?.lowercase()
        val host = data.host?.lowercase()
        val isAppLink = (scheme == "in4up" || scheme == "i4u") &&
            (host == "dict" || host == "open" || host == "action" || host == "nav")
        val isWebLink = (scheme == "https" || scheme == "http") &&
            (host == "in4up.app" || host == "www.in4up.app")
        if (!isAppLink && !isWebLink) return null
        val consumed = data.toString()
        setIntent(Intent(Intent.ACTION_MAIN))
        return consumed
    }

    /**
     * ADR-0018 P2 — trả `EXTRA_PROCESS_TEXT` MỘT LẦN cho Dart (ProcessTextRouter
     * gọi ngay sau runApp qua `getInitialProcessText`). Đọc xong xoá extra để
     * activity dựng lại (xoay màn/process restore) không gửi lại chuỗi cũ.
     */
    private fun consumeInitialProcessText(): String? {
        val queued = pendingProcessText
        pendingProcessText = null
        return queued
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        pendingProcessText?.let { outState.putString(STATE_PENDING_PROCESS_TEXT, it) }
        // Chỉ lưu khi thật sự có phiên quét đang chờ: instance mới đọc cờ này
        // để biết kết quả máy quét đã bị hệ thống nuốt mất.
        if (scanSessionInFlight) {
            outState.putBoolean(STATE_OCR_SCAN_IN_FLIGHT, true)
        }
    }

    /**
     * Mở màn cho phép "Dừng tối ưu mức sử dụng pin" — trả về true nếu đã mở
     * được một màn nào đó của hệ thống.
     *
     * Thứ tự thử (dừng ở cái đầu tiên mở được):
     *   1. `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` + `package:<appId>` — mở
     *      THẲNG hộp thoại cho In4Up (1 bước, đúng yêu cầu "bấm là vào chỗ mở pin").
     *   2. `ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS` — danh sách app được
     *      miễn tối ưu pin (máy ẩn hộp thoại bước 1).
     *   3. `ACTION_BATTERY_SAVER_SETTINGS` — màn tiết kiệm pin chung.
     *   4. Settings của hệ thống — lưới an toàn cuối.
     *
     * Không bao giờ ném ra Dart: mọi lỗi nuốt lại và trả `false` để UI hiện
     * thông báo hướng dẫn thay vì crash.
     */
    private fun openBatteryOptimizationSettings(): Boolean {
        val candidates = listOf(
            // ⚠ TÊN CHÍNH XÁC là ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
            // (có chữ REQUEST). Viết thiếu REQUEST ⇒ "Unresolved reference"
            // và Kotlin báo cascade sang cả `listOf` / `addFlags` / `action`.
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            },
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in candidates) {
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                Log.i("in4up-battery", "đã mở: ${intent.action}")
                return true
            } catch (e: Exception) {
                // ROM không hỗ trợ action này ⇒ thử action kế tiếp.
                Log.w("in4up-battery", "không mở được ${intent.action}: ${e.message}")
            }
        }
        Log.e("in4up-battery", "không mở được màn tối ưu pin nào")
        return false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(com.in4up.collection.AroundMeVisionPlugin())
        // ADR-0018 P1 — kênh nhận link. Đăng ký TRƯỚC mọi thứ khác để link
        // khởi động không bị mất nếu một plugin phía sau ném lỗi.
        deepLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            deepLinkChannelName,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    // App vừa được mở bằng link ⇒ trả URL một lần rồi xoá.
                    "getInitialLink" -> {
                        deepLinkListenerReady = true
                        result.success(consumeInitialDeepLink())
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // ADR-0018 P2 — chữ bôi chọn từ app khác. Native CHỈ chuyển tiếp
        // `EXTRA_PROCESS_TEXT` thô; smart split nằm ở Dart
        // (features/dictionary/services/process_text_router.dart).
        processTextChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            processTextChannelName,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    // App vừa được mở bằng PROCESS_TEXT ⇒ trả chuỗi một lần.
                    "getInitialProcessText" -> {
                        processTextListenerReady = true
                        result.success(consumeInitialProcessText())
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // BATTERY-OPT-001 — mở màn "Tối ưu pin" của hệ thống cho app này.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, platformChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openBatteryOptimizationSettings" ->
                        result.success(openBatteryOptimizationSettings())
                    else -> result.notImplemented()
                }
            }
        DictionaryBubblePlugin(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            dictionaryBubblePlugin = it
        }
        ScreenTranslatePlugin(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            screenTranslatePlugin = it
        }
        CabinSystemAudioPlugin(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            cabinSystemAudioPlugin = it
        }
        HomeWidgetPlugin(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            homeWidgetPlugin = it
        }
        VieneuRenderPlugin(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            vieneuRenderPlugin = it
        }
        // WEB-LOGIN-INAPP-001: popup đăng nhập thật cho khung đọc web.
        WebPopupPlugin(this, flutterEngine).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
            webPopupPlugin = it
        }
        ocrChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OCR_CHANNEL_NAME)
        ocrChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "probeCapabilities" -> result.success(probeOcrCapabilities())
                "beginScanSession" -> {
                    scanSessionInFlight = true
                    result.success(null)
                }
                "endScanSession" -> {
                    scanSessionInFlight = false
                    result.success(null)
                }
                "pollScanSignal" -> result.success(pollOcrScanSignal())
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanMediaStore" -> result.success(scanMediaStore())
                    "copyContentToCache", "resolveContentToCache", "claimLegacyCache" -> {
                        val uri = call.argument<String>("uri")
                        if (uri == null) {
                            result.success(null)
                        } else {
                            val method = call.method
                            // Copy/hash large files off the Flutter platform thread.
                            audioCacheExecutor.execute {
                                val resolution = audioCacheResolver.resolve(
                                    uri, claimLegacy = method == "claimLegacyCache"
                                )
                                mainHandler.post {
                                    if (method == "copyContentToCache") {
                                        result.success(resolution?.get("path") as? String)
                                    } else {
                                        result.success(resolution)
                                    }
                                }
                            }
                        }
                    }
                    "readAudioDurationMs" -> {
                        val uri = call.argument<String>("uri")
                        result.success(uri?.let { readAudioDurationMs(it) })
                    }
                    else -> result.notImplemented()
                }
            }
        textChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, textChannelName)
        textChannel!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickFolder" -> launchFolderPicker(result)
                    "videoSdkVersion" -> result.success(Build.VERSION.SDK_INT)
                    "scanDeviceVideos" -> {
                        audioCacheExecutor.execute {
                            try {
                                val videos = scanDeviceVideos()
                                mainHandler.post { result.success(videos) }
                            } catch (e: Exception) {
                                mainHandler.post { result.error("SCAN_FAILED", e.message, null) }
                            }
                        }
                    }
                    "normalizeTreeUri" -> {
                        val treeUri = call.argument<String>("treeUri")
                        result.success(treeUri?.let { normalizeTreeUri(it) })
                    }
                    "scanTree" -> {
                        val treeUri = call.argument<String>("treeUri")
                        val scanId = call.argument<String>("scanId")
                        // Danh sách extension muốn quét (chữ thường, không kèm
                        // dấu chấm). null/rỗng → dùng bộ mặc định textExtensions
                        // (giữ tương thích với Thư viện đọc). Thư viện video
                        // truyền ["mp4","mkv",...,"srt","vtt",...] để quét cả
                        // video lẫn phụ đề trong cùng một lượt.
                        val exts = call.argument<List<String>>("extensions")
                            ?.mapNotNull { it?.toString()?.lowercase() }
                            ?.toSet()
                        if (treeUri.isNullOrBlank()) {
                            result.success(emptyList<Map<String, Any?>>())
                        } else {
                            if (!scanId.isNullOrBlank()) {
                                cancelledScanIds.remove(scanId)
                            }
                            // PSRC-206: chạy SAF traversal ngoài UI thread để không
                            // khóa khung hình / gây ANR trên thư mục lớn.
                            textScanExecutor.execute {
                                try {
                                    val scanned = scanTextTree(
                                        treeUri = treeUri,
                                        extensions = exts,
                                        scanId = scanId,
                                    )
                                    val cancelled = !scanId.isNullOrBlank() &&
                                        cancelledScanIds.remove(scanId)
                                    mainHandler.post {
                                        if (cancelled) {
                                            result.error("SCAN_CANCELLED", "Đã dừng quét thư mục.", null)
                                        } else {
                                            result.success(scanned)
                                        }
                                    }
                                } catch (se: SecurityException) {
                                    if (!scanId.isNullOrBlank()) cancelledScanIds.remove(scanId)
                                    // Mất persistable permission (gỡ/cập nhật app,
                                    // user thu hồi quyền) → phía Dart hiện lỗi +
                                    // hướng user CHỌN LẠI thư mục.
                                    mainHandler.post {
                                        result.error(
                                            "PERMISSION_LOST",
                                            "Mất quyền đọc thư mục: ${se.message}",
                                            null,
                                        )
                                    }
                                } catch (iae: IllegalArgumentException) {
                                    if (!scanId.isNullOrBlank()) cancelledScanIds.remove(scanId)
                                    mainHandler.post {
                                        result.error("BAD_URI", iae.message, null)
                                    }
                                } catch (e: Exception) {
                                    if (!scanId.isNullOrBlank()) cancelledScanIds.remove(scanId)
                                    mainHandler.post {
                                        result.error("SCAN_FAILED", e.message, null)
                                    }
                                }
                            }
                        }
                    }
                    "cancelScanTree" -> {
                        val scanId = call.argument<String>("scanId")
                        if (!scanId.isNullOrBlank()) {
                            cancelledScanIds.add(scanId)
                        }
                        result.success(true)
                    }
                    "keepTreePermission" -> {
                        val treeUri = call.argument<String>("treeUri")
                        result.success(treeUri?.let { keepTreePermission(it) } ?: false)
                    }
                    "videoSourceMetadata" -> {
                        val uri = call.argument<String>("uri")
                        if (uri.isNullOrBlank()) {
                            result.success(null)
                        } else {
                            Thread {
                                val metadata = queryVideoSourceMetadata(uri)
                                runOnUiThread { result.success(metadata) }
                            }.start()
                        }
                    }
                    // M4U-IMPORT-002 — copy 1 file SAF (content://) ra đường dẫn
                    // thật (model .onnx nặng hàng trăm MB ⇒ copy nền, KHÔNG
                    // chạy trên luồng chính để tránh ANR).
                    "copyDocumentToPath" -> {
                        val uri = call.argument<String>("uri")
                        val destination = call.argument<String>("destination")
                        if (uri.isNullOrBlank() || destination.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            Thread {
                                val copied = copyContentToPath(uri, destination)
                                runOnUiThread { result.success(copied) }
                            }.start()
                        }
                    }
                    "copyContentToCache" -> {
                        val uri = call.argument<String>("uri")
                        if (uri.isNullOrBlank()) {
                            result.success(null)
                        } else {
                            // PSRC-206: mở tài liệu lớn (.pdf/.docx) từ SAF không
                            // copy đồng bộ trên main thread.
                            audioCacheExecutor.execute {
                                val cachedPath = copyContentToCache(uri)
                                mainHandler.post { result.success(cachedPath) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, dictionaryChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickFolder" -> launchFolderPicker(result)
                    "pickDocuments" -> launchDictionaryDocumentsPicker(result)
                    "scanFolder" -> {
                        val treeUri = call.argument<String>("treeUri")
                        val exts = call.argument<List<String>>("extensions")
                            ?.mapNotNull { it?.toString()?.lowercase() }
                            ?.toSet()
                        if (treeUri.isNullOrBlank()) {
                            result.success(emptyList<Map<String, Any?>>())
                        } else {
                            textScanExecutor.execute {
                                try {
                                    val scanned = scanTextTree(treeUri, exts)
                                    mainHandler.post { result.success(scanned) }
                                } catch (se: SecurityException) {
                                    mainHandler.post {
                                        result.error("PERMISSION_LOST", se.message, null)
                                    }
                                } catch (iae: IllegalArgumentException) {
                                    mainHandler.post {
                                        result.error("BAD_URI", iae.message, null)
                                    }
                                } catch (e: Exception) {
                                    mainHandler.post {
                                        result.error("SCAN_FAILED", e.message, null)
                                    }
                                }
                            }
                        }
                    }
                    "isDocumentAccessible" -> {
                        val uri = call.argument<String>("uri")
                        if (uri.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            Thread {
                                val accessible = isDocumentAccessible(uri)
                                runOnUiThread { result.success(accessible) }
                            }.start()
                        }
                    }
                    "openRandomAccess" -> {
                        val uri = call.argument<String>("uri")
                        if (uri.isNullOrBlank()) {
                            result.error("BAD_URI", "Thiếu SAF document URI.", null)
                        } else {
                            Thread {
                                try {
                                    val opened = openDictionaryDocument(uri)
                                    runOnUiThread { result.success(opened) }
                                } catch (e: SecurityException) {
                                    runOnUiThread {
                                        result.error("PERMISSION_LOST", e.message, null)
                                    }
                                } catch (e: FileNotFoundException) {
                                    runOnUiThread {
                                        result.error("SOURCE_UNAVAILABLE", e.message, null)
                                    }
                                } catch (e: UnsupportedOperationException) {
                                    runOnUiThread {
                                        result.error("NOT_SEEKABLE", e.message, null)
                                    }
                                } catch (e: Exception) {
                                    runOnUiThread {
                                        result.error("SOURCE_UNAVAILABLE", e.message, null)
                                    }
                                }
                            }.start()
                        }
                    }
                    "readRandomAccess" -> {
                        val id = call.argument<String>("id")
                        val offset = call.argument<Number>("offset")?.toLong()
                        val count = call.argument<Number>("count")?.toInt()
                        if (id.isNullOrBlank() || offset == null || count == null) {
                            result.error("BAD_RANGE", "Thiếu tham số đọc file.", null)
                        } else {
                            Thread {
                                try {
                                    val bytes = readDictionaryRange(id, offset, count)
                                    runOnUiThread { result.success(bytes) }
                                } catch (e: SecurityException) {
                                    runOnUiThread {
                                        result.error("PERMISSION_LOST", e.message, null)
                                    }
                                } catch (e: FileNotFoundException) {
                                    runOnUiThread {
                                        result.error("SOURCE_UNAVAILABLE", e.message, null)
                                    }
                                } catch (e: UnsupportedOperationException) {
                                    runOnUiThread {
                                        result.error("NOT_SEEKABLE", e.message, null)
                                    }
                                } catch (e: Exception) {
                                    runOnUiThread {
                                        result.error("READ_FAILED", e.message, null)
                                    }
                                }
                            }.start()
                        }
                    }
                    "closeRandomAccess" -> {
                        val id = call.argument<String>("id")
                        if (id != null) closeDictionaryDocument(id)
                        result.success(null)
                    }
                    "copyDocumentToPath" -> {
                        val uri = call.argument<String>("uri")
                        val destination = call.argument<String>("destination")
                        if (uri.isNullOrBlank() || destination.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            // MDD files can be hundreds of MB. Keep the existing
                            // copy/import mode off Android's main thread.
                            Thread {
                                val copied = copyContentToPath(uri, destination)
                                runOnUiThread { result.success(copied) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        val exportChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            filesChannelName,
        )
        exportChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialIncomingFile" -> {
                    incomingFileListenerReady = true
                    if (initialIncomingInFlight && pendingIncomingFile == null) {
                        waitingInitialIncomingResults.add(result)
                    } else {
                        val payload = pendingIncomingFile
                        pendingIncomingFile = null
                        result.success(payload)
                    }
                }
                "getAndroidSdkInt" -> result.success(Build.VERSION.SDK_INT)
                "getLegacyDownloadsRoot" -> {
                    result.success(ExportStorageHelper.legacyDownloadsRoot())
                }
                "pickExportTree" -> launchExportFolderPicker(result)
                "isExportTreeWritable" -> {
                    val treeUri = call.argument<String>("treeUri")
                    if (treeUri.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        Thread {
                            val ok = ExportStorageHelper.isTreeWritable(
                                applicationContext,
                                treeUri,
                            )
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                }
                "saveFileToDownloads" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    val subFolder = call.argument<String>("subFolder") ?: "In4Up"
                    if (sourcePath.isNullOrBlank() || fileName.isNullOrBlank()) {
                        result.error("BAD_ARGS", "Thiếu sourcePath hoặc fileName.", null)
                    } else {
                        Thread {
                            try {
                                val saved = ExportStorageHelper.saveToDownloads(
                                    context = applicationContext,
                                    sourceFile = File(sourcePath),
                                    desiredFileName = fileName,
                                    mimeType = mimeType,
                                    subFolder = subFolder,
                                )
                                runOnUiThread { result.success(saved) }
                            } catch (e: SecurityException) {
                                runOnUiThread {
                                    result.error("PERMISSION_DENIED", e.message, null)
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("EXPORT_FAILED", e.message, null)
                                }
                            }
                        }.start()
                    }
                }
                "saveFileToSafTree" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val treeUri = call.argument<String>("treeUri")
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    if (sourcePath.isNullOrBlank() ||
                        treeUri.isNullOrBlank() ||
                        fileName.isNullOrBlank()
                    ) {
                        result.error("BAD_ARGS", "Thiếu sourcePath, treeUri hoặc fileName.", null)
                    } else {
                        Thread {
                            try {
                                val saved = ExportStorageHelper.saveToSafTree(
                                    context = applicationContext,
                                    sourceFile = File(sourcePath),
                                    treeUriString = treeUri,
                                    desiredFileName = fileName,
                                    mimeType = mimeType,
                                )
                                runOnUiThread { result.success(saved) }
                            } catch (e: SecurityException) {
                                runOnUiThread {
                                    result.error("PERMISSION_LOST", e.message, null)
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("EXPORT_FAILED", e.message, null)
                                }
                            }
                        }.start()
                    }
                }
                "openExportLocation" -> {
                    val kind = call.argument<String>("kind") ?: ""
                    val location = call.argument<String>("location") ?: ""
                    val fileUri = call.argument<String>("fileUri")
                    result.success(
                        ExportStorageHelper.openExportFolder(
                            activity = this,
                            kind = kind,
                            location = location,
                            fileUri = fileUri,
                        ),
                    )
                }
                else -> result.notImplemented()
            }
        }
        filesChannel = exportChannel
    }

    // ═══════════════════════════════════════════════════════════
    // in4up/textlib — SAF folder picker (ACTION_OPEN_DOCUMENT_TREE)
    // ═══════════════════════════════════════════════════════════

    private fun launchFolderPicker(result: MethodChannel.Result) {
        if (pendingFolderPicker != null ||
            pendingDictionaryDocumentsPicker != null ||
            pendingExportFolderPicker != null
        ) {
            result.error("PICKER_BUSY", "SAF picker đang mở.", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
            // Cho phép truy cập cả thẻ SD/USB OTG trong DocumentsUI.
            addFlags(Intent.FLAG_GRANT_PREFIX_URI_PERMISSION)
        }
        pendingFolderPicker = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, reqOpenTextTree)
        } catch (e: Exception) {
            pendingFolderPicker = null
            result.error("PICKER_UNAVAILABLE", e.message, null)
        }
    }

    private fun launchExportFolderPicker(result: MethodChannel.Result) {
        if (pendingFolderPicker != null ||
            pendingDictionaryDocumentsPicker != null ||
            pendingExportFolderPicker != null
        ) {
            result.error("PICKER_BUSY", "SAF picker đang mở.", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PREFIX_URI_PERMISSION)
        }
        pendingExportFolderPicker = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, reqOpenExportTree)
        } catch (e: Exception) {
            pendingExportFolderPicker = null
            result.error("PICKER_UNAVAILABLE", e.message, null)
        }
    }

    private fun launchDictionaryDocumentsPicker(result: MethodChannel.Result) {
        if (pendingFolderPicker != null ||
            pendingDictionaryDocumentsPicker != null ||
            pendingExportFolderPicker != null
        ) {
            result.error("PICKER_BUSY", "SAF picker đang mở.", null)
            return
        }
        // Viết tuần tự (không dùng apply) cho rõ ràng; mime SAF đặt ở dưới.
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = "*/*"
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        intent.addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        pendingDictionaryDocumentsPicker = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, reqOpenDictionaryDocuments)
        } catch (e: Exception) {
            pendingDictionaryDocumentsPicker = null
            result.error("PICKER_UNAVAILABLE", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            reqOpenTextTree -> handleFolderPickerResult(resultCode, data)
            reqOpenDictionaryDocuments -> handleDictionaryDocumentsResult(resultCode, data)
            reqOpenExportTree -> handleExportFolderPickerResult(resultCode, data)
        }
    }

    private fun handleExportFolderPickerResult(resultCode: Int, data: Intent?) {
        val pending = pendingExportFolderPicker
        pendingExportFolderPicker = null
        if (pending == null) return
        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.success(null)
            return
        }
        val uri = data.data
        if (uri == null) {
            pending.success(null)
            return
        }
        val writeFlag = data.flags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        if (writeFlag == 0) {
            pending.error("PERMISSION_DENIED", "Thư mục chọn không cấp quyền ghi.", null)
            return
        }
        try {
            val takeFlags = data.flags and (
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
            contentResolver.takePersistableUriPermission(uri, takeFlags)
        } catch (_: SecurityException) {
            // Neu provider chi cho quyen tam thoi trong phien hien tai thi van dung duoc cho 1 lan xuat.
        }
        pending.success(
            mapOf(
                "uri" to uri.toString(),
                "displayName" to ExportStorageHelper.queryTreeDisplayName(applicationContext, uri),
            ),
        )
    }

    private fun handleFolderPickerResult(resultCode: Int, data: Intent?) {
        val pending = pendingFolderPicker
        pendingFolderPicker = null
        if (pending == null) return
        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.success(null)
            return
        }
        val uri = data.data
        if (uri == null) {
            pending.success(null)
            return
        }
        try {
            val readFlag = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            if (readFlag == 0) {
                pending.error("PERMISSION_PERSIST_FAILED", "SAF không cấp quyền đọc.", null)
                return
            }
            contentResolver.takePersistableUriPermission(uri, readFlag)
            pending.success(uri.toString())
        } catch (e: Exception) {
            pending.error("PERMISSION_PERSIST_FAILED", e.message, null)
        }
    }

    private fun handleDictionaryDocumentsResult(resultCode: Int, data: Intent?) {
        val pending = pendingDictionaryDocumentsPicker
        pendingDictionaryDocumentsPicker = null
        if (pending == null) return
        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.success(null)
            return
        }

        val uris = mutableListOf<Uri>()
        data.clipData?.let { clip ->
            for (index in 0 until clip.itemCount) {
                clip.getItemAt(index).uri?.let(uris::add)
            }
        }
        if (uris.isEmpty()) data.data?.let(uris::add)
        if (uris.isEmpty()) {
            pending.success(emptyList<Map<String, Any?>>())
            return
        }

        try {
            val readFlag = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            if (readFlag == 0) {
                pending.error("PERMISSION_PERSIST_FAILED", "SAF không cấp quyền đọc.", null)
                return
            }
            val documents = uris.distinct().map { uri ->
                contentResolver.takePersistableUriPermission(uri, readFlag)
                val metadata = queryDocumentMetadata(uri)
                val name = metadata.first ?: uri.lastPathSegment ?: "dictionary.bin"
                val dot = name.lastIndexOf('.')
                val ext = if (dot >= 0 && dot < name.length - 1) {
                    name.substring(dot + 1).lowercase()
                } else {
                    ""
                }
                mapOf(
                    "uri" to uri.toString(),
                    "name" to name,
                    "relativePath" to name,
                    "sizeBytes" to metadata.second,
                    "ext" to ext,
                )
            }
            pending.success(documents)
        } catch (e: SecurityException) {
            pending.error("PERMISSION_PERSIST_FAILED", e.message, null)
        } catch (e: Exception) {
            pending.error("PICK_FAILED", e.message, null)
        }
    }

    // Best-effort metadata only, not a content fingerprint. Some providers
    // omit fields or reject queries; callers must treat null as unknown.
    private fun queryVideoSourceMetadata(rawUri: String): Map<String, Long>? {
        return try {
            val uri = Uri.parse(rawUri)
            if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                if (!cursor.moveToFirst()) return null
                fun positiveValue(column: String): Long? {
                    val index = cursor.getColumnIndex(column)
                    if (index < 0 || cursor.isNull(index)) return null
                    return cursor.getLong(index).takeIf { it > 0 }
                }
                val size = positiveValue(OpenableColumns.SIZE)
                val documentModified = positiveValue(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
                val mediaModified = positiveValue(MediaStore.MediaColumns.DATE_MODIFIED)
                val modified = documentModified ?: mediaModified?.let { seconds ->
                    if (seconds <= Long.MAX_VALUE / 1000) seconds * 1000 else null
                }
                val result = mutableMapOf<String, Long>()
                if (size != null) result["sizeBytes"] = size
                if (modified != null) result["modifiedMs"] = modified
                result
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun queryDocumentMetadata(uri: Uri): Pair<String?, Long> {
        return try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null,
                null,
                null,
            )?.use { cursor ->
                if (!cursor.moveToFirst()) return null to 0L
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                val name = if (nameIndex >= 0) cursor.getString(nameIndex) else null
                val size = if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                    cursor.getLong(sizeIndex)
                } else {
                    0L
                }
                name to size
            } ?: (null to 0L)
        } catch (_: Exception) {
            null to 0L
        }
    }

    // ═══════════════════════════════════════════════════════════
    // in4up/textlib — quét thư mục (SAF tree) cho Thư viện đọc
    // ═══════════════════════════════════════════════════════════

    /**
     * Chuẩn hoá về SAF tree URI (content://):
     * - content:// sẵn → giữ nguyên.
     * - Legacy raw path (/storage/... — do file_picker trả về lúc trước) →
     *   content://com.android.externalstorage.documents/tree/<docId>.
     * - file:///storage/... → xử lý như raw path.
     * - Không đổi được → null.
     */
    private fun normalizeTreeUri(raw: String): String? {
        val parsed = Uri.parse(raw)
        if (parsed.scheme == "content") return raw
        val path = (if (parsed.scheme == "file") parsed.path else raw)
            ?.trimEnd('/')
            .orEmpty()
        if (path.isEmpty()) return null
        val docId = docIdFromStoragePath(path) ?: return null
        return DocumentsContract.buildTreeDocumentUri(
            "com.android.externalstorage.documents",
            docId,
        ).toString()
    }

    /**
     * Raw storage path → SAF documentId:
     *   /storage/emulated/0/a/b, /sdcard/a/b        → "primary:a/b"
     *   /storage/emulated/<userId>/a/b              → "primary:a/b"
     *   /storage/<volume-uuid>/a/b (thẻ SD/USB OTG) → "<volume-uuid>:a/b"
     *     (vd /storage/3033-3963/2_DOI_SONG/... → "3033-3963:2_DOI_SONG/...")
     */
    private fun docIdFromStoragePath(path: String): String? {
        if (!path.startsWith("/")) return null
        // Alias của bộ nhớ trong chính.
        for (prefix in listOf(
            "/storage/emulated/0", "/sdcard", "/mnt/sdcard", "/storage/self/primary",
        )) {
            if (path == prefix) return "primary:"
            if (path.startsWith("$prefix/")) {
                return "primary:" + path.removePrefix("$prefix/")
            }
        }
        // Multi-user: /storage/emulated/<userId>/<rel>
        val emu = Regex("^/storage/emulated/\\d+(?:/(.*))?$").find(path)
        if (emu != null) return "primary:" + emu.groupValues[1]
        // Thẻ SD / USB OTG: /storage/<volume-uuid>/<rel>
        val vol = Regex("^/storage/([^/]+)(?:/(.*))?$").find(path)
        if (vol != null) return "${vol.groupValues[1]}:${vol.groupValues[2]}"
        return null
    }

    private fun keepTreePermission(treeUri: String): Boolean {
        return try {
            // Normalize TRƯỚC: raw path (/storage/...) không có grant nào →
            // SecurityException; phải persist trên SAF URI tương ứng (grant
            // từ picker — mới pick xong vẫn còn trong phiên → persist được).
            val normalized = normalizeTreeUri(treeUri) ?: treeUri
            contentResolver.takePersistableUriPermission(
                Uri.parse(normalized),
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
            true
        } catch (e: Exception) {
            // Không còn grant (đổi thiết bị/app reinstall từ lâu) — không
            // nghiêm trọng: scan sẽ báo PERMISSION_LOST, user chọn lại.
            e.printStackTrace()
            false
        }
    }

    private val ignoredScanDirectories = setOf(
        ".git",
        ".svn",
        ".hg",
        ".trash",
        ".thumbnails",
        "node_modules",
        "__pycache__",
    )

    private fun isScanCancelled(scanId: String?): Boolean {
        if (Thread.currentThread().isInterrupted) return true
        return !scanId.isNullOrBlank() && cancelledScanIds.contains(scanId)
    }

    private fun scanTextTree(
        treeUri: String,
        extensions: Set<String>? = null,
        scanId: String? = null,
    ): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        // Bộ extension hiệu lực: caller truyền → dùng; không → textExtensions.
        val exts = if (extensions.isNullOrEmpty()) textExtensions else extensions
        val normalized = normalizeTreeUri(treeUri)
            ?: throw IllegalArgumentException(
                "Không phải SAF tree URI / đường dẫn hợp lệ: $treeUri",
            )
        val rootUri = Uri.parse(normalized)
        val rootDocId = try {
            DocumentsContract.getTreeDocumentId(rootUri)
        } catch (e: Exception) {
            // Tên thư mục chứa ký tự đặc biệt (vd dấu gạch chéo, dấu
            // tiếng Việt) → getTreeDocumentId có thể lỗi percent-encoding.
            // Fallback: lấy segment sau "/tree/" và DECODE an toàn
            // (giữ nguyên % lỗi thay vì throw).
            e.printStackTrace()
            val idx = normalized.lastIndexOf("/tree/")
            if (idx >= 0) safeDecodePercent(normalized.substring(idx + "/tree/".length)) else ""
        }
        if (rootDocId.isBlank()) return out
        var lastProgressEmitMs = 0L
        fun maybeEmitProgress(folder: String) {
            if (scanId.isNullOrBlank()) return
            val now = android.os.SystemClock.elapsedRealtime()
            if (now - lastProgressEmitMs < 150L) return
            lastProgressEmitMs = now
            val count = out.size
            mainHandler.post {
                textChannel?.invokeMethod(
                    "onScanProgress",
                    mapOf(
                        "scanId" to scanId,
                        "count" to count,
                        "folder" to folder,
                    ),
                )
            }
        }
        try {
            scanTextFolder(
                treeUri = rootUri,
                docId = rootDocId,
                out = out,
                depth = 0,
                extensions = exts,
                relativeDir = "",
                scanId = scanId,
                onProgress = ::maybeEmitProgress,
            )
        } catch (e: SecurityException) {
            // Mất quyền từ gốc (chưa quét được file nào) → ném lên để báo
            // PERMISSION_LOST. Mất quyền giữa chừng (thư mục con) → trả
            // phần đã quét được.
            if (out.isEmpty()) throw e
            e.printStackTrace()
        }
        return out
    }

    /// Decode percent-encoding AN TOÀN: giữ nguyên % lỗi (không throw).
    private fun safeDecodePercent(s: String): String {
        val sb = StringBuilder()
        var i = 0
        while (i < s.length) {
            val c = s[i]
            if (c == '%' && i + 2 < s.length) {
                val hex = s.substring(i + 1, i + 3)
                val code = hex.toIntOrNull(16)
                if (code != null) {
                    sb.appendCodePoint(code)
                    i += 3
                    continue
                }
            }
            sb.append(c)
            i++
        }
        return sb.toString()
    }

    private fun scanTextFolder(
        treeUri: Uri,
        docId: String,
        out: MutableList<Map<String, Any?>>,
        depth: Int,
        extensions: Set<String> = textExtensions,
        relativeDir: String = "",
        scanId: String? = null,
        onProgress: ((String) -> Unit)? = null,
    ) {
        // Giới hạn: depth 12, 5000 file — đủ cho thư viện sách, tránh quét
        // hang trên tree khổng lồ.
        if (depth > 12 || out.size >= 5000 || isScanCancelled(scanId)) return
        onProgress?.invoke(relativeDir)
        val childUri = try {
            DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, docId)
        } catch (e: Exception) {
            // docId chứa ký tự đặc biệt (vd dấu gạch chéo) → buildChild
            // DocumentsUriUsingTree có thể lỗi percent-encoding. Fallback:
            // encode docId thủ công an toàn (slash → %2F).
            e.printStackTrace()
            Uri.parse(treeUri.toString())
                .buildUpon()
                .appendPath("document")
                .appendPath(Uri.encode(docId))
                .build()
        }
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        // PSRC-206: thu thập thư mục con rồi ĐÓNG Cursor ngay trước khi đệ quy,
        // tránh giữ 10+ Binder CursorWindow mở lồng nhau khi duyệt cây lớn.
        val childDirectories = ArrayList<Pair<String, String>>()
        try {
            contentResolver.query(childUri, projection, null, null, null)?.use { c ->
                val idCol = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                val nameCol = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                val sizeCol = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_SIZE)
                val modCol = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
                val mimeCol = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)

                while (c.moveToNext() && out.size < 5000 && !isScanCancelled(scanId)) {
                    val id = c.getString(idCol) ?: continue
                    val name = c.getString(nameCol) ?: ""
                    val mime = c.getString(mimeCol) ?: ""

                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        val lowerName = name.lowercase(Locale.ROOT)
                        if (ignoredScanDirectories.contains(lowerName)) continue
                        if (depth == 0 && lowerName == "android") continue
                        childDirectories.add(id to "$relativeDir$name/")
                        continue
                    }

                    val dot = name.lastIndexOf('.')
                    val ext = if (dot >= 0 && dot < name.length - 1) {
                        name.substring(dot + 1).lowercase()
                    } else {
                        ""
                    }
                    if (!extensions.contains(ext)) continue

                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, id)
                    out.add(
                        mapOf(
                            "uri" to docUri.toString(),
                            "name" to name,
                            "relativePath" to "$relativeDir$name",
                            // Thư mục chứa file (PLAN-042): Dart cần tên thư mục
                            // để dựng lại series/vị Thầy khi quét THƯ MỤC GỐC.
                            // Rỗng = file nằm ngay thư mục gốc.
                            "relativeDir" to relativeDir,
                            "sizeBytes" to c.getLong(sizeCol),
                            "dateModifiedMs" to c.getLong(modCol),
                            "ext" to ext,
                        ),
                    )
                    if (out.size % 50 == 0) {
                        onProgress?.invoke(relativeDir)
                    }
                }
            }
        } catch (e: SecurityException) {
            // Mất quyền → KHÔNG nuốt (nuốt sẽ khiến UI tưởng nhầm "thư mục
            // trống"), ném lên scanTextTree xử lý.
            throw e
        } catch (e: Exception) {
            // Thư mục con không truy cập được (lỗi khác) — bỏ qua, tiếp tục.
            e.printStackTrace()
        }

        for ((subId, subRelDir) in childDirectories) {
            if (out.size >= 5000 || isScanCancelled(scanId)) break
            scanTextFolder(
                treeUri = treeUri,
                docId = subId,
                out = out,
                depth = depth + 1,
                extensions = extensions,
                relativeDir = subRelDir,
                scanId = scanId,
                onProgress = onProgress,
            )
        }
    }

    private fun isDocumentAccessible(documentUri: String): Boolean {
        return try {
            val uri = Uri.parse(documentUri)
            if (uri.scheme != "content") return false
            contentResolver.openFileDescriptor(uri, "r")?.use { true } ?: false
        } catch (_: Exception) {
            false
        }
    }

    /** Open and retain a seekable SAF PFD; Dart receives only an opaque id. */
    private fun openDictionaryDocument(documentUri: String): Map<String, Any> {
        val uri = Uri.parse(documentUri)
        if (uri.scheme != "content") {
            throw IllegalArgumentException("Không phải SAF document URI: $documentUri")
        }
        val descriptor = contentResolver.openAssetFileDescriptor(uri, "r")
            ?: throw FileNotFoundException("SAF document không mở được: $documentUri")
        val statSize = descriptor.parcelFileDescriptor.statSize
        val length = if (descriptor.length >= 0) {
            descriptor.length
        } else if (statSize >= descriptor.startOffset) {
            statSize - descriptor.startOffset
        } else {
            // Some document providers do not expose fstat size on the PFD but
            // do provide OpenableColumns.SIZE in their metadata cursor.
            queryDocumentMetadata(uri).second
        }
        if (length < 0) {
            descriptor.close()
            throw UnsupportedOperationException("Provider không cung cấp kích thước file.")
        }
        try {
            Os.lseek(
                descriptor.parcelFileDescriptor.fileDescriptor,
                descriptor.startOffset,
                OsConstants.SEEK_SET,
            )
        } catch (error: ErrnoException) {
            descriptor.close()
            if (error.errno == OsConstants.ESPIPE) {
                throw UnsupportedOperationException(
                    "Provider chỉ cấp stream, không hỗ trợ seek ngẫu nhiên.",
                    error,
                )
            }
            throw error
        }

        val id = UUID.randomUUID().toString()
        openDictionaryDocuments[id] = OpenDictionaryDocument(
            descriptor = descriptor,
            startOffset = descriptor.startOffset,
            length = length,
        )
        return mapOf("id" to id, "length" to length)
    }

    /** Read at most 64 KiB from a retained seekable document descriptor. */
    private fun readDictionaryRange(id: String, offset: Long, count: Int): ByteArray {
        val handle = openDictionaryDocuments[id]
            ?: throw FileNotFoundException("SAF reader handle is closed.")
        if (offset < 0 || offset > handle.length || count < 0 || count > maxDictionaryReadBytes) {
            throw IllegalArgumentException("Offset/count ngoài phạm vi hoặc vượt 64 KiB.")
        }
        val amount = minOf(count.toLong(), handle.length - offset).toInt()
        if (amount == 0) return byteArrayOf()

        synchronized(handle) {
            val fd = handle.descriptor.parcelFileDescriptor.fileDescriptor
            try {
                Os.lseek(fd, handle.startOffset + offset, OsConstants.SEEK_SET)
            } catch (error: ErrnoException) {
                if (error.errno == OsConstants.ESPIPE) {
                    throw UnsupportedOperationException(
                        "Provider không còn hỗ trợ seek ngẫu nhiên.",
                        error,
                    )
                }
                if (error.errno == OsConstants.EBADF || error.errno == OsConstants.ENOENT) {
                    throw FileNotFoundException(
                        error.message ?: "SAF source is no longer available.",
                    )
                }
                throw error
            }
            val bytes = ByteArray(amount)
            var read = 0
            while (read < amount) {
                val countRead = try {
                    Os.read(fd, bytes, read, amount - read)
                } catch (error: ErrnoException) {
                    if (error.errno == OsConstants.EBADF || error.errno == OsConstants.ENOENT) {
                        throw FileNotFoundException(
                            error.message ?: "SAF source is no longer available.",
                        )
                    }
                    throw error
                }
                if (countRead <= 0) break
                read += countRead
            }
            return if (read == amount) bytes else bytes.copyOf(read)
        }
    }

    private fun closeDictionaryDocument(id: String) {
        val handle = openDictionaryDocuments.remove(id) ?: return
        try {
            handle.descriptor.close()
        } catch (_: Exception) {
            // Best-effort close after app-side cancellation/provider removal.
        }
    }

    private fun copyContentToCache(contentUri: String): String? {
        return try {
            val resolver: ContentResolver = contentResolver
            val uri = Uri.parse(contentUri)
            val input = resolver.openInputStream(uri) ?: return null

            // Tên file tạm: giữ extension nếu lấy được từ OpenableColumns,
            // lọc ký tự đường dẫn lạ (/, \, :) để FileOutputStream không lỗi.
            val rawName = queryDisplayName(resolver, uri) ?: "doc_${System.currentTimeMillis()}.bin"
            val safeName = rawName
                .replace(Regex("[/\\\\:*?\"<>|\\u0000]"), "_")
                .trim()
                .ifEmpty { "doc_${System.currentTimeMillis()}.bin" }
            val outFile = File(cacheDir, "in4up_$safeName")
            FileOutputStream(outFile).use { output ->
                input.use { inputStream ->
                    inputStream.copyTo(output)
                }
            }
            outFile.absolutePath
        } catch (e: Exception) {
            e.printStackTrace()
            null
        }
    }

    /**
     * Materialize one SAF document at an app-owned path.  MDX parsing needs a
     * seekable File and cannot operate on a content:// URI directly.  The
     * destination is always supplied by Dart under the app documents/cache
     * directory; a partial destination is removed on failure.
     */
    private fun copyContentToPath(contentUri: String, destination: String): Boolean {
        val outputFile = File(destination)
        return try {
            val input = contentResolver.openInputStream(Uri.parse(contentUri))
                ?: return false
            outputFile.parentFile?.mkdirs()
            FileOutputStream(outputFile).use { output ->
                input.use { inputStream ->
                    inputStream.copyTo(output)
                }
            }
            true
        } catch (e: Exception) {
            e.printStackTrace()
            try {
                outputFile.delete()
            } catch (_: Exception) {
            }
            false
        }
    }

    private fun queryDisplayName(resolver: ContentResolver, uri: Uri): String? {
        return try {
            val cols = arrayOf(MediaStore.Audio.Media.DISPLAY_NAME)
            resolver.query(uri, cols, null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        } catch (e: Exception) {
            null
        }
    }

    /**
     * Thời lượng file audio (ms) — MediaMetadataRetriever, đọc được cả
     * content:// lẫn đường dẫn cục bộ.
     *
     * Dùng cho auto-TOC (Âm mục): khi waveform/ffmpeg không dùng được, app
     * vẫn chia đều mục lục theo thời lượng → không còn báo "không tạo được
     * mục lục". Lỗi / metadata trống → null (Dart tự xử lý tiếp).
     */
    private fun readAudioDurationMs(pathOrUri: String): Long? {
        var retriever: MediaMetadataRetriever? = null
        return try {
            retriever = MediaMetadataRetriever()
            if (pathOrUri.startsWith("content://") || pathOrUri.startsWith("file://")) {
                retriever.setDataSource(this, Uri.parse(pathOrUri))
            } else {
                val f = File(pathOrUri)
                if (!f.exists()) return null
                retriever.setDataSource(f.absolutePath)
            }
            val raw = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            raw?.toLongOrNull()?.takeIf { it > 0 }
        } catch (e: Exception) {
            e.printStackTrace()
            null
        } finally {
            try {
                retriever?.release()
            } catch (_: Exception) {
            }
        }
    }

    override fun onDestroy() {
        cabinSystemAudioPlugin?.detach()
        cabinSystemAudioPlugin = null
        homeWidgetPlugin?.detach()
        homeWidgetPlugin = null
        vieneuRenderPlugin?.detach()
        vieneuRenderPlugin = null
        webPopupPlugin?.detach()
        webPopupPlugin = null
        dictionaryBubblePlugin?.detach()
        dictionaryBubblePlugin = null
        screenTranslatePlugin?.detach()
        screenTranslatePlugin = null
        openDictionaryDocuments.keys.toList().forEach(::closeDictionaryDocument)
        ocrChannel = null
        textChannel = null
        audioCacheExecutor.shutdown()
        textScanExecutor.shutdownNow()
        super.onDestroy()
    }

    /**
     * Trạng thái + hạ tầng an toàn cho lane quét tài liệu (OCR-SCAN-CRASH-001).
     *
     * Đặt ở companion (static) vì crash shield sống lâu hơn một activity: nó
     * bắt exception trên luồng chính và phải còn hiệu lực khi activity đã bị
     * huỷ/tạo lại (đúng cảnh giả thuyết 2). Không giữ Activity trong handler —
     * chỉ giữ applicationContext (không rò rỉ).
     */
    private companion object {
        private const val OCR_TAG = "In4UpOcr"
        private const val OCR_CHANNEL_NAME = "in4up/ocr"
        private const val STATE_OCR_SCAN_IN_FLIGHT = "in4up.ocrScanInFlight"
        private const val STATE_PENDING_PROCESS_TEXT = "in4up.pendingProcessText"

        /** Dấu vết nhận diện exception đến từ lane quét tài liệu (ML Kit/GMS). */
        private val OCR_CRASH_MARKERS = listOf(
            "com.google_mlkit_document_scanner",
            "mlkit_vision_document_scanner",
            "GmsDocumentScanning",
            "com.google.mlkit.vision.documentscanner",
        )

        @Volatile private var crashShieldInstalled = false
        @Volatile private var appContext: Context? = null

        /** Vết crash đã bắt, chờ Dart đọc (pollScanSignal / onOcrNativeCrash). */
        @Volatile private var capturedCrash: String? = null

        /** Dart đang có phiên quét chờ kết quả (beginScanSession/endScanSession). */
        @Volatile private var scanSessionInFlight = false

        /** Instance mới phát hiện phiên quét bị cắt ngang lúc activity bị huỷ. */
        @Volatile private var interruptedScanPending = false

        /** Kênh để đẩy thông báo crash sang Dart (null khi engine chưa sẵn). */
        @Volatile private var ocrChannel: MethodChannel? = null

        /** Cài crash shield đúng một lần cho cả tiến trình. */
        private fun installOcrCrashShield() {
            if (crashShieldInstalled) return
            crashShieldInstalled = true
            val previous = Thread.getDefaultUncaughtExceptionHandler()
            Thread.setDefaultUncaughtExceptionHandler { thread, error ->
                val trace = Log.getStackTraceString(error)
                writeOcrDiagnostics(trace)

                val isOcrLane = OCR_CRASH_MARKERS.any { trace.contains(it) }
                if (!isOcrLane) {
                    // Ngoài lane quét: giữ nguyên hành vi hệ thống (không che bug).
                    previous?.uncaughtException(thread, error)
                    return@setDefaultUncaughtExceptionHandler
                }

                capturedCrash = trace
                Log.e(OCR_TAG, "Bắt crash lane quét tài liệu — giữ app sống, báo Dart")
                // MethodChannel yêu cầu gọi trên luồng chính.
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    try {
                        ocrChannel?.invokeMethod("onOcrNativeCrash", trace)
                    } catch (e: Exception) {
                        Log.e(OCR_TAG, "Không báo được Dart: ${e.message}")
                    }
                }
            }
        }

        /** Ghi vết crash ra tệp để owner dán vào KANBAN (thay cho adb logcat). */
        private fun writeOcrDiagnostics(trace: String) {
            val context = appContext ?: return
            try {
                val base = context.getExternalFilesDir(null) ?: context.filesDir
                val dir = File(base, "in4up_diagnostics")
                if (!dir.exists()) dir.mkdirs()
                val stamp = SimpleDateFormat("yyyyMMdd-HHmmss", Locale.US).format(Date())
                val file = File(dir, "ocr-crash-$stamp.log")
                file.writeText(trace)
                Log.e(OCR_TAG, "Đã ghi vết crash: ${file.absolutePath}")
            } catch (e: Exception) {
                Log.e(OCR_TAG, "Không ghi được vết crash: ${e.message}")
            }
        }

        /** Dữ liệu thô cho `OcrPrecheck.decide()` — không bao giờ ném. */
        private fun probeOcrCapabilities(): Map<String, Any?> {
            val context = appContext
            var installed = false
            var enabled = false
            var versionCode: Long? = null

            if (context != null) {
                val pm = context.packageManager
                try {
                    val info = pm.getPackageInfo("com.google.android.gms", 0)
                    installed = true
                    enabled = pm.getApplicationInfo("com.google.android.gms", 0).enabled
                    versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        info.longVersionCode
                    } else {
                        info.versionCode.toLong()
                    }
                } catch (e: PackageManager.NameNotFoundException) {
                    // Không thấy gói = máy không có Play services (hoặc bị ẩn với
                    // app này — manifest đã khai <queries> cho gói đó).
                    installed = false
                    enabled = false
                } catch (e: Exception) {
                    Log.e(OCR_TAG, "probe OCR thất bại: ${e.message}")
                }
            }

            return mapOf(
                "gmsInstalled" to installed,
                "gmsEnabled" to enabled,
                "gmsVersionCode" to versionCode,
                "sdkInt" to Build.VERSION.SDK_INT,
                "totalRamBytes" to totalRamBytes(context),
            )
        }

        /** Tổng RAM (byte) — ngưỡng Document Scanner của Google là 1,7 GB. */
        private fun totalRamBytes(context: Context?): Long? {
            val ctx = context ?: return null
            return try {
                val manager = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                val memoryInfo = ActivityManager.MemoryInfo()
                manager?.getMemoryInfo(memoryInfo)
                memoryInfo.totalMem.takeIf { it > 0 }
            } catch (e: Exception) {
                null
            }
        }

        /** Nhịp hỏi của `watchOcrScan` (ocr_scan_guard.dart). */
        private fun pollOcrScanSignal(): Map<String, Any?> {
            val crash = capturedCrash
            if (crash != null) {
                capturedCrash = null
                return mapOf("signal" to "nativeCrash", "trace" to crash)
            }
            if (interruptedScanPending) {
                interruptedScanPending = false
                return mapOf("signal" to "interrupted")
            }
            return mapOf("signal" to "none")
        }
    }

    /** Query MediaStore off the platform thread. Fail the entire scan on any
     * provider error, so Dart never mistakes a partial result for an empty library. */
    private fun scanDeviceVideos(): List<Map<String, Any?>> {
        val output = mutableListOf<Map<String, Any?>>()
        val modern = Build.VERSION.SDK_INT >= 29
        val volumes = if (modern) MediaStore.getExternalVolumeNames(this).toList()
            else listOf("external")
        for (volume in volumes) {
            val collection = if (modern) MediaStore.Video.Media.getContentUri(volume)
                else MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            val columns = mutableListOf(
                MediaStore.Video.Media._ID, MediaStore.Video.Media.DISPLAY_NAME,
                MediaStore.Video.Media.SIZE, MediaStore.Video.Media.DATE_MODIFIED,
                MediaStore.Video.Media.DURATION,
            )
            if (modern) columns.add(MediaStore.Video.Media.RELATIVE_PATH)
            else columns.add(MediaStore.Video.Media.DATA)
            val cursor = contentResolver.query(collection, columns.toTypedArray(), null, null, null)
                ?: throw IllegalStateException("MediaStore returned no cursor")
            cursor.use {
                val idIndex = it.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
                val nameIndex = it.getColumnIndexOrThrow(MediaStore.Video.Media.DISPLAY_NAME)
                val sizeIndex = it.getColumnIndexOrThrow(MediaStore.Video.Media.SIZE)
                val modifiedIndex = it.getColumnIndexOrThrow(MediaStore.Video.Media.DATE_MODIFIED)
                val durationIndex = it.getColumnIndexOrThrow(MediaStore.Video.Media.DURATION)
                val pathIndex = it.getColumnIndexOrThrow(
                    if (modern) MediaStore.Video.Media.RELATIVE_PATH else MediaStore.Video.Media.DATA)
                while (it.moveToNext()) {
                    val id = it.getLong(idIndex)
                    val name = it.getString(nameIndex) ?: ""
                    val rawPath = it.getString(pathIndex) ?: ""
                    val normalizedVolume = if (volume == "external_primary") "primary" else volume.lowercase(Locale.ROOT)
                    val relative = rawPath.trim('/')
                    val key = if (modern && name.isNotEmpty())
                        "$normalizedVolume:${if (relative.isEmpty()) "" else "$relative/"}$name"
                    else if (!modern && rawPath.startsWith("/storage/emulated/0/"))
                        "primary:" + rawPath.removePrefix("/storage/emulated/0/")
                    else null
                    val folder = if (modern) relative else rawPath.substringBeforeLast('/', "")
                    output.add(mapOf(
                        "uri" to ContentUris.withAppendedId(collection, id).toString(),
                        "name" to name, "sizeBytes" to it.getLong(sizeIndex),
                        "dateModifiedMs" to it.getLong(modifiedIndex) * 1000L,
                        "durationMs" to it.getLong(durationIndex),
                        "physicalKey" to key, "folderPath" to folder,
                    ))
                }
            }
        }
        return output
    }

    private fun scanMediaStore(): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        try {
            // RELATIVE_PATH có từ API 29 (scoped storage) — dùng để nhóm theo
            // thư mục trong tab Nghe. Trên API cũ hơn cột không tồn tại → bọc
            // try/catch khi đọc chỉ số cột (không thêm vào projection để tránh
            // IllegalArgumentException toàn cursor).
            val hasRelPath = android.os.Build.VERSION.SDK_INT >= 29
            val projection = mutableListOf(
                MediaStore.Audio.Media._ID,
                MediaStore.Audio.Media.DISPLAY_NAME,
                MediaStore.Audio.Media.TITLE,
                MediaStore.Audio.Media.ARTIST,
                MediaStore.Audio.Media.ALBUM,
                MediaStore.Audio.Media.DURATION,
                MediaStore.Audio.Media.SIZE,
                MediaStore.Audio.Media.DATE_ADDED,
            )
            if (hasRelPath) projection.add(MediaStore.Audio.Media.RELATIVE_PATH)
            contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection.toTypedArray(),
                null,
                null,
                MediaStore.Audio.Media.DATE_ADDED + " DESC",
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                val durCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
                val relCol = if (hasRelPath) {
                    cursor.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH)
                } else {
                    -1
                }

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val relPath = if (relCol >= 0) {
                        cursor.getString(relCol) ?: ""
                    } else {
                        ""
                    }
                    out.add(
                        mapOf(
                            "id" to id.toString(),
                            "uri" to "content://media/external/audio/media/$id",
                            "displayName" to (cursor.getString(nameCol) ?: ""),
                            "title" to (cursor.getString(titleCol) ?: ""),
                            "artist" to (cursor.getString(artistCol) ?: ""),
                            "album" to (cursor.getString(albumCol) ?: ""),
                            "durationMs" to cursor.getLong(durCol),
                            "sizeBytes" to cursor.getLong(sizeCol),
                            "dateAddedSec" to cursor.getLong(dateCol),
                            "relativePath" to relPath,
                        ),
                    )
                }
            }
        } catch (e: Exception) {
            // Trả danh sách đã có (có thể rỗng) — không crash app.
            e.printStackTrace()
        }
        return out
    }
}
