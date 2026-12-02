package br.com.innominata.mysweethome.widgets

import android.app.PendingIntent
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import br.com.innominata.mysweethome.MainActivity
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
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
 * Shared base class for all My Sweet Home Android home screen widgets.
 *
 * Centralizes versioned snapshot JSON deserialization, privacy masking helpers,
 * empty-state visibility toggles, and `home_widget` [PendingIntent] creation.
 */
abstract class BaseHomeWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val SUPPORTED_SCHEMA_VERSION = 1
        const val MASKED_VALUE = "••••"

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
