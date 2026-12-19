package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * Scrollable, height-responsive interactive home screen widget showing
 * today's pending tasks with one-tap completion and deep-link navigation.
 */
class TodayTasksWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        private const val STORAGE_KEY = "msh_widget_today_tasks"
        private const val DEEP_LINK_TASKS = "mshwidget://tasks"
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val theme = WidgetTheme.load(context, widgetData)
        val launchIntent = createLaunchPendingIntent(context, DEEP_LINK_TASKS)
        val backgroundTemplate = createBackgroundTemplatePendingIntent(context, requestCode = 103)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_today_tasks)
            theme.applyCardBackground(views, R.id.widget_today_tasks_root)
            views.setTextColor(R.id.widget_today_tasks_title, theme.textPrimary)
            theme.applyBadge(views, R.id.widget_today_tasks_count_badge)
            views.setTextColor(R.id.widget_today_tasks_add, theme.primary)
            views.setTextColor(R.id.widget_today_tasks_overflow, theme.primary)
            views.setTextColor(R.id.widget_today_tasks_empty, theme.textSecondary)
            views.setOnClickPendingIntent(R.id.widget_today_tasks_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_today_tasks_add, createLaunchPendingIntent(context, "mshwidget://quick/tasks"))
            views.setOnClickPendingIntent(R.id.widget_today_tasks_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_today_tasks_overflow, launchIntent)

            val payload = snapshot?.payload
            val items = payload?.optJSONArray("items")
            val hasContent = items != null && items.length() > 0

            applyEmptyOrContentState(
                views = views,
                hasContent = hasContent,
                contentViewId = R.id.widget_today_tasks_content,
                emptyViewId = R.id.widget_today_tasks_empty,
            )

            if (!hasContent) {
                val emptyRes = if (snapshot == null) {
                    R.string.widget_no_data
                } else {
                    R.string.widget_today_tasks_empty
                }
                views.setTextViewText(R.id.widget_today_tasks_empty, context.getString(emptyRes))
                views.setViewVisibility(R.id.widget_today_tasks_count_badge, View.GONE)
                views.setViewVisibility(R.id.widget_today_tasks_overflow, View.GONE)
            } else {
                val remainingCount = payload?.optInt("remainingCount", items!!.length()) ?: items!!.length()
                if (remainingCount > 0) {
                    views.setViewVisibility(R.id.widget_today_tasks_count_badge, View.VISIBLE)
                    views.setTextViewText(R.id.widget_today_tasks_count_badge, remainingCount.toString())
                } else {
                    views.setViewVisibility(R.id.widget_today_tasks_count_badge, View.GONE)
                }

                bindRemoteListAdapter(
                    context = context,
                    appWidgetId = appWidgetId,
                    views = views,
                    listViewId = R.id.widget_today_tasks_list,
                    widgetKind = WidgetListRemoteViewsService.KIND_TASKS,
                    pendingIntentTemplate = backgroundTemplate,
                )

                val overflowCount = payload?.optInt("overflowCount", 0) ?: 0
                if (overflowCount > 0) {
                    views.setViewVisibility(R.id.widget_today_tasks_overflow, View.VISIBLE)
                    views.setTextViewText(
                        R.id.widget_today_tasks_overflow,
                        context.getString(R.string.widget_today_tasks_overflow, overflowCount),
                    )
                } else {
                    views.setViewVisibility(R.id.widget_today_tasks_overflow, View.GONE)
                }
            }

            updateAppWidgetWithOptionalList(
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                views = views,
                notifyListViewId = if (hasContent) R.id.widget_today_tasks_list else null,
            )
        }
    }
}
