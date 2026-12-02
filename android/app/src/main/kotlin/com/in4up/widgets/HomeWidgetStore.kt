package com.in4up.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import com.in4up.MainActivity
import com.in4up.R
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

// PLAN-050 · PLAN-054 · ADR-0040 · ADR-0048
// Fast < 2 ms SharedPreferences store for Home Screen Widgets + Offline SRS Journal.
object HomeWidgetStore {
    private const val PREFS_NAME = "in4up_home_widgets_v1"
    private const val KEY_SNAPSHOT_JSON = "snapshot_json"
    private const val KEY_FLASHCARD_INDEX = "flashcard_index"
    private const val KEY_FLASHCARD_FLIPPED = "flashcard_flipped"

    // PLAN-054 · ADR-0048: Offline SRS grading journal & optimistic UI state.
    private const val KEY_PENDING_JOURNAL = "pending_srs_journal_v1"
    private const val KEY_OPTIMISTIC_DONE_IDS = "optimistic_done_ids_v1"
    private const val KEY_PENDING_AGAIN_REVEAL_ID = "pending_again_reveal_id_v1"
    private const val KEY_UNDO_SLOT_JSON = "undo_slot_json_v1"
    private const val KEY_SPOTLIGHT_OFFSET = "spotlight_manual_offset_v1"
    private const val MAX_JOURNAL_EVENTS = 64

    data class QuickSlot(
        val id: String,
        val label: String,
        val iconKey: String,
        val deepLink: String,
    )

    data class ResumeRow(
        val title: String,
        val subtitle: String,
        val progressPercent: Int,
        val isPlaying: Boolean,
        val deepLink: String,
    )

    data class FlashcardCard(
        val id: String,
        val word: String,
        val ipa: String,
        val meaning: String,
        val example: String,
        val understandPercent: Int,
        val listenPercent: Int,
        val readPercent: Int,
        val understandDots: Int,
        val listenDots: Int,
        val readDots: Int,
    )

    data class SpotlightItem(
        val id: String,
        val word: String,
        val ipa: String,
        val meaning: String,
        val example: String,
        val reason: String,
        val reasonLabel: String,
        val encounters: Int,
        val deepLink: String,
    )

    data class UndoSlot(
        val eventId: String,
        val wordId: String,
        val outcome: String,
        val prevIndex: Int,
    )

