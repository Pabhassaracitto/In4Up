package com.in4up.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import com.in4up.R

// PLAN-050 · PLAN-054 · ADR-0040 · ADR-0048
// Widget 3: Flashcard & Memory Garden (4x2) with 1-tap In-Widget Micro-SRS Grading:
// - Tap card body -> flip meaning/example in place (zero app launch)
// - [Again] -> 2-beat pedagogical reveal when unflipped, then record `again`
// - [Later] -> optimistic advance + due badge decrement + record `later`
// - [Mastered] -> optimistic retire + due badge decrement + record `mastered`
// - [Undo] -> 1-tap revert of last grading action
// Strictly preserves 3 separate SM-2 skill indicators (Golden Rule #2).
class FlashcardSrsWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_FLIP_CARD -> {
                HomeWidgetStore.toggleFlashcardFlip(context)
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_NEXT_CARD -> {
                val snap = HomeWidgetStore.load(context)
                val deckSize = HomeWidgetStore.activeDeck(context, snap).size
                HomeWidgetStore.advanceFlashcard(context, deckSize)
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_GRADE_AGAIN -> {
                HomeWidgetStore.handleFlashcardGrade(context, "again")
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_GRADE_LATER -> {
                HomeWidgetStore.handleFlashcardGrade(context, "later")
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_GRADE_MASTERED -> {
                HomeWidgetStore.handleFlashcardGrade(context, "mastered")
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_UNDO_GRADE -> {
                HomeWidgetStore.undoLastFlashcardGrade(context)
                HomeWidgetStore.refreshAllWidgets(context)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val snapshot = HomeWidgetStore.load(context)
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                widgetId,
                buildRemoteViews(context, snapshot, widgetId),
            )
        }
    }

    companion object {
        const val ACTION_FLIP_CARD = "com.in4up.widgets.ACTION_FLIP_CARD"
        const val ACTION_NEXT_CARD = "com.in4up.widgets.ACTION_NEXT_CARD"
        const val ACTION_GRADE_AGAIN = "com.in4up.widgets.ACTION_GRADE_AGAIN"
        const val ACTION_GRADE_LATER = "com.in4up.widgets.ACTION_GRADE_LATER"
        const val ACTION_GRADE_MASTERED = "com.in4up.widgets.ACTION_GRADE_MASTERED"
        const val ACTION_UNDO_GRADE = "com.in4up.widgets.ACTION_UNDO_GRADE"

        fun updateAll(context: Context, manager: AppWidgetManager) {
            val component = ComponentName(context, FlashcardSrsWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component) ?: return
            if (ids.isEmpty()) return
            val snapshot = HomeWidgetStore.load(context)
            for (widgetId in ids) {
                manager.updateAppWidget(
                    widgetId,
                    buildRemoteViews(context, snapshot, widgetId),
                )
            }
        }

        private fun selfBroadcastPendingIntent(
            context: Context,
            action: String,
            requestCode: Int,
        ): PendingIntent {
            val intent = Intent(context, FlashcardSrsWidgetProvider::class.java).apply {
                this.action = action
                setPackage(context.packageName)
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun buildRemoteViews(
            context: Context,
            snapshot: HomeWidgetStore.ParsedSnapshot,
            widgetId: Int,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_flashcard_srs)
            views.setTextViewText(R.id.txt_srs_header, "🌱 ${snapshot.gardenHeader}")
            views.setTextViewText(
                R.id.txt_srs_due_badge,
                HomeWidgetStore.effectiveDueBadge(context, snapshot),
            )

            val hasUndo = HomeWidgetStore.getUndoSlot(context) != null
            views.setViewVisibility(R.id.btn_undo_grade, if (hasUndo) View.VISIBLE else View.GONE)
            views.setTextViewText(R.id.btn_undo_grade, "↩ ${snapshot.undoLabel}")
            views.setOnClickPendingIntent(
                R.id.btn_undo_grade,
                selfBroadcastPendingIntent(context, ACTION_UNDO_GRADE, 7106),
            )

            val reviewIntent = HomeWidgetStore.deepLinkPendingIntent(
                context,
                "in4up://action/review_due?mode=srs&src=widget",
                requestSeed = widgetId + 200,
            )
            views.setOnClickPendingIntent(R.id.txt_srs_due_badge, reviewIntent)
            views.setOnClickPendingIntent(R.id.btn_srs_open_empty, reviewIntent)

            val deck = HomeWidgetStore.activeDeck(context, snapshot)
            if (deck.isEmpty()) {
                views.setTextViewText(R.id.txt_srs_word, "✓")
                views.setTextViewText(R.id.txt_srs_ipa, "")
                views.setTextViewText(R.id.txt_srs_position, "")
                views.setTextViewText(R.id.txt_srs_meaning, snapshot.srsEmptyHint)
                views.setTextColor(R.id.txt_srs_meaning, Color.parseColor("#CBD5E1"))
                views.setViewVisibility(R.id.row_srs_skills, View.GONE)
                views.setViewVisibility(R.id.row_srs_triage, View.GONE)
                views.setViewVisibility(R.id.btn_srs_open_empty, View.VISIBLE)
                views.setTextViewText(R.id.btn_srs_open_empty, snapshot.reviewNowLabel)
                views.setOnClickPendingIntent(
                    R.id.box_srs_card_body,
                    HomeWidgetStore.deepLinkPendingIntent(
                        context,
                        "in4up://nav/studio?target=remember&src=widget",
                        requestSeed = widgetId + 201,
                    ),
                )
                return views
            }

            views.setViewVisibility(R.id.row_srs_skills, View.VISIBLE)
            views.setViewVisibility(R.id.row_srs_triage, View.VISIBLE)
            views.setViewVisibility(R.id.btn_srs_open_empty, View.GONE)

            val cardIndex = HomeWidgetStore.getFlashcardIndex(context) % deck.size
            val card = deck[cardIndex]
            val cardKey = card.id.ifBlank { card.word }
            val flipped = HomeWidgetStore.isFlashcardFlipped(context)
            val isPendingAgainReveal = HomeWidgetStore.getPendingAgainRevealId(context) == cardKey

            views.setTextViewText(R.id.txt_srs_word, card.word)
            val ipaDisplay = if (card.ipa.isNotEmpty()) {
                if (card.ipa.startsWith("/")) card.ipa else "/${card.ipa}/"
            } else {
                ""
            }
            views.setTextViewText(R.id.txt_srs_ipa, ipaDisplay)
            views.setTextViewText(R.id.txt_srs_position, "${cardIndex + 1}/${deck.size}")

            val meaningText = if (flipped) {
                if (card.example.isNotEmpty() && card.meaning.isNotEmpty()) {
                    "${card.meaning} · ${card.example}"
                } else if (card.meaning.isNotEmpty()) {
                    card.meaning
                } else {
                    card.example
                }
            } else if (card.example.isNotEmpty()) {
                "“${card.example}” · ${snapshot.tapToFlipHint}"
            } else {
                "•••  (${snapshot.tapToFlipHint})"
            }
            views.setTextViewText(R.id.txt_srs_meaning, meaningText)
            views.setTextColor(
                R.id.txt_srs_meaning,
                Color.parseColor(if (flipped) "#81C784" else "#CBD5E1"),
            )

            // Golden Rule #2: 3 SEPARATE SM-2 skill indicators (never merged).
            views.setTextViewText(
                R.id.txt_skill_understand,
                "${snapshot.skillUnderstand} ${HomeWidgetStore.dotsBar(card.understandDots)}",
            )
            views.setTextViewText(
                R.id.txt_skill_listen,
                "${snapshot.skillListen} ${HomeWidgetStore.dotsBar(card.listenDots)}",
            )
            views.setTextViewText(
                R.id.txt_skill_read,
                "${snapshot.skillRead} ${HomeWidgetStore.dotsBar(card.readDots)}",
            )

            views.setTextViewText(
                R.id.btn_grade_again,
                if (isPendingAgainReveal) snapshot.rateSeenNextLabel else "🔁 ${snapshot.rateAgainLabel}",
            )
            views.setTextViewText(R.id.btn_grade_later, "⏳ ${snapshot.rateLaterLabel}")
            views.setTextViewText(R.id.btn_grade_mastered, "✓ ${snapshot.rateMasteredLabel}")

            views.setOnClickPendingIntent(
                R.id.box_srs_card_body,
                selfBroadcastPendingIntent(context, ACTION_FLIP_CARD, 7101),
            )
            views.setOnClickPendingIntent(
                R.id.btn_grade_again,
                selfBroadcastPendingIntent(context, ACTION_GRADE_AGAIN, 7103),
            )
            views.setOnClickPendingIntent(
                R.id.btn_grade_later,
                selfBroadcastPendingIntent(context, ACTION_GRADE_LATER, 7104),
            )
            views.setOnClickPendingIntent(
                R.id.btn_grade_mastered,
                selfBroadcastPendingIntent(context, ACTION_GRADE_MASTERED, 7105),
            )
            return views
        }
    }
}
