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
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';
import 'shopping_list_test_helpers.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 14);

  test(
    'registry wires check action, promotes 6th item, refreshes widget',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      addTearDown(db.close);

      final repo = FakeShoppingTestRepo([
        buildShoppingTestList(
          'default',
          items: [
            for (var i = 1; i <= 6; i++)
              buildShoppingTestItem('i$i', 'Item $i'),
          ],
        ),
      ]);
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          shoppingListRepositoryProvider.overrideWithValue(repo),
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
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/shopping/check?id=i1&listId=default'),
        ),
        isTrue,
      );
      final snap = HomeWidgetSnapshot.tryFromJsonString(
        port.data[HomeWidgetKind.shoppingList.storageKey] as String?,
      )!;
      expect(snap.payload['totalUnchecked'], 5);
      expect(snap.payload['overflowCount'], 0);
      expect((snap.payload['items']! as List).map((e) => (e as Map)['id']), [
        'i2',
        'i3',
        'i4',
        'i5',
        'i6',
      ]);
      expect(port.updatedAndroidNames, contains('ShoppingListWidgetProvider'));
    },
  );

  test('deep link and Android shopping manifest, layout, string contracts', () {
    expect(
      HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://shopping')),
      '/listas',
    );
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    final block = RegExp(
      r'<receiver\b[^>]*android:name="\.widgets\.ShoppingListWidgetProvider"[\s\S]*?</receiver>',
    ).stringMatch(manifest);
    expect(block, isNotNull);
    expect(block, contains('@xml/widget_shopping_list_info'));

    expect(manifest, contains('WidgetListRemoteViewsService'));

    final layout = File(
      'android/app/src/main/res/layout/widget_shopping_list.xml',
    ).readAsStringSync();
    expect(layout, contains('<ListView'));
    expect(layout, contains('widget_shopping_list'));
    expect(layout, contains('widget_shopping_overflow'));
    expect(layout, contains('widget_shopping_empty'));

    final itemLayout = File(
      'android/app/src/main/res/layout/widget_list_item_shopping.xml',
    ).readAsStringSync();
    expect(itemLayout, contains('widget_list_shopping_check'));
    expect(itemLayout, contains('android:minHeight="44dp"'));

    final pt = File(
      'android/app/src/main/res/values-pt/widget_shopping_list_strings.xml',
    ).readAsStringSync();
    final en = File(
      'android/app/src/main/res/values/widget_shopping_list_strings.xml',
    ).readAsStringSync();
    for (final key in [
      'widget_shopping_list_title',
      'widget_shopping_list_empty',
      'widget_shopping_list_more_items',
      'widget_shopping_list_check_item_cd',
    ]) {
      expect(en, contains(key));
      expect(pt, contains(key));
    }
  });
}
