library;

import '../../core/sync/domain/sync_table_registry.dart';

/// Canonical implementation of the table, area, and column registry for
/// household P2P sync (RF-121, RN-310..RN-313, RN-326, RN-327).
class SyncTableRegistryImpl implements SyncTableRegistry {
  final Map<String, SyncTableSpec> _specs;
  final Set<String> _localTables;

  SyncTableRegistryImpl({
    Map<String, SyncTableSpec>? specs,
    Set<String>? localTables,
  }) : _specs = Map.unmodifiable(specs ?? _defaultSpecs),
       _localTables = Set.unmodifiable(localTables ?? defaultLocalTables);

  @override
  Iterable<SyncTableSpec> get tables => _specs.values;

  @override
  SyncTableSpec? findTable(String table) => _specs[table];

  @override
  Set<String> get localTables => _localTables;

  @override
  bool isLocal(String table) => _localTables.contains(table);

  /// All user-toggleable functional domains.
  static const Set<SyncArea> functionalAreas = SyncArea.functionalAreas;

  /// Expands legacy [SyncArea.home] and [SyncArea.finance] values into their
  /// granular domain equivalents.
  static Set<SyncArea> expandLegacyAreas(Set<SyncArea> areas) =>
      SyncArea.expandLegacyAreas(areas);

  /// Returns active areas taking into account that catalog always accompanies
  /// any selected functional shared area (RN-311).
  /// If no functional area is selected, catalog is not shared in isolation.
  static Set<SyncArea> effectiveAreas(Set<SyncArea> selectedAreas) {
    final expanded = expandLegacyAreas(selectedAreas);
    final activeFunctional = expanded.intersection(functionalAreas);
    if (activeFunctional.isEmpty) return const {};
    return {...activeFunctional, SyncArea.catalog};
  }

  /// Returns whether [table] belongs to any area in [areas] for tombstone filtering.
  ///
  /// Derived and unregistered tables are excluded. Tables with row-dependent
  /// area mapping (such as `recurring_rules`) cannot resolve a row map after
  /// physical deletion, so they are included whenever any of their possible
  /// functional areas (`tasks`, `bills`, `expenses`) is active.
  static bool isTableInAreas(
    SyncTableRegistry registry,
    String table,
    Set<SyncArea> areas,
  ) {
    final spec = registry.findTable(table);
    if (spec == null || spec.derived) return false;
    final expanded = expandLegacyAreas(areas);
    try {
      return expanded.contains(spec.areaOf(const {}));
    } on ArgumentError {
      return expanded.contains(SyncArea.tasks) ||
          expanded.contains(SyncArea.bills) ||
          expanded.contains(SyncArea.expenses);
    }
  }

  /// Strictly local tables that must NOT be synchronized (RN-312).
  ///
  /// Includes settings, consents, local image attachments, local OCR denials,
  /// and sync infrastructure operational metadata.
  static const Set<String> defaultLocalTables = {
    'settings',
    'consents',
    'attachments',
    'product_denials',
    'sync_household',
    'sync_members',
    'sync_column_versions',
    'sync_row_tombstones',
    'sync_peer_vectors',
    'sync_member_acks',
    'sync_applied_bundles',
    'sync_compaction_horizon',
  };

