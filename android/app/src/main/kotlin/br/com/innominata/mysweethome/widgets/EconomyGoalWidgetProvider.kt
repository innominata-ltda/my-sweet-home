package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONObject
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeParseException
import java.util.Locale

/**
 * Android home screen widget provider for the monthly Economy Goal summary.
 *
 * Reads the versioned snapshot published by `EconomyGoalSnapshotBuilder`,
 * renders goal completion progress and privacy masking, and links to `/economia`.
 */
class EconomyGoalWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_economy_goal"
        const val DEEP_LINK_URI = "mshwidget://economy"
        private const val MONTH_FORMATTER_PATTERN = "MMM yyyy"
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
        val views = RemoteViews(context.packageName, R.layout.widget_economy_goal)
        theme.applyCardBackground(views, R.id.widget_economy_goal_root)
        theme.applyBadge(views, R.id.widget_economy_goal_percent_badge)
        views.setTextColor(R.id.widget_economy_goal_month, theme.textSecondary)
        views.setTextColor(R.id.widget_economy_goal_saved_label, theme.textSecondary)
        views.setTextColor(R.id.widget_economy_goal_empty_title, theme.textPrimary)
        views.setTextColor(R.id.widget_economy_goal_empty_message, theme.textSecondary)
        views.setTextColor(R.id.widget_economy_goal_empty_hint, theme.primary)
        theme.applyProgressTint(views, R.id.widget_economy_goal_progress_active)
        theme.applyProgressTint(views, R.id.widget_economy_goal_progress_completed)
        theme.applyProgressTint(views, R.id.widget_economy_goal_progress_exceeded)
        views.setOnClickPendingIntent(R.id.widget_economy_goal_root, createLaunchPendingIntent(context, DEEP_LINK_URI))

        val payload = snapshot?.payload
        val status = optNonNullString(payload, "status")
        val rawTarget = optNonNullString(payload, "targetText")
        val rawSaved = optNonNullString(payload, "savedText")
        val isNoGoal = status == "noGoal"
        val hasContent = snapshot != null && !isNoGoal && (snapshot.hideValues || rawTarget.isNotBlank())

        applyEmptyOrContentState(views, hasContent, R.id.widget_economy_goal_content, R.id.widget_economy_goal_empty)
        if (!hasContent || snapshot == null || payload == null) {
            val isEmptyGoal = snapshot != null && isNoGoal
            views.setTextViewText(R.id.widget_economy_goal_empty_message, context.getString(if (isEmptyGoal) R.string.widget_economy_goal_set_goal else R.string.widget_no_data))
            views.setTextViewText(R.id.widget_economy_goal_empty_hint, context.getString(if (isEmptyGoal) R.string.widget_economy_goal_tap_to_set else R.string.widget_tap_to_open))
            return views
        }

        val hideValues = snapshot.hideValues
        views.setTextViewText(R.id.widget_economy_goal_month, formatMonthLabel(context, optNonNullString(payload, "monthIso")))

        val masked = context.getString(R.string.widget_masked_value)
        val targetDisplay = formatValueOrMask(rawTarget, hideValues, masked)

        if (status == "noBudget") {
            bindNoBudgetState(views, context, hideValues, targetDisplay)
            return views
        }

        val percent = payload.optInt("percent", 0).coerceIn(0, 999)
        val progressBar = payload.optInt("progressBar", 0).coerceIn(0, 100)
        views.setTextViewText(R.id.widget_economy_goal_percent_badge, context.getString(R.string.widget_economy_goal_percent_format, percent))
        views.setViewVisibility(R.id.widget_economy_goal_progress_container, View.VISIBLE)
        applyStatusProgressBar(views, status, progressBar)

        val (savedLabelRes, savedColor) = when (status) {
            "completed" -> R.string.widget_economy_goal_completed_label to context.getColor(R.color.widget_positive)
            "exceeded" -> R.string.widget_economy_goal_exceeded_label to context.getColor(R.color.widget_negative)
            else -> R.string.widget_economy_goal_saved_label to theme.textPrimary
        }
        views.setTextViewText(R.id.widget_economy_goal_saved_label, context.getString(savedLabelRes))
        views.setTextViewText(R.id.widget_economy_goal_saved_value, formatValueOrMask(rawSaved, hideValues, masked))
        views.setTextColor(R.id.widget_economy_goal_saved_value, savedColor)
        val savedSp = when {
            size.isCompactHeight -> 16f
            size.isExpandedHeight -> 24f
            else -> 20f
        }
        views.setTextViewTextSize(R.id.widget_economy_goal_saved_value, TypedValue.COMPLEX_UNIT_SP, savedSp)
        views.setViewVisibility(R.id.widget_economy_goal_target, if (size.isCompactHeight) View.GONE else View.VISIBLE)
        views.setTextViewText(R.id.widget_economy_goal_target, context.getString(R.string.widget_economy_goal_target_format, targetDisplay))
        views.setTextColor(R.id.widget_economy_goal_target, theme.textSecondary)
        return views
    }

    private fun bindNoBudgetState(views: RemoteViews, context: Context, hideValues: Boolean, targetDisplay: String) {
        views.setTextViewText(R.id.widget_economy_goal_percent_badge, context.getString(R.string.widget_economy_goal_no_budget))
        views.setViewVisibility(R.id.widget_economy_goal_progress_container, View.GONE)
        views.setTextViewText(R.id.widget_economy_goal_saved_label, context.getString(R.string.widget_economy_goal_target_label))
        views.setTextViewText(R.id.widget_economy_goal_saved_value, targetDisplay)
        views.setTextColor(R.id.widget_economy_goal_saved_value, context.getColor(R.color.widget_text_primary))
        val hintRes = if (hideValues) R.string.widget_values_hidden else R.string.widget_economy_goal_set_budget
        views.setTextViewText(R.id.widget_economy_goal_target, context.getString(hintRes))
        views.setTextColor(R.id.widget_economy_goal_target, context.getColor(R.color.widget_text_secondary))
    }

    private fun applyStatusProgressBar(views: RemoteViews, status: String, progressBar: Int) {
        val activeId = when (status) {
            "completed" -> R.id.widget_economy_goal_progress_completed
            "exceeded" -> R.id.widget_economy_goal_progress_exceeded
            else -> R.id.widget_economy_goal_progress_active
        }
        val allIds = intArrayOf(
            R.id.widget_economy_goal_progress_active,
            R.id.widget_economy_goal_progress_completed,
            R.id.widget_economy_goal_progress_exceeded,
        )
        for (id in allIds) {
            views.setViewVisibility(id, if (id == activeId) View.VISIBLE else View.GONE)
            if (id == activeId) views.setProgressBar(id, 100, progressBar, false)
        }
    }

    private fun formatMonthLabel(context: Context, monthIso: String): String {
        if (monthIso.isBlank()) return context.getString(R.string.widget_economy_goal_title)
        return try {
            YearMonth.parse(monthIso).format(DateTimeFormatter.ofPattern(MONTH_FORMATTER_PATTERN, Locale.getDefault()))
        } catch (_: DateTimeParseException) {
            monthIso
        }
    }

    private fun optNonNullString(obj: JSONObject?, key: String): String =
        if (obj == null || obj.isNull(key)) "" else obj.optString(key, "").trim()
}
