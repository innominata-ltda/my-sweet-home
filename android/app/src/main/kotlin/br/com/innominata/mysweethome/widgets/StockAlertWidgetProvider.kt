package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * Scrollable, height-responsive Android home screen widget surfacing
 * out-of-stock and low-stock household items with deep-link navigation.
 */
class StockAlertWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_stock_alert"
        const val DEEP_LINK_URI = "mshwidget://stock"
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
        val launchTemplate = createLaunchTemplatePendingIntent(context, requestCode = 105)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_stock_alert)
            theme.applyCardBackground(views, R.id.widget_stock_alert_root)
            views.setTextColor(R.id.widget_stock_alert_title, theme.textPrimary)
            theme.applyBadge(views, R.id.widget_stock_alert_total_badge)
            views.setTextColor(R.id.widget_stock_alert_overflow, theme.primary)
            views.setTextColor(R.id.widget_stock_alert_empty, theme.textSecondary)
            views.setOnClickPendingIntent(R.id.widget_stock_alert_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_stock_alert_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_stock_alert_overflow, launchIntent)

            var notifyListViewId: Int? = null
            if (snapshot == null) {
                renderEmptyState(context, views, R.string.widget_no_data)
            } else {
                val payload = snapshot.payload
                val items = payload.optJSONArray("items")
                if (items == null || items.length() == 0) {
                    renderEmptyState(context, views, R.string.widget_stock_alert_empty)
                } else {
                    applyEmptyOrContentState(
                        views = views,
                        hasContent = true,
                        contentViewId = R.id.widget_stock_alert_content,
                        emptyViewId = R.id.widget_stock_alert_empty,
                    )
                    val totalAlerts = payload.optInt("totalAlerts", items.length()).coerceAtLeast(items.length())
                    views.setViewVisibility(R.id.widget_stock_alert_total_badge, View.VISIBLE)
                    views.setTextViewText(R.id.widget_stock_alert_total_badge, totalAlerts.toString())

                    bindRemoteListAdapter(
                        context = context,
                        appWidgetId = appWidgetId,
                        views = views,
                        listViewId = R.id.widget_stock_alert_list,
                        widgetKind = WidgetListRemoteViewsService.KIND_STOCK,
                        pendingIntentTemplate = launchTemplate,
                    )
                    notifyListViewId = R.id.widget_stock_alert_list

                    val overflow = payload.optInt("overflowCount", 0).coerceAtLeast(0)
                    if (overflow > 0) {
                        views.setViewVisibility(R.id.widget_stock_alert_overflow, View.VISIBLE)
                        views.setTextViewText(
                            R.id.widget_stock_alert_overflow,
                            context.getString(R.string.widget_stock_alert_overflow, overflow),
                        )
                    } else {
                        views.setViewVisibility(R.id.widget_stock_alert_overflow, View.GONE)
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
            contentViewId = R.id.widget_stock_alert_content,
            emptyViewId = R.id.widget_stock_alert_empty,
        )
        views.setViewVisibility(R.id.widget_stock_alert_total_badge, View.GONE)
        views.setViewVisibility(R.id.widget_stock_alert_overflow, View.GONE)
        views.setTextViewText(R.id.widget_stock_alert_empty, context.getString(messageRes))
    }
}
