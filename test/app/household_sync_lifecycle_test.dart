import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/app.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';

import '../fakes/fake_clock.dart';
import '../fakes/fake_settings_repository.dart';

class _MockSyncTransport extends Mock implements SyncTransportPort {}

GoRouter _buildRouter() => GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => const Scaffold(body: Text('Home')),
    ),
  ],
);

void main() {
  group('MySweetHomeApp household sync lifecycle (issue #162)', () {
    testWidgets(
      'starts coordinator once (not inside build) and triggers sync on app resume',
      (tester) async {
        final householdCtrl = StreamController<Household?>.broadcast();
        final tableUpdatesCtrl = StreamController<Set<String>>.broadcast();
        final batchAppliedCtrl = StreamController<SyncAppliedEvent>.broadcast();
        final peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
        final mockLan = _MockSyncTransport();
        final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
        var syncCalls = 0;

        when(() => mockLan.start()).thenAnswer((_) async => const Ok(null));
        when(() => mockLan.stop()).thenAnswer((_) async => const Ok(null));
        when(() => mockLan.watchPeers()).thenAnswer((_) => peersCtrl.stream);

        final coordinator = HouseholdSyncCoordinator(
          householdStream: householdCtrl.stream,
          lanTransport: mockLan,
          syncRunner: () async {
            syncCalls++;
            return const Ok(SyncReport(peersContactedCount: 1));
          },
          tableUpdates: tableUpdatesCtrl.stream,
          onBatchApplied: batchAppliedCtrl.stream,
          clock: clock,
          debounceDuration: const Duration(milliseconds: 30),
        );

        final router = _buildRouter();
        addTearDown(() async {
          router.dispose();
          await coordinator.dispose();
          await householdCtrl.close();
          await tableUpdatesCtrl.close();
          await batchAppliedCtrl.close();
          await peersCtrl.close();
        });

        final localeProviderOverride = appLocaleProvider;
        final container = ProviderContainer(
          overrides: [
            householdSyncCoordinatorProvider.overrideWithValue(coordinator),
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(),
            ),
            clockProvider.overrideWithValue(clock),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MySweetHomeApp(router: router),
          ),
        );
        await tester.pumpAndSettle();

        // Activate household after mount.
        householdCtrl.add(
          Household(
            id: 'hh_1',
            name: 'Casa',
            localSiteId: 'site_1',
            sharedAreas: const {SyncArea.home},
            createdAt: clock.nowUtc(),
            joinedAt: clock.nowUtc(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 20));

        // Force multiple root widget rebuilds via locale state change.
        container.read(localeProviderOverride.notifier).setLocale('en_US');
        await tester.pump();
        container.read(localeProviderOverride.notifier).setLocale('pt_BR');
        await tester.pump();
        container.read(localeProviderOverride.notifier).setLocale('en_US');
        await tester.pump();

        // LAN transport started only once, never restarted by build().
        verify(() => mockLan.start()).called(1);
        expect(syncCalls, 0);

        // App resume triggers automatic sync (valid AppLifecycleListener sequence).
        for (final state in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 20));

        expect(syncCalls, 1);
      },
    );
  });
}