    data class ParsedSnapshot(
        val searchHint: String,
        val continueHeader: String,
        val continueEmptyHint: String,
        val openReadLabel: String,
        val openListenLabel: String,
        val gardenHeader: String,
        val srsEmptyHint: String,
        val flipShowLabel: String,
        val flipHideLabel: String,
        val nextCardLabel: String,
        val reviewNowLabel: String,
        val skillUnderstand: String,
        val skillListen: String,
        val skillRead: String,
        val dueBadge: String,
        val rateAgainLabel: String,
        val rateSeenNextLabel: String,
        val rateLaterLabel: String,
        val rateMasteredLabel: String,
        val undoLabel: String,
        val tapToFlipHint: String,
        val dueUnitLabel: String,
        val allDoneBadge: String,
        val spotlightHeader: String,
        val spotlightEmptyHint: String,
        val spotlightNextLabel: String,
        val streakHeadline: String,
        val streakTodaySummary: String,
        val streakBars: List<Double>,
        val streakDayLabels: List<String>,
        val streakCtaLabel: String,
        val streakCtaDeepLink: String,
        val resumeListen: ResumeRow?,
        val resumeRead: ResumeRow?,
        val dueTotalCount: Int,
        val deck: List<FlashcardCard>,
        val quickSlots: List<QuickSlot>,
        val spotlight: List<SpotlightItem>,
        val quickBarSpotlightEnabled: Boolean,
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveSnapshotJson(context: Context, rawJson: String) {
        val p = prefs(context)
        val pendingRaw = p.getString(KEY_PENDING_JOURNAL, null)
        val hasPendingEvents = try {
            !pendingRaw.isNullOrBlank() && JSONArray(pendingRaw).length() > 0
        } catch (_: Exception) {
            false
        }
        val editor = p.edit().putString(KEY_SNAPSHOT_JSON, rawJson)
        // Once Flutter has drained the journal and pushed a reconciled snapshot,
        // clear optimistic local overrides so counts match canonical SM-2 truth.
        if (!hasPendingEvents) {
            editor.remove(KEY_OPTIMISTIC_DONE_IDS)
            editor.remove(KEY_PENDING_AGAIN_REVEAL_ID)
            editor.remove(KEY_UNDO_SLOT_JSON)
        }
        editor.apply()
    }

    fun getFlashcardIndex(context: Context): Int =
        prefs(context).getInt(KEY_FLASHCARD_INDEX, 0).coerceAtLeast(0)

    fun isFlashcardFlipped(context: Context): Boolean =
        prefs(context).getBoolean(KEY_FLASHCARD_FLIPPED, false)

    fun getPendingAgainRevealId(context: Context): String? =
        prefs(context).getString(KEY_PENDING_AGAIN_REVEAL_ID, null)?.takeIf { it.isNotBlank() }

    fun getOptimisticDoneIds(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_OPTIMISTIC_DONE_IDS, emptySet()) ?: emptySet()

    fun getUndoSlot(context: Context): UndoSlot? {
        val raw = prefs(context).getString(KEY_UNDO_SLOT_JSON, null) ?: return null
        return try {
            val obj = JSONObject(raw)
            val eventId = obj.optString("eventId", "")
            val wordId = obj.optString("wordId", "")
            val outcome = obj.optString("outcome", "")
            if (eventId.isEmpty() || wordId.isEmpty()) return null
            UndoSlot(
                eventId = eventId,
                wordId = wordId,
                outcome = outcome,
                prevIndex = obj.optInt("prevIndex", 0).coerceAtLeast(0),
            )
        } catch (_: Exception) {
            null
        }
    }

    fun toggleFlashcardFlip(context: Context) {
        val current = isFlashcardFlipped(context)
        prefs(context)
            .edit()
            .putBoolean(KEY_FLASHCARD_FLIPPED, !current)
            .apply()
    }

    fun advanceFlashcard(context: Context, deckSize: Int) {
        val next = if (deckSize <= 0) 0 else (getFlashcardIndex(context) + 1) % deckSize
        prefs(context)
            .edit()
            .putInt(KEY_FLASHCARD_INDEX, next)
            .putBoolean(KEY_FLASHCARD_FLIPPED, false)
            .remove(KEY_PENDING_AGAIN_REVEAL_ID)
            .apply()
    }

    // Active deck excluding cards optimistically completed (`later` or `mastered`).
    fun activeDeck(context: Context, snapshot: ParsedSnapshot): List<FlashcardCard> {
        val doneIds = getOptimisticDoneIds(context)
        if (doneIds.isEmpty()) return snapshot.deck
        return snapshot.deck.filter { card ->
            val key = card.id.ifBlank { card.word }
            !doneIds.contains(key)
        }
    }

    fun activeSpotlight(context: Context, snapshot: ParsedSnapshot): List<SpotlightItem> {
        val doneIds = getOptimisticDoneIds(context)
        if (doneIds.isEmpty()) return snapshot.spotlight
        return snapshot.spotlight.filter { item ->
            val key = item.id.ifBlank { item.word }
            !doneIds.contains(key)
        }
    }

    fun currentSpotlightItem(context: Context, snapshot: ParsedSnapshot): SpotlightItem? {
        val items = activeSpotlight(context, snapshot)
        if (items.isEmpty()) return null
        val timeSlot = (System.currentTimeMillis() / 1_800_000L).toInt()
        val manualOffset = prefs(context).getInt(KEY_SPOTLIGHT_OFFSET, 0).coerceAtLeast(0)
        val idx = ((timeSlot + manualOffset) % items.size + items.size) % items.size
        return items[idx]
    }

    fun rotateSpotlight(context: Context) {
        val p = prefs(context)
        val next = (p.getInt(KEY_SPOTLIGHT_OFFSET, 0) + 1) and 0x7FFFFFFF
        p.edit().putInt(KEY_SPOTLIGHT_OFFSET, next).apply()
    }

    // 2-beat pedagogical grading for `again` + 1-tap optimistic grading for `later` / `mastered`.
    fun handleFlashcardGrade(context: Context, outcome: String) {
        val snapshot = load(context)
        val deck = activeDeck(context, snapshot)
        if (deck.isEmpty()) return

        val curIdx = getFlashcardIndex(context) % deck.size
        val card = deck[curIdx]
        val cardKey = card.id.ifBlank { card.word }
        val flipped = isFlashcardFlipped(context)
        val pendingRevealId = getPendingAgainRevealId(context)

        // Pedagogical Beat 1: tapping `Again` on an unflipped card reveals meaning + example first!
        if (outcome == "again" && !flipped && pendingRevealId != cardKey) {
            prefs(context)
                .edit()
                .putBoolean(KEY_FLASHCARD_FLIPPED, true)
                .putString(KEY_PENDING_AGAIN_REVEAL_ID, cardKey)
                .apply()
            return
        }

        val eventId = UUID.randomUUID().toString()
        appendJournalEvent(
            context = context,
            eventId = eventId,
            wordId = card.id,
            word = card.word,
            outcome = outcome,
        )

        val p = prefs(context)
        val doneSet = HashSet(getOptimisticDoneIds(context))
        val nextIndex: Int
        if (outcome == "later" || outcome == "mastered") {
            doneSet.add(cardKey)
            val remaining = (deck.size - 1).coerceAtLeast(0)
            nextIndex = if (remaining <= 0) 0 else curIdx % remaining
        } else {
            nextIndex = if (deck.size <= 1) 0 else (curIdx + 1) % deck.size
        }

        val undoJson = JSONObject()
            .put("eventId", eventId)
            .put("wordId", cardKey)
            .put("outcome", outcome)
            .put("prevIndex", curIdx)
            .toString()

        p.edit()
            .putStringSet(KEY_OPTIMISTIC_DONE_IDS, doneSet)
            .putInt(KEY_FLASHCARD_INDEX, nextIndex)
            .putBoolean(KEY_FLASHCARD_FLIPPED, false)
            .remove(KEY_PENDING_AGAIN_REVEAL_ID)
            .putString(KEY_UNDO_SLOT_JSON, undoJson)
            .apply()
    }

    fun undoLastFlashcardGrade(context: Context) {
        val slot = getUndoSlot(context) ?: return
        val p = prefs(context)
        val doneSet = HashSet(getOptimisticDoneIds(context))
        doneSet.remove(slot.wordId)

        val rawJournal = p.getString(KEY_PENDING_JOURNAL, null)
        val filtered = JSONArray()
        if (!rawJournal.isNullOrBlank()) {
            try {
                val arr = JSONArray(rawJournal)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    if (obj.optString("eventId") != slot.eventId) {
                        filtered.put(obj)
                    }
                }
            } catch (_: Exception) {
            }
        }

        p.edit()
            .putString(KEY_PENDING_JOURNAL, filtered.toString())
            .putStringSet(KEY_OPTIMISTIC_DONE_IDS, doneSet)
            .putInt(KEY_FLASHCARD_INDEX, slot.prevIndex)
            .putBoolean(KEY_FLASHCARD_FLIPPED, false)
            .remove(KEY_PENDING_AGAIN_REVEAL_ID)
            .remove(KEY_UNDO_SLOT_JSON)
            .apply()
    }

