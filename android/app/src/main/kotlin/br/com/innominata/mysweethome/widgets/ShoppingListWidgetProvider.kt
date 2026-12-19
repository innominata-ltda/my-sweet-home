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
 * Scrollable, height-responsive interactive Android home screen widget
 * displaying unchecked shopping list items with one-tap check-off.
 */
class ShoppingListWidgetProvider : BaseHomeWidgetProvider() {

    companion object {
        const val STORAGE_KEY = "msh_widget_shopping_list"
        const val LAUNCH_URI = "mshwidget://shopping"
        const val DEFAULT_LIST_ID = "default"
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val theme = WidgetTheme.load(context, widgetData)
        val payload = snapshot?.payload
        val listName = optNonNullString(payload, "listName")
            .ifEmpty { context.getString(R.string.widget_shopping_list_title) }
        val totalUnchecked = (payload?.optInt("totalUnchecked", 0) ?: 0).coerceAtLeast(0)
        val overflowCount = (payload?.optInt("overflowCount", 0) ?: 0).coerceAtLeast(0)
        val items = payload?.optJSONArray("items") ?: JSONArray()
        val hasContent = items.length() > 0

        val launchIntent = createLaunchPendingIntent(context, LAUNCH_URI)
        val backgroundTemplate = createBackgroundTemplatePendingIntent(context, requestCode = 102)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_shopping_list)
            theme.applyCardBackground(views, R.id.widget_shopping_root)
            views.setTextColor(R.id.widget_shopping_title, theme.textPrimary)
            theme.applyBadge(views, R.id.widget_shopping_badge)
            views.setTextColor(R.id.widget_shopping_add, theme.primary)
            views.setTextColor(R.id.widget_shopping_overflow, theme.primary)
            views.setTextColor(R.id.widget_shopping_empty_title, theme.textSecondary)
            views.setTextColor(R.id.widget_shopping_empty_hint, theme.primary)
            views.setOnClickPendingIntent(R.id.widget_shopping_header, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_shopping_add, createLaunchPendingIntent(context, "mshwidget://quick/shopping"))
            views.setOnClickPendingIntent(R.id.widget_shopping_empty, launchIntent)
            views.setOnClickPendingIntent(R.id.widget_shopping_overflow, launchIntent)
            views.setTextViewText(R.id.widget_shopping_title, listName)

            applyEmptyOrContentState(
                views = views,
                hasContent = hasContent,
                contentViewId = R.id.widget_shopping_content,
                emptyViewId = R.id.widget_shopping_empty,
            )

            views.setTextViewText(
                R.id.widget_shopping_badge,
                totalUnchecked.coerceAtLeast(items.length()).toString(),
            )

            if (hasContent) {
                bindRemoteListAdapter(
                    context = context,
                    appWidgetId = appWidgetId,
                    views = views,
                    listViewId = R.id.widget_shopping_list,
                    widgetKind = WidgetListRemoteViewsService.KIND_SHOPPING,
                    pendingIntentTemplate = backgroundTemplate,
                )
            }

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

            updateAppWidgetWithOptionalList(
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                views = views,
                notifyListViewId = if (hasContent) R.id.widget_shopping_list else null,
            )
        }
    }

    private fun optNonNullString(obj: JSONObject?, key: String): String {
        if (obj == null || obj.isNull(key)) return ""
        return obj.optString(key, "").trim()
    }
}
