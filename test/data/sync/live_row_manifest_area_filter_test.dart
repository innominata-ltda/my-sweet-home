import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';

void main() {
  late AppDatabase db;
  late ChangeCapture capture;
  late DriftBatchApplier applier;

  setUp(() {
    db = AppDatabase.memory();
    capture = ChangeCapture(db: db);
    applier = DriftBatchApplier(db: db, changeCapture: capture);
  });

  tearDown(() async {
    applier.dispose();
    await db.close();
  });

  test('liveRowManifest preserves unshared private rows', () async {
    await capture.activateHousehold(
      householdId: 'hh-1',
      name: 'Home',
      localSiteId: 'site-a',
      sharedAreas: const [SyncArea.tasks],
    );

    const hlcStr = '2026-10-15T10:00:00.000Z:00001:site-a';
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            id: 'task-shared',
            title: 'Shared task',
            createdAt: const Value('2026-10-15T10:00:00.000Z'),
            updatedAt: const Value('2026-10-15T10:00:00.000Z'),
          ),
        );
    await db
        .into(db.expenses)
        .insert(
          ExpensesCompanion.insert(
            id: 'exp-private',
            description: const Value('Private expense'),
            amountCents: 1500,
            occurredOn: '2026-10-15',
            createdAt: const Value('2026-10-15T10:00:00.000Z'),
            updatedAt: const Value('2026-10-15T10:00:00.000Z'),
          ),
        );
    await db.customStatement(
      'INSERT OR REPLACE INTO sync_column_versions '
      '(table_name, row_id, column_name, hlc, site_id, updated_at) VALUES '
      "('tasks', 'task-shared', 'title', ?, 'site-a', '2026-10-15T10:00:00.000Z'), "
      "('expenses', 'exp-private', 'description', ?, 'site-a', '2026-10-15T10:00:00.000Z');",
      [hlcStr, hlcStr],
    );

    final batch = SyncBatch(
      householdId: 'hh-1',
      fromSiteId: 'site-b',
      senderVector: VersionVector({
        'site-a': Hlc.parse('2099-01-01T00:00:00.000Z:00001:site-a'),
      }),
      changes: const [],
      purged: const [],
      liveRowManifest: const {'tasks': [], 'expenses': []},
    );

    final res = await applier.apply(batch);
    expect(res.isOk, isTrue);

    final tasks = await db.select(db.tasks).get();
    final expenses = await db.select(db.expenses).get();
    expect(tasks, isEmpty);
    expect(expenses.map((e) => e.id).toList(), ['exp-private']);
  });

  test(
    'liveRowManifest skips deletions when no active household exists',
    () async {
      await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              id: 'task-local',
              title: 'Local task',
              createdAt: const Value('2026-10-15T10:00:00.000Z'),
              updatedAt: const Value('2026-10-15T10:00:00.000Z'),
            ),
          );
      await db.customStatement(
        'INSERT INTO sync_column_versions '
        '(table_name, row_id, column_name, hlc, site_id, updated_at) VALUES '
        "('tasks', 'task-local', 'title', '2026-10-15T10:00:00.000Z:00001:site-a', 'site-a', '2026-10-15T10:00:00.000Z');",
      );

      final batch = SyncBatch(
        householdId: 'hh-1',
        fromSiteId: 'site-b',
        senderVector: VersionVector({
          'site-a': Hlc.parse('2026-10-15T10:00:00.000Z:00002:site-a'),
        }),
        changes: const [],
        purged: const [],
        liveRowManifest: const {'tasks': []},
      );

      final res = await applier.apply(batch);
      expect(res.isOk, isTrue);

      final tasks = await db.select(db.tasks).get();
      expect(tasks.map((t) => t.id).toList(), ['task-local']);
    },
  );
}
