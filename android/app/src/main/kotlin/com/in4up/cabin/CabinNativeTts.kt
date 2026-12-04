package com.in4up.cabin

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/**
 * CABIN-BG-RESUME-001 P3 — TTS NATIVE đọc bản dịch khi thu ngầm: Android
 * system TextToSpeech (không cần tải model, giọng vi/en phụ thuộc hệ điều
 * hành). Chọn system TTS thay vì sherpa vits vì không tăng dung lượng APK
 * và không cần tải thêm model — roadmap CABIN-NATIVE-FGS cho phép cả hai.
 *
 * Anti-feedback: service ghi IM LẶNG vào WAV + KHÔNG feed ASR trong lúc TTS
 * đang đọc ([onSpeakingChange] → `headlessTtsSpeaking` trong service, khớp
 * hành vi `gateCabinSystemPcm(mute:)` của đường live Dart). Không có cơ chế
 * này, tiếng app đọc sẽ bị thu lại → transcript dính "kiếm".
 */
class CabinNativeTts(
    context: Context,
    languageTag: String,
    private val onSpeakingChange: (Boolean) -> Unit,
) {
    private val speaking = AtomicBoolean(false)
    @Volatile private var ready = false
    private val tts: TextToSpeech? = TextToSpeech(context) { status ->
        ready = status == TextToSpeech.SUCCESS && initLanguage(languageTag)
    }
    private var counter = 0

    private fun initLanguage(tag: String): Boolean {
        val engine = tts ?: return false
        val language = Locale.forLanguageTag(tag).language
        if (language.isBlank()) return false
        // >= LANG_AVAILABLE (0); LANG_MISSING_DATA/-NOT_SUPPORTED là số âm.
        return try {
            engine.setLanguage(Locale.forLanguageTag(tag)) >= TextToSpeech.LANG_AVAILABLE
        } catch (_: Throwable) {
            false
        }
    }

    val isSpeaking: Boolean get() = speaking.get()

    /** Đọc bản dịch — QUEUE_ADD để các câu nối tiếp không giật lấy nhau. */
    fun speak(text: String) {
        if (!ready || text.isBlank()) return
        try {
            tts?.speak(text, TextToSpeech.QUEUE_ADD, null, "cabin-headless-${counter++}")
        } catch (_: Throwable) {}
    }

    fun stop() {
        try { tts?.stop() } catch (_: Throwable) {}
    }

    fun shutdown() {
        try { tts?.stop() } catch (_: Throwable) {}
        try { tts?.shutdown() } catch (_: Throwable) {}
        if (speaking.compareAndSet(true, false)) onSpeakingChange(false)
    }

    init {
        tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {
                if (speaking.compareAndSet(false, true)) onSpeakingChange(true)
            }

            override fun onDone(utteranceId: String?) {
                if (speaking.compareAndSet(true, false)) onSpeakingChange(false)
            }

            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                if (speaking.compareAndSet(true, false)) onSpeakingChange(false)
            }

            override fun onError(utteranceId: String?, errorCode: Int) {
                if (speaking.compareAndSet(true, false)) onSpeakingChange(false)
            }
        })
    }
}
