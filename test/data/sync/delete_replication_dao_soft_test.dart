import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_expense_repository.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/expense.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/tasks/data/task_dao.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart' as task_domain;

import '../../fakes/fake_clock.dart';
import 'delete_replication_harness.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('soft deletes, restores, and trash sweep replicate over LAN with tableUpdates', () async {
    final key = HouseholdKey(List.generate(32, (i) => i ^ 0x3C));
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 15, 0));
    final nodeA = await createDeleteTestNode(
      key: key,
      clock: clock,
      sitePrefix: 'site-a',
    );
    final hhA = (await nodeA.repo.getHousehold()).valueOrNull!;
    final nodeB = await createDeleteTestNode(
      key: key,
      clock: clock,
      sitePrefix: 'site-b',
      existingHouseholdId: hhA.id,
      existingHouseholdName: hhA.name,
    );
    addTearDown(nodeA.dispose);
    addTearDown(nodeB.dispose);

    await seedDeleteTestCatalog(nodeA.db);
    await seedDeleteTestCatalog(nodeB.db);
    await Future.wait([nodeA.transport.start(), nodeB.transport.start()]);
    final hhB = (await nodeB.repo.getHousehold()).valueOrNull!;
    nodeA.transport.registerPeer(
      DiscoveredPeer(
        siteId: hhB.localSiteId,
        address: '127.0.0.1',
        port: nodeB.transport.serverPort!,
      ),
    );

    final expRepoA = DriftExpenseRepository(
      db: nodeA.db,
      clock: clock,
      idGenerator: nodeA.idGen,
      trashPolicy: nodeA.trashPolicy,
    );
    final taskDaoA = TaskDao(
      db: nodeA.db,
      clock: clock,
      idGenerator: nodeA.idGen,
      trashPolicy: nodeA.trashPolicy,
    );

    final expense = (await expRepoA.add(
      NewExpense(
        amount: const Money(4500),
        occurredOn: DateTime.utc(2026, 12, 18),
        description: 'Groceries',
        categoryId: const CategoryId('cat-general'),
      ),
    )).valueOrNull!;
    final task = (await taskDaoA.upsert(
      const task_domain.NewTask(title: 'Take out trash', allDay: true),
    )).valueOrNull!;
    expect((await nodeA.transport.syncNow()).isOk, isTrue);

    final expCountsB = <int>[];
    final taskCountsB = <int>[];
    final updatesA = <Set<String>>[];
    final subExp =
        (nodeB.db.select(nodeB.db.expenses)..where((t) => t.deletedAt.isNull()))
            .watch()
            .listen((r) => expCountsB.add(r.length));
    final subTask =
        (nodeB.db.select(nodeB.db.tasks)..where((t) => t.deletedAt.isNull()))
            .watch()
            .listen((r) => taskCountsB.add(r.length));
    final subUpd = nodeA.db.tableUpdates().listen(
      (u) => updatesA.add(u.map((e) => e.table).toSet()),
    );
    addTearDown(() async {
      await subExp.cancel();
      await subTask.cancel();
      await subUpd.cancel();
    });
    await pumpEventQueue();
    expect([expCountsB.last, taskCountsB.last], [1, 1]);

    expect((await expRepoA.remove(expense.id)).isOk, isTrue);
    expect((await taskDaoA.remove(task.id, alsoRemote: false)).isOk, isTrue);
    await pumpEventQueue();
    expect(
      updatesA.expand((s) => s).toSet(),
      containsAll({'expenses', 'tasks'}),
    );

    expect(
      (await nodeA.transport.syncNow()).valueOrNull!.sentChangesCount,
      greaterThan(0),
    );
    await pumpEventQueue();
    expect([expCountsB.last, taskCountsB.last], [0, 0]);

    updatesA.clear();
    clock.advance(const Duration(days: 31));
    expect((await nodeA.trashPolicy.sweepExpired()).valueOrNull, 2);
    await pumpEventQueue();
    expect(
      updatesA.expand((s) => s).toSet(),
      containsAll({'expenses', 'tasks'}),
    );

    expect(
      (await nodeA.transport.syncNow()).valueOrNull!.sentChangesCount,
      greaterThan(0),
    );
    expect(await nodeB.db.select(nodeB.db.expenses).get(), isEmpty);
    expect(await nodeB.db.select(nodeB.db.tasks).get(), isEmpty);

    final rt = (await taskDaoA.upsert(
      const task_domain.NewTask(title: 'Restore me', allDay: true),
    )).valueOrNull!;
    final ticket = (await taskDaoA.remove(
      rt.id,
      alsoRemote: false,
    )).valueOrNull!;
    updatesA.clear();
    expect((await nodeA.trashPolicy.restore(ticket)).isOk, isTrue);
    await pumpEventQueue();
    expect(updatesA.expand((s) => s).toSet(), contains('tasks'));
  });
}