  /// Canonical specifications of all shareable and derived app tables.
  static final Map<String, SyncTableSpec> _defaultSpecs = {
    // -------------------------------------------------------------------------
    // Shared catalog (RN-311: always synchronized if any area is active)
    // -------------------------------------------------------------------------
    'products': const SyncTableSpec(
      table: 'products',
      areaOf: _areaCatalog,
      naturalKey: ['canonical_name'],
    ),
    'product_aliases': const SyncTableSpec(
      table: 'product_aliases',
      areaOf: _areaCatalog,
      naturalKey: ['normalized_alias', 'product_id'],
    ),
    'stores': const SyncTableSpec(
      table: 'stores',
      areaOf: _areaCatalog,
      naturalKey: ['cnpj'],
    ),
    'categories': const SyncTableSpec(
      table: 'categories',
      areaOf: _areaCatalog,
      naturalKey: ['name', 'kind'],
    ),

    // -------------------------------------------------------------------------
    // Home granular domains (RN-310)
    // -------------------------------------------------------------------------
    'shopping_lists': const SyncTableSpec(
      table: 'shopping_lists',
      areaOf: _areaShopping,
    ),
    'shopping_items': const SyncTableSpec(
      table: 'shopping_items',
      areaOf: _areaShopping,
    ),
    'tasks': const SyncTableSpec(
      table: 'tasks',
      areaOf: _areaTasks,
      excludedColumns: {'remote_event_id', 'remote_etag', 'sync_state'},
    ),
    'recipes': const SyncTableSpec(
      table: 'recipes',
      areaOf: _areaRecipes,
      naturalKey: ['title'],
    ),
    'recipe_ingredients': const SyncTableSpec(
      table: 'recipe_ingredients',
      areaOf: _areaRecipes,
    ),
    'recipe_tags': const SyncTableSpec(
      table: 'recipe_tags',
      areaOf: _areaRecipes,
      naturalKey: ['recipe_id', 'tag'],
    ),
    'stock_items': const SyncTableSpec(
      table: 'stock_items',
      areaOf: _areaStock,
      naturalKey: ['product_id'],
    ),
    'checklist_items': const SyncTableSpec(
      table: 'checklist_items',
      areaOf: _areaChecklist,
    ),

    // -------------------------------------------------------------------------
    // Finance granular domains (RN-310)
    // -------------------------------------------------------------------------
    'purchases': const SyncTableSpec(
      table: 'purchases',
      areaOf: _areaExpenses,
      excludedColumns: {'receipt_image_path', 'receipt_key'},
    ),
    'purchase_items': const SyncTableSpec(
      table: 'purchase_items',
      areaOf: _areaExpenses,
    ),
    'expenses': const SyncTableSpec(table: 'expenses', areaOf: _areaExpenses),
    'budgets': const SyncTableSpec(
      table: 'budgets',
      areaOf: _areaExpenses,
      naturalKey: ['year_month', 'category_id'],
    ),
    'bills': const SyncTableSpec(
      table: 'bills',
      areaOf: _areaBills,
      naturalKey: ['title', 'due_day'],
    ),
    'bill_payments': const SyncTableSpec(
      table: 'bill_payments',
      areaOf: _areaBills,
      naturalKey: ['bill_id', 'due_on'],
    ),

    // -------------------------------------------------------------------------
    // Dynamic area by type (RN-310, plan.md line 80)
    // -------------------------------------------------------------------------
    'recurring_rules': const SyncTableSpec(
      table: 'recurring_rules',
      areaOf: _areaRecurringRules,
    ),

    // -------------------------------------------------------------------------
    // Derived table (RN-327: never transmitted)
    // -------------------------------------------------------------------------
    'price_points': const SyncTableSpec(
      table: 'price_points',
      areaOf: _areaExpenses,
      derived: true,
    ),
  };

  static SyncArea _areaCatalog(Map<String, Object?> _) => SyncArea.catalog;
  static SyncArea _areaShopping(Map<String, Object?> _) => SyncArea.shopping;
  static SyncArea _areaChecklist(Map<String, Object?> _) => SyncArea.checklist;
  static SyncArea _areaTasks(Map<String, Object?> _) => SyncArea.tasks;
  static SyncArea _areaRecipes(Map<String, Object?> _) => SyncArea.recipes;
  static SyncArea _areaStock(Map<String, Object?> _) => SyncArea.stock;
  static SyncArea _areaBills(Map<String, Object?> _) => SyncArea.bills;
  static SyncArea _areaExpenses(Map<String, Object?> _) => SyncArea.expenses;
  static SyncArea _areaRecurringRules(Map<String, Object?> row) {
    final kind = row['kind'];
    if (kind == 'task') {
      return SyncArea.tasks;
    }
    if (kind == 'bill') {
      return SyncArea.bills;
    }
    if (kind == 'expense') {
      return SyncArea.expenses;
    }
    throw ArgumentError.value(
      kind,
      'row["kind"]',
      'Unknown or invalid recurring rule kind for sync',
    );
  }
}
