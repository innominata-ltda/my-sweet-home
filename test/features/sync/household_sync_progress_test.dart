import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';

class _MockLan extends Mock implements SyncTransportPort {}

Household _household() => Household(
  id: 'hh_1',
  name: 'Casa',
  localSiteId: 'site_local',
  sharedAreas: const {SyncArea.home},
  createdAt: DateTime.utc(2026, 12, 18),
  joinedAt: DateTime.utc(2026, 12, 18),
);

void main() {
  test('groupSyncCountsByArea maps tables and skips non-positive counts', () {
    expect(groupSyncCountsByArea(const {}), isEmpty);
    expect(groupSyncCountsByArea(const {'tasks': 0, 'bills': -1}), isEmpty);
    expect(
      groupSyncCountsByArea(const {
        'shopping_lists': 1,
        'shopping_items': 2,
        'checklist_items': 3,
        'tasks': 1,
        'bills': 1,
        'expenses': 2,
        'recipes': 1,
        'stock_items': 4,
        'products': 1,
        'price_points': 2,
        'custom_table': 1,
      }),
      {
        SyncSummaryArea.shopping: 3,
        SyncSummaryArea.checklist: 3,
        SyncSummaryArea.tasks: 1,
        SyncSummaryArea.bills: 1,
        SyncSummaryArea.expenses: 2,
        SyncSummaryArea.recipes: 1,
        SyncSummaryArea.stock: 4,
        SyncSummaryArea.products: 1,
        SyncSummaryArea.prices: 2,
        SyncSummaryArea.other: 1,
      },
    );
  });

  test('monotonicPhaseCallback advances forward only', () {
    expect(monotonicPhaseCallback(null), isNull);
    final seen = <HouseholdSyncPhase>[];
    final cb = monotonicPhaseCallback(seen.add)!;
    cb(HouseholdSyncPhase.connecting);
    cb(HouseholdSyncPhase.receiving);
    cb(HouseholdSyncPhase.sending);
    cb(HouseholdSyncPhase.idle);
    expect(seen, [HouseholdSyncPhase.connecting, HouseholdSyncPhase.receiving]);
  });

  test('SyncReport.merge sums totals and table maps with equality', () {
    const a = SyncReport(
      sentChangesCount: 2,
      appliedChangesCount: 1,
      peersContactedCount: 1,
      sentByTable: {'shopping_items': 2},
      appliedByTable: {'tasks': 1},
    );
    const b = SyncReport(
      sentChangesCount: 1,
      appliedChangesCount: 2,
      peersContactedCount: 1,
      sentByTable: {'shopping_items': 1, 'bills': 1},
      appliedByTable: {'checklist_items': 2},
    );
    final merged = a.merge(b);
    expect(merged.sentChangesCount, 3);
    expect(merged.appliedChangesCount, 3);
    expect(merged.peersContactedCount, 2);
    expect(merged.sentByTable, {'shopping_items': 3, 'bills': 1});
    expect(merged.appliedByTable, {'tasks': 1, 'checklist_items': 2});
    expect(
      merged,
      equals(
        const SyncReport(
          sentChangesCount: 3,
          appliedChangesCount: 3,
          peersContactedCount: 2,
          sentByTable: {'bills': 1, 'shopping_items': 3},
          appliedByTable: {'checklist_items': 2, 'tasks': 1},
        ),
      ),
    );
    expect(mergeTableCounts(const {}, const {}), isEmpty);
  });

  test(
    'HouseholdSyncCoordinator streams live phases and error state',
    () async {
      final hhCtrl = StreamController<Household?>.broadcast();
      final updatesCtrl = StreamController<Set<String>>.broadcast();
      final appliedCtrl = StreamController<SyncAppliedEvent>.broadcast();
      final peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
      final mockLan = _MockLan();
      when(() => mockLan.start()).thenAnswer((_) async => const Ok(null));
      when(() => mockLan.stop()).thenAnswer((_) async => const Ok(null));
      when(() => mockLan.watchPeers()).thenAnswer((_) => peersCtrl.stream);

      var fail = false;
      final coordinator = HouseholdSyncCoordinator(
        householdStream: hhCtrl.stream,
        lanTransport: mockLan,
        phasedSyncRunner: (onPhase) async {
          onPhase(HouseholdSyncPhase.sending);
          onPhase(HouseholdSyncPhase.receiving);
          onPhase(HouseholdSyncPhase.synced);
          if (fail) return const Err(NetworkFailure(isOffline: true));
          return const Ok(
            SyncReport(
              sentChangesCount: 2,
              appliedChangesCount: 1,
              sentByTable: {'shopping_items': 2},
              appliedByTable: {'tasks': 1},
            ),
          );
        },
        tableUpdates: updatesCtrl.stream,
        onBatchApplied: appliedCtrl.stream,
        clock: FakeClock(DateTime.utc(2026, 12, 18, 12, 0)),
        debounceDuration: const Duration(milliseconds: 50),
      );
      final phases = <HouseholdSyncPhase>[];
      final sub = coordinator.statusStream.listen((s) => phases.add(s.phase));
      coordinator.start();

      hhCtrl.add(_household());
      await Future<void>.delayed(Duration.zero);
      await coordinator.syncNow();
      await Future<void>.delayed(Duration.zero);
      expect(phases, [
        HouseholdSyncPhase.connecting,
        HouseholdSyncPhase.sending,
        HouseholdSyncPhase.receiving,
        HouseholdSyncPhase.synced,
      ]);
      expect(coordinator.currentStatus.sentByTable, {'shopping_items': 2});

      phases.clear();
      fail = true;
      await coordinator.syncNow();
      await Future<void>.delayed(Duration.zero);
      expect(phases.last, HouseholdSyncPhase.error);

      await sub.cancel();
      coordinator.dispose();
      await hhCtrl.close();
      await updatesCtrl.close();
      await appliedCtrl.close();
      await peersCtrl.close();
    },
  );
}
