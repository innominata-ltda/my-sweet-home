package br.com.innominata.mysweethome.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.MainActivity
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject

/**
 * Parsed version 1 snapshot envelope written by Flutter's `HomeWidgetSnapshot`.
 */
data class WidgetSnapshot(
    val schemaVersion: Int,
    val updatedAtUtc: String,
    val hideValues: Boolean,
    val payload: JSONObject,
)

/**
 * Launcher-allocated widget dimensions in dp.
 */
data class WidgetSize(val widthDp: Int, val heightDp: Int) {
    val isCompactWidth: Boolean get() = widthDp in 1 until 190
    val isCompactHeight: Boolean get() = heightDp in 1 until 130
    val isExpandedHeight: Boolean get() = heightDp >= 180
}

/**
 * Shared base class for all My Sweet Home Android home screen widgets.
 *
 * Centralizes versioned snapshot JSON deserialization, privacy masking helpers,
 * empty-state visibility toggles, resize re-rendering, and `home_widget`
 * [PendingIntent] creation.
 */
abstract class BaseHomeWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val SUPPORTED_SCHEMA_VERSION = 1
        const val MASKED_VALUE = "••••"
        private const val ACTION_LAUNCH = "es.antonborri.home_widget.action.LAUNCH"
        private const val ACTION_BACKGROUND = "es.antonborri.home_widget.action.BACKGROUND"

        /**
         * Parses a JSON snapshot envelope string matching schema version 1.
         *
         * Returns `null` when [rawJson] is null, blank, malformed JSON, missing
         * required fields (`schemaVersion`, `hideValues`, `payload`), or using an
         * unsupported schema version.
         */
        fun parseSnapshotJson(rawJson: String?): WidgetSnapshot? {
            if (rawJson.isNullOrBlank()) {
                return null
            }
            return try {
                val root = JSONObject(rawJson)
                val rawVersion = root.opt("schemaVersion")
                val schemaVersion = when (rawVersion) {
                    is Int -> rawVersion
                    is Long -> if (rawVersion == SUPPORTED_SCHEMA_VERSION.toLong()) SUPPORTED_SCHEMA_VERSION else return null
                    else -> return null
                }
                if (schemaVersion != SUPPORTED_SCHEMA_VERSION) {
                    return null
                }
                val hideValues = root.opt("hideValues") as? Boolean ?: return null
                val payload = root.optJSONObject("payload") ?: return null
                val updatedAtUtc = root.opt("updatedAtUtc") as? String ?: ""
                WidgetSnapshot(
                    schemaVersion = schemaVersion,
                    updatedAtUtc = updatedAtUtc,
                    hideValues = hideValues,
                    payload = payload,
                )
            } catch (_: JSONException) {
                null
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(
            context,
            appWidgetManager,
            intArrayOf(appWidgetId),
            HomeWidgetPlugin.getData(context),
        )
    }

    protected fun readWidgetSize(
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ): WidgetSize {
        val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
        val widthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
        val heightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0
        return WidgetSize(widthDp = widthDp, heightDp = heightDp)
    }

    /**
     * Reads and parses the snapshot stored under [storageKey] from [widgetData].
     * Returns `null` if the entry is missing, non-string, or invalid JSON.
     */
    protected fun parseSnapshot(
        widgetData: SharedPreferences,
        storageKey: String,
    ): WidgetSnapshot? {
        val raw = try {
            widgetData.getString(storageKey, null)
        } catch (_: ClassCastException) {
            null
        }
        return parseSnapshotJson(raw)
    }

    /**
     * Creates a [PendingIntent] that launches [MainActivity] with [uriString]
     * using `home_widget`'s launch action.
     */
    fun createLaunchPendingIntent(
        context: Context,
        uriString: String,
    ): PendingIntent {
        return HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse(uriString),
        )
    }

    /**
     * Creates a [PendingIntent] that triggers a background Dart callback via
     * `HomeWidgetBackgroundReceiver` with [uriString].
     */
    fun createBackgroundPendingIntent(
        context: Context,
        uriString: String,
    ): PendingIntent {
        return HomeWidgetBackgroundIntent.getBroadcast(
            context,
            Uri.parse(uriString),
        )
    }

    /**
     * Creates a mutable [PendingIntent] template for `ListView` widget items
     * that dispatches `fillInIntent` URIs to `HomeWidgetBackgroundReceiver`.
     */
    protected fun createBackgroundTemplatePendingIntent(
        context: Context,
        requestCode: Int = 0,
    ): PendingIntent {
        val intent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
            action = ACTION_BACKGROUND
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    /**
     * Creates a mutable [PendingIntent] template for `ListView` widget items
     * that launches [MainActivity] with `fillInIntent` deep-link URIs.
     */
    protected fun createLaunchTemplatePendingIntent(
        context: Context,
        requestCode: Int = 0,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_LAUNCH
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    /**
     * Binds [WidgetListRemoteViewsService] to [listViewId] on [views].
     *
     * Callers must invoke [updateAppWidgetWithOptionalList] (or
     * `appWidgetManager.notifyAppWidgetViewDataChanged` strictly after
     * `appWidgetManager.updateAppWidget`) so the launcher has the updated
     * [RemoteViews] before refreshing list items.
     */
    protected fun bindRemoteListAdapter(
        context: Context,
        appWidgetId: Int,
        views: RemoteViews,
        listViewId: Int,
        widgetKind: String,
        pendingIntentTemplate: PendingIntent,
    ) {
        val serviceIntent = Intent(context, WidgetListRemoteViewsService::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            putExtra(WidgetListRemoteViewsService.EXTRA_WIDGET_KIND, widgetKind)
            data = Uri.parse("mshwidget://remote_adapter/$widgetKind/$appWidgetId")
        }
        @Suppress("DEPRECATION")
        views.setRemoteAdapter(listViewId, serviceIntent)
        views.setPendingIntentTemplate(listViewId, pendingIntentTemplate)
    }

    /**
     * Publishes [views] for [appWidgetId] and, when [notifyListViewId] is
     * non-null, triggers `notifyAppWidgetViewDataChanged` strictly afterwards.
     */
    protected fun updateAppWidgetWithOptionalList(
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        views: RemoteViews,
        notifyListViewId: Int? = null,
    ) {
        appWidgetManager.updateAppWidget(appWidgetId, views)
        if (notifyListViewId != null) {
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, notifyListViewId)
        }
    }

    /**
     * Returns [MASKED_VALUE] when [hideValues] is true, otherwise [value] or
     * [fallback] if [value] is null or blank.
     */
    protected fun formatValueOrMask(
        value: String?,
        hideValues: Boolean,
        fallback: String = "",
    ): String {
        if (hideValues) {
            return MASKED_VALUE
        }
        return value?.takeIf { it.isNotBlank() } ?: fallback
    }

    /**
     * Toggles visibility between [contentViewId] and [emptyViewId].
     */
    protected fun applyEmptyOrContentState(
        views: RemoteViews,
        hasContent: Boolean,
        contentViewId: Int,
        emptyViewId: Int,
    ) {
        views.setViewVisibility(contentViewId, if (hasContent) View.VISIBLE else View.GONE)
        views.setViewVisibility(emptyViewId, if (hasContent) View.GONE else View.VISIBLE)
    }
}
