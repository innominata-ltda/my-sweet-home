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
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/extras/data/checklist_repository_provider.dart';
import 'package:my_sweet_home/features/extras/domain/models/checklist_item.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/checklist_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _MutableChecklistRepo implements ChecklistRepository {
  _MutableChecklistRepo(this.items);
  List<ChecklistItem> items;
  Failure? failure;
  Object? thrownError;

  @override
  Future<Result<List<ChecklistItem>, Failure>> getItems({
    String? roomCategory,
  }) async {
    if (thrownError != null) throw thrownError!;
    if (failure != null) return Err(failure!);
    return Ok(List<ChecklistItem>.unmodifiable(items));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ChecklistItem _item(String id, String title, bool marked) => ChecklistItem(
  id: id,
  roomCategory: 'Kitchen',
  title: title,
  isMarked: marked,
  position: id.codeUnitAt(0),
);

void main() {
  final now = DateTime.utc(2026, 12, 2, 11);
  const kind = HomeWidgetKind.firstHomeChecklist;
  final key = kind.storageKey;
  HomeWidgetSnapshot? snapOf(FakeHomeWidgetPort p) =>
      HomeWidgetSnapshot.tryFromJsonString(p.data[key] as String?);

  test(
    'registry wires builder, preserves cache on faults, and refreshes state',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final repo = _MutableChecklistRepo([
        _item('1', 'Plates', true),
        _item('2', 'Kettle', false),
      ]);
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          checklistRepositoryProvider.overrideWithValue(repo),
          homeWidgetPortProvider.overrideWithValue(port),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          clockProvider.overrideWithValue(FakeClock(now)),
          homeWidgetSnapshotBuildersProvider.overrideWith(
            buildAppHomeWidgetSnapshotBuilders,
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(homeWidgetSnapshotBuildersProvider).map((b) => b.kind),
        contains(kind),
      );
      final coordinator = container.read(homeWidgetSyncCoordinatorProvider);
      await coordinator.syncAll();
      final initialRaw = port.data[key] as String?;
      final baseUpdates = port.updateCallCount;
      expect(snapOf(port)!.payload['percent'], 50);
      expect(snapOf(port)!.payload['isCompleted'], isFalse);
      expect(port.updatedAndroidNames, contains(kind.androidProviderName));

      repo.failure = const StorageFailure(detail: 'read error');
      await coordinator.syncKind(kind);
      expect(port.data[key], initialRaw);
      expect(port.updateCallCount, baseUpdates);

      repo.failure = null;
      repo.thrownError = StateError('unexpected');
      await coordinator.syncKind(kind);
      expect(port.data[key], initialRaw);
      expect(port.updateCallCount, baseUpdates);

      repo.thrownError = null;
      repo.items = [_item('1', 'Plates', true), _item('2', 'Kettle', true)];
      await coordinator.syncKind(kind);
      final done = snapOf(port)!.payload;
      expect(done['percent'], 100);
      expect(done['isCompleted'], isTrue);
      expect(done['completedCount'], 2);
      expect(done['pendingItems'], isEmpty);
      expect(port.updateCallCount, baseUpdates + 1);
    },
  );

  test('resolves mshwidget://checklist and validates Android contracts', () {
    expect(
      HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://checklist')),
      '/checklist',
    );
    const root = 'android/app/src/main';
    String hasAll(String rel, List<String> parts) {
      final text = File('$root/$rel').readAsStringSync();
      for (final p in parts) {
        expect(text, contains(p), reason: '$rel missing $p');
      }
      return text;
    }

    final manifest = hasAll(
      'AndroidManifest.xml',
      'android:allowBackup="false" .widgets.QuickActionsWidgetProvider .widgets.MonthBalanceWidgetProvider .widgets.DueBillsWidgetProvider .widgets.TodayTasksWidgetProvider .widgets.ShoppingListWidgetProvider'
          .split(' '),
    );
    final block = RegExp(
      r'<receiver\b[^>]*android:name="\.widgets\.FirstHomeChecklistWidgetProvider"[\s\S]*?</receiver>',
    ).stringMatch(manifest);
    expect(block, isNotNull);
    for (final p
        in 'android:exported="true" APPWIDGET_UPDATE @xml/widget_first_home_checklist_info'
            .split(' ')) {
      expect(block, contains(p));
    }

    hasAll(
      'res/xml/widget_first_home_checklist_info.xml',
      'minWidth="110dp" minHeight="110dp" minResizeWidth="110dp" minResizeHeight="110dp" resizeMode="horizontal|vertical" updatePeriodMillis="1800000" targetCellWidth="2" targetCellHeight="2" @layout/widget_first_home_checklist'
          .split(' '),
    );
    final layout = hasAll('res/layout/widget_first_home_checklist.xml', [
      ...'widget_checklist_root widget_checklist_progress_label widget_checklist_percent_badge widget_checklist_progress_bar @android:style/Widget.ProgressBar.Horizontal <ListView widget_checklist_list widget_checklist_overflow widget_checklist_completed widget_checklist_empty'
          .split(' '),
    ]);
    expect(layout, isNot(contains('?android:')));
    hasAll('res/layout/widget_list_item_checklist.xml', [
      'widget_list_checklist_check',
      'widget_list_checklist_title',
      'ellipsize="end"',
      'maxLines="1"',
    ]);

    final en = hasAll('res/values/widget_first_home_checklist_strings.xml', [
      'First home ready!',
    ]);
    final pt = File(
      '$root/res/values-pt/widget_first_home_checklist_strings.xml',
    ).readAsStringSync();
    final keyRe = RegExp(r'<string\s+name="([^"]+)"');
    expect(
      keyRe.allMatches(pt).map((m) => m.group(1)!).toSet(),
      equals(keyRe.allMatches(en).map((m) => m.group(1)!).toSet()),
    );
    hasAll(
      'kotlin/br/com/innominata/mysweethome/widgets/FirstHomeChecklistWidgetProvider.kt',
      [
        'BaseHomeWidgetProvider()',
        'msh_widget_first_home_checklist',
        'mshwidget://checklist',
      ],
    );
  });
}
