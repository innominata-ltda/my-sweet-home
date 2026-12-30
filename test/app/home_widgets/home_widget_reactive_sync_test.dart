import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_reactive_sync.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/data/database/database.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _RecordingBuilder implements HomeWidgetSnapshotBuilder {
  _RecordingBuilder(this.kind, this.builtKinds);

  @override
  final HomeWidgetKind kind;
  final List<HomeWidgetKind> builtKinds;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    builtKinds.add(kind);
    return <String, Object?>{'kind': kind.name};
  }
}

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 1),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 6, 15, 0);

  HomeWidgetSyncCoordinator makeCoordinator({
    required FakeHomeWidgetPort port,
    required List<HomeWidgetKind> builtKinds,
  }) {
    return HomeWidgetSyncCoordinator(
      widgetPort: port,
      settingsRepository: FakeSettingsRepository(),
      clock: FakeClock(fixedNow),
      builders: [
        for (final kind in HomeWidgetKind.values)
          if (kind != HomeWidgetKind.quickActions)
            _RecordingBuilder(kind, builtKinds),
      ],
    );
  }

  test('debounces rapid edits per kind and fans out shared tables', () async {
    final port = FakeHomeWidgetPort();
    addTearDown(port.dispose);
    final builtKinds = <HomeWidgetKind>[];
    final controller = StreamController<Set<String>>.broadcast();
    addTearDown(controller.close);

    final reactiveSync = HomeWidgetReactiveSync(
      coordinator: makeCoordinator(port: port, builtKinds: builtKinds),
      tableUpdates: controller.stream,
      debounceDuration: const Duration(milliseconds: 30),
    );
    addTearDown(reactiveSync.dispose);

    // Burst of 5 checklist edits within the debounce window.
    for (var i = 0; i < 5; i++) {
      controller.add({'checklist_items'});
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(builtKinds, isEmpty);

    await _waitUntil(() => builtKinds.isNotEmpty);
    expect(builtKinds, [HomeWidgetKind.firstHomeChecklist]);

    // Shared table: expenses -> monthBalance, mascotMomo, economyGoal.
    builtKinds.clear();
    controller.add({'expenses'});
    await _waitUntil(() => builtKinds.length >= 3);
    expect(
      builtKinds.toSet(),
      equals({
        HomeWidgetKind.monthBalance,
        HomeWidgetKind.mascotMomo,
        HomeWidgetKind.economyGoal,
      }),
    );

    // Shared table: tasks -> todayTasks, mascotMomo.
    builtKinds.clear();
    controller.add({'tasks'});
    await _waitUntil(() => builtKinds.length >= 2);
    expect(
      builtKinds.toSet(),
      equals({HomeWidgetKind.todayTasks, HomeWidgetKind.mascotMomo}),
    );

    // Shared table: bills -> dueBills, mascotMomo.
    builtKinds.clear();
    controller.add({'bill_payments'});
    await _waitUntil(() => builtKinds.length >= 2);
    expect(
      builtKinds.toSet(),
      equals({HomeWidgetKind.dueBills, HomeWidgetKind.mascotMomo}),
    );
  });

  test('skips initial emission when skipInitial is true', () async {
    final port = FakeHomeWidgetPort();
    addTearDown(port.dispose);
    final builtKinds = <HomeWidgetKind>[];
    final controller = StreamController<Set<String>>();
    addTearDown(controller.close);

    final reactiveSync = HomeWidgetReactiveSync(
      coordinator: makeCoordinator(port: port, builtKinds: builtKinds),
      tableUpdates: controller.stream,
      debounceDuration: const Duration(milliseconds: 20),
      skipInitial: true,
    );
    addTearDown(reactiveSync.dispose);

    controller.add({'shopping_items'});
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(builtKinds, isEmpty);

    controller.add({'shopping_items'});
    await _waitUntil(() => builtKinds.isNotEmpty);
    expect(builtKinds, [HomeWidgetKind.shoppingList]);
  });

  test(
    'isolates stream errors and cancels pending timers on dispose',
    () async {
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final builtKinds = <HomeWidgetKind>[];
      final controller = StreamController<Set<String>>.broadcast();
      addTearDown(controller.close);

      final reactiveSync = HomeWidgetReactiveSync(
        coordinator: makeCoordinator(port: port, builtKinds: builtKinds),
        tableUpdates: controller.stream,
        debounceDuration: const Duration(milliseconds: 30),
      );

      controller.addError(StateError('stream hiccup'));
      controller.add({'stock_items'});
      await _waitUntil(() => builtKinds.isNotEmpty);
      expect(builtKinds, [HomeWidgetKind.stockAlert]);

      builtKinds.clear();
      controller.add({'recipes'});
      await reactiveSync.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(builtKinds, isEmpty);
    },
  );

  test('fromDatabase triggers syncKind on Drift table mutation', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final port = FakeHomeWidgetPort();
    addTearDown(port.dispose);
    final builtKinds = <HomeWidgetKind>[];

    final reactiveSync = HomeWidgetReactiveSync.fromDatabase(
      coordinator: makeCoordinator(port: port, builtKinds: builtKinds),
      database: db,
      debounceDuration: const Duration(milliseconds: 20),
    );
    addTearDown(reactiveSync.dispose);

    await db
        .into(db.checklistItems)
        .insert(
          ChecklistItemsCompanion.insert(
            id: 'cl-1',
            roomCategory: 'home',
            title: 'Buy curtains',
            position: const Value(1),
            updatedAt: Value(fixedNow.toIso8601String()),
          ),
        );

    await _waitUntil(
      () => builtKinds.contains(HomeWidgetKind.firstHomeChecklist),
    );
    expect(builtKinds, contains(HomeWidgetKind.firstHomeChecklist));
  });
}
