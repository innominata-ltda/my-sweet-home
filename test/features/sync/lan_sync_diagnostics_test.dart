import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';
import 'package:my_sweet_home/features/sync/data/lan_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_household_repository.dart';

class _InMemoryDiagnosticLog implements DiagnosticLogPort {
  final List<DiagnosticEntry> recorded = [];

  @override
  Future<void> record(DiagnosticEntry entry) async => recorded.add(entry);

  @override
  Future<List<DiagnosticEntry>> entries() async => List.of(recorded);

  @override
  Future<void> wipe() async => recorded.clear();
}

void main() {
  test('syncDiagnosticLogProvider returns a non-null DiagnosticLogPort', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(syncDiagnosticLogProvider), isNotNull);
  });

  test(
    'LanSyncTransport records diagnostic entry on handshake failure',
    () async {
      final db = AppDatabase.memory();
      final now = DateTime.utc(2026, 12, 20, 12);
      final clock = FakeClock(now);
      final log = _InMemoryDiagnosticLog();
      final key = HouseholdKey(Uint8List.fromList(List.generate(32, (i) => 9)));
      final repo = FakeHouseholdRepository(
        initialHousehold: Household(
          id: 'h1',
          name: 'Home',
          localSiteId: 'site-a',
          sharedAreas: const {SyncArea.shopping},
          createdAt: now,
          joinedAt: now,
        ),
      );
      final registry = SyncTableRegistryImpl();
      final transport = LanSyncTransport(
        householdRepository: repo,
        keyStore: FakeHouseholdKeyStore(key),
        changeSource: DriftChangeSource(db: db, registry: registry),
        tombstoneStore: TombstoneStore(db: db, clock: clock),
        codec: SyncBatchCodecImpl(),
        batchApplier: DriftBatchApplier(
          db: db,
          registry: registry,
          changeCapture: ChangeCapture(db: db, clock: clock),
          clock: clock,
        ),
        clock: clock,
        diagnosticLog: log,
      );

      // Use a closed port so connection fails deterministically without broken-pipe races
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = server.port;
      await server.close();

      transport.registerPeer(
        DiscoveredPeer(
          siteId: 'site-bad',
          name: 'Bad Peer',
          address: '127.0.0.1',
          port: closedPort,
        ),
      );

      final res = await transport.syncNow();
      expect(res.isOk, isTrue);
      expect(log.recorded, isNotEmpty);
      expect(log.recorded.any((e) => e.origin.startsWith('sync.lan.')), isTrue);

      transport.dispose();
      repo.dispose();
      await db.close();
    },
  );
}
