import 'package:drift/drift.dart' hide Column, isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/member_ack_store.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/data/lan_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';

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
    batchFactory: SyncBatchFactory(
      db: db,
      registry: registry,
      householdRepository: repo,
      clock: clock,
    ),
    memberAckStore: MemberAckStore(db: db, clock: clock),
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

  test('recovers multiple cached peers with distinct siteIds and reports applied count', () async {
    final key = HouseholdKey(List.generate(32, (i) => i ^ 0x33));
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
    final dbClient = AppDatabase.memory();
    final dbS1 = AppDatabase.memory();
    final dbS2 = AppDatabase.memory();
    addTearDown(dbClient.close);
    addTearDown(dbS1.close);
    addTearDown(dbS2.close);

    final ksClient = FakeHouseholdKeyStore(key);
    final ks1 = FakeHouseholdKeyStore(key);
    final ks2 = FakeHouseholdKeyStore(key);
    final repoClient = DriftHouseholdRepository(
      db: dbClient,
      keyStore: ksClient,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    final repo1 = DriftHouseholdRepository(
      db: dbS1,
      keyStore: ks1,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    final repo2 = DriftHouseholdRepository(
      db: dbS2,
      keyStore: ks2,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );

    final house = (await repoClient.createHousehold(
      name: 'Home',
      deviceName: 'Client',
      sharedAreas: {SyncArea.home},
      key: key,
    )).valueOrNull!;
    final h1 = (await repo1.joinHousehold(
      householdId: house.id,
      householdName: house.name,
      deviceName: 'Server 1',
      sharedAreas: house.sharedAreas,
      key: key,
    )).valueOrNull!;
    final h2 = (await repo2.joinHousehold(
      householdId: house.id,
      householdName: house.name,
      deviceName: 'Server 2',
      sharedAreas: house.sharedAreas,
      key: key,
    )).valueOrNull!;

    final s1 = _buildTransport(dbS1, repo1, ks1, clock);
    final s2 = _buildTransport(dbS2, repo2, ks2, clock);
    final client = _buildTransport(dbClient, repoClient, ksClient, clock);
    addTearDown(s1.dispose);
    addTearDown(s2.dispose);
    addTearDown(client.dispose);

    await Future.wait([s1.start(), s2.start(), client.start()]);

    await dbS2.customStatement(
      "INSERT INTO shopping_lists (id, name, created_at, updated_at) "
      "VALUES ('list_s2', 'Groceries', '2026-12-18T12:00:00Z', '2026-12-18T12:00:00Z');",
    );

    await dbClient.customStatement(
      'INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?);',
      ['sync_peer_${h1.localSiteId}_ip', '127.0.0.1:${s1.serverPort}'],
    );
    await dbClient.customStatement(
      'INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?);',
      ['sync_peer_${h2.localSiteId}_ip', '127.0.0.1:${s2.serverPort}'],
    );

    final res = await client.syncNow();
    expect(res.isOk, isTrue);
    expect(res.valueOrNull!.peersContactedCount, 2);
    expect(res.valueOrNull!.appliedChangesCount, greaterThan(0));
    final recoveredIds = client.peers.map((p) => p.siteId).toSet();
    expect(recoveredIds, containsAll([h1.localSiteId, h2.localSiteId]));
    expect(recoveredIds.contains('cached_peer'), isFalse);
  });
}
