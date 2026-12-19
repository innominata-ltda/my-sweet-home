package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONObject

/**
 * Android home screen widget provider for Mascot Momo (2x2 / 4x2).
 *
 * Reads the versioned snapshot published by Flutter's `MascotSnapshotBuilder`
 * and renders Momo's customized name, mood vector drawable, sanitized message,
 * and dual deep links (`mshwidget://mascot` and `mshwidget://dashboard`).
 */
class MascotMomoWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_mascot_momo"
        const val URI_MASCOT = "mshwidget://mascot"
        const val URI_DASHBOARD = "mshwidget://dashboard"
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val theme = WidgetTheme.load(context, widgetData)
        for (appWidgetId in appWidgetIds) {
            val size = readWidgetSize(appWidgetManager, appWidgetId)
            appWidgetManager.updateAppWidget(appWidgetId, buildRemoteViews(context, snapshot, size, theme))
        }
    }

    internal fun buildRemoteViews(
        context: Context,
        snapshot: WidgetSnapshot?,
        size: WidgetSize = WidgetSize(0, 0),
        theme: WidgetThemeColors = WidgetTheme.fromResources(context),
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_mascot_momo)
        theme.applyCardBackground(views, R.id.widget_mascot_momo_root)
        theme.applyCardBackground(views, R.id.widget_mascot_momo_avatar)
        views.setTextColor(R.id.widget_mascot_momo_name, theme.textPrimary)
        views.setTextColor(R.id.widget_mascot_momo_message, theme.textPrimary)
        val mascotIntent = createLaunchPendingIntent(context, URI_MASCOT)
        val dashboardIntent = createLaunchPendingIntent(context, URI_DASHBOARD)

        views.setOnClickPendingIntent(R.id.widget_mascot_momo_root, dashboardIntent)
        views.setOnClickPendingIntent(R.id.widget_mascot_momo_content, dashboardIntent)
        views.setOnClickPendingIntent(R.id.widget_mascot_momo_body, dashboardIntent)
        views.setOnClickPendingIntent(R.id.widget_mascot_momo_empty, dashboardIntent)
        views.setOnClickPendingIntent(R.id.widget_mascot_momo_avatar, mascotIntent)

        val payload = snapshot?.payload
        val hasContent = payload != null
        applyEmptyOrContentState(
            views,
            hasContent,
            R.id.widget_mascot_momo_content,
            R.id.widget_mascot_momo_empty,
        )
        if (snapshot == null || payload == null) return views

        val name = payload.optCleanString("name")
            .ifEmpty { context.getString(R.string.widget_mascot_momo_title) }
        val mood = payload.optCleanString("mood", "happy")
        val messageKey = payload.optCleanString("messageKey", "greeting")
        val count = payload.optInt("count", 0)
        val rawAmountText = payload.optCleanString("amountText")
        val amountText = if (snapshot.hideValues) "" else rawAmountText

        views.setImageViewResource(R.id.widget_mascot_momo_image, moodDrawableRes(mood))
        views.setContentDescription(
            R.id.widget_mascot_momo_avatar,
            context.getString(R.string.widget_mascot_momo_avatar_cd, name),
        )
        views.setTextViewText(R.id.widget_mascot_momo_name, name)
        views.setViewVisibility(
            R.id.widget_mascot_momo_mood_label,
            if (size.isCompactWidth) View.GONE else View.VISIBLE,
        )
        views.setTextViewText(
            R.id.widget_mascot_momo_mood_label,
            context.getString(moodLabelRes(mood)),
        )
        views.setTextColor(
            R.id.widget_mascot_momo_mood_label,
            when (mood) {
                "relaxed" -> theme.primary
                "happy", "default" -> theme.textSecondary
                else -> context.getColor(moodColorRes(mood))
            },
        )
        val msgSp = when {
            size.isCompactHeight || size.isCompactWidth -> 12f
            size.isExpandedHeight -> 14f
            else -> 13f
        }
        val msgLines = when {
            size.isCompactHeight -> 2
            size.isExpandedHeight -> 4
            else -> 3
        }
        views.setTextViewTextSize(R.id.widget_mascot_momo_message, TypedValue.COMPLEX_UNIT_SP, msgSp)
        views.setInt(R.id.widget_mascot_momo_message, "setMaxLines", msgLines)
        views.setTextViewText(
            R.id.widget_mascot_momo_message,
            resolveMessage(context, messageKey, count, amountText),
        )
        return views
    }

    private fun moodDrawableRes(mood: String): Int = when (mood) {
        "alert" -> R.drawable.ic_momo_alert
        "relaxed" -> R.drawable.ic_momo_relaxed
        "celebrating" -> R.drawable.ic_momo_celebrating
        else -> R.drawable.ic_momo_happy
    }

    private fun moodLabelRes(mood: String): Int = when (mood) {
        "alert" -> R.string.widget_mascot_momo_mood_alert
        "relaxed" -> R.string.widget_mascot_momo_mood_relaxed
        "celebrating" -> R.string.widget_mascot_momo_mood_celebrating
        else -> R.string.widget_mascot_momo_mood_happy
    }

    private fun moodColorRes(mood: String): Int = when (mood) {
        "alert" -> R.color.widget_warning
        "relaxed" -> R.color.widget_primary
        "celebrating" -> R.color.widget_positive
        else -> R.color.widget_text_secondary
    }

    private fun resolveMessage(
        context: Context,
        messageKey: String,
        count: Int,
        amountText: String,
    ): String = when (messageKey) {
        "overdue_bills" -> if (count == 1) {
            context.getString(R.string.widget_mascot_momo_msg_overdue_one)
        } else {
            context.getString(R.string.widget_mascot_momo_msg_overdue_many, count.coerceAtLeast(0))
        }
        "budget_exceeded" -> if (amountText.isNotBlank()) {
            context.getString(R.string.widget_mascot_momo_msg_budget_exceeded_amount, amountText)
        } else {
            context.getString(R.string.widget_mascot_momo_msg_budget_exceeded_generic)
        }
        "budget_warning" -> if (amountText.isNotBlank()) {
            context.getString(
                R.string.widget_mascot_momo_msg_budget_warning_amount,
                count.coerceAtLeast(0),
                amountText,
            )
        } else {
            context.getString(R.string.widget_mascot_momo_msg_budget_warning_generic)
        }
        "pending_tasks" -> if (count == 1) {
            context.getString(R.string.widget_mascot_momo_msg_pending_one)
        } else {
            context.getString(R.string.widget_mascot_momo_msg_pending_many, count.coerceAtLeast(0))
        }
        "all_done" -> if (count <= 1) {
            context.getString(R.string.widget_mascot_momo_msg_all_done_one)
        } else {
            context.getString(R.string.widget_mascot_momo_msg_all_done_many, count)
        }
        else -> context.getString(R.string.widget_mascot_momo_msg_greeting)
    }

    private fun JSONObject.optCleanString(key: String, fallback: String = ""): String =
        if (isNull(key)) fallback else optString(key, fallback).trim().ifEmpty { fallback }
}
