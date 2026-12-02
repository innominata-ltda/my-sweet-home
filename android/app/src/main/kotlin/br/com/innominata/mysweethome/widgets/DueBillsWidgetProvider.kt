package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * 4x2 Android home screen widget displaying up to 4 unpaid due bills,
 * urgency indicators, optional overflow count, and empty/no-data states.
 */
class DueBillsWidgetProvider : BaseHomeWidgetProvider() {

    private data class RowSlot(
        val rowId: Int,
        val urgencyId: Int,
        val titleId: Int,
        val dueId: Int,
        val amountId: Int,
    )

    companion object {
        const val STORAGE_KEY = "msh_widget_due_bills"
        const val DEEP_LINK_URI = "mshwidget://bills"
        const val MAX_VISIBLE_ROWS = 4

        private val ROW_SLOTS = listOf(
            RowSlot(
                rowId = R.id.row_bill_0,
                urgencyId = R.id.bill_urgency_0,
                titleId = R.id.bill_title_0,
                dueId = R.id.bill_due_0,
                amountId = R.id.bill_amount_0,
            ),
            RowSlot(
                rowId = R.id.row_bill_1,
                urgencyId = R.id.bill_urgency_1,
                titleId = R.id.bill_title_1,
                dueId = R.id.bill_due_1,
                amountId = R.id.bill_amount_1,
            ),
            RowSlot(
                rowId = R.id.row_bill_2,
                urgencyId = R.id.bill_urgency_2,
                titleId = R.id.bill_title_2,
                dueId = R.id.bill_due_2,
                amountId = R.id.bill_amount_2,
            ),
            RowSlot(
                rowId = R.id.row_bill_3,
                urgencyId = R.id.bill_urgency_3,
                titleId = R.id.bill_title_3,
                dueId = R.id.bill_due_3,
                amountId = R.id.bill_amount_3,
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
            val views = RemoteViews(context.packageName, R.layout.widget_due_bills)
            views.setOnClickPendingIntent(R.id.widget_due_bills_root, launchIntent)
            bindSnapshot(context, views, snapshot)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bindSnapshot(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot?,
    ) {
        if (snapshot == null) {
            renderEmptyState(
                context = context,
                views = views,
                messageResId = R.string.widget_no_data,
            )
            return
        }

        val items = snapshot.payload.optJSONArray("items")
        if (items == null || items.length() == 0) {
            renderEmptyState(
                context = context,
                views = views,
                messageResId = R.string.widget_due_bills_empty,
            )
            return
        }

        applyEmptyOrContentState(
            views = views,
            hasContent = true,
            contentViewId = R.id.widget_due_bills_content,
            emptyViewId = R.id.widget_due_bills_empty_container,
        )

        val totalCount = snapshot.payload.optInt("totalCount", items.length())
        if (totalCount > 0) {
            views.setTextViewText(R.id.widget_due_bills_total_badge, totalCount.toString())
            views.setViewVisibility(R.id.widget_due_bills_total_badge, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_due_bills_total_badge, View.GONE)
        }

        val hideValues = snapshot.hideValues
        for (index in 0 until MAX_VISIBLE_ROWS) {
            val slot = ROW_SLOTS[index]
            val item = if (index < items.length()) items.optJSONObject(index) else null
            if (item == null) {
                views.setViewVisibility(slot.rowId, View.GONE)
                continue
            }

            views.setViewVisibility(slot.rowId, View.VISIBLE)
            views.setTextViewText(slot.titleId, item.optString("title", ""))

            val dueDay = item.optString("dueDay", "")
            if (dueDay.isNotBlank()) {
                views.setTextViewText(slot.dueId, dueDay)
                views.setViewVisibility(slot.dueId, View.VISIBLE)
            } else {
                views.setViewVisibility(slot.dueId, View.GONE)
            }

            val urgency = item.optString("urgency", "upcoming")
            val (urgencyLabelRes, urgencyColorRes) = when (urgency) {
                "overdue" -> R.string.widget_due_bills_urgency_overdue to R.color.widget_negative
                "today" -> R.string.widget_due_bills_urgency_today to R.color.widget_warning
                else -> R.string.widget_due_bills_urgency_upcoming to R.color.widget_primary
            }
            views.setTextViewText(slot.urgencyId, context.getString(urgencyLabelRes))
            views.setTextColor(slot.urgencyId, context.getColor(urgencyColorRes))

            val rawAmount = item.optString("amountText", "")
            if (rawAmount.isNotBlank()) {
                views.setTextViewText(
                    slot.amountId,
                    formatValueOrMask(rawAmount, hideValues),
                )
                views.setViewVisibility(slot.amountId, View.VISIBLE)
            } else {
                views.setViewVisibility(slot.amountId, View.GONE)
            }
        }

        val overflowCount = snapshot.payload.optInt("overflowCount", 0)
        if (overflowCount > 0) {
            views.setTextViewText(
                R.id.widget_due_bills_overflow,
                context.getString(R.string.widget_due_bills_overflow, overflowCount),
            )
            views.setViewVisibility(R.id.widget_due_bills_overflow, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_due_bills_overflow, View.GONE)
        }
    }

    private fun renderEmptyState(
        context: Context,
        views: RemoteViews,
        messageResId: Int,
    ) {
        views.setViewVisibility(R.id.widget_due_bills_total_badge, View.GONE)
        views.setViewVisibility(R.id.widget_due_bills_overflow, View.GONE)
        for (slot in ROW_SLOTS) {
            views.setViewVisibility(slot.rowId, View.GONE)
        }
        applyEmptyOrContentState(
            views = views,
            hasContent = false,
            contentViewId = R.id.widget_due_bills_content,
            emptyViewId = R.id.widget_due_bills_empty_container,
        )
        views.setTextViewText(
            R.id.widget_due_bills_empty_text,
            context.getString(messageResId),
        )
    }
}
