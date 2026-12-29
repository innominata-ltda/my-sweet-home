import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';
import 'today_tasks_test_helpers.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 15);
  DateTime utcHour(int h) => DateTime.utc(2026, 12, 1, h);

  test(
    'registry completes tasks, promotes 5th, and reaches empty state',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      addTearDown(db.close);

      final repo = FakeTodayTaskRepo([
        for (var i = 1; i <= 5; i++)
          buildTodayTask('t$i', 'Task $i', due: utcHour(9 + i)),
      ]);
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          taskRepositoryProvider.overrideWithValue(repo),
          homeWidgetPortProvider.overrideWithValue(port),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          clockProvider.overrideWithValue(FakeClock(now)),
          homeWidgetSnapshotBuildersProvider.overrideWith(
            buildAppHomeWidgetSnapshotBuilders,
          ),
          homeWidgetActionDispatcherProvider.overrideWith(
            buildAppHomeWidgetActionDispatcher,
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(homeWidgetSyncCoordinatorProvider).syncAll();
      final dispatcher = container.read(homeWidgetActionDispatcherProvider);
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://tasks')),
        '/tarefas',
      );

      Future<bool> tap(String id) => dispatcher.dispatch(
        Uri.parse('mshwidget://action/tasks/complete?id=$id'),
      );
      HomeWidgetSnapshot snap() => HomeWidgetSnapshot.tryFromJsonString(
        port.data[HomeWidgetKind.todayTasks.storageKey] as String?,
      )!;

      expect(await tap('t1'), isTrue);
      expect(snap().payload['remainingCount'], 4);
      expect(snap().payload['overflowCount'], 0);
      expect((snap().payload['items']! as List).map((e) => (e as Map)['id']), [
        't2',
        't3',
        't4',
        't5',
      ]);
      expect(port.updatedAndroidNames, contains('TodayTasksWidgetProvider'));
      expect(await tap('t1'), isTrue);
      expect(await tap('nope'), isTrue);
      for (final id in ['t2', 't3', 't4', 't5']) {
        expect(await tap(id), isTrue);
      }
      expect(snap().payload, {
        'remainingCount': 0,
        'overflowCount': 0,
        'items': <Object?>[],
      });
    },
  );

  test('Android manifest, widget info, layout, and strings contracts', () {
    void hasAll(String path, List<String> parts) {
      final text = File(path).readAsStringSync();
      for (final part in parts) {
        expect(text, contains(part), reason: '$path missing $part');
      }
    }

    hasAll('android/app/src/main/AndroidManifest.xml', [
      'android:allowBackup="false"',
      '.widgets.TodayTasksWidgetProvider',
      'APPWIDGET_UPDATE',
      '@xml/widget_today_tasks_info',
    ]);
    hasAll('android/app/src/main/res/xml/widget_today_tasks_info.xml', [
      'minWidth="250dp"',
      'minHeight="110dp"',
      'resizeMode="horizontal|vertical"',
      '@layout/widget_today_tasks',
    ]);
    hasAll('android/app/src/main/res/layout/widget_today_tasks.xml', [
      '<ListView',
      'widget_today_tasks_list',
      'widget_today_tasks_overflow',
      'widget_today_tasks_empty',
    ]);
    hasAll('android/app/src/main/res/layout/widget_list_item_task.xml', [
      'widget_list_task_check',
      'widget_list_task_title',
      'widget_list_task_overdue',
    ]);
    hasAll('android/app/src/main/res/values/widget_today_tasks_strings.xml', [
      'All done for today',
    ]);
    hasAll(
      'android/app/src/main/res/values-pt/widget_today_tasks_strings.xml',
      ['Tudo concluído por hoje'],
    );
  });
}
