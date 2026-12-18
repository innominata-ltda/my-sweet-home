import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';

class _MockSyncTransport extends Mock implements SyncTransportPort {}

Household _testHousehold() => Household(
  id: 'hh_1',
  name: 'Casa',
  localSiteId: 'site_local',
  sharedAreas: const {SyncArea.home},
  createdAt: DateTime.utc(2026, 12, 18),
  joinedAt: DateTime.utc(2026, 12, 18),
);

void main() {
  group('HouseholdSyncCoordinator', () {
    late StreamController<Household?> householdCtrl;
    late StreamController<Set<String>> tableUpdatesCtrl;
    late StreamController<SyncAppliedEvent> batchAppliedCtrl;
    late StreamController<List<DiscoveredPeer>> peersCtrl;
    late _MockSyncTransport mockLan;
    late FakeClock clock;
    late int syncCalls;
    late Future<Result<SyncReport, Failure>> Function() syncRunner;
    late HouseholdSyncCoordinator coordinator;

    setUp(() {
      householdCtrl = StreamController<Household?>.broadcast();
      tableUpdatesCtrl = StreamController<Set<String>>.broadcast();
      batchAppliedCtrl = StreamController<SyncAppliedEvent>.broadcast();
      peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
      mockLan = _MockSyncTransport();
      clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
      syncCalls = 0;
      syncRunner = () async {
        syncCalls++;
        return const Ok(SyncReport(peersContactedCount: 1));
      };

      when(() => mockLan.start()).thenAnswer((_) async => const Ok(null));
      when(() => mockLan.stop()).thenAnswer((_) async => const Ok(null));
      when(() => mockLan.watchPeers()).thenAnswer((_) => peersCtrl.stream);

      coordinator = HouseholdSyncCoordinator(
        householdStream: householdCtrl.stream,
        lanTransport: mockLan,
        syncRunner: () => syncRunner(),
        tableUpdates: tableUpdatesCtrl.stream,
        onBatchApplied: batchAppliedCtrl.stream,
        clock: clock,
        debounceDuration: const Duration(milliseconds: 40),
        echoSuppressionWindow: const Duration(milliseconds: 200),
        initialBackoff: const Duration(milliseconds: 50),
        maxBackoff: const Duration(milliseconds: 200),
      );
    });

    tearDown(() async {
      await coordinator.dispose();
      await householdCtrl.close();
      await tableUpdatesCtrl.close();
      await batchAppliedCtrl.close();
      await peersCtrl.close();
    });

    test(
      'starts and stops LAN transport once per active/inactive transition',
      () async {
        coordinator.start();
        coordinator.start(); // idempotent

        final hh = _testHousehold();
        householdCtrl.add(hh);
        householdCtrl.add(hh);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        verify(() => mockLan.start()).called(1);
        verifyNever(() => mockLan.stop());

        householdCtrl.add(null);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        verify(() => mockLan.stop()).called(1);
      },
    );

    test('debounces and coalesces rapid shared-table edits and ignores local tables', () async {
      coordinator.start();
      householdCtrl.add(_testHousehold());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Local-only tables must not trigger sync.
      tableUpdatesCtrl.add({'settings', 'sync_column_versions'});
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(syncCalls, 0);

      // Rapid shared-table mutations coalesce into a single sync.
      tableUpdatesCtrl.add({'shopping_items'});
      await Future<void>.delayed(const Duration(milliseconds: 15));
      tableUpdatesCtrl.add({'tasks'});
      await Future<void>.delayed(const Duration(milliseconds: 15));
      tableUpdatesCtrl.add({'shopping_lists'});

      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncCalls, 1);
    });

    test('suppresses echo sync when onBatchApplied fires', () async {
      coordinator.start();
      householdCtrl.add(_testHousehold());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Case 1: tableUpdates fires right before onBatchApplied.
      tableUpdatesCtrl.add({'shopping_items'});
      batchAppliedCtrl.add(
        const SyncAppliedEvent(
          householdId: 'hh_1',
          fromSiteId: 'peer_1',
          touchedTables: {'shopping_items'},
          touchedRowIds: {'item_1'},
          changesAppliedCount: 1,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncCalls, 0);

      // Case 2: tableUpdates fires right after onBatchApplied within window.
      tableUpdatesCtrl.add({'shopping_items'});
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncCalls, 0);

      // After echo window expires, real local edit triggers sync.
      clock.advance(const Duration(milliseconds: 250));
      tableUpdatesCtrl.add({'shopping_items'});
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncCalls, 1);
    });

    test('triggers debounced sync when a new LAN peer appears after initial emission', () async {
      coordinator.start();
      householdCtrl.add(_testHousehold());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Initial emission with existing peer must not trigger sync.
      peersCtrl.add([
        const DiscoveredPeer(
          siteId: 'peer_1',
          address: '192.168.1.10',
          port: 42424,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(syncCalls, 0);

      // Subsequent emission with a new peer triggers sync.
      peersCtrl.add([
        const DiscoveredPeer(
          siteId: 'peer_1',
          address: '192.168.1.10',
          port: 42424,
        ),
        const DiscoveredPeer(
          siteId: 'peer_2',
          address: '192.168.1.11',
          port: 42424,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncCalls, 1);
    });
  });
}
