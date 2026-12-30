import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/features/sync/data/calendar_owner_guard.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_settings_repository.dart';

void main() {
  late AppDatabase db;
  late DriftHouseholdRepository repo;
  final key = HouseholdKey(Uint8List.fromList(List.filled(32, 3)));

  setUp(() {
    db = AppDatabase.memory();
    repo = DriftHouseholdRepository(
      db: db,
      keyStore: FakeHouseholdKeyStore(),
      settingsRepository: FakeSettingsRepository(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'leaveHousehold suppresses triggers and clears all sync metadata',
    () async {
      final created = await repo.createHousehold(
        name: 'Home',
        deviceName: 'Phone',
        sharedAreas: {SyncArea.tasks, SyncArea.recipes},
        key: key,
      );
      final household = created.valueOrNull!;

      await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'task-1',
              title: 'Task',
              createdAt: const Value('2026-10-15T10:00:00.000Z'),
              updatedAt: const Value('2026-10-15T10:00:00.000Z'),
            ),
          );
      await db.customStatement(
        'INSERT INTO sync_member_acks '
        '(household_id, member_site_id, origin_site_id, hlc, updated_at) '
        "VALUES (?, 'site-b', ?, '2026-10-15T10:00:00.000Z:00001:site-a', "
        "'2026-10-15T10:00:00.000Z');",
        [household.id, household.localSiteId],
      );
      await db.customStatement(
        'INSERT INTO sync_applied_bundles (digest, applied_at) VALUES '
        "('bundle-1', '2026-10-15T10:00:00.000Z');",
      );
      await db.customStatement(
        'INSERT INTO sync_compaction_horizon '
        '(household_id, origin_site_id, hlc) VALUES '
        "(?, ?, '2026-10-15T10:00:00.000Z:00001:site-a');",
        [household.id, household.localSiteId],
      );
      await db
          .into(db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: CalendarOwnerGuard.settingKey,
              value: household.localSiteId,
            ),
          );

      final leaveRes = await repo.leaveHousehold(keepCopy: false);
      expect(leaveRes.isOk, isTrue);

      for (final table in [
        'sync_column_versions',
        'sync_peer_vectors',
        'sync_row_tombstones',
        'sync_member_acks',
        'sync_applied_bundles',
        'sync_compaction_horizon',
      ]) {
        final row = await db
            .customSelect('SELECT COUNT(*) AS c FROM $table')
            .getSingle();
        expect(row.read<int>('c'), 0, reason: '$table should be empty');
      }

      final calOwner =
          await (db.select(db.settings)
                ..where((t) => t.key.equals(CalendarOwnerGuard.settingKey)))
              .getSingleOrNull();
      expect(calOwner, isNull);
    },
  );

  test(
    'upsertMember scopes by householdId and keeps removed members inactive',
    () async {
      final created = await repo.createHousehold(
        name: 'Home',
        deviceName: 'Phone',
        sharedAreas: {SyncArea.tasks},
        key: key,
      );
      final household = created.valueOrNull!;

      await db.customStatement(
        'INSERT INTO sync_household '
        '(id, name, local_site_id, shared_areas, created_at, joined_at, active) '
        "VALUES ('other-hh', 'Other', 'site-other', 'tasks', "
        "'2026-10-15T10:00:00.000Z', '2026-10-15T10:00:00.000Z', 0);",
      );
      await db.customStatement(
        'INSERT INTO sync_members '
        '(id, household_id, site_id, name, joined_at, is_active) VALUES '
        "('other-hh-member', 'other-hh', 'site-shared', 'Old', "
        "'2026-10-15T10:00:00.000Z', 0);",
      );

      final upsert1 = await repo.upsertMember(
        siteId: 'site-shared',
        deviceName: 'New Phone',
      );
      expect(upsert1.isOk, isTrue);

      final membersAfterJoin = (await repo.getMembers()).valueOrNull!;
      final activeMember = membersAfterJoin.firstWhere(
        (m) => m.siteId == 'site-shared',
      );
      expect(activeMember.householdId, household.id);

      await repo.removeMember(activeMember.id);
      await repo.upsertMember(
        siteId: 'site-shared',
        deviceName: 'Renamed Phone',
      );

      final membersAfterRemove = (await repo.getMembers()).valueOrNull!;
      expect(membersAfterRemove.any((m) => m.siteId == 'site-shared'), isFalse);
    },
  );

  test('runInitialBackfill covers composite-PK recipe_tags', () async {
    final created = await repo.createHousehold(
      name: 'Home',
      deviceName: 'Phone',
      sharedAreas: {SyncArea.recipes},
      key: key,
    );
    final household = created.valueOrNull!;

    await db
        .into(db.recipes)
        .insert(
          RecipesCompanion.insert(
            id: 'rec-1',
            title: 'Pasta',
            createdAt: const Value('2026-10-15T10:00:00.000Z'),
            updatedAt: const Value('2026-10-15T10:00:00.000Z'),
          ),
        );
    await db.customStatement(
      "INSERT INTO recipe_tags (recipe_id, tag) VALUES ('rec-1', 'dinner');",
    );

    final backfillRes = await repo.runInitialBackfill(household);
    expect(backfillRes.isOk, isTrue);

    final rows = await db
        .customSelect(
          "SELECT row_id FROM sync_column_versions WHERE table_name = 'recipe_tags';",
        )
        .get();
    expect(rows.map((r) => r.read<String>('row_id')).toSet(), {'rec-1:dinner'});
  });
}
