package com.in4up.cabin

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * CABIN-BG-RESUME-001 P2 — dịch NATIVE on-device (ML Kit translate) cho thu
 * ngầm: khi Dart đã chết, câu STT native vẫn được dịch và hiện trên bong
 * bóng «nguồn\bản dịch» + ghi `tgt` vào journal (phiên hồi sinh có bản dịch).
 *
 * Vì sao ML Kit: on-device offline (model ~30 MB/ngôn ngữ tải 1 lần qua Play
 * Services), chạy được trong service không Flutter. Thiếu GMS / model chưa
 * tải / ngôn ngữ không hỗ trợ (vd my, si có thể không có) ⇒ translate trả
 * null ⇒ caption chỉ nguồn — KHÔNG BAO GIỜ làm chết capture.
 *
 * Đồng bộ: [translate] chặn tối đa 5 giây bằng CountDownLatch — gọi từ
 * executor tuần tự của CabinHeadlessAsr (không phải main thread).
 */
class CabinNativeTranslate private constructor(private val translator: Translator) {
    private var modelEnsured = false

    /** Dịch và CHỜ kết quả (chặn thread gọi). null = không dịch được. */
    fun translate(text: String, timeoutMs: Long = 5000L): String? = try {
        val latch = CountDownLatch(1)
        var result: String? = null
        translator.translate(text)
            .addOnSuccessListener { translated ->
                result = translated
                latch.countDown()
            }
            .addOnFailureListener { latch.countDown() }
        latch.await(timeoutMs, TimeUnit.MILLISECONDS)
        result
    } catch (_: Throwable) {
        null
    }

    /**
     * Tải model nếu chưa có (cần mạng LẦN ĐẦU) — best-effort, không chặn:
     * translate trước khi model sẵn sàng sẽ fail ⇒ caption chỉ nguồn; các
     * câu sau (model đã tải xong) vẫn được dịch bình thường.
     */
    fun ensureModel() {
        if (modelEnsured) return
        modelEnsured = true
        try {
            translator.downloadModelIfNeeded(DownloadConditions.Builder().build())
        } catch (_: Throwable) {}
    }

    fun close() {
        try { translator.close() } catch (_: Throwable) {}
    }

    companion object {
        /**
         * null khi: trùng ngôn ngữ, rỗng, hoặc ML Kit không dựng được
         * (thiết bị thiếu GMS v.v.). Caller thu caption nguồn như P1-lite.
         */
        fun create(sourceLang: String, targetLang: String): CabinNativeTranslate? {
            if (sourceLang.isBlank() || targetLang.isBlank() ||
                sourceLang == targetLang) return null
            return try {
                val options = TranslatorOptions.Builder()
                    .setSourceLanguageCode(sourceLang)
                    .setTargetLanguageCode(targetLang)
                    .build()
                CabinNativeTranslate(Translation.getClient(options))
            } catch (_: Throwable) {
                null
            }
        }
    }
}
