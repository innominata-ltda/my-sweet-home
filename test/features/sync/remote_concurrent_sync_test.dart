import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/column_version.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/applied_bundle_ledger.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/data/remote_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_cloud_storage_port.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_settings_repository.dart';

class _TrackingCloudPort extends FakeCloudStoragePort {
  _TrackingCloudPort({required this.delay, this.failingFiles = const {}});

  final Duration delay;
  final Set<String> failingFiles;
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<Result<String, Failure>> downloadBackup({
    required String fileName,
    String? folderId,
  }) async {
    inFlight++;
    maxInFlight = math.max(maxInFlight, inFlight);
    try {
      await Future<void>.delayed(delay);
      if (failingFiles.contains(fileName)) {
        return const Err(NetworkFailure(isOffline: false));
      }
      return await super.downloadBackup(fileName: fileName, folderId: folderId);
    } finally {
      inFlight--;
    }
  }
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late HouseholdKey key;
  late SyncBatchCodecImpl codec;
  late Household household;
  late DriftHouseholdRepository repo;

  setUp(() async {
    db = AppDatabase.memory();
    clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
    key = HouseholdKey(List.generate(32, (i) => i));
    codec = SyncBatchCodecImpl();
    final keyStore = FakeHouseholdKeyStore(key);
    final settings = FakeSettingsRepository(householdSyncRemoteAllowed: true);
    repo = DriftHouseholdRepository(
      db: db,
      keyStore: keyStore,
      settingsRepository: settings,
      clock: clock,
    );
    household = (await repo.createHousehold(
      name: 'Casa',
      deviceName: 'Owner',
      sharedAreas: {SyncArea.catalog, SyncArea.home, SyncArea.finance},
      key: key,
    )).valueOrNull!;
  });

  tearDown(() async => db.close());

  Future<String> sealTaskBatch(String siteId, String taskId) async {
    final hlc = Hlc(
      millis: clock.nowUtc().millisecondsSinceEpoch,
      counter: 0,
      siteId: siteId,
    );
    final batch = SyncBatch(
      householdId: household.id,
      fromSiteId: siteId,
      fromDeviceName: 'Peer $siteId',
      senderVector: VersionVector({siteId: hlc}),
      changes: [
        ColumnVersion(
          table: 'tasks',
          rowId: taskId,
          column: 'title',
          hlc: hlc,
          value: 'Task $taskId',
        ),
        ColumnVersion(
          table: 'tasks',
          rowId: taskId,
          column: 'is_completed',
          hlc: hlc,
          value: 0,
        ),
      ],
    );
    return base64Encode((await codec.seal(batch, key)).valueOrNull!);
  }

  RemoteSyncTransport buildTransport(_TrackingCloudPort cloud) {
    final registry = SyncTableRegistryImpl();
    final settings = FakeSettingsRepository(householdSyncRemoteAllowed: true)
      ..setMemberAnnounced(true);
    return RemoteSyncTransport(
      householdRepository: repo,
      keyStore: FakeHouseholdKeyStore(key),
      changeSource: DriftChangeSource(db: db, registry: registry),
      tombstoneStore: TombstoneStore(db: db, clock: clock),
      codec: codec,
      batchApplier: DriftBatchApplier(
        db: db,
        registry: registry,
        changeCapture: ChangeCapture(db: db, clock: clock),
        clock: clock,
      ),
      appliedBundleLedger: AppliedBundleLedger(db),
      settingsRepository: settings,
      cloudStoragePort: cloud,
      clock: clock,
    );
  }

  test('downloads 5 batches with max concurrency bounded to 3', () async {
    final cloud = _TrackingCloudPort(delay: const Duration(milliseconds: 60));
    for (var i = 1; i <= 5; i++) {
      cloud.remoteFiles['sync_${household.id}_peer${i}_$i.syncbatch'] =
          await sealTaskBatch('peer$i', 't_$i');
    }
    final transport = buildTransport(cloud);
    final phases = <HouseholdSyncPhase>[];

    final res = await transport.syncNow(onPhaseChanged: phases.add);
    expect(res.isOk, isTrue);
    expect(cloud.maxInFlight, inInclusiveRange(2, 3));
    expect(res.valueOrNull!.appliedByTable, {'tasks': 10});
    expect(phases, contains(HouseholdSyncPhase.connecting));
    expect(phases, contains(HouseholdSyncPhase.receiving));
  });

  test('partial download failure still applies valid batches', () async {
    final badName = 'sync_${household.id}_peer2_2.syncbatch';
    final cloud = _TrackingCloudPort(
      delay: const Duration(milliseconds: 80),
      failingFiles: {badName},
    );
    for (var i = 1; i <= 3; i++) {
      cloud.remoteFiles['sync_${household.id}_peer${i}_$i.syncbatch'] =
          await sealTaskBatch('peer$i', 't_$i');
    }
    final transport = buildTransport(cloud);

    final sw = Stopwatch()..start();
    final res = await transport.syncNow();
    sw.stop();

    expect(res.isOk, isTrue);
    expect(sw.elapsedMilliseconds, lessThan(200));
    expect(res.valueOrNull!.appliedByTable, {'tasks': 4});
    expect(res.valueOrNull!.peersContactedCount, 2);
  });
}