    fun masterCurrentSpotlightWord(context: Context) {
        val snapshot = load(context)
        val current = currentSpotlightItem(context, snapshot) ?: return
        val key = current.id.ifBlank { current.word }
        appendJournalEvent(
            context = context,
            eventId = UUID.randomUUID().toString(),
            wordId = current.id,
            word = current.word,
            outcome = "mastered",
        )
        val p = prefs(context)
        val doneSet = HashSet(getOptimisticDoneIds(context))
        doneSet.add(key)
        p.edit()
            .putStringSet(KEY_OPTIMISTIC_DONE_IDS, doneSet)
            .apply()
    }

    private fun appendJournalEvent(
        context: Context,
        eventId: String,
        wordId: String,
        word: String,
        outcome: String,
    ) {
        val p = prefs(context)
        val existing = try {
            val raw = p.getString(KEY_PENDING_JOURNAL, null)
            if (raw.isNullOrBlank()) JSONArray() else JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        val trimmed = JSONArray()
        val startIdx = (existing.length() - (MAX_JOURNAL_EVENTS - 1)).coerceAtLeast(0)
        for (i in startIdx until existing.length()) {
            existing.optJSONObject(i)?.let { trimmed.put(it) }
        }
        trimmed.put(
            JSONObject()
                .put("eventId", eventId)
                .put("wordId", wordId)
                .put("word", word)
                .put("outcome", outcome)
                .put("actedAtEpochMs", System.currentTimeMillis()),
        )
        p.edit().putString(KEY_PENDING_JOURNAL, trimmed.toString()).apply()
    }

    @Synchronized
    fun drainSrsJournal(context: Context): String {
        val p = prefs(context)
        val raw = p.getString(KEY_PENDING_JOURNAL, null) ?: "[]"
        p.edit()
            .remove(KEY_PENDING_JOURNAL)
            .remove(KEY_UNDO_SLOT_JSON)
            .apply()
        return raw
    }

    fun effectiveDueCount(context: Context, snapshot: ParsedSnapshot): Int {
        val doneCount = getOptimisticDoneIds(context).size
        return (snapshot.dueTotalCount - doneCount).coerceAtLeast(0)
    }

    fun effectiveDueBadge(context: Context, snapshot: ParsedSnapshot): String {
        val doneCount = getOptimisticDoneIds(context).size
        if (doneCount == 0) return snapshot.dueBadge
        val remaining = (snapshot.dueTotalCount - doneCount).coerceAtLeast(0)
        return if (remaining <= 0) {
            snapshot.allDoneBadge
        } else {
            "$remaining ${snapshot.dueUnitLabel}"
        }
    }

    fun load(context: Context): ParsedSnapshot {
        val raw = prefs(context).getString(KEY_SNAPSHOT_JSON, null)
        val root = try {
            if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }

        val labels = root.optJSONObject("labels") ?: JSONObject()
        val streak = root.optJSONObject("streak") ?: JSONObject()
        val resume = root.optJSONObject("resume") ?: JSONObject()
        val srs = root.optJSONObject("srs") ?: JSONObject()

        val dueVocab = srs.optInt("dueVocabCount", 0)
        val dueLhb = srs.optInt("dueLhbCount", 0)
        val totalDue = (dueVocab + dueLhb).coerceAtLeast(0)

        return ParsedSnapshot(
            searchHint = labels.optNonBlank(
                "searchHint",
                context.getString(R.string.widget_default_search_hint),
            ),
            continueHeader = labels.optNonBlank(
                "continueHeader",
                context.getString(R.string.widget_default_continue_header),
            ),
            continueEmptyHint = labels.optNonBlank(
                "continueEmptyHint",
                context.getString(R.string.widget_default_continue_empty),
            ),
            openReadLabel = labels.optNonBlank(
                "openReadLabel",
                context.getString(R.string.widget_default_read),
            ),
            openListenLabel = labels.optNonBlank(
                "openListenLabel",
                context.getString(R.string.widget_default_listen),
            ),
            gardenHeader = labels.optNonBlank(
                "gardenHeader",
                context.getString(R.string.widget_default_garden_header),
            ),
            srsEmptyHint = labels.optNonBlank(
                "srsEmptyHint",
                context.getString(R.string.widget_default_srs_empty),
            ),
            flipShowLabel = labels.optNonBlank(
                "flipShowLabel",
                context.getString(R.string.widget_default_flip_show),
            ),
            flipHideLabel = labels.optNonBlank(
                "flipHideLabel",
                context.getString(R.string.widget_default_flip_hide),
            ),
            nextCardLabel = labels.optNonBlank(
                "nextCardLabel",
                context.getString(R.string.widget_default_next_card),
            ),
            reviewNowLabel = labels.optNonBlank(
                "reviewNowLabel",
                context.getString(R.string.widget_default_review_now),
            ),
            skillUnderstand = labels.optNonBlank(
                "skillUnderstand",
                context.getString(R.string.widget_default_understand),
            ),
            skillListen = labels.optNonBlank(
                "skillListen",
                context.getString(R.string.widget_default_listen),
            ),
            skillRead = labels.optNonBlank(
                "skillRead",
                context.getString(R.string.widget_default_read),
            ),
            dueBadge = labels.optNonBlank("dueCountBadge", totalDue.toString()),
            rateAgainLabel = labels.optNonBlank(
                "rateAgainLabel",
                context.getString(R.string.widget_default_rate_again),
            ),
            rateSeenNextLabel = labels.optNonBlank(
                "rateSeenNextLabel",
                context.getString(R.string.widget_default_rate_seen_next),
            ),
            rateLaterLabel = labels.optNonBlank(
                "rateLaterLabel",
                context.getString(R.string.widget_default_rate_later),
            ),
            rateMasteredLabel = labels.optNonBlank(
                "rateMasteredLabel",
                context.getString(R.string.widget_default_rate_mastered),
            ),
            undoLabel = labels.optNonBlank(
                "undoLabel",
                context.getString(R.string.widget_default_undo),
            ),
            tapToFlipHint = labels.optNonBlank(
                "tapToFlipHint",
                context.getString(R.string.widget_default_tap_flip_hint),
            ),
            dueUnitLabel = labels.optNonBlank("dueUnitLabel", "due"),
            allDoneBadge = labels.optNonBlank(
                "allDoneBadge",
                context.getString(R.string.widget_default_review_now),
            ),
            spotlightHeader = labels.optNonBlank(
                "spotlightHeader",
                context.getString(R.string.widget_default_spotlight_header),
            ),
            spotlightEmptyHint = labels.optNonBlank(
                "spotlightEmptyHint",
                context.getString(R.string.widget_default_spotlight_empty),
            ),
            spotlightNextLabel = labels.optNonBlank(
                "spotlightNextLabel",
                context.getString(R.string.widget_default_spotlight_next),
            ),
            streakHeadline = streak.optNonBlank(
                "headline",
                context.getString(R.string.widget_default_streak_headline),
            ),
            streakTodaySummary = streak.optNonBlank(
                "todaySummary",
                context.getString(R.string.widget_default_streak_today),
            ),
            streakBars = parseDoubleList(streak.optJSONArray("weekBars")),
            streakDayLabels = parseStringList(streak.optJSONArray("weekDayLabels")),
            streakCtaLabel = streak.optNonBlank(
                "ctaLabel",
                context.getString(R.string.widget_default_start_learning),
            ),
            streakCtaDeepLink = streak.optNonBlank(
                "ctaDeepLink",
                "in4up://nav/studio?target=home&src=widget",
            ),
            resumeListen = parseResumeRow(resume.optJSONObject("listen")),
            resumeRead = parseResumeRow(resume.optJSONObject("read")),
            dueTotalCount = totalDue,
            deck = parseDeck(srs.optJSONArray("deck")),
            quickSlots = parseQuickSlots(context, root.optJSONArray("quickSlots")),
            spotlight = parseSpotlight(root.optJSONArray("spotlight")),
            quickBarSpotlightEnabled = root.optBoolean("quickBarSpotlightEnabled", true),
        )
    }

    private fun parseResumeRow(obj: JSONObject?): ResumeRow? {
        if (obj == null) return null
        val title = obj.optString("title", "").trim()
        if (title.isEmpty()) return null
        val progress = (obj.optDouble("progress", 0.0).coerceIn(0.0, 1.0) * 100.0).toInt()
        return ResumeRow(
            title = title,
            subtitle = obj.optString("subtitle", "").trim(),
            progressPercent = progress,
            isPlaying = obj.optBoolean("isPlaying", false),
            deepLink = obj.optNonBlank(
                "deepLink",
                "in4up://nav/studio?target=home&src=widget",
            ),
        )
    }

    private fun scoreToDots(score: Double): Int {
        val clamped = score.coerceIn(0.0, 1.0)
        return when {
            clamped <= 0.0 -> 0
            clamped < 0.4 -> 1
            clamped < 0.75 -> 2
            else -> 3
        }
    }

    private fun parseDeck(arr: JSONArray?): List<FlashcardCard> {
        if (arr == null || arr.length() == 0) return emptyList()
        val list = ArrayList<FlashcardCard>(arr.length())
        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            val word = item.optString("word", "").trim()
            if (word.isEmpty()) continue
            val uScore = item.optDouble("understandScore", 0.0).coerceIn(0.0, 1.0)
            val lScore = item.optDouble("listenScore", 0.0).coerceIn(0.0, 1.0)
            val rScore = item.optDouble("readScore", 0.0).coerceIn(0.0, 1.0)
            list.add(
                FlashcardCard(
                    id = item.optString("id", "").trim(),
                    word = word,
                    ipa = item.optString("ipa", "").trim(),
                    meaning = item.optString("meaning", "").trim(),
                    example = item.optString("example", "").trim(),
                    understandPercent = (uScore * 100.0).toInt(),
                    listenPercent = (lScore * 100.0).toInt(),
                    readPercent = (rScore * 100.0).toInt(),
                    understandDots = item.optInt("understandDots", scoreToDots(uScore)).coerceIn(0, 3),
                    listenDots = item.optInt("listenDots", scoreToDots(lScore)).coerceIn(0, 3),
                    readDots = item.optInt("readDots", scoreToDots(rScore)).coerceIn(0, 3),
                ),
            )
        }
        return list
    }

