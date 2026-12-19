package br.com.innominata.mysweethome.widgets

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import br.com.innominata.mysweethome.R
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shared [RemoteViewsService] backing scrollable `ListView` home screen widgets
 * (First-Home Checklist, Shopping List, Today's Tasks, Due Bills, Stock Alert).
 */
class WidgetListRemoteViewsService : RemoteViewsService() {

    companion object {
        const val EXTRA_WIDGET_KIND = "msh_widget_kind"
        const val KIND_CHECKLIST = "checklist"
        const val KIND_SHOPPING = "shopping"
        const val KIND_TASKS = "tasks"
        const val KIND_BILLS = "bills"
        const val KIND_STOCK = "stock"
    }

    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val kind = intent.getStringExtra(EXTRA_WIDGET_KIND) ?: KIND_CHECKLIST
        return WidgetListRemoteViewsFactory(applicationContext, kind)
    }
}

private class WidgetListRemoteViewsFactory(
    private val context: Context,
    private val kind: String,
) : RemoteViewsService.RemoteViewsFactory {

    private val rows = ArrayList<JSONObject>()
    private var hideValues: Boolean = false
    private var listId: String = ShoppingListWidgetProvider.DEFAULT_LIST_ID
    private var theme: WidgetThemeColors? = null

    override fun onCreate() {}

    override fun onDataSetChanged() {
        rows.clear()
        val prefs = HomeWidgetPlugin.getData(context)
        theme = WidgetTheme.load(context, prefs)
        val storageKey = when (kind) {
            WidgetListRemoteViewsService.KIND_CHECKLIST -> FirstHomeChecklistWidgetProvider.STORAGE_KEY
            WidgetListRemoteViewsService.KIND_SHOPPING -> ShoppingListWidgetProvider.STORAGE_KEY
            WidgetListRemoteViewsService.KIND_TASKS -> "msh_widget_today_tasks"
            WidgetListRemoteViewsService.KIND_BILLS -> DueBillsWidgetProvider.STORAGE_KEY
            WidgetListRemoteViewsService.KIND_STOCK -> StockAlertWidgetProvider.STORAGE_KEY
            else -> return
        }
        val snapshot = BaseHomeWidgetProvider.parseSnapshotJson(prefs.getString(storageKey, null)) ?: return
        hideValues = snapshot.hideValues
        val payload = snapshot.payload
        listId = optStr(payload, "listId").ifEmpty { ShoppingListWidgetProvider.DEFAULT_LIST_ID }
        val arrayKey = if (kind == WidgetListRemoteViewsService.KIND_CHECKLIST) "pendingItems" else "items"
        val items: JSONArray = payload.optJSONArray(arrayKey) ?: return
        for (i in 0 until items.length()) {
            items.optJSONObject(i)?.let(rows::add)
        }
    }

    override fun onDestroy() {
        rows.clear()
    }

    override fun getCount(): Int = rows.size

    override fun getViewAt(position: Int): RemoteViews? {
        if (position < 0 || position >= rows.size) return null
        val item = rows[position]
        return when (kind) {
            WidgetListRemoteViewsService.KIND_CHECKLIST -> buildChecklistRow(item)
            WidgetListRemoteViewsService.KIND_SHOPPING -> buildShoppingRow(item)
            WidgetListRemoteViewsService.KIND_TASKS -> buildTaskRow(item)
            WidgetListRemoteViewsService.KIND_BILLS -> buildBillRow(item)
            WidgetListRemoteViewsService.KIND_STOCK -> buildStockRow(item)
            else -> null
        }
    }

    private fun activeTheme(): WidgetThemeColors = theme ?: WidgetTheme.fromResources(context)

    private fun buildChecklistRow(item: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_item_checklist)
        val colors = activeTheme()
        val title = optStr(item, "title")
        val id = optStr(item, "id")
        views.setTextViewText(R.id.widget_list_checklist_title, title)
        views.setTextColor(R.id.widget_list_checklist_check, colors.primary)
        views.setTextColor(R.id.widget_list_checklist_title, colors.textPrimary)
        if (id.isNotEmpty()) {
            views.setContentDescription(R.id.widget_list_checklist_check, context.getString(R.string.widget_checklist_check_item_cd, title))
            val uri = Uri.parse("${FirstHomeChecklistWidgetProvider.ACTION_TOGGLE_PREFIX}${Uri.encode(id)}")
            views.setOnClickFillInIntent(R.id.widget_list_checklist_check, Intent().setData(uri))
        }
        return views
    }

    private fun buildShoppingRow(item: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_item_shopping)
        val colors = activeTheme()
        val id = optStr(item, "id")
        val quantity = optStr(item, "quantity")
        views.setTextViewText(R.id.widget_list_shopping_name, optStr(item, "name"))
        views.setTextColor(R.id.widget_list_shopping_check, colors.primary)
        views.setTextColor(R.id.widget_list_shopping_name, colors.textPrimary)
        views.setTextColor(R.id.widget_list_shopping_qty, colors.textSecondary)
        views.setViewVisibility(R.id.widget_list_shopping_qty, if (quantity.isNotEmpty()) View.VISIBLE else View.GONE)
        views.setTextViewText(R.id.widget_list_shopping_qty, quantity)
        if (id.isNotEmpty()) {
            val uri = Uri.Builder().scheme("mshwidget").authority("action").appendPath("shopping")
                .appendPath("check").appendQueryParameter("id", id).appendQueryParameter("listId", listId).build()
            views.setOnClickFillInIntent(R.id.widget_list_shopping_check, Intent().setData(uri))
        }
        return views
    }

    private fun buildTaskRow(item: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_item_task)
        val colors = activeTheme()
        val id = optStr(item, "id")
        val title = optStr(item, "title")
        val overdue = item.optBoolean("overdue", false)
        views.setTextViewText(R.id.widget_list_task_title, title)
        views.setTextColor(R.id.widget_list_task_check, colors.primary)
        views.setTextColor(R.id.widget_list_task_title, if (overdue) context.getColor(R.color.widget_negative) else colors.textPrimary)
        views.setViewVisibility(R.id.widget_list_task_overdue, if (overdue) View.VISIBLE else View.GONE)
        if (id.isNotEmpty()) {
            views.setContentDescription(R.id.widget_list_task_check, context.getString(R.string.widget_today_tasks_complete_cd, title))
            views.setOnClickFillInIntent(R.id.widget_list_task_check, Intent().setData(Uri.parse("mshwidget://action/tasks/complete?id=${Uri.encode(id)}")))
        }
        return views
    }

    private fun buildBillRow(item: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_item_bill)
        val colors = activeTheme()
        val urgency = optStr(item, "urgency")
        val rawAmount = optStr(item, "amountText")
        views.setTextViewText(R.id.widget_list_bill_title, optStr(item, "title"))
        views.setTextViewText(R.id.widget_list_bill_due, optStr(item, "dueDay"))
        views.setTextViewText(R.id.widget_list_bill_amount, if (hideValues) BaseHomeWidgetProvider.MASKED_VALUE else rawAmount)
        views.setTextColor(R.id.widget_list_bill_title, colors.textPrimary)
        views.setTextColor(R.id.widget_list_bill_due, colors.textSecondary)
        views.setTextColor(R.id.widget_list_bill_amount, colors.textPrimary)
        val (urgencyRes, urgencyColor) = when (urgency) {
            "overdue" -> R.string.widget_due_bills_urgency_overdue to context.getColor(R.color.widget_negative)
            "today" -> R.string.widget_due_bills_urgency_today to context.getColor(R.color.widget_warning)
            else -> R.string.widget_due_bills_urgency_upcoming to colors.primary
        }
        views.setTextViewText(R.id.widget_list_bill_urgency, context.getString(urgencyRes))
        views.setTextColor(R.id.widget_list_bill_urgency, urgencyColor)
        views.setOnClickFillInIntent(R.id.widget_list_bill_row, Intent().setData(Uri.parse(DueBillsWidgetProvider.DEEP_LINK_URI)))
        return views
    }

    private fun buildStockRow(item: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_item_stock)
        val colors = activeTheme()
        val isCritical = optStr(item, "severity") == "critical"
        views.setTextViewText(R.id.widget_list_stock_name, optStr(item, "productName"))
        views.setTextViewText(R.id.widget_list_stock_qty, optStr(item, "quantityText"))
        views.setTextColor(R.id.widget_list_stock_name, colors.textPrimary)
        views.setTextColor(R.id.widget_list_stock_qty, colors.textSecondary)
        views.setTextViewText(R.id.widget_list_stock_severity, context.getString(if (isCritical) R.string.widget_stock_alert_severity_critical else R.string.widget_stock_alert_severity_warning))
        views.setTextColor(R.id.widget_list_stock_severity, context.getColor(if (isCritical) R.color.widget_negative else R.color.widget_warning))
        views.setOnClickFillInIntent(R.id.widget_list_stock_row, Intent().setData(Uri.parse(StockAlertWidgetProvider.DEEP_LINK_URI)))
        return views
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = position.toLong()
    override fun hasStableIds(): Boolean = false

    private fun optStr(obj: JSONObject?, key: String): String =
        if (obj == null || obj.isNull(key)) "" else obj.optString(key, "").trim()
}
