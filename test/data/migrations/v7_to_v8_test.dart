import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/data/database/database.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Migration v7 to v8 — Sync delete trigger upgrade', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase db;

    setUp(() async {
      final fixtureFile = File('test/fixtures/db/v7_plain_populated.sqlite');
      expect(fixtureFile.existsSync(), isTrue);

      tempDir = Directory.systemTemp.createTempSync('drift_migration_v8_test_');
      dbFile = File('${tempDir.path}/app_v8.db');
      fixtureFile.copySync(dbFile.path);

      // Inject a legacy v7-style trigger without column-version cleanup
      final raw = sqlite3.sqlite3.open(dbFile.path);
      raw.execute('DROP TRIGGER IF EXISTS trg_sync_bills_delete;');
      raw.execute('''
        CREATE TRIGGER trg_sync_bills_delete
        AFTER DELETE ON bills
        WHEN (SELECT COUNT(*) FROM sync_household WHERE active = 1) > 0
          AND (SELECT value FROM settings WHERE key = 'sync_applying_remote') IS NOT '1'
        BEGIN
          INSERT OR REPLACE INTO sync_row_tombstones (id, table_name, row_id, hlc, purged_at)
          VALUES (
            lower(hex(randomblob(16))),
            'bills',
            OLD.id,
            strftime('%Y-%m-%dT%H:%M:%fZ', 'now') || ':00000:' || (SELECT local_site_id FROM sync_household WHERE active = 1 LIMIT 1),
            strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          );
        END;
      ''');
      raw.execute('PRAGMA user_version = 7;');
      raw.close();

      db = AppDatabase(LazyDatabase(() async => NativeDatabase(dbFile)));
      await db.customSelect('SELECT 1').get();
    });

    tearDown(() async {
      await db.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('bumps user_version to 8 and preserves existing data', () async {
      final version = await db.customSelect('PRAGMA user_version;').getSingle();
      expect(version.read<int>('user_version'), greaterThanOrEqualTo(8));
      expect(await db.expenses.count().getSingle(), equals(10000));
      expect(await db.bills.count().getSingle(), equals(500));
    });

    test('replaces legacy delete trigger with column-version cleanup and monotonic HLC', () async {
      final triggerRow = await db
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE type = 'trigger' AND name = 'trg_sync_bills_delete';",
          )
          .getSingle();
      final triggerSql = triggerRow.read<String>('sql');
      expect(triggerSql, contains('DELETE FROM sync_column_versions'));
      expect(triggerSql, contains('sync_row_tombstones'));

      // Activate household and delete one bill to verify upgraded trigger
      await db
          .into(db.syncHouseholds)
          .insert(
            SyncHouseholdsCompanion.insert(
              id: 'hh-v8',
              name: 'Home',
              localSiteId: 'site-v8',
              sharedAreas: 'catalog,home,finance',
              createdAt: '2026-12-18T12:00:00.000Z',
              joinedAt: '2026-12-18T12:00:00.000Z',
              active: const Value(true),
            ),
          );

      await db
          .into(db.bills)
          .insert(
            BillsCompanion.insert(
              id: 'bill-migrated-del',
              title: 'Temp Bill',
              isAmountVariable: false,
              dueDay: 10,
            ),
          );

      final versionsBefore = await (db.select(
        db.syncColumnVersions,
      )..where((t) => t.rowId.equals('bill-migrated-del'))).get();
      expect(versionsBefore, isNotEmpty);
      final maxBefore = versionsBefore
          .map((v) => Hlc.parse(v.hlc))
          .reduce((a, b) => a > b ? a : b);

      await (db.delete(
        db.bills,
      )..where((t) => t.id.equals('bill-migrated-del'))).go();

      final versionsAfter = await (db.select(
        db.syncColumnVersions,
      )..where((t) => t.rowId.equals('bill-migrated-del'))).get();
      expect(versionsAfter, isEmpty);

      final tomb = await (db.select(
        db.syncRowTombstones,
      )..where((t) => t.rowId.equals('bill-migrated-del'))).getSingle();
      expect(Hlc.parse(tomb.hlc) > maxBefore, isTrue);
    });
  });
}