    private fun parseSpotlight(arr: JSONArray?): List<SpotlightItem> {
        if (arr == null || arr.length() == 0) return emptyList()
        val list = ArrayList<SpotlightItem>(arr.length())
        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            val word = item.optString("word", "").trim()
            if (word.isEmpty()) continue
            list.add(
                SpotlightItem(
                    id = item.optString("id", "").trim(),
                    word = word,
                    ipa = item.optString("ipa", "").trim(),
                    meaning = item.optString("meaning", "").trim(),
                    example = item.optString("example", "").trim(),
                    reason = item.optNonBlank("reason", "fading"),
                    reasonLabel = item.optString("reasonLabel", "").trim(),
                    encounters = item.optInt("encounters", 1).coerceAtLeast(1),
                    deepLink = item.optNonBlank(
                        "deepLink",
                        "in4up://action/dict_search?autofocus=1&src=widget",
                    ),
                ),
            )
        }
        return list
    }

    private fun parseQuickSlots(context: Context, arr: JSONArray?): List<QuickSlot> {
        val list = ArrayList<QuickSlot>(3)
        if (arr != null) {
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val link = item.optString("deepLink", "").trim()
                if (link.isEmpty()) continue
                list.add(
                    QuickSlot(
                        id = item.optString("id", "slot_$i"),
                        label = item.optNonBlank("label", context.getString(R.string.app_name)),
                        iconKey = item.optNonBlank("iconKey", "sparkle"),
                        deepLink = link,
                    ),
                )
                if (list.size >= 3) break
            }
        }
        if (list.size < 3) {
            val defaults = listOf(
                QuickSlot(
                    id = "voice_capture",
                    label = context.getString(R.string.shortcut_voice_short),
                    iconKey = "mic",
                    deepLink = "in4up://action/voice_capture?autostart=1&src=widget",
                ),
                QuickSlot(
                    id = "ocr_scan",
                    label = context.getString(R.string.shortcut_ocr_short),
                    iconKey = "ocr",
                    deepLink = "in4up://action/ocr_scan?src=widget",
                ),
                QuickSlot(
                    id = "screen_translate",
                    label = context.getString(R.string.tile_screen_translate_label),
                    iconKey = "translate",
                    deepLink = "in4up://action/screen_translate?src=widget",
                ),
            )
            for (fallback in defaults) {
                if (list.size >= 3) break
                if (list.none { it.id == fallback.id }) {
                    list.add(fallback)
                }
            }
        }
        return list
    }

    private fun parseDoubleList(arr: JSONArray?): List<Double> {
        if (arr == null) return emptyList()
        val out = ArrayList<Double>(arr.length())
        for (i in 0 until arr.length()) {
            out.add(arr.optDouble(i, 0.0).coerceIn(0.0, 1.0))
        }
        return out
    }

    private fun parseStringList(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        val out = ArrayList<String>(arr.length())
        for (i in 0 until arr.length()) {
            out.add(arr.optString(i, "-"))
        }
        return out
    }

    private fun JSONObject.optNonBlank(key: String, fallback: String): String {
        val raw = optString(key, "").trim()
        return if (raw.isEmpty()) fallback else raw
    }

    fun dotsBar(dots: Int): String =
        when (dots.coerceIn(0, 3)) {
            0 -> "○○○"
            1 -> "●○○"
            2 -> "●●○"
            else -> "●●●"
        }

    fun iconResForKey(iconKey: String): Int =
        when (iconKey.trim().lowercase()) {
            "search" -> R.drawable.ic_widget_search
            "mic" -> R.drawable.ic_widget_mic
            "ocr" -> R.drawable.ic_widget_ocr
            "translate" -> R.drawable.ic_widget_translate
            "sparkle" -> R.drawable.ic_widget_sparkle
            "cabin" -> R.drawable.ic_widget_cabin
            "leaf" -> R.drawable.ic_widget_leaf
            "book" -> R.drawable.ic_widget_book
            "headphones" -> R.drawable.ic_widget_headphones
            "play" -> R.drawable.ic_widget_play
            "pause" -> R.drawable.ic_widget_pause
            "add_word" -> R.drawable.ic_widget_add_word
            else -> R.drawable.ic_widget_sparkle
        }

    fun deepLinkPendingIntent(
        context: Context,
        deepLinkUri: String,
        requestSeed: Int = 0,
    ): PendingIntent {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(deepLinkUri)).apply {
            setPackage(context.packageName)
            setClass(context, MainActivity::class.java)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val reqCode = (deepLinkUri.hashCode() * 31) + requestSeed
        return PendingIntent.getActivity(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        QuickBarWidgetProvider.updateAll(context, manager)
        ContinueLearningWidgetProvider.updateAll(context, manager)
        FlashcardSrsWidgetProvider.updateAll(context, manager)
        StreakPulseWidgetProvider.updateAll(context, manager)
        WordSpotlightWidgetProvider.updateAll(context, manager)
    }

    fun syncDynamicShortcuts(context: Context, snapshot: ParsedSnapshot) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        try {
            val shortcutManager =
                context.getSystemService(ShortcutManager::class.java) ?: return
            val reviewLabel = if (snapshot.dueTotalCount > 0) {
                "${snapshot.reviewNowLabel} (${snapshot.dueTotalCount})"
            } else {
                snapshot.reviewNowLabel
            }
            val reviewIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("in4up://action/review_due?mode=srs&src=dyn_shortcut"),
            ).apply {
                setPackage(context.packageName)
                setClass(context, MainActivity::class.java)
            }
            val reviewShortcut = ShortcutInfo.Builder(context, "dyn_review_due")
                .setShortLabel(reviewLabel.take(24))
                .setLongLabel(snapshot.dueBadge.take(48))
                .setIcon(Icon.createWithResource(context, R.drawable.ic_widget_leaf))
                .setIntent(reviewIntent)
                .build()

            val resumeLink = snapshot.resumeListen?.deepLink
                ?: snapshot.resumeRead?.deepLink
            val dynamicList = ArrayList<ShortcutInfo>(2)
            dynamicList.add(reviewShortcut)
            if (!resumeLink.isNullOrBlank()) {
                val resumeTitle = snapshot.resumeListen?.title
                    ?: snapshot.resumeRead?.title
                    ?: snapshot.continueHeader
                val resumeIntent = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse(resumeLink),
                ).apply {
                    setPackage(context.packageName)
                    setClass(context, MainActivity::class.java)
                }
                val iconRes = if (snapshot.resumeListen != null) {
                    R.drawable.ic_widget_headphones
                } else {
                    R.drawable.ic_widget_book
                }
                dynamicList.add(
                    ShortcutInfo.Builder(context, "dyn_continue_learning")
                        .setShortLabel(resumeTitle.take(24))
                        .setLongLabel(resumeTitle.take(48))
                        .setIcon(Icon.createWithResource(context, iconRes))
                        .setIntent(resumeIntent)
                        .build(),
                )
            }
            shortcutManager.dynamicShortcuts = dynamicList
        } catch (_: Exception) {
        }
    }

    fun providerComponentForKind(context: Context, kind: String): ComponentName? =
        when (kind) {
            "quick_bar" -> ComponentName(context, QuickBarWidgetProvider::class.java)
            "continue_learning" ->
                ComponentName(context, ContinueLearningWidgetProvider::class.java)
            "flashcard_srs" ->
                ComponentName(context, FlashcardSrsWidgetProvider::class.java)
            "streak_pulse" ->
                ComponentName(context, StreakPulseWidgetProvider::class.java)
            "word_spotlight" ->
                ComponentName(context, WordSpotlightWidgetProvider::class.java)
            else -> null
        }
}
