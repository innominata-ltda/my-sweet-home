package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONArray
import org.json.JSONObject

/**
 * Interactive 4x2 Android home screen widget displaying up to five unchecked
 * items from the active shopping list and supporting one-tap check-off.
 */
class ShoppingListWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_shopping_list"
        const val LAUNCH_URI = "mshwidget://shopping"
        const val DEFAULT_LIST_ID = "default"
        const val MAX_VISIBLE_ITEMS = 5

        private val ROW_IDS = intArrayOf(
            R.id.widget_shopping_row_0,
            R.id.widget_shopping_row_1,
            R.id.widget_shopping_row_2,
            R.id.widget_shopping_row_3,
            R.id.widget_shopping_row_4,
        )
        private val CHECK_IDS = intArrayOf(
            R.id.widget_shopping_check_0,
            R.id.widget_shopping_check_1,
            R.id.widget_shopping_check_2,
            R.id.widget_shopping_check_3,
            R.id.widget_shopping_check_4,
        )
        private val NAME_IDS = intArrayOf(
            R.id.widget_shopping_item_name_0,
            R.id.widget_shopping_item_name_1,
            R.id.widget_shopping_item_name_2,
            R.id.widget_shopping_item_name_3,
            R.id.widget_shopping_item_name_4,
        )
        private val QTY_IDS = intArrayOf(
            R.id.widget_shopping_item_qty_0,
            R.id.widget_shopping_item_qty_1,
            R.id.widget_shopping_item_qty_2,
            R.id.widget_shopping_item_qty_3,
            R.id.widget_shopping_item_qty_4,
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val payload = snapshot?.payload
        val listId = optNonNullString(payload, "listId").ifEmpty { DEFAULT_LIST_ID }
        val listName = optNonNullString(payload, "listName")
            .ifEmpty { context.getString(R.string.widget_shopping_list_title) }
        val totalUnchecked = (payload?.optInt("totalUnchecked", 0) ?: 0).coerceAtLeast(0)
        val overflowCount = (payload?.optInt("overflowCount", 0) ?: 0).coerceAtLeast(0)
        val items = payload?.optJSONArray("items") ?: JSONArray()

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_shopping_list)
            val launchIntent = createLaunchPendingIntent(context, LAUNCH_URI)
            views.setOnClickPendingIntent(R.id.widget_shopping_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_shopping_empty, launchIntent)
            views.setTextViewText(R.id.widget_shopping_title, listName)

            val renderedCount = bindItemRows(context, views, items, listId)
            val hasContent = renderedCount > 0
            applyEmptyOrContentState(
                views = views,
                hasContent = hasContent,
                contentViewId = R.id.widget_shopping_content,
                emptyViewId = R.id.widget_shopping_empty,
            )

            views.setTextViewText(
                R.id.widget_shopping_badge,
                totalUnchecked.coerceAtLeast(renderedCount).toString(),
            )
            if (hasContent && overflowCount > 0) {
                views.setViewVisibility(R.id.widget_shopping_overflow, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_shopping_overflow,
                    context.getString(R.string.widget_shopping_list_more_items, overflowCount),
                )
            } else {
                views.setViewVisibility(R.id.widget_shopping_overflow, View.GONE)
            }

            if (!hasContent) {
                val isMissingSnapshot = snapshot == null
                views.setTextViewText(
                    R.id.widget_shopping_empty_title,
                    context.getString(
                        if (isMissingSnapshot) R.string.widget_no_data
                        else R.string.widget_shopping_list_empty,
                    ),
                )
                views.setTextViewText(
                    R.id.widget_shopping_empty_hint,
                    context.getString(
                        if (isMissingSnapshot) R.string.widget_tap_to_open
                        else R.string.widget_shopping_list_empty_hint,
                    ),
                )
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bindItemRows(
        context: Context,
        views: RemoteViews,
        items: JSONArray,
        listId: String,
    ): Int {
        var slot = 0
        for (i in 0 until items.length()) {
            if (slot >= MAX_VISIBLE_ITEMS) break
            val item = items.optJSONObject(i) ?: continue
            val itemId = optNonNullString(item, "id")
            val itemName = optNonNullString(item, "name")
            if (itemId.isEmpty() || itemName.isEmpty()) continue

            val quantity = optNonNullString(item, "quantity")
            views.setViewVisibility(ROW_IDS[slot], View.VISIBLE)
            views.setTextViewText(NAME_IDS[slot], itemName)
            if (quantity.isNotEmpty()) {
                views.setViewVisibility(QTY_IDS[slot], View.VISIBLE)
                views.setTextViewText(QTY_IDS[slot], quantity)
            } else {
                views.setViewVisibility(QTY_IDS[slot], View.GONE)
                views.setTextViewText(QTY_IDS[slot], "")
            }

            val actionUri = Uri.Builder()
                .scheme("mshwidget")
                .authority("action")
                .appendPath("shopping")
                .appendPath("check")
                .appendQueryParameter("id", itemId)
                .appendQueryParameter("listId", listId)
                .build()
                .toString()
            views.setOnClickPendingIntent(
                CHECK_IDS[slot],
                createBackgroundPendingIntent(context, actionUri),
            )
            slot++
        }

        for (unused in slot until MAX_VISIBLE_ITEMS) {
            views.setViewVisibility(ROW_IDS[unused], View.GONE)
        }
        return slot
    }

    private fun optNonNullString(obj: JSONObject?, key: String): String {
        if (obj == null || obj.isNull(key)) return ""
        return obj.optString(key, "").trim()
    }
}
