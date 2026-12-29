import 'dart:async';

import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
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
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_settings_repository.dart';
import '../../fakes/sequential_id_generator.dart';

class DeleteTestNode {
  DeleteTestNode({
    required this.db,
    required this.clock,
    required this.idGen,
    required this.capture,
    required this.tombstones,
    required this.applier,
    required this.factory,
    required this.repo,
    required this.transport,
    required this.trashPolicy,
  });

  final AppDatabase db;
  final FakeClock clock;
  final SequentialIdGenerator idGen;
  final ChangeCapture capture;
  final TombstoneStore tombstones;
  final DriftBatchApplier applier;
  final SyncBatchFactory factory;
  final DriftHouseholdRepository repo;
  final LanSyncTransport transport;
  final DriftTrashPolicy trashPolicy;

  Future<void> dispose() async {
    transport.dispose();
    applier.dispose();
    await db.close();
  }
}

Future<DeleteTestNode> createDeleteTestNode({
  required HouseholdKey key,
  required FakeClock clock,
  required String sitePrefix,
  String? existingHouseholdId,
  String? existingHouseholdName,
  Set<SyncArea> sharedAreas = const {
    SyncArea.catalog,
    SyncArea.home,
    SyncArea.finance,
  },
}) async {
  final db = AppDatabase.memory();
  final idGen = SequentialIdGenerator(prefix: sitePrefix);
  final registry = SyncTableRegistryImpl();
  final keyStore = FakeHouseholdKeyStore(key);
  final repo = DriftHouseholdRepository(
    db: db,
    keyStore: keyStore,
    settingsRepository: FakeSettingsRepository(),
    clock: clock,
    idGenerator: idGen,
  );
  if (existingHouseholdId == null) {
    await repo.createHousehold(
      name: existingHouseholdName ?? 'Household',
      deviceName: sitePrefix,
      sharedAreas: sharedAreas,
      key: key,
    );
  } else {
    await repo.joinHousehold(
      householdId: existingHouseholdId,
      householdName: existingHouseholdName ?? 'Household',
      deviceName: sitePrefix,
      sharedAreas: sharedAreas,
      key: key,
    );
  }
  final capture = ChangeCapture(db: db, clock: clock);
  final changeSource = DriftChangeSource(db: db, registry: registry);
  final tombstones = TombstoneStore(db: db, clock: clock);
  final applier = DriftBatchApplier(
    db: db,
    registry: registry,
    changeCapture: capture,
    clock: clock,
  );
  final factory = SyncBatchFactory(
    db: db,
    changeSource: changeSource,
    tombstoneStore: tombstones,
    registry: registry,
    householdRepository: repo,
    clock: clock,
  );
  final transport = LanSyncTransport(
    householdRepository: repo,
    keyStore: keyStore,
    changeSource: changeSource,
    tombstoneStore: tombstones,
    codec: SyncBatchCodecImpl(),
    batchApplier: applier,
    batchFactory: factory,
    memberAckStore: MemberAckStore(db: db, clock: clock),
    preferredPort: 0,
    clock: clock,
    db: db,
    limits: const SecurityLimits(
      lanPreAuthTimeout: Duration(milliseconds: 500),
      lanReadTimeout: Duration(seconds: 2),
    ),
  );
  return DeleteTestNode(
    db: db,
    clock: clock,
    idGen: idGen,
    capture: capture,
    tombstones: tombstones,
    applier: applier,
    factory: factory,
    repo: repo,
    transport: transport,
    trashPolicy: DriftTrashPolicy(db: db, clock: clock),
  );
}

Future<void> seedDeleteTestCatalog(AppDatabase db) async {
  await db
      .into(db.categories)
      .insert(
        CategoriesCompanion.insert(
          id: 'cat-general',
          name: 'General',
          kind: 'both',
          iconKey: 'cart',
        ),
        mode: InsertMode.insertOrIgnore,
      );
  await db
      .into(db.products)
      .insert(
        ProductsCompanion.insert(
          id: 'prod-milk',
          canonicalName: 'Milk',
          categoryId: const Value('cat-general'),
          defaultUnit: 'l',
        ),
        mode: InsertMode.insertOrIgnore,
      );
}

class NoopSyncTransport implements SyncTransportPort {
  @override
  Future<Result<void, Failure>> start() async => const Ok(null);

  @override
  Future<Result<void, Failure>> stop() async => const Ok(null);

  @override
  Future<Result<SyncReport, Failure>> syncNow() async => const Ok(SyncReport());

  @override
  Stream<List<DiscoveredPeer>> watchPeers() => const Stream.empty();
}
