package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * Scrollable, height-responsive Android home screen widget displaying
 * First-Home Checklist completion progress, up to 20 pending items with
 * one-tap check-off, celebratory completion, and deep-link navigation.
 */
class FirstHomeChecklistWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_first_home_checklist"
        const val DEEP_LINK_URI = "mshwidget://checklist"
        const val ACTION_TOGGLE_PREFIX = "mshwidget://action/checklist/toggle?id="
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val theme = WidgetTheme.load(context, widgetData)
        val launchIntent = createLaunchPendingIntent(context, DEEP_LINK_URI)
        val backgroundTemplate = createBackgroundTemplatePendingIntent(context, requestCode = 101)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_first_home_checklist)
            theme.applyCardBackground(views, R.id.widget_checklist_root)
            views.setTextColor(R.id.widget_checklist_title, theme.textPrimary)
            views.setTextColor(R.id.widget_checklist_progress_label, theme.textSecondary)
            theme.applyBadge(views, R.id.widget_checklist_percent_badge)
            theme.applyProgressTint(views, R.id.widget_checklist_progress_bar, theme.primary)
            views.setTextColor(R.id.widget_checklist_overflow, theme.primary)
            views.setTextColor(R.id.widget_checklist_empty, theme.textSecondary)
            views.setOnClickPendingIntent(R.id.widget_checklist_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_completed, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_overflow, launchIntent)

            val notifyListViewId = bindSnapshot(
                context = context,
                appWidgetId = appWidgetId,
                views = views,
                snapshot = snapshot,
                backgroundTemplate = backgroundTemplate,
            )
            updateAppWidgetWithOptionalList(
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                views = views,
                notifyListViewId = notifyListViewId,
            )
        }
    }

    private fun bindSnapshot(
        context: Context,
        appWidgetId: Int,
        views: RemoteViews,
        snapshot: WidgetSnapshot?,
        backgroundTemplate: android.app.PendingIntent,
    ): Int? {
        if (snapshot == null) {
            renderEmptyFallback(views, context.getString(R.string.widget_no_data))
            return null
        }

        val payload = snapshot.payload
        val totalCount = payload.optInt("totalCount", 0).coerceAtLeast(0)
        if (totalCount == 0) {
            renderEmptyFallback(views, context.getString(R.string.widget_checklist_empty))
            return null
        }

        val completedCount = payload.optInt("completedCount", 0).coerceIn(0, totalCount)
        val percent = payload.optInt("percent", 0).coerceIn(0, 100)
        val isCompleted = payload.optBoolean("isCompleted", false) || completedCount == totalCount

        views.setViewVisibility(R.id.widget_checklist_progress_label, View.VISIBLE)
        views.setTextViewText(
            R.id.widget_checklist_progress_label,
            context.getString(R.string.widget_checklist_progress_format, completedCount, totalCount),
        )
        views.setViewVisibility(R.id.widget_checklist_percent_badge, View.VISIBLE)
        views.setTextViewText(
            R.id.widget_checklist_percent_badge,
            context.getString(R.string.widget_checklist_percent_format, percent),
        )
        views.setViewVisibility(R.id.widget_checklist_progress_bar, View.VISIBLE)
        views.setProgressBar(R.id.widget_checklist_progress_bar, 100, percent, false)

        if (isCompleted) {
            views.setViewVisibility(R.id.widget_checklist_overflow, View.GONE)
            setBodyVisibility(views, content = View.GONE, completed = View.VISIBLE, empty = View.GONE)
            return null
        }

        val pendingItems = payload.optJSONArray("pendingItems")
        if (pendingItems == null || pendingItems.length() == 0) {
            views.setViewVisibility(R.id.widget_checklist_overflow, View.GONE)
            setBodyVisibility(views, content = View.GONE, completed = View.GONE, empty = View.VISIBLE)
            views.setTextViewText(
                R.id.widget_checklist_empty,
                context.getString(R.string.widget_checklist_empty),
            )
            return null
        }

        setBodyVisibility(views, content = View.VISIBLE, completed = View.GONE, empty = View.GONE)
        bindRemoteListAdapter(
            context = context,
            appWidgetId = appWidgetId,
            views = views,
            listViewId = R.id.widget_checklist_list,
            widgetKind = WidgetListRemoteViewsService.KIND_CHECKLIST,
            pendingIntentTemplate = backgroundTemplate,
        )

        val overflowCount = payload.optInt("pendingOverflowCount", 0).coerceAtLeast(0)
        if (overflowCount > 0) {
            views.setViewVisibility(R.id.widget_checklist_overflow, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_checklist_overflow,
                context.getString(R.string.widget_checklist_overflow, overflowCount),
            )
        } else {
            views.setViewVisibility(R.id.widget_checklist_overflow, View.GONE)
        }
        return R.id.widget_checklist_list
    }

    private fun renderEmptyFallback(views: RemoteViews, message: String) {
        views.setViewVisibility(R.id.widget_checklist_progress_label, View.GONE)
        views.setViewVisibility(R.id.widget_checklist_percent_badge, View.GONE)
        views.setViewVisibility(R.id.widget_checklist_progress_bar, View.GONE)
        views.setViewVisibility(R.id.widget_checklist_overflow, View.GONE)
        setBodyVisibility(views, content = View.GONE, completed = View.GONE, empty = View.VISIBLE)
        views.setTextViewText(R.id.widget_checklist_empty, message)
    }

    private fun setBodyVisibility(
        views: RemoteViews,
        content: Int,
        completed: Int,
        empty: Int,
    ) {
        views.setViewVisibility(R.id.widget_checklist_content, content)
        views.setViewVisibility(R.id.widget_checklist_completed, completed)
        views.setViewVisibility(R.id.widget_checklist_empty, empty)
    }
}
