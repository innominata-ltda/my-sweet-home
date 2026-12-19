library;

/// Household sharing functional areas (RN-310, RN-311).
enum SyncArea {
  /// Shared catalog (products, aliases, categories, stores).
  /// Always shared whenever any functional area is enabled (RN-311).
  catalog,

  /// Legacy grouped home area (expanded on read to shopping, checklist,
  /// tasks, recipes, and stock).
  home,

  /// Legacy grouped finance area (expanded on read to bills and expenses).
  finance,

  /// Shopping lists and items.
  shopping,

  /// Checklist items.
  checklist,

  /// Tasks and task recurring rules.
  tasks,

  /// Recipes, ingredients, and tags.
  recipes,

  /// Pantry stock items.
  stock,

  /// Bills, payments, and bill recurring rules.
  bills,

  /// Expenses, budgets, purchases, purchase items, and expense recurring rules.
  expenses;

  /// Granular home domains expanded from legacy [home].
  static const Set<SyncArea> homeDomains = {
    shopping,
    checklist,
    tasks,
    recipes,
    stock,
  };

  /// Granular finance domains expanded from legacy [finance].
  static const Set<SyncArea> financeDomains = {bills, expenses};

  /// All user-toggleable functional domains.
  static const Set<SyncArea> functionalAreas = {
    shopping,
    checklist,
    tasks,
    recipes,
    stock,
    bills,
    expenses,
  };

  /// Expands legacy [home] and [finance] entries into their granular domains.
  static Set<SyncArea> expandLegacyAreas(Set<SyncArea> areas) {
    final expanded = <SyncArea>{};
    for (final area in areas) {
      switch (area) {
        case SyncArea.home:
          expanded.addAll(homeDomains);
        case SyncArea.finance:
          expanded.addAll(financeDomains);
        case SyncArea.catalog:
        case SyncArea.shopping:
        case SyncArea.checklist:
        case SyncArea.tasks:
        case SyncArea.recipes:
        case SyncArea.stock:
        case SyncArea.bills:
        case SyncArea.expenses:
          expanded.add(area);
      }
    }
    return expanded;
  }
}

/// Specification of a table participating in synchronization.
final class SyncTableSpec {
  /// SQLite database table name.
  final String table;

  /// Function mapping a specific table row to its functional area.
  /// Required because certain tables (e.g. recurring_rules) belong to 'finance'
  /// or 'home' depending on the rule kind.
  final SyncArea Function(Map<String, Object?> row) areaOf;

  /// Set of local columns that MUST NOT be synchronized (RN-312).
  /// E.g. remote_event_id, receipt_image_path.
  final Set<String> excludedColumns;

  /// Natural key columns for duplicate resolution and merging (RN-326).
  final List<String>? naturalKey;

  /// If `true`, derived table whose data is not transmitted (e.g. price_points) (RN-327).
  final bool derived;

  const SyncTableSpec({
    required this.table,
    required this.areaOf,
    this.excludedColumns = const {},
    this.naturalKey,
    this.derived = false,
  });
}

/// Contract for registry of synchronizable tables.
abstract interface class SyncTableRegistry {
  /// Returns specifications of all registered tables.
  Iterable<SyncTableSpec> get tables;

  /// Looks up table specification by name, or returns `null` if not synchronizable.
  SyncTableSpec? findTable(String table);

  /// Returns set of strictly local table names (RN-312).
  Set<String> get localTables;

  /// Returns `true` if table is strictly local (neither synchronizable nor derived).
  bool isLocal(String table);
}
