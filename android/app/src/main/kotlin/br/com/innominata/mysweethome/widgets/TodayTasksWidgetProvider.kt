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
 * Interactive 4x2 home screen widget showing today's pending tasks with
 * one-tap completion checkboxes and deep-link navigation to `/tarefas`.
 */
class TodayTasksWidgetProvider : BaseHomeWidgetProvider() {

    private data class RowViews(
        val rowId: Int,
        val checkboxId: Int,
        val titleId: Int,
        val overdueId: Int,
    )

    private data class TodayTaskItem(
        val id: String,
        val title: String,
        val overdue: Boolean,
    )

    companion object {
        private const val STORAGE_KEY = "msh_widget_today_tasks"
        private const val DEEP_LINK_TASKS = "mshwidget://tasks"
        private const val ACTION_COMPLETE_PREFIX = "mshwidget://action/tasks/complete?id="
        private const val MAX_VISIBLE_ROWS = 4

        private val ROW_SLOTS = listOf(
            RowViews(
                rowId = R.id.widget_today_tasks_row_1,
                checkboxId = R.id.widget_today_tasks_checkbox_1,
                titleId = R.id.widget_today_tasks_title_1,
                overdueId = R.id.widget_today_tasks_overdue_1,
            ),
            RowViews(
                rowId = R.id.widget_today_tasks_row_2,
                checkboxId = R.id.widget_today_tasks_checkbox_2,
                titleId = R.id.widget_today_tasks_title_2,
                overdueId = R.id.widget_today_tasks_overdue_2,
            ),
            RowViews(
                rowId = R.id.widget_today_tasks_row_3,
                checkboxId = R.id.widget_today_tasks_checkbox_3,
                titleId = R.id.widget_today_tasks_title_3,
                overdueId = R.id.widget_today_tasks_overdue_3,
            ),
            RowViews(
                rowId = R.id.widget_today_tasks_row_4,
                checkboxId = R.id.widget_today_tasks_checkbox_4,
                titleId = R.id.widget_today_tasks_title_4,
                overdueId = R.id.widget_today_tasks_overdue_4,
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
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_today_tasks)
            bindWidget(context, views, snapshot)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bindWidget(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot?,
    ) {
        val launchIntent = createLaunchPendingIntent(context, DEEP_LINK_TASKS)
        views.setOnClickPendingIntent(R.id.widget_today_tasks_header, launchIntent)
        views.setOnClickPendingIntent(R.id.widget_today_tasks_empty, launchIntent)

        val payload = snapshot?.payload
        val items = extractVisibleItems(payload?.optJSONArray("items"))
        val hasContent = items.isNotEmpty()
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
            for (slot in ROW_SLOTS) {
                views.setViewVisibility(slot.rowId, View.GONE)
            }
            return
        }

        val remainingCount = payload?.optInt("remainingCount", items.size) ?: items.size
        if (remainingCount > 0) {
            views.setViewVisibility(R.id.widget_today_tasks_count_badge, View.VISIBLE)
            views.setTextViewText(R.id.widget_today_tasks_count_badge, remainingCount.toString())
        } else {
            views.setViewVisibility(R.id.widget_today_tasks_count_badge, View.GONE)
        }

        for ((index, slot) in ROW_SLOTS.withIndex()) {
            if (index >= items.size) {
                views.setViewVisibility(slot.rowId, View.GONE)
                continue
            }
            val item = items[index]
            views.setViewVisibility(slot.rowId, View.VISIBLE)
            views.setTextViewText(slot.titleId, item.title)
            val titleColorRes = if (item.overdue) {
                R.color.widget_negative
            } else {
                R.color.widget_text_primary
            }
            views.setTextColor(slot.titleId, context.getColor(titleColorRes))
            views.setViewVisibility(slot.overdueId, if (item.overdue) View.VISIBLE else View.GONE)
            views.setContentDescription(
                slot.checkboxId,
                context.getString(R.string.widget_today_tasks_complete_cd, item.title),
            )
            val actionUri = "$ACTION_COMPLETE_PREFIX${Uri.encode(item.id)}"
            views.setOnClickPendingIntent(
                slot.checkboxId,
                createBackgroundPendingIntent(context, actionUri),
            )
        }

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

    private fun extractVisibleItems(itemsArray: JSONArray?): List<TodayTaskItem> {
        if (itemsArray == null) return emptyList()
        val items = ArrayList<TodayTaskItem>(minOf(itemsArray.length(), MAX_VISIBLE_ROWS))
        for (i in 0 until itemsArray.length()) {
            if (items.size >= MAX_VISIBLE_ROWS) break
            val obj = itemsArray.optJSONObject(i) ?: continue
            if (obj.isNull("id") || obj.isNull("title")) continue
            val id = obj.optString("id", "").trim()
            val title = obj.optString("title", "").trim()
            if (id.isEmpty() || title.isEmpty()) continue
            val overdue = obj.optBoolean("overdue", false)
            items.add(TodayTaskItem(id = id, title = title, overdue = overdue))
        }
        return items
    }
}
