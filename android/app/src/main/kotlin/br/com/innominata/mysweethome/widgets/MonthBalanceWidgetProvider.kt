package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeParseException
import java.util.Locale

/**
 * Android home screen widget provider for the Month Balance summary.
 *
 * Reads the versioned snapshot published by Flutter's `MonthBalanceSnapshotBuilder`
 * and renders total spent, budget progress, privacy masking, and deep links.
 */
class MonthBalanceWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_month_balance"
        const val URI_EXPENSES = "mshwidget://expenses"
        const val URI_BUDGET = "mshwidget://budget"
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
        val views = RemoteViews(context.packageName, R.layout.widget_month_balance)
        theme.applyCardBackground(views, R.id.widget_month_balance_root)
        theme.applyBadge(views, R.id.widget_month_balance_budget_badge)
        views.setTextColor(R.id.widget_month_balance_month, theme.textSecondary)
        views.setTextColor(R.id.widget_month_balance_add, theme.primary)
        views.setTextColor(R.id.widget_month_balance_spent_label, theme.textSecondary)
        views.setTextColor(R.id.widget_month_balance_spent_value, theme.textPrimary)
        views.setTextColor(R.id.widget_month_balance_budget_limit, theme.textSecondary)
        theme.applyProgressTint(views, R.id.widget_month_balance_progress_ok)
        theme.applyProgressTint(views, R.id.widget_month_balance_progress_warning)
        theme.applyProgressTint(views, R.id.widget_month_balance_progress_exceeded)
        val expensesIntent = createLaunchPendingIntent(context, URI_EXPENSES)
        val budgetIntent = createLaunchPendingIntent(context, URI_BUDGET)

        views.setOnClickPendingIntent(R.id.widget_month_balance_root, expensesIntent)
        views.setOnClickPendingIntent(R.id.widget_month_balance_add, createLaunchPendingIntent(context, "mshwidget://quick/expense"))
        views.setOnClickPendingIntent(R.id.widget_month_balance_budget_badge, budgetIntent)
        views.setOnClickPendingIntent(R.id.widget_month_balance_progress_container, budgetIntent)
        views.setOnClickPendingIntent(R.id.widget_month_balance_budget_limit, budgetIntent)

        val payload = snapshot?.payload
        val rawSpent = payload?.optString("spentText", "") ?: ""
        val hasContent = snapshot != null && (snapshot.hideValues || rawSpent.isNotBlank())

        applyEmptyOrContentState(
            views,
            hasContent,
            R.id.widget_month_balance_content,
            R.id.widget_month_balance_empty,
        )
        if (!hasContent || snapshot == null || payload == null) return views

        val hideValues = snapshot.hideValues
        val status = payload.optString("status", "noBudget")
        val spentDisplay = formatValueOrMask(rawSpent, hideValues, context.getString(R.string.widget_no_data))
        views.setTextViewText(R.id.widget_month_balance_month, formatMonthLabel(context, payload.optString("monthIso", "")))
        views.setTextViewText(R.id.widget_month_balance_spent_value, spentDisplay)
        val spentSp = when {
            size.isCompactHeight -> 18f
            size.isExpandedHeight -> 26f
            else -> 22f
        }
        views.setTextViewTextSize(R.id.widget_month_balance_spent_value, TypedValue.COMPLEX_UNIT_SP, spentSp)

        if (status == "noBudget") {
            bindNoBudgetState(views, context, hideValues, payload.optBoolean("hasExpenses", false), size)
            return views
        }

        val percent = payload.optInt("percent", 0).coerceIn(0, 999)
        val progressBar = payload.optInt("progressBar", 0).coerceIn(0, 100)
        views.setTextViewText(
            R.id.widget_month_balance_budget_badge,
            context.getString(R.string.widget_month_balance_percent_format, percent),
        )
        views.setViewVisibility(R.id.widget_month_balance_progress_container, View.VISIBLE)
        applyStatusProgressBar(views, status, progressBar)

        val masked = context.getString(R.string.widget_masked_value)
        val remainingDisplay = formatValueOrMask(payload.optString("remainingText", ""), hideValues, masked)
        val budgetDisplay = formatValueOrMask(payload.optString("budgetText", ""), hideValues, masked)
        val remainingFormat = if (status == "exceeded") {
            R.string.widget_month_balance_exceeded_format
        } else {
            R.string.widget_month_balance_remaining_format
        }
        views.setTextViewText(R.id.widget_month_balance_remaining, context.getString(remainingFormat, remainingDisplay))
        views.setTextColor(R.id.widget_month_balance_remaining, context.getColor(statusColorRes(status)))
        views.setViewVisibility(
            R.id.widget_month_balance_budget_limit,
            if (size.isCompactHeight) View.GONE else View.VISIBLE,
        )
        views.setTextViewText(
            R.id.widget_month_balance_budget_limit,
            context.getString(R.string.widget_month_balance_budget_format, budgetDisplay),
        )
        return views
    }

    private fun bindNoBudgetState(
        views: RemoteViews,
        context: Context,
        hideValues: Boolean,
        hasExpenses: Boolean,
        size: WidgetSize,
    ) {
        views.setTextViewText(R.id.widget_month_balance_budget_badge, context.getString(R.string.widget_month_balance_no_budget))
        views.setViewVisibility(R.id.widget_month_balance_progress_container, View.GONE)

        val remainingLabel = when {
            hideValues -> context.getString(R.string.widget_values_hidden)
            !hasExpenses -> context.getString(R.string.widget_month_balance_ready)
            else -> context.getString(R.string.widget_month_balance_set_budget)
        }
        val colorRes = if (!hideValues && !hasExpenses) R.color.widget_positive else R.color.widget_text_secondary
        views.setTextViewText(R.id.widget_month_balance_remaining, remainingLabel)
        views.setTextColor(R.id.widget_month_balance_remaining, context.getColor(colorRes))

        if (!hideValues && !hasExpenses && !size.isCompactHeight) {
            views.setViewVisibility(R.id.widget_month_balance_budget_limit, View.VISIBLE)
            views.setTextViewText(R.id.widget_month_balance_budget_limit, context.getString(R.string.widget_month_balance_set_budget))
        } else {
            views.setViewVisibility(R.id.widget_month_balance_budget_limit, View.GONE)
        }
    }

    private fun applyStatusProgressBar(views: RemoteViews, status: String, progressBar: Int) {
        val activeId = when (status) {
            "exceeded" -> R.id.widget_month_balance_progress_exceeded
            "warning" -> R.id.widget_month_balance_progress_warning
            else -> R.id.widget_month_balance_progress_ok
        }
        val allIds = intArrayOf(
            R.id.widget_month_balance_progress_ok,
            R.id.widget_month_balance_progress_warning,
            R.id.widget_month_balance_progress_exceeded,
        )
        for (id in allIds) {
            views.setViewVisibility(id, if (id == activeId) View.VISIBLE else View.GONE)
            if (id == activeId) views.setProgressBar(id, 100, progressBar, false)
        }
    }

    private fun statusColorRes(status: String): Int = when (status) {
        "exceeded" -> R.color.widget_negative
        "warning" -> R.color.widget_warning
        else -> R.color.widget_positive
    }

    private fun formatMonthLabel(context: Context, monthIso: String): String {
        if (monthIso.isBlank()) return context.getString(R.string.widget_month_balance_title)
        return try {
            val formatter = DateTimeFormatter.ofPattern(MONTH_FORMATTER_PATTERN, Locale.getDefault())
            YearMonth.parse(monthIso).format(formatter)
        } catch (_: DateTimeParseException) {
            monthIso
        }
    }
}
