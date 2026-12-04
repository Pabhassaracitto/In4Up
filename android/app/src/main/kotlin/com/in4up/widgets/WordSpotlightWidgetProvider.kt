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

// PLAN-054 · ADR-0048 — Widget 5: Word Spotlight («Tu Dap Vao Mat», 2x2 / 4x1).
// Zero-tap ambient vocabulary billboard:
// - Rotates priority vocabulary every 30 minutes at 0% battery cost
// - Displays word + /IPA/ + crisp meaning immediately without requiring a flip
// - Tap body -> open word in Dictionary
// - [Next word] -> rotate immediately on Home Screen
// - [Mastered] -> retire word from widget rotation & record SM-2 mastery
class WordSpotlightWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_SPOTLIGHT_NEXT -> {
                HomeWidgetStore.rotateSpotlight(context)
                HomeWidgetStore.refreshAllWidgets(context)
            }
            ACTION_SPOTLIGHT_MASTERED -> {
                HomeWidgetStore.masterCurrentSpotlightWord(context)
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
        const val ACTION_SPOTLIGHT_NEXT = "com.in4up.widgets.ACTION_SPOTLIGHT_NEXT"
        const val ACTION_SPOTLIGHT_MASTERED = "com.in4up.widgets.ACTION_SPOTLIGHT_MASTERED"

        fun updateAll(context: Context, manager: AppWidgetManager) {
            val component = ComponentName(context, WordSpotlightWidgetProvider::class.java)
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
            val intent = Intent(context, WordSpotlightWidgetProvider::class.java).apply {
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
            val views = RemoteViews(context.packageName, R.layout.widget_word_spotlight)
            val item = HomeWidgetStore.currentSpotlightItem(context, snapshot)

            if (item == null) {
                views.setTextViewText(R.id.txt_spotlight_tag, snapshot.spotlightHeader)
                views.setInt(
                    R.id.txt_spotlight_tag,
                    "setBackgroundResource",
                    R.drawable.bg_widget_tag_blue,
                )
                views.setTextColor(R.id.txt_spotlight_tag, Color.parseColor("#64B5F6"))
                views.setTextViewText(R.id.txt_spotlight_encounters, "")
                views.setTextViewText(R.id.txt_spotlight_word, "In4Up")
                views.setTextViewText(R.id.txt_spotlight_ipa, "")
                views.setTextViewText(R.id.txt_spotlight_meaning, snapshot.spotlightEmptyHint)
                views.setViewVisibility(R.id.row_spotlight_actions, View.GONE)
                views.setOnClickPendingIntent(
                    R.id.box_spotlight_body,
                    HomeWidgetStore.deepLinkPendingIntent(
                        context,
                        "in4up://action/dict_search?autofocus=1&src=widget_spotlight",
                        requestSeed = widgetId + 500,
                    ),
                )
                return views
            }

            views.setViewVisibility(R.id.row_spotlight_actions, View.VISIBLE)

            val (tagPrefix, tagBg, tagColor) = when (item.reason) {
                "lapse" -> Triple("🔥", R.drawable.bg_widget_tag_amber, "#FFCA28")
                "fresh" -> Triple("🌱", R.drawable.bg_widget_tag_emerald, "#81C784")
                else -> Triple("💎", R.drawable.bg_widget_tag_blue, "#64B5F6")
            }
            val tagLabel = item.reasonLabel.ifBlank { snapshot.spotlightHeader }
            views.setTextViewText(R.id.txt_spotlight_tag, "$tagPrefix $tagLabel")
            views.setInt(R.id.txt_spotlight_tag, "setBackgroundResource", tagBg)
            views.setTextColor(R.id.txt_spotlight_tag, Color.parseColor(tagColor))
            views.setTextViewText(R.id.txt_spotlight_encounters, "👁 ×${item.encounters}")

            views.setTextViewText(R.id.txt_spotlight_word, item.word)
            if (item.ipa.isNotEmpty()) {
                val formattedIpa = if (item.ipa.startsWith("/")) item.ipa else "/${item.ipa}/"
                views.setTextViewText(R.id.txt_spotlight_ipa, formattedIpa)
                views.setViewVisibility(R.id.txt_spotlight_ipa, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.txt_spotlight_ipa, View.GONE)
            }
            views.setTextViewText(R.id.txt_spotlight_meaning, item.meaning)

            views.setTextViewText(R.id.btn_spotlight_next, "↻ ${snapshot.spotlightNextLabel}")
            views.setTextViewText(R.id.btn_spotlight_mastered, "✓ ${snapshot.rateMasteredLabel}")

            views.setOnClickPendingIntent(
                R.id.box_spotlight_body,
                HomeWidgetStore.deepLinkPendingIntent(
                    context,
                    item.deepLink,
                    requestSeed = widgetId + 501,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.btn_spotlight_next,
                selfBroadcastPendingIntent(context, ACTION_SPOTLIGHT_NEXT, 7201),
            )
            views.setOnClickPendingIntent(
                R.id.btn_spotlight_mastered,
                selfBroadcastPendingIntent(context, ACTION_SPOTLIGHT_MASTERED, 7202),
            )
            return views
        }
    }
}
