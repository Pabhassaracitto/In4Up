package com.in4up.cabin

import org.json.JSONObject
import java.io.File
import java.io.FileWriter
import java.io.BufferedWriter
import java.nio.ByteBuffer
import java.nio.ByteOrder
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
 * CHỦ ĐÍCH KHÔNG nạp Parakeet (~670 MB) trong service — RAM đá OEM kill
 * (roadmap CABIN-NATIVE-FGS). Family parakeet ⇒ trả null ⇒ thu audio-only.
 *
 * Journal JSONL khớp `CabinTranscriptEntry.toJson()` của Dart
 * ({ms,endMs,src,sourceLang,targetLang}) để `reviveBackgroundSession()`
 * nhập thẳng thành phiên Cabin có transcript.
 *
 * Mọi lỗi (thiếu model, file hỏng, JNI không nạp được) ⇒ fromConfigFile trả
 * null ⇒ service thu audio-only như Pha A — không bao giờ làm chết capture.
 */
class CabinHeadlessAsr private constructor(
    private val journal: File,
    private val language: String,
    private val targetLang: String,
    private val onText: (String) -> Unit,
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
    private var lastPartial = ""

    private val endMs: Long get() = totalSamples * 1000L / SAMPLE_RATE

    /** PCM 16-bit LE mono 16 kHz — cùng luồng với Dart khi còn sống. */
    fun feed(data: ByteArray, count: Int) {
        if (count <= 0) return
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
            onText(text)
        }
        if (rec.isEndpoint(st)) {
            if (text.isNotEmpty()) journalLine(text)
            rec.reset(st)
            lastPartial = ""
            onText("")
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
            journalLineAt(startMs, end, text)
            lastPartial = text
            onText(text)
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

    /** Kết thúc thu ngầm: chốt câu đang dang dở rồi thả JNI resources. */
    fun close() {
        try {
            if (lastPartial.isNotBlank()) journalLine(lastPartial)
        } catch (_: Exception) {}
        try { journalWriter.flush() } catch (_: Exception) {}
        try { journalWriter.close() } catch (_: Exception) {}
        try { stream?.release() } catch (_: Exception) {}
        try { recognizer?.release() } catch (_: Exception) {}
        try { vad?.release() } catch (_: Exception) {}
        try { offline?.release() } catch (_: Exception) {}
        stream = null
        recognizer = null
        vad = null
        offline = null
    }

    private fun journalLine(text: String) = journalLineAt(segmentStartMs, endMs, text)

    @Synchronized
    private fun journalLineAt(startMs: Long, end: Long, text: String) {
        try {
            val entry = JSONObject()
            entry.put("ms", startMs)
            if (end > startMs) entry.put("endMs", end)
            entry.put("src", text)
            entry.put("sourceLang", language)
            entry.put("targetLang", targetLang)
            journalWriter.write(entry.toString())
            journalWriter.newLine()
            journalWriter.flush()
            segmentStartMs = endMs
        } catch (_: Exception) {}
    }

    companion object {
        private const val SAMPLE_RATE = 16000

        /**
         * Đọc asr_config.json do Dart ghi lúc bắt đầu phiên thu hệ thống.
         * Đường dẫn nằm trong `cabin_sessions` (AppDocuments = filesDir/app_flutter).
         * Trả null khi thiếu config/model/file — caller thu audio-only.
         */
        fun fromConfigFile(
            filesDir: File,
            journal: File,
            onText: (String) -> Unit,
        ): CabinHeadlessAsr? {
            return try {
                val config = listOf(
                    File(filesDir, "app_flutter/cabin_sessions/asr_config.json"),
                    File(filesDir, "cabin_sessions/asr_config.json"),
                ).firstOrNull { it.isFile }?.let { JSONObject(it.readText()) } ?: return null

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
                val asr = CabinHeadlessAsr(journal, language, targetLang, onText)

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
