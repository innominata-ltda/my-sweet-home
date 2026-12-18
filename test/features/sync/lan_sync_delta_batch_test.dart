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
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_settings_repository.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('SyncBatchFactory sends only deltas on subsequent LAN syncs', () async {
    final key = HouseholdKey(List.generate(32, (i) => i ^ 0x33));
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
    final registry = SyncTableRegistryImpl();
    final codec = SyncBatchCodecImpl();
    const limits = SecurityLimits(
      lanPreAuthTimeout: Duration(milliseconds: 500),
      lanReadTimeout: Duration(seconds: 2),
    );

    final dbClient = AppDatabase.memory();
    final dbServer = AppDatabase.memory();
    addTearDown(dbClient.close);
    addTearDown(dbServer.close);

    final ksClient = FakeHouseholdKeyStore(key);
    final ksServer = FakeHouseholdKeyStore(key);
    final repoClient = DriftHouseholdRepository(
      db: dbClient,
      keyStore: ksClient,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );
    final repoServer = DriftHouseholdRepository(
      db: dbServer,
      keyStore: ksServer,
      settingsRepository: FakeSettingsRepository(),
      clock: clock,
    );

    final house = (await repoClient.createHousehold(
      name: 'Home',
      deviceName: 'Client',
      sharedAreas: {SyncArea.home},
      key: key,
    )).valueOrNull!;
    final serverHouse = (await repoServer.joinHousehold(
      householdId: house.id,
      householdName: house.name,
      deviceName: 'Server',
      sharedAreas: house.sharedAreas,
      key: key,
    )).valueOrNull!;

    LanSyncTransport build(
      AppDatabase db,
      DriftHouseholdRepository repo,
      FakeHouseholdKeyStore ks,
    ) {
      return LanSyncTransport(
        householdRepository: repo,
        keyStore: ks,
        changeSource: DriftChangeSource(db: db, registry: registry),
        tombstoneStore: TombstoneStore(db: db, clock: clock),
        codec: codec,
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
        limits: limits,
      );
    }

    final server = build(dbServer, repoServer, ksServer);
    final client = build(dbClient, repoClient, ksClient);
    addTearDown(server.dispose);
    addTearDown(client.dispose);

    await Future.wait([server.start(), client.start()]);
    client.registerPeer(
      DiscoveredPeer(
        siteId: serverHouse.localSiteId,
        address: '127.0.0.1',
        port: server.serverPort!,
      ),
    );

    await dbClient.customStatement(
      "INSERT INTO shopping_lists (id, name, created_at, updated_at) "
      "VALUES ('list_1', 'List 1', '2026-12-18T12:00:00Z', '2026-12-18T12:00:00Z');",
    );

    final first = await client.syncNow();
    expect(first.isOk, isTrue);
    final firstSent = first.valueOrNull!.sentChangesCount;
    expect(firstSent, greaterThan(0));

    final second = await client.syncNow();
    expect(second.isOk, isTrue);
    expect(second.valueOrNull!.sentChangesCount, 0);

    clock.advance(const Duration(seconds: 1));
    await dbClient.customStatement(
      "INSERT INTO shopping_lists (id, name, created_at, updated_at) "
      "VALUES ('list_2', 'List 2', '2026-12-18T12:00:01Z', '2026-12-18T12:00:01Z');",
    );

    final third = await client.syncNow();
    expect(third.isOk, isTrue);
    expect(third.valueOrNull!.sentChangesCount, greaterThan(0));
    expect(third.valueOrNull!.sentChangesCount, lessThan(firstSent + 1));
  });
}
