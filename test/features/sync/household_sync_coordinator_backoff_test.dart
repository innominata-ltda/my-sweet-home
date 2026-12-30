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

void main() {
  test('HouseholdSyncCoordinator retries transient failures with exponential backoff', () async {
    final householdCtrl = StreamController<Household?>.broadcast();
    final tableUpdatesCtrl = StreamController<Set<String>>.broadcast();
    final batchAppliedCtrl = StreamController<SyncAppliedEvent>.broadcast();
    final peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
    final mockLan = _MockSyncTransport();
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));

    when(() => mockLan.start()).thenAnswer((_) async => const Ok(null));
    when(() => mockLan.stop()).thenAnswer((_) async => const Ok(null));
    when(() => mockLan.watchPeers()).thenAnswer((_) => peersCtrl.stream);

    var syncCalls = 0;
    final coordinator = HouseholdSyncCoordinator(
      householdStream: householdCtrl.stream,
      lanTransport: mockLan,
      syncRunner: () async {
        syncCalls++;
        if (syncCalls < 3) {
          return const Err(NetworkFailure(isOffline: true));
        }
        return const Ok(SyncReport(peersContactedCount: 1));
      },
      tableUpdates: tableUpdatesCtrl.stream,
      onBatchApplied: batchAppliedCtrl.stream,
      clock: clock,
      debounceDuration: const Duration(milliseconds: 30),
      initialBackoff: const Duration(milliseconds: 50),
      maxBackoff: const Duration(milliseconds: 200),
    );
    addTearDown(() async {
      await coordinator.dispose();
      await householdCtrl.close();
      await tableUpdatesCtrl.close();
      await batchAppliedCtrl.close();
      await peersCtrl.close();
    });

    coordinator.start();
    householdCtrl.add(
      Household(
        id: 'hh_1',
        name: 'Casa',
        localSiteId: 'site_local',
        sharedAreas: const {SyncArea.home},
        createdAt: DateTime.utc(2026, 12, 18),
        joinedAt: DateTime.utc(2026, 12, 18),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final res = await coordinator.syncNow();
    expect(res.isErr, isTrue);
    expect(coordinator.currentStatus.state, HouseholdSyncState.error);
    expect(coordinator.currentStatus.consecutiveFailures, 1);

    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (syncCalls < 3 ||
        coordinator.currentStatus.state != HouseholdSyncState.idle) {
      if (DateTime.now().isAfter(deadline)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(syncCalls, 3);
    expect(coordinator.currentStatus.state, HouseholdSyncState.idle);
    expect(coordinator.currentStatus.consecutiveFailures, 0);
    expect(coordinator.currentStatus.lastError, isNull);
  });

  test('HouseholdSyncCoordinator onAppResumed triggers immediate sync and coalesces', () async {
    final householdCtrl = StreamController<Household?>.broadcast();
    final tableUpdatesCtrl = StreamController<Set<String>>.broadcast();
    final batchAppliedCtrl = StreamController<SyncAppliedEvent>.broadcast();
    final peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
    final mockLan = _MockSyncTransport();
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));

    when(() => mockLan.start()).thenAnswer((_) async => const Ok(null));
    when(() => mockLan.stop()).thenAnswer((_) async => const Ok(null));
    when(() => mockLan.watchPeers()).thenAnswer((_) => peersCtrl.stream);

    final gate = Completer<Result<SyncReport, Failure>>();
    var syncCalls = 0;
    final coordinator = HouseholdSyncCoordinator(
      householdStream: householdCtrl.stream,
      lanTransport: mockLan,
      syncRunner: () {
        syncCalls++;
        return syncCalls == 1
            ? gate.future
            : Future.value(const Ok(SyncReport(peersContactedCount: 1)));
      },
      tableUpdates: tableUpdatesCtrl.stream,
      onBatchApplied: batchAppliedCtrl.stream,
      clock: clock,
      debounceDuration: const Duration(milliseconds: 30),
    );
    addTearDown(() async {
      await coordinator.dispose();
      await householdCtrl.close();
      await tableUpdatesCtrl.close();
      await batchAppliedCtrl.close();
      await peersCtrl.close();
    });

    coordinator.start();
    householdCtrl.add(
      Household(
        id: 'hh_1',
        name: 'Casa',
        localSiteId: 'site_local',
        sharedAreas: const {SyncArea.home},
        createdAt: DateTime.utc(2026, 12, 18),
        joinedAt: DateTime.utc(2026, 12, 18),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    coordinator.onAppResumed();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(coordinator.currentStatus.isSyncing, isTrue);

    tableUpdatesCtrl.add({'tasks'});
    coordinator.onAppResumed();
    gate.complete(const Ok(SyncReport(peersContactedCount: 1)));
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (syncCalls < 2 ||
        coordinator.currentStatus.state != HouseholdSyncState.idle) {
      if (DateTime.now().isAfter(deadline)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(syncCalls, 2);
    expect(coordinator.currentStatus.state, HouseholdSyncState.idle);
    expect(coordinator.currentStatus.lastSyncedAt, isNotNull);
  });
}
