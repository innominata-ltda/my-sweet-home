import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/stock/data/stock_repository_provider.dart';
import 'package:my_sweet_home/features/stock/presentation/stock_screen.dart';
import 'package:my_sweet_home/features/products/presentation/providers/product_detail_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

import '../../fakes/fake_stock_repository.dart';

class _FakeShoppingListRepo implements ShoppingListRepository {
  _FakeShoppingListRepo({this.failSave = false});

  final bool failSave;
  final Map<String, ShoppingList> saved = {};

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async =>
      Ok(saved.values.toList());

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async {
    final list = saved[id];
    if (list == null) {
      return Err(NotFoundFailure(what: 'shopping_list:$id'));
    }
    return Ok(list);
  }

  @override
  Future<Result<void, Failure>> save(ShoppingList list) async {
    if (failSave) {
      return const Err(StorageFailure(detail: 'disk full'));
    }
    saved[list.id] = list;
    return const Ok(null);
  }
}

class _FixedClock extends Clock {
  const _FixedClock(this._now);
  final DateTime _now;

  @override
  DateTime nowUtc() => _now;

  @override
  DateTime nowLocal() => _now.toLocal();
}

Widget _wrap({
  required Locale locale,
  required FakeStockRepository stockRepo,
  required _FakeShoppingListRepo shoppingRepo,
}) {
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(_FixedClock(DateTime.utc(2026, 12, 28))),
      stockRepositoryProvider.overrideWithValue(stockRepo),
      productDetailProvider('p1').overrideWith((_) async => null),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: StockScreen(
        onAddToShoppingList:
            ({
              required productId,
              required displayName,
              required unit,
              required defaultListName,
            }) async {
              final now = DateTime.utc(2026, 12, 28);
              final list =
                  (await shoppingRepo.getById('default')).valueOrNull ??
                  ShoppingList(
                    id: 'default',
                    name: defaultListName,
                    items: const [],
                    createdAt: now,
                  );
              final saveRes = await shoppingRepo.save(
                list.copyWith(
                  items: [
                    ...list.items,
                    ShoppingItem(
                      id: 'stock-${now.microsecondsSinceEpoch}',
                      rawText: '1 $displayName',
                      parsedName: displayName,
                      parsedQuantity: Quantity(1000, unit),
                      productId: productId,
                    ),
                  ],
                ),
              );
              return saveRes.isErr
                  ? Err(saveRes.failureOrNull!)
                  : Ok(list.name);
            },
      ),
    ),
  );
}

void main() {
  testWidgets('inc/dec adjusts quantity, disables dec at 0, and has tooltips', (
    tester,
  ) async {
    final stockRepo = FakeStockRepository(
      _FixedClock(DateTime.utc(2026, 12, 28)),
    );
    await stockRepo.upsertStockItem(
      productId: 'p1',
      quantity: const Quantity(1000, Unit.un),
    );
    final shoppingRepo = _FakeShoppingListRepo();
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      _wrap(
        locale: const Locale('en'),
        stockRepo: stockRepo,
        shoppingRepo: shoppingRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip(l10n.stockDecreaseTooltip), findsOneWidget);
    expect(find.byTooltip(l10n.stockIncreaseTooltip), findsOneWidget);
    expect(find.byTooltip(l10n.stockAddToListTooltip), findsOneWidget);

    await tester.tap(find.byKey(const Key('stock_inc_p1')));
    await tester.pumpAndSettle();
    var item = (await stockRepo.getStockItemByProductId('p1')).valueOrNull!;
    expect(item.quantity.valueMilli, 2000);

    await tester.tap(find.byKey(const Key('stock_dec_p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stock_dec_p1')));
    await tester.pumpAndSettle();
    item = (await stockRepo.getStockItemByProductId('p1')).valueOrNull!;
    expect(item.quantity.valueMilli, 0);

    final decButton = tester.widget<IconButton>(
      find.byKey(const Key('stock_dec_p1')),
    );
    expect(decButton.onPressed, isNull);
  });

  testWidgets('add-to-list saves localized default list name and shows snack', (
    tester,
  ) async {
    final stockRepo = FakeStockRepository(
      _FixedClock(DateTime.utc(2026, 12, 28)),
    );
    await stockRepo.upsertStockItem(
      productId: 'p1',
      quantity: const Quantity(1000, Unit.pack),
    );
    final shoppingRepo = _FakeShoppingListRepo();
    final l10n = lookupAppLocalizations(const Locale('pt'));

    await tester.pumpWidget(
      _wrap(
        locale: const Locale('pt'),
        stockRepo: stockRepo,
        shoppingRepo: shoppingRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining(l10n.stockUnitPack), findsOneWidget);

    await tester.tap(find.byKey(const Key('stock_to_list_p1')));
    await tester.pumpAndSettle();

    expect(shoppingRepo.saved['default']?.name, l10n.stockDefaultShoppingList);
    expect(shoppingRepo.saved['default']?.items.length, 1);
    expect(
      find.text(l10n.stockAddedToList('p1', l10n.stockDefaultShoppingList)),
      findsOneWidget,
    );
  });

  testWidgets('add-to-list shows localized error when repo.save returns Err', (
    tester,
  ) async {
    final stockRepo = FakeStockRepository(
      _FixedClock(DateTime.utc(2026, 12, 28)),
    );
    await stockRepo.upsertStockItem(
      productId: 'p1',
      quantity: const Quantity(1000, Unit.un),
    );
    final shoppingRepo = _FakeShoppingListRepo(failSave: true);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      _wrap(
        locale: const Locale('en'),
        stockRepo: stockRepo,
        shoppingRepo: shoppingRepo,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('stock_to_list_p1')));
    await tester.pumpAndSettle();

    expect(find.text(l10n.stockAddToListError), findsOneWidget);
  });
}
