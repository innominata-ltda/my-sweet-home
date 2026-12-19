package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * Scrollable, height-responsive Android home screen widget displaying unpaid
 * due bills, urgency indicators, optional overflow count, and empty/no-data states.
 */
class DueBillsWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_due_bills"
        const val DEEP_LINK_URI = "mshwidget://bills"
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
        val launchTemplate = createLaunchTemplatePendingIntent(context, requestCode = 104)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_due_bills)
            theme.applyCardBackground(views, R.id.widget_due_bills_root)
            views.setTextColor(R.id.widget_due_bills_title, theme.textPrimary)
            theme.applyBadge(views, R.id.widget_due_bills_total_badge)
            views.setTextColor(R.id.widget_due_bills_add, theme.primary)
            views.setTextColor(R.id.widget_due_bills_overflow, theme.primary)
            views.setTextColor(R.id.widget_due_bills_empty, theme.textSecondary)
            views.setOnClickPendingIntent(R.id.widget_due_bills_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_due_bills_add, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_due_bills_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_due_bills_overflow, launchIntent)

            var notifyListViewId: Int? = null
            if (snapshot == null) {
                renderEmptyState(context, views, R.string.widget_no_data)
            } else {
                val payload = snapshot.payload
                val items = payload.optJSONArray("items")
                if (items == null || items.length() == 0) {
                    renderEmptyState(context, views, R.string.widget_due_bills_empty)
                } else {
                    applyEmptyOrContentState(
                        views = views,
                        hasContent = true,
                        contentViewId = R.id.widget_due_bills_content,
                        emptyViewId = R.id.widget_due_bills_empty,
                    )
                    val totalCount = payload.optInt("totalCount", items.length()).coerceAtLeast(items.length())
                    views.setViewVisibility(R.id.widget_due_bills_total_badge, View.VISIBLE)
                    views.setTextViewText(R.id.widget_due_bills_total_badge, totalCount.toString())

                    bindRemoteListAdapter(
                        context = context,
                        appWidgetId = appWidgetId,
                        views = views,
                        listViewId = R.id.widget_due_bills_list,
                        widgetKind = WidgetListRemoteViewsService.KIND_BILLS,
                        pendingIntentTemplate = launchTemplate,
                    )
                    notifyListViewId = R.id.widget_due_bills_list

                    val overflowCount = payload.optInt("overflowCount", 0).coerceAtLeast(0)
                    if (overflowCount > 0) {
                        views.setViewVisibility(R.id.widget_due_bills_overflow, View.VISIBLE)
                        views.setTextViewText(
                            R.id.widget_due_bills_overflow,
                            context.getString(R.string.widget_due_bills_overflow, overflowCount),
                        )
                    } else {
                        views.setViewVisibility(R.id.widget_due_bills_overflow, View.GONE)
                    }
                }
            }

            updateAppWidgetWithOptionalList(
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                views = views,
                notifyListViewId = notifyListViewId,
            )
        }
    }

    private fun renderEmptyState(context: Context, views: RemoteViews, messageRes: Int) {
        applyEmptyOrContentState(
            views = views,
            hasContent = false,
            contentViewId = R.id.widget_due_bills_content,
            emptyViewId = R.id.widget_due_bills_empty,
        )
        views.setViewVisibility(R.id.widget_due_bills_total_badge, View.GONE)
        views.setViewVisibility(R.id.widget_due_bills_overflow, View.GONE)
        views.setTextViewText(R.id.widget_due_bills_empty, context.getString(messageRes))
    }
}
