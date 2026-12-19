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
 * 4x2 Android home screen widget surfacing up to 4 favorite (and backfilled
 * non-favorite) recipes with prep-time badges and per-row deep links.
 */
class FavoriteRecipesWidgetProvider : BaseHomeWidgetProvider() {

    private data class RowSlot(val rowId: Int, val favId: Int, val titleId: Int, val timeId: Int)

    private data class RecipeItem(
        val id: String,
        val title: String,
        val prepTimeLabel: String,
        val isFavorite: Boolean,
    )

    companion object {
        const val STORAGE_KEY = "msh_widget_favorite_recipes"
        const val DEEP_LINK_RECIPES = "mshwidget://recipes"
        const val MAX_VISIBLE_ROWS = 4

        private val ROW_SLOTS = listOf(
            RowSlot(R.id.row_recipe_0, R.id.recipe_fav_0, R.id.recipe_title_0, R.id.recipe_time_0),
            RowSlot(R.id.row_recipe_1, R.id.recipe_fav_1, R.id.recipe_title_1, R.id.recipe_time_1),
            RowSlot(R.id.row_recipe_2, R.id.recipe_fav_2, R.id.recipe_title_2, R.id.recipe_time_2),
            RowSlot(R.id.row_recipe_3, R.id.recipe_fav_3, R.id.recipe_title_3, R.id.recipe_time_3),
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val snapshot = parseSnapshot(widgetData, STORAGE_KEY)
        val theme = WidgetTheme.load(context, widgetData)
        val listLaunchIntent = createLaunchPendingIntent(context, DEEP_LINK_RECIPES)

        for (appWidgetId in appWidgetIds) {
            val size = readWidgetSize(appWidgetManager, appWidgetId)
            val views = RemoteViews(context.packageName, R.layout.widget_favorite_recipes)
            theme.applyCardBackground(views, R.id.widget_favorite_recipes_root)
            views.setTextColor(R.id.widget_favorite_recipes_title, theme.textPrimary)
            theme.applyBadge(views, R.id.widget_favorite_recipes_badge)
            views.setTextColor(R.id.widget_favorite_recipes_overflow, theme.primary)
            views.setTextColor(R.id.widget_favorite_recipes_empty_text, theme.textSecondary)
            views.setTextColor(R.id.widget_favorite_recipes_empty_hint, theme.primary)
            for (slot in ROW_SLOTS) {
                views.setTextColor(slot.titleId, theme.textPrimary)
                views.setTextColor(slot.timeId, theme.primary)
            }
            views.setOnClickPendingIntent(R.id.widget_favorite_recipes_root, listLaunchIntent)
            views.setOnClickPendingIntent(R.id.widget_favorite_recipes_header, listLaunchIntent)
            views.setOnClickPendingIntent(R.id.widget_favorite_recipes_overflow, listLaunchIntent)
            views.setOnClickPendingIntent(R.id.widget_favorite_recipes_empty, listLaunchIntent)
            bindWidget(context, views, snapshot, size)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun maxRowsForSize(size: WidgetSize): Int = when {
        size.heightDp in 1 until 130 -> 2
        size.heightDp in 130 until 165 -> 3
        else -> MAX_VISIBLE_ROWS
    }

    private fun bindWidget(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot?,
        size: WidgetSize = WidgetSize(0, 0),
    ) {
        val payload = snapshot?.payload
        val items = extractVisibleItems(payload?.optJSONArray("items"))
        val hasContent = items.isNotEmpty()
        applyEmptyOrContentState(
            views = views,
            hasContent = hasContent,
            contentViewId = R.id.widget_favorite_recipes_content,
            emptyViewId = R.id.widget_favorite_recipes_empty,
        )

        if (!hasContent) {
            views.setViewVisibility(R.id.widget_favorite_recipes_badge, View.GONE)
            views.setViewVisibility(R.id.widget_favorite_recipes_overflow, View.GONE)
            for (slot in ROW_SLOTS) {
                views.setViewVisibility(slot.rowId, View.GONE)
            }
            val emptyRes = if (snapshot == null) R.string.widget_no_data else R.string.widget_favorite_recipes_empty
            views.setTextViewText(R.id.widget_favorite_recipes_empty_text, context.getString(emptyRes))
            views.setTextViewText(R.id.widget_favorite_recipes_empty_hint, context.getString(R.string.widget_tap_to_open))
            return
        }

        val totalCount = (payload?.optInt("totalCount", items.size) ?: items.size).coerceAtLeast(items.size)
        views.setViewVisibility(R.id.widget_favorite_recipes_badge, View.VISIBLE)
        views.setTextViewText(R.id.widget_favorite_recipes_badge, totalCount.toString())

        val maxRows = maxRowsForSize(size)
        val visibleCount = minOf(items.size, maxRows)
        for ((index, slot) in ROW_SLOTS.withIndex()) {
            if (index >= visibleCount) {
                views.setViewVisibility(slot.rowId, View.GONE)
                continue
            }
            val item = items[index]
            views.setViewVisibility(slot.rowId, View.VISIBLE)
            views.setTextViewText(slot.titleId, item.title)
            views.setTextViewText(slot.favId, if (item.isFavorite) "★" else "☆")
            val favColorRes = if (item.isFavorite) R.color.widget_warning else R.color.widget_text_secondary
            views.setTextColor(slot.favId, context.getColor(favColorRes))
            views.setContentDescription(
                slot.favId,
                if (item.isFavorite) context.getString(R.string.widget_favorite_recipes_star_cd) else null,
            )

            if (item.prepTimeLabel.isNotEmpty()) {
                views.setViewVisibility(slot.timeId, View.VISIBLE)
                views.setTextViewText(slot.timeId, item.prepTimeLabel)
            } else {
                views.setViewVisibility(slot.timeId, View.GONE)
                views.setTextViewText(slot.timeId, "")
            }

            val detailUri = "$DEEP_LINK_RECIPES/${Uri.encode(item.id)}"
            views.setOnClickPendingIntent(slot.rowId, createLaunchPendingIntent(context, detailUri))
        }

        val overflowCount = (totalCount - visibleCount).coerceAtLeast(0)
        if (overflowCount > 0) {
            views.setViewVisibility(R.id.widget_favorite_recipes_overflow, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_favorite_recipes_overflow,
                context.getString(R.string.widget_favorite_recipes_overflow, overflowCount),
            )
        } else {
            views.setViewVisibility(R.id.widget_favorite_recipes_overflow, View.GONE)
        }
    }

    private fun extractVisibleItems(itemsArray: JSONArray?): List<RecipeItem> {
        if (itemsArray == null) return emptyList()
        val items = ArrayList<RecipeItem>(minOf(itemsArray.length(), MAX_VISIBLE_ROWS))
        for (i in 0 until itemsArray.length()) {
            if (items.size >= MAX_VISIBLE_ROWS) break
            val obj = itemsArray.optJSONObject(i) ?: continue
            val id = optNonNullString(obj, "id")
            val title = optNonNullString(obj, "title")
            if (id.isEmpty() || title.isEmpty()) continue
            items.add(
                RecipeItem(
                    id = id,
                    title = title,
                    prepTimeLabel = optNonNullString(obj, "prepTimeLabel"),
                    isFavorite = obj.optBoolean("isFavorite", false),
                ),
            )
        }
        return items
    }

    private fun optNonNullString(obj: JSONObject?, key: String): String {
        if (obj == null || obj.isNull(key)) return ""
        return obj.optString(key, "").trim()
    }
}
