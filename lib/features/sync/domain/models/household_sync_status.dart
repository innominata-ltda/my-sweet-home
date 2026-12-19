library;

import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

/// Lifecycle state of automatic household synchronization.
enum HouseholdSyncState { idle, syncing, error }

/// Fine-grained phase exposed for live household sync progress feedback.
enum HouseholdSyncPhase { idle, connecting, sending, receiving, synced, error }

/// Callback emitted by transports as sync moves through live phases.
typedef SyncPhaseCallback = void Function(HouseholdSyncPhase phase);

/// User-facing domain areas used to summarize per-table sync counts.
enum SyncSummaryArea {
  shopping,
  checklist,
  tasks,
  bills,
  expenses,
  recipes,
  stock,
  products,
  prices,
  other,
}

const Map<String, SyncSummaryArea> _tableToSummaryArea = {
  'shopping_lists': SyncSummaryArea.shopping,
  'shopping_items': SyncSummaryArea.shopping,
  'checklist_items': SyncSummaryArea.checklist,
  'tasks': SyncSummaryArea.tasks,
  'bills': SyncSummaryArea.bills,
  'bill_payments': SyncSummaryArea.bills,
  'expenses': SyncSummaryArea.expenses,
  'budgets': SyncSummaryArea.expenses,
  'purchases': SyncSummaryArea.expenses,
  'purchase_items': SyncSummaryArea.expenses,
  'recurring_rules': SyncSummaryArea.expenses,
  'recipes': SyncSummaryArea.recipes,
  'recipe_ingredients': SyncSummaryArea.recipes,
  'recipe_tags': SyncSummaryArea.recipes,
  'stock_items': SyncSummaryArea.stock,
  'products': SyncSummaryArea.products,
  'product_aliases': SyncSummaryArea.products,
  'stores': SyncSummaryArea.products,
  'categories': SyncSummaryArea.products,
  'price_points': SyncSummaryArea.prices,
};

/// Groups raw per-table counts into user-friendly domain areas.
Map<SyncSummaryArea, int> groupSyncCountsByArea(Map<String, int> byTable) {
  if (byTable.isEmpty) return const {};
  final grouped = <SyncSummaryArea, int>{};
  for (final entry in byTable.entries) {
    if (entry.value <= 0) continue;
    final area = _tableToSummaryArea[entry.key] ?? SyncSummaryArea.other;
    grouped[area] = (grouped[area] ?? 0) + entry.value;
  }
  return grouped.isEmpty ? const {} : Map.unmodifiable(grouped);
}

/// Wraps [target] so concurrent transports only advance active phases forward.
SyncPhaseCallback? monotonicPhaseCallback(SyncPhaseCallback? target) {
  if (target == null) return null;
  var highest = 0;
  return (phase) {
    final rank = switch (phase) {
      HouseholdSyncPhase.connecting => 1,
      HouseholdSyncPhase.sending => 2,
      HouseholdSyncPhase.receiving => 3,
      _ => 0,
    };
    if (rank > highest) {
      highest = rank;
      target(phase);
    }
  };
}

/// Immutable status snapshot exposed by `HouseholdSyncCoordinator`.
final class HouseholdSyncStatus {
  final HouseholdSyncState state;
  final HouseholdSyncPhase phase;
  final DateTime? lastSyncedAt;
  final Failure? lastError;
  final SyncReport? lastReport;
  final int consecutiveFailures;

  const HouseholdSyncStatus({
    this.state = HouseholdSyncState.idle,
    this.phase = HouseholdSyncPhase.idle,
    this.lastSyncedAt,
    this.lastError,
    this.lastReport,
    this.consecutiveFailures = 0,
  });

  bool get isSyncing => state == HouseholdSyncState.syncing;

  Map<String, int> get sentByTable => lastReport?.sentByTable ?? const {};

  Map<String, int> get appliedByTable => lastReport?.appliedByTable ?? const {};

  HouseholdSyncStatus copyWith({
    HouseholdSyncState? state,
    HouseholdSyncPhase? phase,
    DateTime? lastSyncedAt,
    Failure? lastError,
    bool clearLastError = false,
    SyncReport? lastReport,
    int? consecutiveFailures,
  }) {
    return HouseholdSyncStatus(
      state: state ?? this.state,
      phase: phase ?? this.phase,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      lastReport: lastReport ?? this.lastReport,
      consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseholdSyncStatus &&
          runtimeType == other.runtimeType &&
          state == other.state &&
          phase == other.phase &&
          lastSyncedAt == other.lastSyncedAt &&
          lastError == other.lastError &&
          lastReport == other.lastReport &&
          consecutiveFailures == other.consecutiveFailures;

  @override
  int get hashCode => Object.hash(
    state,
    phase,
    lastSyncedAt,
    lastError,
    lastReport,
    consecutiveFailures,
  );
}
