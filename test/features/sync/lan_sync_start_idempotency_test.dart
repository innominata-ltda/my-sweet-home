import 'package:drift/drift.dart' hide Column, isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/data/lan_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_lan_peer_discovery.dart';
import '../../fakes/fake_settings_repository.dart';

class _CountingLanPeerDiscovery extends FakeLanPeerDiscovery {
  int startCount = 0;
  int stopCount = 0;

  @override
  Future<Result<void, Failure>> start({
    required int port,
    required String advertisedTag,
  }) async {
    startCount++;
    return super.start(port: port, advertisedTag: advertisedTag);
  }

  @override
  Future<Result<void, Failure>> stop() async {
    stopCount++;
    return super.stop();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('LanSyncTransport.start() is idempotent for same household and tag, preserving peers', () async {
    final sharedKey = HouseholdKey(List.generate(32, (i) => i ^ 0x33));
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
    final registry = SyncTableRegistryImpl();
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final keyStore = FakeHouseholdKeyStore(sharedKey);
    final repo = DriftHouseholdRepository(
      db: db,
      keyStore: keyStore,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    await repo.createHousehold(
      name: 'Home',
      deviceName: 'Phone A',
      sharedAreas: const {},
      key: sharedKey,
    );
    final discovery = _CountingLanPeerDiscovery();
    addTearDown(discovery.dispose);
    final transport = LanSyncTransport(
      householdRepository: repo,
      keyStore: keyStore,
      changeSource: DriftChangeSource(db: db, registry: registry),
      tombstoneStore: TombstoneStore(db: db, clock: clock),
      codec: SyncBatchCodecImpl(),
      batchApplier: DriftBatchApplier(
        db: db,
        registry: registry,
        changeCapture: ChangeCapture(db: db, clock: clock),
        clock: clock,
      ),
      peerDiscovery: discovery,
      preferredPort: 0,
      clock: clock,
      db: db,
      limits: const SecurityLimits(),
    );
    addTearDown(transport.dispose);

    await transport.start();
    transport.registerPeer(
      const DiscoveredPeer(
        siteId: 'peer_1',
        name: 'Peer 1',
        address: '192.168.1.20',
        port: 42424,
      ),
    );

    await Future.wait([
      transport.start(),
      transport.start(),
      transport.start(),
    ]);

    expect(discovery.startCount, 1);
    expect(discovery.stopCount, 0);
    expect(transport.peers.map((p) => p.siteId), ['peer_1']);

    clock.advance(const Duration(days: 1));
    await transport.start();
    expect(discovery.startCount, 2);

    await transport.stop();
    await transport.start();
    expect(discovery.startCount, 3);
  });
}
