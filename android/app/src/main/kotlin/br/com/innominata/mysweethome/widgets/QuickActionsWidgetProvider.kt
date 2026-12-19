package br.com.innominata.mysweethome.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R

/**
 * Android AppWidgetProvider for the Quick Actions home screen widget.
 *
 * Binds one-tap deep-link launch intents for New Expense, Scan Receipt (OCR),
 * Shopping List, and Today's Tasks, and adapts between a 4x1 strip and a 2x2
 * grid depending on the launcher-allocated widget dimensions.
 */
class QuickActionsWidgetProvider : BaseHomeWidgetProvider() {

    private data class ActionShortcut(
        val rowButtonId: Int,
        val gridButtonId: Int,
        val deepLinkUri: String,
    )

    companion object {
        private const val GRID_MAX_WIDTH_DP = 220
        private const val GRID_MIN_HEIGHT_DP = 90

        private val SHORTCUTS = listOf(
            ActionShortcut(
                rowButtonId = R.id.btn_quick_expense,
                gridButtonId = R.id.btn_quick_expense_grid,
                deepLinkUri = "mshwidget://quick/expense",
            ),
            ActionShortcut(
                rowButtonId = R.id.btn_quick_ocr,
                gridButtonId = R.id.btn_quick_ocr_grid,
                deepLinkUri = "mshwidget://quick/ocr",
            ),
            ActionShortcut(
                rowButtonId = R.id.btn_quick_shopping,
                gridButtonId = R.id.btn_quick_shopping_grid,
                deepLinkUri = "mshwidget://quick/shopping",
            ),
            ActionShortcut(
                rowButtonId = R.id.btn_quick_tasks,
                gridButtonId = R.id.btn_quick_tasks_grid,
                deepLinkUri = "mshwidget://quick/tasks",
            ),
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val theme = WidgetTheme.load(context, widgetData)
        for (appWidgetId in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            appWidgetManager.updateAppWidget(appWidgetId, buildRemoteViews(context, options, theme))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val theme = WidgetTheme.load(context, es.antonborri.home_widget.HomeWidgetPlugin.getData(context))
        appWidgetManager.updateAppWidget(appWidgetId, buildRemoteViews(context, newOptions, theme))
    }

    private fun buildRemoteViews(
        context: Context,
        options: Bundle?,
        theme: WidgetThemeColors = WidgetTheme.fromResources(context),
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_actions)
        theme.applyCardBackground(views, R.id.widget_quick_actions_root)
        val iconIds = intArrayOf(
            R.id.icon_quick_expense, R.id.icon_quick_ocr, R.id.icon_quick_shopping, R.id.icon_quick_tasks,
            R.id.icon_quick_expense_grid, R.id.icon_quick_ocr_grid, R.id.icon_quick_shopping_grid, R.id.icon_quick_tasks_grid,
        )
        val labelIds = intArrayOf(
            R.id.label_quick_expense, R.id.label_quick_ocr, R.id.label_quick_shopping, R.id.label_quick_tasks,
            R.id.label_quick_expense_grid, R.id.label_quick_ocr_grid, R.id.label_quick_shopping_grid, R.id.label_quick_tasks_grid,
        )
        for (iconId in iconIds) {
            theme.applyIconTint(views, iconId)
        }
        for (labelId in labelIds) {
            views.setTextColor(labelId, theme.textPrimary)
        }
        val useGrid = shouldUseGridLayout(options)

        views.setViewVisibility(
            R.id.quick_actions_row_container,
            if (useGrid) View.GONE else View.VISIBLE,
        )
        views.setViewVisibility(
            R.id.quick_actions_grid_container,
            if (useGrid) View.VISIBLE else View.GONE,
        )

        for (shortcut in SHORTCUTS) {
            val pendingIntent = createLaunchPendingIntent(context, shortcut.deepLinkUri)
            views.setOnClickPendingIntent(shortcut.rowButtonId, pendingIntent)
            views.setOnClickPendingIntent(shortcut.gridButtonId, pendingIntent)
        }

        return views
    }

    private fun shouldUseGridLayout(options: Bundle?): Boolean {
        if (options == null) {
            return false
        }
        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        return minWidth in 1 until GRID_MAX_WIDTH_DP && minHeight >= GRID_MIN_HEIGHT_DP
    }
}
