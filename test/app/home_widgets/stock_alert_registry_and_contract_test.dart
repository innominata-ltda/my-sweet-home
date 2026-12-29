import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/stock_alert_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/extras/data/stock_repository_provider.dart';
import 'package:my_sweet_home/features/extras/domain/stock_item.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';
import '../../fakes/fake_stock_repository.dart';

void main() {
  final now = DateTime.utc(2026, 12, 2, 12);

  test('registry wires StockAlertSnapshotBuilder, syncs, and preserves cache on Err', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final stockRepo = _FaultyStockRepo(FakeClock(now), [
      const StockItem(
        id: 's1',
        productId: 'p1',
        quantity: Quantity(500000, Unit.g),
        lowStockThreshold: Quantity(1000, Unit.kg),
      ),
    ]);
    final port = FakeHomeWidgetPort();
    addTearDown(port.dispose);
    final prodRepo = _FakeProductRepo('p1', 'Rice');
    final settings = FakeSettingsRepository(hideValuesEnabled: true);
    const reg = buildAppHomeWidgetSnapshotBuilders;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        stockRepositoryProvider.overrideWithValue(stockRepo),
        productRepositoryProvider.overrideWithValue(prodRepo),
        homeWidgetPortProvider.overrideWithValue(port),
        settingsRepositoryProvider.overrideWithValue(settings),
        clockProvider.overrideWithValue(FakeClock(now)),
        homeWidgetSnapshotBuildersProvider.overrideWith(reg),
      ],
    );
    addTearDown(container.dispose);

    final builders = container.read(homeWidgetSnapshotBuildersProvider);
    expect(builders.whereType<StockAlertSnapshotBuilder>(), isNotEmpty);
    expect(builders.map((b) => b.kind), contains(HomeWidgetKind.stockAlert));

    final coordinator = container.read(homeWidgetSyncCoordinatorProvider);
    await coordinator.syncAll();
    final raw = port.data[HomeWidgetKind.stockAlert.storageKey] as String?;
    final snap = HomeWidgetSnapshot.tryFromJsonString(raw)!;
    final item = (snap.payload['items']! as List).single as Map;
    expect(snap.payload['totalAlerts'], 1);
    expect(port.updatedAndroidNames, contains('StockAlertWidgetProvider'));
    expect(
      '${item['id']}|${item['name']}|${item['quantityText']}|${item['severity']}',
      's1|Rice|500 g|warning',
    );

    final callsBeforeFault = port.updateCallCount;
    stockRepo.failGet = true;
    await coordinator.syncKind(HomeWidgetKind.stockAlert);
    expect(port.data[HomeWidgetKind.stockAlert.storageKey], raw);
    expect(port.updateCallCount, callsBeforeFault);
  });

  test('resolves mshwidget://stock and validates Android contracts', () {
    expect(
      HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://stock')),
      '/estoque',
    );
    const a = 'android/app/src/main';
    final manifest = _hasAll(
      '$a/AndroidManifest.xml',
      'android:allowBackup="false"|.widgets.QuickActionsWidgetProvider|'
          '.widgets.MonthBalanceWidgetProvider|.widgets.DueBillsWidgetProvider|'
          '.widgets.TodayTasksWidgetProvider|.widgets.ShoppingListWidgetProvider|'
          '.widgets.StockAlertWidgetProvider',
    );
    final block = RegExp(
      r'<receiver\b[^>]*android:name="\.widgets\.StockAlertWidgetProvider"[\s\S]*?</receiver>',
    ).stringMatch(manifest);
    _tokens(
      block!,
      'android.appwidget.action.APPWIDGET_UPDATE|@xml/widget_stock_alert_info',
    );

    _hasAll(
      '$a/res/xml/widget_stock_alert_info.xml',
      'android:minWidth="110dp"|android:minHeight="110dp"|'
          'android:minResizeWidth="110dp"|android:minResizeHeight="110dp"|'
          'android:resizeMode="horizontal|vertical"|android:updatePeriodMillis="1800000"|'
          'android:targetCellWidth="2"|android:targetCellHeight="2"',
    );
    final layout = _hasAll(
      '$a/res/layout/widget_stock_alert.xml',
      '<ListView|widget_stock_alert_list|widget_stock_alert_total_badge|'
          'widget_stock_alert_overflow|widget_stock_alert_empty|'
          'WidgetContainer|WidgetTitle|WidgetCaption',
    );
    expect(layout, isNot(contains('?android:')));
    _hasAll(
      '$a/res/layout/widget_list_item_stock.xml',
      'widget_list_stock_row|widget_list_stock_severity|widget_list_stock_name|widget_list_stock_qty',
    );

    final en = _hasAll(
      '$a/res/values/widget_stock_alert_strings.xml',
      'All stocked up',
    );
    final pt = File('$a/res/values-pt/widget_stock_alert_strings.xml')
        .readAsStringSync();
    final keyRe = RegExp(r'<string\s+name="([^"]+)"');
    final enKeys = keyRe.allMatches(en).map((m) => m.group(1)!).toSet();
    expect(enKeys, isNotEmpty);
    expect(keyRe.allMatches(pt).map((m) => m.group(1)!).toSet(), enKeys);
    _hasAll(
      '$a/kotlin/br/com/innominata/mysweethome/widgets/StockAlertWidgetProvider.kt',
      'BaseHomeWidgetProvider()|msh_widget_stock_alert|mshwidget://stock',
    );
  });
}

String _hasAll(String p, String t) => _tokens(File(p).readAsStringSync(), t);
String _tokens(String text, String tokens) {
  for (final token in tokens.split('|')) {
    expect(text, contains(token));
  }
  return text;
}

class _FaultyStockRepo extends FakeStockRepository {
  _FaultyStockRepo(super.clock, this.items);
  final List<StockItem> items;
  bool failGet = false;
  @override
  Future<Result<List<StockItem>, Failure>> getStockItems() async =>
      failGet ? const Err(StorageFailure(detail: 'err')) : Ok(items);
}

class _FakeProductRepo implements ProductRepository {
  _FakeProductRepo(this.id, this.name);
  final String id;
  final String name;
  @override
  Future<Result<ProductIndex, Failure>> buildIndex() async => Ok(
    ProductIndex(
      products: [
        Product(
          id: id,
          canonicalName: name,
          categoryId: 'c1',
          defaultUnit: Unit.un,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ],
      aliases: const [],
      denials: const [],
    ),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
