package com.in4up.cabin

import org.json.JSONObject
import java.io.File
import java.io.FileWriter
import java.io.BufferedWriter
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineStream
import com.k2fsa.sherpa.onnx.OnlineTransducerModelConfig
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineTransducerModelConfig
import com.k2fsa.sherpa.onnx.SileroVadModelConfig
import com.k2fsa.sherpa.onnx.Vad
import com.k2fsa.sherpa.onnx.VadModelConfig

/**
 * CABIN-BG-RESUME-001 P1-lite — STT headless NATIVE cho thu ngầm khi Dart đã
 * chết (ẩn app / vuốt tắt): chạy NGAY trong CabinSystemAudioService như bong
 * bóng dịch — không cần Flutter, không cần consent mới (tiến trình còn sống).
 *
 * Hai đường (chọn theo `isStreaming` trong asr_config.json do Dart ghi):
 * - Streaming (zipformer EN 20M): [OnlineRecognizer] + endpoint ⇒ caption
 *   tức thời, khớp đường live của Dart.
 * - Offline (zipformer VI 30M int8): Silero VAD + [OfflineRecognizer] ⇒
 *   caption theo ĐOẠN nói (giống đường "simulated streaming" của Dart).
 *
 * P2 — dịch NATIVE: mỗi câu chốt qua [translator] (ML Kit on-device) rồi đẩy
 * cặp «nguồn\bản dịch» lên [onPair] + ghi `tgt` vào journal.
 * P3 — TTS NATIVE: bản dịch được đọc bằng [tts] (service tự mute luồng thu
 * trong lúc đọc để chống feedback).
 *
 * CHỦ ĐÍCH KHÔNG nạp Parakeet (~670 MB) trong service — RAM đá OEM kill
 * (roadmap CABIN-NATIVE-FGS). Family parakeet ⇒ trả null ⇒ thu audio-only.
 *
 * Journal JSONL khớp `CabinTranscriptEntry.toJson()` của Dart
 * ({ms,endMs,src,tgt,sourceLang,targetLang}) để `reviveBackgroundSession()`
 * nhập thẳng thành phiên Cabin có transcript + bản dịch.
 *
 * Mọi lỗi (thiếu model, file hỏng, JNI không nạp được) ⇒ fromConfigFile trả
 * null ⇒ service thu audio-only như Pha A — không bao giờ làm chết capture.
 */
