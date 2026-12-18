import 'dart:io';

import 'package:drift/drift.dart' hide Column, isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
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
import '../../fakes/fake_settings_repository.dart';

LanSyncTransport _buildTransport(
  AppDatabase db,
  DriftHouseholdRepository repo,
  FakeHouseholdKeyStore ks,
  FakeClock clock,
) {
  final registry = SyncTableRegistryImpl();
  return LanSyncTransport(
    householdRepository: repo,
    keyStore: ks,
    changeSource: DriftChangeSource(db: db, registry: registry),
    tombstoneStore: TombstoneStore(db: db, clock: clock),
    codec: SyncBatchCodecImpl(),
    batchApplier: DriftBatchApplier(
      db: db,
      registry: registry,
      changeCapture: ChangeCapture(db: db, clock: clock),
      clock: clock,
    ),
    preferredPort: 0,
    clock: clock,
    db: db,
    limits: const SecurityLimits(
      lanPreAuthTimeout: Duration(milliseconds: 500),
      lanReadTimeout: Duration(seconds: 2),
    ),
  );
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('auth failure is not counted as contacted and offline peer does not block others', () async {
    final key = HouseholdKey(List.generate(32, (i) => i ^ 0x33));
    final wrongKey = HouseholdKey(List.generate(32, (i) => i ^ 0xFF));
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
    final dbClient = AppDatabase.memory();
    final dbBad = AppDatabase.memory();
    final dbGood = AppDatabase.memory();
    addTearDown(dbClient.close);
    addTearDown(dbBad.close);
    addTearDown(dbGood.close);

    final ksClient = FakeHouseholdKeyStore(key);
    final ksBad = FakeHouseholdKeyStore(wrongKey);
    final ksGood = FakeHouseholdKeyStore(key);
    final repoClient = DriftHouseholdRepository(
      db: dbClient,
      keyStore: ksClient,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    final repoBad = DriftHouseholdRepository(
      db: dbBad,
      keyStore: ksBad,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    final repoGood = DriftHouseholdRepository(
      db: dbGood,
      keyStore: ksGood,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );

    final house = (await repoClient.createHousehold(
      name: 'Home',
      deviceName: 'Client',
      sharedAreas: {SyncArea.home},
      key: key,
    )).valueOrNull!;
    await repoBad.createHousehold(
      name: 'Other',
      deviceName: 'Bad',
      sharedAreas: {SyncArea.home},
      key: wrongKey,
    );
    await repoGood.joinHousehold(
      householdId: house.id,
      householdName: house.name,
      deviceName: 'Good',
      sharedAreas: house.sharedAreas,
      key: key,
    );

    final badServer = _buildTransport(dbBad, repoBad, ksBad, clock);
    final goodServer = _buildTransport(dbGood, repoGood, ksGood, clock);
    final client = _buildTransport(dbClient, repoClient, ksClient, clock);
    addTearDown(badServer.dispose);
    addTearDown(goodServer.dispose);
    addTearDown(client.dispose);

    await Future.wait([badServer.start(), goodServer.start(), client.start()]);

    final temp = await ServerSocket.bind('127.0.0.1', 0);
    final deadPort = temp.port;
    await temp.close();

    client.registerPeer(
      DiscoveredPeer(siteId: 'offline', address: '127.0.0.1', port: deadPort),
    );
    client.registerPeer(
      DiscoveredPeer(
        siteId: 'bad_auth',
        address: '127.0.0.1',
        port: badServer.serverPort!,
      ),
    );
    client.registerPeer(
      DiscoveredPeer(
        siteId: 'good_peer',
        address: '127.0.0.1',
        port: goodServer.serverPort!,
      ),
    );

    final res = await client.syncNow();
    expect(res.isOk, isTrue);
    expect(res.valueOrNull!.peersContactedCount, 1);
  });
}
