package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONArray

/**
 * 2x2 / 4x2 Android home screen widget displaying First-Home Checklist
 * completion progress, up to 3 next pending items with one-tap check-off,
 * celebratory completion, and deep-link navigation to `/checklist`.
 */
class FirstHomeChecklistWidgetProvider : BaseHomeWidgetProvider() {

    private data class RowSlot(val rowId: Int, val checkId: Int, val titleId: Int)
    private data class PendingChecklistItem(val id: String, val title: String)

    companion object {
        const val STORAGE_KEY = "msh_widget_first_home_checklist"
        const val DEEP_LINK_URI = "mshwidget://checklist"
        const val ACTION_TOGGLE_PREFIX = "mshwidget://action/checklist/toggle?id="
        const val MAX_VISIBLE_ROWS = 3

        private val ROW_SLOTS = listOf(
            RowSlot(
                rowId = R.id.row_checklist_0,
                checkId = R.id.checklist_check_0,
                titleId = R.id.checklist_title_0,
            ),
            RowSlot(
                rowId = R.id.row_checklist_1,
                checkId = R.id.checklist_check_1,
                titleId = R.id.checklist_title_1,
            ),
            RowSlot(
                rowId = R.id.row_checklist_2,
                checkId = R.id.checklist_check_2,
                titleId = R.id.checklist_title_2,
            ),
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
            val views = RemoteViews(context.packageName, R.layout.widget_first_home_checklist)
            views.setOnClickPendingIntent(R.id.widget_checklist_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_completed, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_checklist_overflow, launchIntent)
            bindSnapshot(context, views, snapshot, launchIntent)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bindSnapshot(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot?,
        launchIntent: android.app.PendingIntent,
    ) {
        if (snapshot == null) {
            renderEmptyFallback(views, context.getString(R.string.widget_no_data))
            return
        }

        val payload = snapshot.payload
        val totalCount = payload.optInt("totalCount", 0).coerceAtLeast(0)
        if (totalCount == 0) {
            renderEmptyFallback(views, context.getString(R.string.widget_checklist_empty))
            return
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
            hideAllRowsAndOverflow(views)
            setBodyVisibility(views, content = View.GONE, completed = View.VISIBLE, empty = View.GONE)
            return
        }

        val pendingItems = extractPendingItems(payload.optJSONArray("pendingItems"))
        if (pendingItems.isEmpty()) {
            hideAllRowsAndOverflow(views)
            setBodyVisibility(views, content = View.GONE, completed = View.GONE, empty = View.VISIBLE)
            views.setTextViewText(
                R.id.widget_checklist_empty,
                context.getString(R.string.widget_checklist_empty),
            )
            return
        }

        setBodyVisibility(views, content = View.VISIBLE, completed = View.GONE, empty = View.GONE)
        for ((index, slot) in ROW_SLOTS.withIndex()) {
            if (index < pendingItems.size) {
                val item = pendingItems[index]
                views.setViewVisibility(slot.rowId, View.VISIBLE)
                views.setTextViewText(slot.titleId, item.title)
                views.setOnClickPendingIntent(slot.titleId, launchIntent)
                if (item.id.isNotEmpty()) {
                    views.setContentDescription(
                        slot.checkId,
                        context.getString(R.string.widget_checklist_check_item_cd, item.title),
                    )
                    val actionUri = "$ACTION_TOGGLE_PREFIX${Uri.encode(item.id)}"
                    views.setOnClickPendingIntent(
                        slot.checkId,
                        createBackgroundPendingIntent(context, actionUri),
                    )
                }
            } else {
                views.setViewVisibility(slot.rowId, View.GONE)
            }
        }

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
    }

    private fun renderEmptyFallback(views: RemoteViews, message: String) {
        views.setViewVisibility(R.id.widget_checklist_progress_label, View.GONE)
        views.setViewVisibility(R.id.widget_checklist_percent_badge, View.GONE)
        views.setViewVisibility(R.id.widget_checklist_progress_bar, View.GONE)
        hideAllRowsAndOverflow(views)
        setBodyVisibility(views, content = View.GONE, completed = View.GONE, empty = View.VISIBLE)
        views.setTextViewText(R.id.widget_checklist_empty, message)
    }

    private fun hideAllRowsAndOverflow(views: RemoteViews) {
        views.setViewVisibility(R.id.widget_checklist_overflow, View.GONE)
        for (slot in ROW_SLOTS) {
            views.setViewVisibility(slot.rowId, View.GONE)
        }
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

    private fun extractPendingItems(array: JSONArray?): List<PendingChecklistItem> {
        if (array == null) return emptyList()
        val items = ArrayList<PendingChecklistItem>(minOf(array.length(), MAX_VISIBLE_ROWS))
        for (i in 0 until array.length()) {
            if (items.size >= MAX_VISIBLE_ROWS) break
            val obj = array.optJSONObject(i) ?: continue
            if (obj.isNull("title")) continue
            val title = obj.optString("title", "").trim()
            val id = if (obj.isNull("id")) "" else obj.optString("id", "").trim()
            if (title.isNotEmpty()) {
                items.add(PendingChecklistItem(id = id, title = title))
            }
        }
        return items
    }
}
