package br.com.innominata.mysweethome.widgets

import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.os.Build
import android.widget.RemoteViews
import br.com.innominata.mysweethome.R
import org.json.JSONException
import org.json.JSONObject

/**
 * Resolved color tokens for a single brightness mode (light or dark).
 */
data class WidgetThemeColors(
    val paletteId: String,
    val surface: Int,
    val surfaceVariant: Int,
    val border: Int,
    val primary: Int,
    val onPrimary: Int,
    val primaryContainer: Int,
    val onPrimaryContainer: Int,
    val textPrimary: Int,
    val textSecondary: Int,
) {
    /**
     * Applies the rounded card background matching the active theme.
     *
     * Uses `setColorStateList` on API 31+ for exact dynamic Material 3 colors
     * and falls back to pre-generated palette shape drawables on API 29-30.
     */
    fun applyCardBackground(views: RemoteViews, viewId: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setInt(viewId, "setBackgroundResource", R.drawable.widget_card_background)
            views.setColorStateList(viewId, "setBackgroundTintList", ColorStateList.valueOf(surface))
        } else {
            val resId = when (paletteId) {
                "lavender" -> R.drawable.widget_card_background_lavender
                "mint" -> R.drawable.widget_card_background_mint
                else -> R.drawable.widget_card_background_rose
            }
            views.setInt(viewId, "setBackgroundResource", resId)
        }
    }

    /**
     * Applies a rounded pill badge background and high-contrast container text color.
     */
    fun applyBadge(views: RemoteViews, viewId: Int) {
        views.setTextColor(viewId, onPrimaryContainer)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setInt(viewId, "setBackgroundResource", R.drawable.widget_badge_background)
            views.setColorStateList(
                viewId,
                "setBackgroundTintList",
                ColorStateList.valueOf(primaryContainer),
            )
        } else {
            val resId = when (paletteId) {
                "lavender" -> R.drawable.widget_badge_background_lavender
                "mint" -> R.drawable.widget_badge_background_mint
                else -> R.drawable.widget_badge_background_rose
            }
            views.setInt(viewId, "setBackgroundResource", resId)
        }
    }

    /**
     * Applies primary accent tint to an [android.widget.ImageView].
     */
    fun applyIconTint(views: RemoteViews, viewId: Int, color: Int = primary) {
        views.setInt(viewId, "setColorFilter", color)
    }

    /**
     * Applies track and optional fill tints to a horizontal `ProgressBar` on API 31+.
     */
    fun applyProgressTint(
        views: RemoteViews,
        viewId: Int,
        progressColor: Int? = null,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorStateList(
                viewId,
                "setProgressBackgroundTintList",
                ColorStateList.valueOf(surfaceVariant),
            )
            if (progressColor != null) {
                views.setColorStateList(
                    viewId,
                    "setProgressTintList",
                    ColorStateList.valueOf(progressColor),
                )
            }
        }
    }
}

/**
 * Loads and parses the version 1 dynamic widget theme persisted by Flutter.
 */
object WidgetTheme {
    const val STORAGE_KEY = "msh_widget_theme"
    private const val SUPPORTED_SCHEMA_VERSION = 1

    /**
     * Loads the active [WidgetThemeColors] for the current system night mode,
     * falling back safely to the `rose`-aligned XML color resources.
     */
    fun load(context: Context, widgetData: SharedPreferences): WidgetThemeColors {
        val raw = try {
            widgetData.getString(STORAGE_KEY, null)
        } catch (_: ClassCastException) {
            null
        }
        val isDark = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        return parse(raw, isDark) ?: fromResources(context)
    }

    /**
     * Parses [rawJson] matching schema version 1 and returns the light or dark token set.
     * Returns `null` if [rawJson] is missing, malformed, or uses an unsupported schema.
     */
    fun parse(rawJson: String?, isDark: Boolean): WidgetThemeColors? {
        if (rawJson.isNullOrBlank()) {
            return null
        }
        return try {
            val root = JSONObject(rawJson)
            val version = root.opt("schemaVersion")
            val validVersion = when (version) {
                is Int -> version == SUPPORTED_SCHEMA_VERSION
                is Long -> version == SUPPORTED_SCHEMA_VERSION.toLong()
                else -> false
            }
            if (!validVersion) {
                return null
            }
            val paletteId = root.optString("paletteId", "").trim().lowercase()
            if (paletteId.isEmpty()) {
                return null
            }
            val modeObj = root.optJSONObject(if (isDark) "dark" else "light") ?: return null
            val surface = readColorInt(modeObj, "surface") ?: return null
            val surfaceVariant = readColorInt(modeObj, "surfaceVariant") ?: return null
            val border = readColorInt(modeObj, "border") ?: return null
            val primary = readColorInt(modeObj, "primary") ?: return null
            val onPrimary = readColorInt(modeObj, "onPrimary") ?: return null
            val primaryContainer = readColorInt(modeObj, "primaryContainer") ?: return null
            val onPrimaryContainer = readColorInt(modeObj, "onPrimaryContainer") ?: return null
            val textPrimary = readColorInt(modeObj, "textPrimary") ?: return null
            val textSecondary = readColorInt(modeObj, "textSecondary") ?: return null
            WidgetThemeColors(
                paletteId = paletteId,
                surface = surface,
                surfaceVariant = surfaceVariant,
                border = border,
                primary = primary,
                onPrimary = onPrimary,
                primaryContainer = primaryContainer,
                onPrimaryContainer = onPrimaryContainer,
                textPrimary = textPrimary,
                textSecondary = textSecondary,
            )
        } catch (_: JSONException) {
            null
        }
    }

    /**
     * Reads fallback colors from XML resources (`values/` or `values-night/`).
     */
    fun fromResources(context: Context): WidgetThemeColors = WidgetThemeColors(
        paletteId = "rose",
        surface = context.getColor(R.color.widget_surface),
        surfaceVariant = context.getColor(R.color.widget_surface_variant),
        border = context.getColor(R.color.widget_border),
        primary = context.getColor(R.color.widget_primary),
        onPrimary = context.getColor(R.color.widget_on_primary),
        primaryContainer = context.getColor(R.color.widget_primary_container),
        onPrimaryContainer = context.getColor(R.color.widget_on_primary_container),
        textPrimary = context.getColor(R.color.widget_text_primary),
        textSecondary = context.getColor(R.color.widget_text_secondary),
    )

    private fun readColorInt(obj: JSONObject, key: String): Int? {
        if (!obj.has(key) || obj.isNull(key)) {
            return null
        }
        return when (val value = obj.opt(key)) {
            is Int -> value
            is Long -> value.toInt()
            else -> null
        }
    }
}