class CabinHeadlessAsr private constructor(
    private val journal: File,
    private val language: String,
    private val targetLang: String,
    private val onPartial: (String) -> Unit,
    private val onPair: (String, String) -> Unit,
    private val translator: CabinNativeTranslate?,
    private val tts: CabinNativeTts?,
) {
    // Streaming (true live): recognizer + stream.
    private var recognizer: OnlineRecognizer? = null
    private var stream: OnlineStream? = null

    // Offline (simulated streaming): Silero VAD + offline recognizer.
    private var vad: Vad? = null
    private var offline: OfflineRecognizer? = null

    private val journalWriter: BufferedWriter = BufferedWriter(FileWriter(journal, true))
    private var totalSamples = 0L
    private var segmentStartMs = 0L

    /** Chỉ đường streaming có partial đang dang dở (offline là câu chốt sẵn). */
    private var lastPartial = ""
    private val closed = AtomicBoolean(false)

    /**
     * Tuần tự hoá translate → caption pair → journal → TTS: một thread duy
     * nhất giữ đúng thứ tự câu trong journal và không dồn ML Kit requests.
     */
    private val post = Executors.newSingleThreadExecutor { r ->
        Thread(r, "cabin-headless-post")
    }

    private val endMs: Long get() = totalSamples * 1000L / SAMPLE_RATE

    /** PCM 16-bit LE mono 16 kHz — cùng luồng với Dart khi còn sống. */
    fun feed(data: ByteArray, count: Int) {
        if (count <= 0 || closed.get()) return
        val shorts = ShortArray(count / 2)
        ByteBuffer.wrap(data, 0, shorts.size * 2).order(ByteOrder.LITTLE_ENDIAN)
            .asShortBuffer().get(shorts)
        val floats = FloatArray(shorts.size)
        for (i in shorts.indices) floats[i] = shorts[i] / 32768.0f
        totalSamples += floats.size

        val online = recognizer
        val v = vad
        if (online != null && stream != null) feedStreaming(online, floats)
        else if (v != null) feedOffline(v, floats)
    }

    private fun feedStreaming(rec: OnlineRecognizer, floats: FloatArray) {
        val st = stream ?: return
        st.acceptWaveform(floats, SAMPLE_RATE)
        while (rec.isReady(st)) rec.decode(st)
        val text = rec.getResult(st).text.trim()
        if (text.isNotEmpty() && text != lastPartial) {
            lastPartial = text
            onPartial(text)
        }
        if (rec.isEndpoint(st)) {
            if (text.isNotEmpty()) {
                val startMs = segmentStartMs
                val end = endMs
                segmentStartMs = end
                enqueueFinal(text, startMs, end)
            }
            rec.reset(st)
            lastPartial = ""
            onPartial("")
        }
    }

    private fun feedOffline(v: Vad, floats: FloatArray) {
        v.acceptWaveform(floats)
        val off = offline ?: return
        while (!v.empty()) {
            val segment = v.front()
            v.pop()
            if (segment.samples.isEmpty()) continue
            val text = decodeSegment(off, segment.samples).trim()
            if (text.isEmpty()) continue
            val startMs = segment.start * 1000L / SAMPLE_RATE
            val end = startMs + segment.samples.size * 1000L / SAMPLE_RATE
            // Offset tuyệt đối trong file — segmentStartMs chỉ dùng cho streaming.
            enqueueFinal(text, startMs, end)
        }
    }

    /** Câu chốt: dịch (P2) → pair caption → journal `tgt` → TTS đọc (P3). */
    private fun enqueueFinal(text: String, startMs: Long, end: Long) {
        if (closed.get()) return
        try {
            post.execute {
                if (closed.get()) return@execute
                val tgt = translator?.translate(text) ?: ""
                try { onPair(text, tgt) } catch (_: Throwable) {}
                journalLineAt(startMs, end, text, tgt)
                if (tgt.isNotBlank()) tts?.speak(tgt)
            }
        } catch (_: RejectedExecutionException) {
            // close() đã chạy — bỏ câu này, capture không chết.
        }
    }

    private fun decodeSegment(off: OfflineRecognizer, samples: FloatArray): String {
        val st = off.createStream()
        return try {
            st.acceptWaveform(samples, SAMPLE_RATE)
            off.decode(st)
            off.getResult(st).text
        } finally {
            st.release()
        }
    }

    /**
     * Kết thúc thu ngầm: chốt câu dang dở (đúng thứ tự qua executor), chờ
     * hàng đợi translate/journal chạy xong rồi mới đóng file — Dart revive
     * mở journal sẽ thấy ĐỦ câu, không mất câu cuối.
     */
    fun close() {
        if (!closed.compareAndSet(false, true)) return
        try {
            val pending = lastPartial
            if (pending.isNotBlank()) {
                val startMs = segmentStartMs
                val end = endMs
                post.execute { journalLineAt(startMs, end, pending, translator?.translate(pending) ?: "") }
                lastPartial = ""
            }
        } catch (_: RejectedExecutionException) {}
        post.shutdown()
        try { post.awaitTermination(30, TimeUnit.SECONDS) } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
        }
        try { tts?.stop() } catch (_: Throwable) {}
        try { journalWriter.flush() } catch (_: Exception) {}
        try { journalWriter.close() } catch (_: Exception) {}
        try { stream?.release() } catch (_: Exception) {}
        try { recognizer?.release() } catch (_: Exception) {}
        try { vad?.release() } catch (_: Exception) {}
        try { offline?.release() } catch (_: Exception) {}
        try { translator?.close() } catch (_: Throwable) {}
        stream = null
        recognizer = null
        vad = null
        offline = null
    }

    private fun journalLineAt(startMs: Long, end: Long, text: String, tgt: String) {
        try {
            val entry = JSONObject()
            entry.put("ms", startMs)
            if (end > startMs) entry.put("endMs", end)
            entry.put("src", text)
            entry.put("tgt", tgt)
            entry.put("sourceLang", language)
            entry.put("targetLang", targetLang)
            synchronized(journalWriter) {
                journalWriter.write(entry.toString())
                journalWriter.newLine()
                journalWriter.flush()
            }
        } catch (_: Exception) {}
    }

    companion object {
        private const val SAMPLE_RATE = 16000

        /**
         * Đọc asr_config.json do Dart ghi lúc bắt đầu phiên thu hệ thống.
         * Đường dẫn nằm trong `cabin_sessions` (AppDocuments = filesDir/app_flutter).
         * Dùng chung cho service (P2/P3 cờ) và [fromConfigFile].
         */
        fun readHeadlessConfig(filesDir: File): JSONObject? = listOf(
            File(filesDir, "app_flutter/cabin_sessions/asr_config.json"),
            File(filesDir, "cabin_sessions/asr_config.json"),
        ).firstOrNull { it.isFile }?.let { file ->
            try { JSONObject(file.readText()) } catch (_: Throwable) { null }
        }

        /**
         * Trả null khi thiếu config/model/file — caller thu audio-only.
         * [translator]/[tts] do service tạo (P2/P3) và giữ quyền sở hữu;
         * [close] chỉ stop TTS, shutdown do service quyết.
         */
        fun fromConfigFile(
            filesDir: File,
            journal: File,
            onPartial: (String) -> Unit,
            onPair: (String, String) -> Unit,
            translator: CabinNativeTranslate?,
            tts: CabinNativeTts?,
        ): CabinHeadlessAsr? {
            return try {
                val config = readHeadlessConfig(filesDir) ?: return null

                val language = config.optString("language", "vi")
                val targetLang = config.optString("targetLang", "en")
                val encoder = config.optString("encoder")
                val decoder = config.optString("decoder")
                val joiner = config.optString("joiner")
                val tokens = config.optString("tokens")
                if (encoder.isBlank() || decoder.isBlank() || joiner.isBlank() || tokens.isBlank()) {
                    return null
                }
                // Parakeet int8 ~670 MB ⇒ KHÔNG nạp trong service (OEM kill).
                if (config.optString("family") == "parakeet") return null
                if (!File(encoder).isFile || !File(tokens).isFile) return null

                val numThreads = config.optInt("numThreads", 2).coerceIn(1, 2)
                journal.parentFile?.mkdirs()
                val asr = CabinHeadlessAsr(
                    journal, language, targetLang, onPartial, onPair, translator, tts,
                )

                if (config.optBoolean("isStreaming")) {
                    if (!File(decoder).isFile || !File(joiner).isFile) return null
                    val rec = OnlineRecognizer(
                        config = OnlineRecognizerConfig(
                            featConfig = FeatureConfig(),
                            modelConfig = OnlineModelConfig(
                                transducer = OnlineTransducerModelConfig(
                                    encoder = encoder, decoder = decoder, joiner = joiner),
                                tokens = tokens,
                                numThreads = numThreads,
                            ),
                        ),
                    )
                    asr.recognizer = rec
                    asr.stream = rec.createStream()
                } else {
                    val vadFile = config.optString("vad")
                    if (vadFile.isBlank() || !File(vadFile).isFile) return null
                    val vad = Vad(
                        config = VadModelConfig(
                            sileroVadModelConfig = SileroVadModelConfig(model = vadFile),
                            sampleRate = SAMPLE_RATE,
                            numThreads = 1,
                        ),
                    )
                    val off = OfflineRecognizer(
                        config = OfflineRecognizerConfig(
                            featConfig = FeatureConfig(),
                            modelConfig = OfflineModelConfig(
                                transducer = OfflineTransducerModelConfig(
                                    encoder = encoder, decoder = decoder, joiner = joiner),
                                tokens = tokens,
                                numThreads = numThreads,
                            ),
                        ),
                    )
                    asr.vad = vad
                    asr.offline = off
                }
                asr
            } catch (_: Throwable) {
                // JNI/model lỗi bất kỳ ⇒ thu audio-only, không bao giờ chết capture.
                null
            }
        }
    }
}
