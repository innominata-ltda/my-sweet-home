import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/applied_bundle_ledger.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/data/remote_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_cloud_storage_port.dart';
import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_settings_repository.dart';

class _InMemoryDiagnosticLog implements DiagnosticLogPort {
  final List<DiagnosticEntry> recorded = [];

  @override
  Future<void> record(DiagnosticEntry entry) async => recorded.add(entry);

  @override
  Future<List<DiagnosticEntry>> entries() async => List.unmodifiable(recorded);

  @override
  Future<void> wipe() async => recorded.clear();
}

void main() {
  group('T-17 / RF-127 — Asynchronous Remote Transport (ADR-0011, CA-8.1, CA-8.2)', () {
    late AppDatabase dbA;
    late AppDatabase dbB;
    late FakeHouseholdKeyStore keyStoreA;
    late FakeHouseholdKeyStore keyStoreB;
    late FakeSettingsRepository settingsRepoA;
    late FakeSettingsRepository settingsRepoB;
    late FakeClock clock;
    late SyncTableRegistry registry;
    late SyncBatchCodecImpl codec;
    late HouseholdKey sharedKey;
    late FakeCloudStoragePort cloudMailbox;

    late DriftHouseholdRepository repoA;
    late DriftHouseholdRepository repoB;
    late RemoteSyncTransport transportA;
    late RemoteSyncTransport transportB;

    setUp(() async {
      dbA = AppDatabase.memory();
      dbB = AppDatabase.memory();
      clock = FakeClock(DateTime.utc(2026, 3, 15, 10, 0));
      registry = SyncTableRegistryImpl();
      codec = SyncBatchCodecImpl();
      sharedKey = HouseholdKey(List.generate(32, (i) => i));
      cloudMailbox = FakeCloudStoragePort();

      keyStoreA = FakeHouseholdKeyStore(sharedKey);
      keyStoreB = FakeHouseholdKeyStore(sharedKey);
      settingsRepoA = FakeSettingsRepository(householdSyncRemoteAllowed: true);
      settingsRepoB = FakeSettingsRepository(householdSyncRemoteAllowed: true);

      repoA = DriftHouseholdRepository(
        db: dbA,
        keyStore: keyStoreA,
        settingsRepository: settingsRepoA,
        clock: clock,
      );

      repoB = DriftHouseholdRepository(
        db: dbB,
        keyStore: keyStoreB,
        settingsRepository: settingsRepoB,
        clock: clock,
      );

      final houseA = (await repoA.createHousehold(
        name: 'Casa Compartilhada',
        deviceName: 'Aparelho A',
        sharedAreas: {SyncArea.home, SyncArea.finance},
        key: sharedKey,
      )).valueOrNull!;

      await dbB
          .into(dbB.syncHouseholds)
          .insert(
            SyncHouseholdsCompanion.insert(
              id: houseA.id,
              name: 'Casa Compartilhada',
              localSiteId: 'site-device-b',
              sharedAreas: 'catalog,home,finance',
              createdAt: clock.nowUtc().toIso8601String(),
              joinedAt: clock.nowUtc().toIso8601String(),
              active: const Value(true),
            ),
          );
      await keyStoreB.write(sharedKey);

      transportA = RemoteSyncTransport(
        householdRepository: repoA,
        keyStore: keyStoreA,
        changeSource: DriftChangeSource(db: dbA, registry: registry),
        tombstoneStore: TombstoneStore(db: dbA, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: dbA,
          registry: registry,
          changeCapture: ChangeCapture(db: dbA, clock: clock),
          clock: clock,
        ),
        settingsRepository: settingsRepoA,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      transportB = RemoteSyncTransport(
        householdRepository: repoB,
        keyStore: keyStoreB,
        changeSource: DriftChangeSource(db: dbB, registry: registry),
        tombstoneStore: TombstoneStore(db: dbB, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: dbB,
          registry: registry,
          changeCapture: ChangeCapture(db: dbB, clock: clock),
          clock: clock,
        ),
        settingsRepository: settingsRepoB,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );
    });

    tearDown(() async {
      await dbA.close();
      await dbB.close();
    });

    test(
      'start, stop and watchPeers behave as static async transport',
      () async {
        expect((await transportA.start()).isOk, isTrue);
        expect((await transportA.stop()).isOk, isTrue);
        expect(await transportA.watchPeers().first, isEmpty);
      },
    );

    test(
      'CA-8.1: consentimento negado impede qualquer tráfego com a nuvem',
      () async {
        settingsRepoA.householdSyncRemoteAllowed = false;

        final res = await transportA.syncNow();
        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<PermissionFailure>());

        expect(cloudMailbox.uploadCallCount, 0);
        expect(cloudMailbox.downloadCallCount, 0);
        expect(cloudMailbox.listCallCount, 0);
      },
    );

    test('without active household does not execute undue sync', () async {
      final emptyDb = AppDatabase.memory();
      addTearDown(emptyDb.close);
      final emptyRepo = DriftHouseholdRepository(
        db: emptyDb,
        keyStore: FakeHouseholdKeyStore(null),
        settingsRepository: settingsRepoA,
        clock: clock,
      );

      final emptyTransport = RemoteSyncTransport(
        householdRepository: emptyRepo,
        keyStore: FakeHouseholdKeyStore(null),
        changeSource: DriftChangeSource(db: emptyDb, registry: registry),
        tombstoneStore: TombstoneStore(db: emptyDb, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: emptyDb,
          registry: registry,
          changeCapture: ChangeCapture(db: emptyDb, clock: clock),
          clock: clock,
        ),
        settingsRepository: settingsRepoA,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      final report = await emptyTransport.syncNow();
      expect(report.isOk, isTrue);
      expect(report.valueOrNull!.sentChangesCount, 0);
    });

    test(
      'with active household but no key in keystore returns HouseholdFailure',
      () async {
        final missingKeyStore = FakeHouseholdKeyStore(null);
        final missingKeyTransport = RemoteSyncTransport(
          householdRepository: repoA,
          keyStore: missingKeyStore,
          changeSource: DriftChangeSource(db: dbA, registry: registry),
          tombstoneStore: TombstoneStore(db: dbA, clock: clock),
          codec: codec,
          batchApplier: DriftBatchApplier(
            db: dbA,
            registry: registry,
            changeCapture: ChangeCapture(db: dbA, clock: clock),
            clock: clock,
          ),
          settingsRepository: settingsRepoA,
          cloudStoragePort: cloudMailbox,
          clock: clock,
        );

        final res = await missingKeyTransport.syncNow();
        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<HouseholdFailure>());
      },
    );

    test('irrelevant and own files are ignored while corrupted remote batch returns Err', () async {
      final houseA = (await repoA.getHousehold()).valueOrNull!;
      // 1. File from another household or invalid extension
      cloudMailbox.remoteFiles['sync_outra-casa_site1_123.syncbatch'] = 'blob';
      cloudMailbox.remoteFiles['sync_${houseA.id}_site1_123.txt'] = 'ignorado';
      // 2. Own device file
      cloudMailbox
              .remoteFiles['sync_${houseA.id}_${houseA.localSiteId}_123.syncbatch'] =
          'ignorado';
      final okReport = await transportA.syncNow();
      expect(okReport.isOk, isTrue);
      expect(okReport.valueOrNull!.appliedChangesCount, 0);

      // 3. Other device file with invalid content (non-base64)
      cloudMailbox
              .remoteFiles['sync_${houseA.id}_site-device-outro_123.syncbatch'] =
          'invalid-base64!';

      final errReport = await transportA.syncNow();
      expect(errReport.isErr, isTrue);
    });

    test('CA-8.2: A modifies data offline and uploads; 1h later B opens and receives all asynchronously', () async {
      // 1. Aparelho A cadastra uma tarefa na casa
      await dbA
          .into(dbA.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'task-remota-1',
              title: 'Trocar filtro de água',
              createdAt: Value(clock.nowUtc().toIso8601String()),
              updatedAt: Value(clock.nowUtc().toIso8601String()),
            ),
          );

      // 2. Aparelho A sincroniza para a caixa postal na nuvem
      final reportA = await transportA.syncNow();
      expect(reportA.isOk, isTrue);
      expect(reportA.valueOrNull!.sentChangesCount, greaterThanOrEqualTo(1));

      // Verify file was saved encrypted in storage
      expect(cloudMailbox.remoteFiles, isNotEmpty);
      final remoteFileName = cloudMailbox.remoteFiles.keys.first;
      expect(remoteFileName, contains('.syncbatch'));

      // 3. Simulates closing app A (A offline) and 1 hour advance
      clock.advance(const Duration(hours: 1));

      // 4. Aparelho B abre o app em outra rede e executa syncNow()
      final reportB = await transportB.syncNow();
      expect(reportB.isOk, isTrue);
      expect(reportB.valueOrNull!.appliedChangesCount, greaterThanOrEqualTo(1));

      // 5. Verifica que B recebeu a tarefa sem que A estivesse online simultaneamente
      final taskOnB = await (dbB.select(
        dbB.tasks,
      )..where((t) => t.id.equals('task-remota-1'))).getSingleOrNull();

      expect(taskOnB, isNotNull);
      expect(taskOnB!.title, 'Trocar filtro de água');
    });

    test(
      'T-B02: falha em uploadBackup propaga o erro e não reporta sucesso falso',
      () async {
        await dbA
            .into(dbA.tasks)
            .insert(
              TasksCompanion.insert(
                id: 'task-upload-fail',
                title: 'Tarefa que vai falhar upload',
                createdAt: Value(clock.nowUtc().toIso8601String()),
                updatedAt: Value(clock.nowUtc().toIso8601String()),
              ),
            );

        cloudMailbox.shouldFail = true;

        final res = await transportA.syncNow();
        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<NetworkFailure>());
      },
    );

    test(
      'T-B02: failure in listBackups propagates error without silencing',
      () async {
        settingsRepoA.memberAnnounced = true;
        cloudMailbox.shouldFail = true;

        final res = await transportA.syncNow();
        expect(res.isErr, isTrue);
        expect(res.failureOrNull, isA<NetworkFailure>());
      },
    );

    test('T-B02: peersContactedCount is 0 when no batch from another device is received', () async {
      // Nenhum arquivo no storage
      cloudMailbox.remoteFiles.clear();

      final report = await transportA.syncNow();
      expect(report.isOk, isTrue);
      expect(report.valueOrNull!.peersContactedCount, 0);
    });

    test('skips redundant downloads via AppliedBundleLedger and prunes superseded own batches', () async {
      const sharedFolder = 'shared-drive-folder-1';
      await settingsRepoA.setRemoteSyncFolderId(sharedFolder);
      await settingsRepoB.setRemoteSyncFolderId(sharedFolder);

      final diagB = _InMemoryDiagnosticLog();
      final ledgerB = AppliedBundleLedger(dbB);
      final ledgerA = AppliedBundleLedger(dbA);

      final wiredA = RemoteSyncTransport(
        householdRepository: repoA,
        keyStore: keyStoreA,
        changeSource: DriftChangeSource(db: dbA, registry: registry),
        tombstoneStore: TombstoneStore(db: dbA, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: dbA,
          registry: registry,
          changeCapture: ChangeCapture(db: dbA, clock: clock),
          clock: clock,
        ),
        batchFactory: SyncBatchFactory(
          db: dbA,
          householdRepository: repoA,
          clock: clock,
        ),
        appliedBundleLedger: ledgerA,
        settingsRepository: settingsRepoA,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      final wiredB = RemoteSyncTransport(
        householdRepository: repoB,
        keyStore: keyStoreB,
        changeSource: DriftChangeSource(db: dbB, registry: registry),
        tombstoneStore: TombstoneStore(db: dbB, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: dbB,
          registry: registry,
          changeCapture: ChangeCapture(db: dbB, clock: clock),
          clock: clock,
        ),
        batchFactory: SyncBatchFactory(
          db: dbB,
          householdRepository: repoB,
          clock: clock,
        ),
        appliedBundleLedger: ledgerB,
        diagnosticLog: diagB,
        settingsRepository: settingsRepoB,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      // A creates task 1 and syncs -> uploads batch 1 into sharedFolder
      await dbA
          .into(dbA.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'shared-task-1',
              title: 'Task 1',
              createdAt: Value(clock.nowUtc().toIso8601String()),
              updatedAt: Value(clock.nowUtc().toIso8601String()),
            ),
          );

      final resA1 = await wiredA.syncNow();
      expect(resA1.isOk, isTrue);
      expect(cloudMailbox.folderFiles[sharedFolder]?.length, 1);

      // B syncs twice: 1st downloads once, 2nd skips download (0 redundant downloads)
      final resB1 = await wiredB.syncNow();
      expect(resB1.isOk, isTrue);
      expect(resB1.valueOrNull!.appliedChangesCount, greaterThanOrEqualTo(1));
      expect(cloudMailbox.downloadCallCount, 1);

      final resB2 = await wiredB.syncNow();
      expect(resB2.isOk, isTrue);
      expect(cloudMailbox.downloadCallCount, 1);

      // A creates task 2 later and syncs -> uploads batch 2 and prunes batch 1
      clock.advance(const Duration(minutes: 5));
      await dbA
          .into(dbA.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'shared-task-2',
              title: 'Task 2',
              createdAt: Value(clock.nowUtc().toIso8601String()),
              updatedAt: Value(clock.nowUtc().toIso8601String()),
            ),
          );

      final resA2 = await wiredA.syncNow();
      expect(resA2.isOk, isTrue);
      expect(cloudMailbox.deleteCallCount, 1);
      final houseA = (await repoA.getHousehold()).valueOrNull!;
      final ownFilesA = cloudMailbox.folderFiles[sharedFolder]!.keys
          .where((k) => k.contains(houseA.localSiteId))
          .toList();
      expect(ownFilesA.length, 1);
    });

    test('fault injection: corrupted remote batch and partial delete failure log diagnostics without crashing', () async {
      final diagA = _InMemoryDiagnosticLog();
      final houseA = (await repoA.getHousehold()).valueOrNull!;
      final wiredA = RemoteSyncTransport(
        householdRepository: repoA,
        keyStore: keyStoreA,
        changeSource: DriftChangeSource(db: dbA, registry: registry),
        tombstoneStore: TombstoneStore(db: dbA, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: dbA,
          registry: registry,
          changeCapture: ChangeCapture(db: dbA, clock: clock),
          clock: clock,
        ),
        appliedBundleLedger: AppliedBundleLedger(dbA),
        diagnosticLog: diagA,
        settingsRepository: settingsRepoA,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      // Seed an old own batch + a corrupted remote batch
      cloudMailbox
              .remoteFiles['sync_${houseA.id}_${houseA.localSiteId}_100.syncbatch'] =
          'old-own';
      cloudMailbox.remoteFiles['sync_${houseA.id}_other-site_200.syncbatch'] =
          'not-valid-base64!!!';
      cloudMailbox.shouldFailDelete = true;

      await dbA
          .into(dbA.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'task-fault-1',
              title: 'Fault test',
              createdAt: Value(clock.nowUtc().toIso8601String()),
              updatedAt: Value(clock.nowUtc().toIso8601String()),
            ),
          );

      final res = await wiredA.syncNow();
      expect(res.isErr, isTrue);
      expect(
        diagA.recorded.map((e) => e.origin),
        contains('sync.remote.prune'),
      );
      expect(
        diagA.recorded.map((e) => e.origin),
        contains('sync.remote.apply'),
      );
    });

    test('joined device with zero edits sends one-time presence batch and owner emits it', () async {
      final houseA = (await repoA.getHousehold()).valueOrNull!;
      final joinDb = AppDatabase.memory();
      addTearDown(joinDb.close);
      final joinKeyStore = FakeHouseholdKeyStore();
      final joinSettings = FakeSettingsRepository(
        householdSyncRemoteAllowed: true,
        memberAnnounced: true,
      );
      final joinRepo = DriftHouseholdRepository(
        db: joinDb,
        keyStore: joinKeyStore,
        settingsRepository: joinSettings,
        clock: clock,
      );

      final joinedRes = await joinRepo.joinHousehold(
        householdId: houseA.id,
        householdName: houseA.name,
        deviceName: 'Phone B',
        sharedAreas: houseA.sharedAreas,
        key: sharedKey,
      );
      expect(joinedRes.isOk, isTrue);
      expect(await joinSettings.isMemberAnnounced(), isFalse);
      final houseB = joinedRes.valueOrNull!;

      final joinTransport = RemoteSyncTransport(
        householdRepository: joinRepo,
        keyStore: joinKeyStore,
        changeSource: DriftChangeSource(db: joinDb, registry: registry),
        tombstoneStore: TombstoneStore(db: joinDb, clock: clock),
        codec: codec,
        batchApplier: DriftBatchApplier(
          db: joinDb,
          registry: registry,
          changeCapture: ChangeCapture(db: joinDb, clock: clock),
          clock: clock,
        ),
        settingsRepository: joinSettings,
        cloudStoragePort: cloudMailbox,
        clock: clock,
      );

      // First empty sync uploads a one-time presence batch
      final firstB = await joinTransport.syncNow();
      expect(firstB.isOk, isTrue);
      expect(cloudMailbox.uploadCallCount, 1);
      expect(await joinSettings.isMemberAnnounced(), isTrue);

      // Second empty sync must not upload again
      final secondB = await joinTransport.syncNow();
      expect(secondB.isOk, isTrue);
      expect(cloudMailbox.uploadCallCount, 1);

      // Owner syncs and stream provider emits Phone B with lastSeenAt
      clock.advance(const Duration(minutes: 5));
      final seenAt = clock.nowUtc();
      final container = ProviderContainer(
        overrides: [householdRepositoryProvider.overrideWithValue(repoA)],
      );
      addTearDown(container.dispose);

      final emitted = <List<Member>>[];
      final sub = container.listen(householdMembersStreamProvider, (_, next) {
        final value = next.value;
        if (value != null) emitted.add(value);
      }, fireImmediately: true);
      addTearDown(sub.close);

      final syncA = await transportA.syncNow();
      expect(syncA.isOk, isTrue);
      await pumpEventQueue();

      expect(
        emitted.any(
          (list) => list.any(
            (m) =>
                m.siteId == houseB.localSiteId &&
                m.name == 'Phone B' &&
                m.lastSeenAt == seenAt,
          ),
        ),
        isTrue,
      );
    });

    test(
      'factory populates fromDeviceName via repository and DB fallback',
      () async {
        final houseA = (await repoA.getHousehold()).valueOrNull!;
        final factoryWithRepo = SyncBatchFactory(
          db: dbA,
          householdRepository: repoA,
          clock: clock,
        );
        final batchRepo = (await factoryWithRepo.forRecipient(null))
            .valueOrNull!;
        expect(batchRepo.fromDeviceName, 'Aparelho A');

        final factoryDbOnly = SyncBatchFactory(db: dbA, clock: clock);
        final batchDb = (await factoryDbOnly.forRecipient(null)).valueOrNull!;
        expect(batchDb.fromDeviceName, 'Aparelho A');

        final joinDb = AppDatabase.memory();
        addTearDown(joinDb.close);
        final joinSettings = FakeSettingsRepository(
          householdSyncRemoteAllowed: true,
        );
        final joinKeyStore = FakeHouseholdKeyStore(sharedKey);
        final joinRepo = DriftHouseholdRepository(
          db: joinDb,
          keyStore: joinKeyStore,
          settingsRepository: joinSettings,
          clock: clock,
        );
        await joinRepo.joinHousehold(
          householdId: houseA.id,
          householdName: houseA.name,
          deviceName: 'Tablet B',
          sharedAreas: houseA.sharedAreas,
          key: sharedKey,
        );

        final wiredB = RemoteSyncTransport(
          householdRepository: joinRepo,
          keyStore: joinKeyStore,
          changeSource: DriftChangeSource(db: joinDb, registry: registry),
          tombstoneStore: TombstoneStore(db: joinDb, clock: clock),
          codec: codec,
          batchApplier: DriftBatchApplier(
            db: joinDb,
            registry: registry,
            changeCapture: ChangeCapture(db: joinDb, clock: clock),
            clock: clock,
          ),
          batchFactory: SyncBatchFactory(
            db: joinDb,
            householdRepository: joinRepo,
            clock: clock,
          ),
          settingsRepository: joinSettings,
          cloudStoragePort: cloudMailbox,
          clock: clock,
        );

        expect((await wiredB.syncNow()).isOk, isTrue);
        expect((await transportA.syncNow()).isOk, isTrue);
        final membersA = (await repoA.getMembers()).valueOrNull!;
        expect(membersA.any((m) => m.name == 'Tablet B'), isTrue);
      },
    );

    test('fault injection: missing fromDeviceName falls back and failed upload keeps flag false', () async {
      final houseA = (await repoA.getHousehold()).valueOrNull!;
      final legacyBatch = SyncBatch(
        householdId: houseA.id,
        fromSiteId: 'legacy-peer-1',
        senderVector: VersionVector.empty,
      );
      final sealed = (await codec.seal(legacyBatch, sharedKey)).valueOrNull!;
      cloudMailbox
              .remoteFiles['sync_${houseA.id}_legacy-peer-1_100.syncbatch'] =
          base64Encode(sealed);

      final syncRes = await transportA.syncNow();
      expect(syncRes.isOk, isTrue);
      final legacyMember = (await repoA.getMembers()).valueOrNull!.firstWhere(
        (m) => m.siteId == 'legacy-peer-1',
      );
      expect(legacyMember.name, 'Aparelho Conectado');
      expect(legacyMember.lastSeenAt, clock.nowUtc());

      // Failed presence upload must not mark memberAnnounced true
      settingsRepoB.memberAnnounced = false;
      cloudMailbox.shouldFail = true;
      final failedRes = await transportB.syncNow();
      expect(failedRes.isErr, isTrue);
      expect(await settingsRepoB.isMemberAnnounced(), isFalse);
    });
  });
}
