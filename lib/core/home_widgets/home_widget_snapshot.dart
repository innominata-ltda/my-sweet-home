import 'dart:convert';

/// Supported home screen widget kinds and their platform-specific identifiers.
enum HomeWidgetKind {
  quickActions(
    storageKey: 'msh_widget_quick_actions',
    androidProviderName: 'QuickActionsWidgetProvider',
    iOSKindName: 'QuickActionsWidget',
  ),
  monthBalance(
    storageKey: 'msh_widget_month_balance',
    androidProviderName: 'MonthBalanceWidgetProvider',
    iOSKindName: 'MonthBalanceWidget',
  ),
  dueBills(
    storageKey: 'msh_widget_due_bills',
    androidProviderName: 'DueBillsWidgetProvider',
    iOSKindName: 'DueBillsWidget',
  ),
  todayTasks(
    storageKey: 'msh_widget_today_tasks',
    androidProviderName: 'TodayTasksWidgetProvider',
    iOSKindName: 'TodayTasksWidget',
  ),
  shoppingList(
    storageKey: 'msh_widget_shopping_list',
    androidProviderName: 'ShoppingListWidgetProvider',
    iOSKindName: 'ShoppingListWidget',
  ),
  mascotMomo(
    storageKey: 'msh_widget_mascot_momo',
    androidProviderName: 'MascotMomoWidgetProvider',
    iOSKindName: 'MascotMomoWidget',
  ),
  stockAlert(
    storageKey: 'msh_widget_stock_alert',
    androidProviderName: 'StockAlertWidgetProvider',
    iOSKindName: 'StockAlertWidget',
  ),
  economyGoal(
    storageKey: 'msh_widget_economy_goal',
    androidProviderName: 'EconomyGoalWidgetProvider',
    iOSKindName: 'EconomyGoalWidget',
  ),
  favoriteRecipes(
    storageKey: 'msh_widget_favorite_recipes',
    androidProviderName: 'FavoriteRecipesWidgetProvider',
    iOSKindName: 'FavoriteRecipesWidget',
  ),
  firstHomeChecklist(
    storageKey: 'msh_widget_first_home_checklist',
    androidProviderName: 'FirstHomeChecklistWidgetProvider',
    iOSKindName: 'FirstHomeChecklistWidget',
  );

  const HomeWidgetKind({
    required this.storageKey,
    required this.androidProviderName,
    required this.iOSKindName,
  });

  /// Shared key used when writing the serialized snapshot envelope.
  final String storageKey;

  /// Android `AppWidgetProvider` class name registered in the manifest.
  final String androidProviderName;

  /// iOS WidgetKit timeline kind identifier.
  final String iOSKindName;
}

/// Versioned snapshot envelope shared between Flutter and native widgets.
final class HomeWidgetSnapshot {
  /// Creates a snapshot envelope, normalizing [updatedAtUtc] to UTC.
  HomeWidgetSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required DateTime updatedAtUtc,
    required this.hideValues,
    required Map<String, Object?> payload,
  }) : updatedAtUtc = updatedAtUtc.toUtc(),
       payload = Map<String, Object?>.unmodifiable(payload);

  /// Current supported envelope schema version.
  static const int currentSchemaVersion = 1;

  /// Envelope schema version number.
  final int schemaVersion;

  /// Timestamp of when the snapshot was generated, always in UTC.
  final DateTime updatedAtUtc;

  /// Whether sensitive monetary amounts in [payload] are masked.
  final bool hideValues;

  /// Widget-specific JSON-compatible payload fields.
  final Map<String, Object?> payload;

  /// Serializes this snapshot envelope to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
    'hideValues': hideValues,
    'payload': payload,
  };

  /// Encodes this snapshot envelope as a JSON string.
  String toJsonString() => jsonEncode(toJson());

  /// Parses [raw] into a [HomeWidgetSnapshot], returning `null` if invalid or
  /// using an unsupported schema version.
  static HomeWidgetSnapshot? tryFromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;

    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion is! int || schemaVersion != currentSchemaVersion) {
      return null;
    }
    final rawUpdatedAt = decoded['updatedAtUtc'];
    if (rawUpdatedAt is! String) return null;
    final parsedUpdatedAt = DateTime.tryParse(rawUpdatedAt);
    if (parsedUpdatedAt == null) return null;

    final hideValues = decoded['hideValues'];
    if (hideValues is! bool) return null;
    final rawPayload = decoded['payload'];
    if (rawPayload is! Map<String, Object?>) return null;

    return HomeWidgetSnapshot(
      schemaVersion: schemaVersion,
      updatedAtUtc: parsedUpdatedAt.toUtc(),
      hideValues: hideValues,
      payload: rawPayload,
    );
  }
}

/// Masks formatted monetary text before writing to unencrypted widget storage.
abstract final class HomeWidgetPrivacyMask {
  /// Neutral placeholder displayed when privacy masking is enabled.
  static const String maskedValue = '••••';

  /// Returns [maskedValue] when [hideValues] is true, else [formattedValue].
  static String formatOrMask(
    String formattedValue, {
    required bool hideValues,
  }) => hideValues ? maskedValue : formattedValue;
}
