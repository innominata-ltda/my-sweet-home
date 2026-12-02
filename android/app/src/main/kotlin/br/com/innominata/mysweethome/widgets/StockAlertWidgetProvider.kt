package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONArray
import org.json.JSONObject

/**
 * 2x2 / 4x2 Android home screen widget surfacing out-of-stock and low-stock
 * household items with severity indicators and deep-link navigation to `/estoque`.
 */
class StockAlertWidgetProvider : BaseHomeWidgetProvider() {

    private data class RowSlot(val rowId: Int, val severityId: Int, val nameId: Int, val qtyId: Int)
    private data class AlertItem(val name: String, val quantityText: String, val severity: String)

    companion object {
        const val STORAGE_KEY = "msh_widget_stock_alert"
        const val DEEP_LINK_URI = "mshwidget://stock"
        const val MAX_VISIBLE_ROWS = 4

        private val ROW_SLOTS = listOf(
            RowSlot(R.id.row_stock_0, R.id.stock_severity_0, R.id.stock_name_0, R.id.stock_qty_0),
            RowSlot(R.id.row_stock_1, R.id.stock_severity_1, R.id.stock_name_1, R.id.stock_qty_1),
            RowSlot(R.id.row_stock_2, R.id.stock_severity_2, R.id.stock_name_2, R.id.stock_qty_2),
            RowSlot(R.id.row_stock_3, R.id.stock_severity_3, R.id.stock_name_3, R.id.stock_qty_3),
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val launchIntent = createLaunchPendingIntent(context, DEEP_LINK_URI)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_stock_alert)
            views.setOnClickPendingIntent(R.id.widget_stock_alert_root, launchIntent)
            bindSnapshot(context, views, snapshot)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bindSnapshot(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        if (snapshot == null) {
            renderEmptyState(context, views, R.string.widget_no_data)
            return
        }

        val items = extractVisibleItems(snapshot.payload.optJSONArray("items"))
        if (items.isEmpty()) {
            renderEmptyState(context, views, R.string.widget_stock_alert_empty)
            return
        }

        applyEmptyOrContentState(
            views = views,
            hasContent = true,
            contentViewId = R.id.widget_stock_alert_content,
            emptyViewId = R.id.widget_stock_alert_empty,
        )

        val totalAlerts = snapshot.payload.optInt("totalAlerts", items.size).coerceAtLeast(0)
        if (totalAlerts > 0) {
            views.setTextViewText(R.id.widget_stock_alert_total_badge, totalAlerts.toString())
            views.setViewVisibility(R.id.widget_stock_alert_total_badge, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_stock_alert_total_badge, View.GONE)
        }

        for ((index, slot) in ROW_SLOTS.withIndex()) {
            if (index >= items.size) {
                views.setViewVisibility(slot.rowId, View.GONE)
                continue
            }
            val item = items[index]
            views.setViewVisibility(slot.rowId, View.VISIBLE)
            views.setTextViewText(slot.nameId, item.name)

            val (severityLabelRes, severityColorRes) = if (item.severity == "critical") {
                R.string.widget_stock_alert_severity_critical to R.color.widget_negative
            } else {
                R.string.widget_stock_alert_severity_warning to R.color.widget_warning
            }
            views.setTextViewText(slot.severityId, context.getString(severityLabelRes))
            views.setTextColor(slot.severityId, context.getColor(severityColorRes))

            if (item.quantityText.isNotEmpty()) {
                views.setTextViewText(slot.qtyId, item.quantityText)
                views.setViewVisibility(slot.qtyId, View.VISIBLE)
            } else {
                views.setTextViewText(slot.qtyId, "")
                views.setViewVisibility(slot.qtyId, View.GONE)
            }
        }

        val overflowCount = snapshot.payload.optInt("overflowCount", 0).coerceAtLeast(0)
        if (overflowCount > 0) {
            views.setTextViewText(
                R.id.widget_stock_alert_overflow,
                context.getString(R.string.widget_stock_alert_overflow, overflowCount),
            )
            views.setViewVisibility(R.id.widget_stock_alert_overflow, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_stock_alert_overflow, View.GONE)
        }
    }

    private fun renderEmptyState(context: Context, views: RemoteViews, messageResId: Int) {
        views.setViewVisibility(R.id.widget_stock_alert_total_badge, View.GONE)
        views.setViewVisibility(R.id.widget_stock_alert_overflow, View.GONE)
        for (slot in ROW_SLOTS) {
            views.setViewVisibility(slot.rowId, View.GONE)
        }
        applyEmptyOrContentState(
            views = views,
            hasContent = false,
            contentViewId = R.id.widget_stock_alert_content,
            emptyViewId = R.id.widget_stock_alert_empty,
        )
        views.setTextViewText(R.id.widget_stock_alert_empty_text, context.getString(messageResId))
    }

    private fun extractVisibleItems(itemsArray: JSONArray?): List<AlertItem> {
        if (itemsArray == null) return emptyList()
        val result = ArrayList<AlertItem>(minOf(itemsArray.length(), MAX_VISIBLE_ROWS))
        for (i in 0 until itemsArray.length()) {
            if (result.size >= MAX_VISIBLE_ROWS) break
            val obj = itemsArray.optJSONObject(i) ?: continue
            val name = optNonNullString(obj, "name")
            if (name.isEmpty()) continue
            result.add(
                AlertItem(
                    name = name,
                    quantityText = optNonNullString(obj, "quantityText"),
                    severity = optNonNullString(obj, "severity").ifEmpty { "warning" },
                ),
            )
        }
        return result
    }

    private fun optNonNullString(obj: JSONObject, key: String): String {
        if (obj.isNull(key)) return ""
        return obj.optString(key, "").trim()
    }
}
