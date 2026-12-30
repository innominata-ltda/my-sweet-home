import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/prices/data/prices_repository_provider.dart';
import 'package:my_sweet_home/features/prices/domain/purchase/purchase.dart';
import 'package:my_sweet_home/features/prices/domain/purchase/purchase_repository.dart';
import 'package:my_sweet_home/features/prices/domain/store/store.dart';
import 'package:my_sweet_home/features/prices/presentation/providers/purchase_registration_provider.dart';
import 'package:my_sweet_home/features/prices/presentation/providers/purchase_registration_state.dart';
import 'package:my_sweet_home/features/prices/presentation/providers/store_list_provider.dart';
import 'package:my_sweet_home/features/prices/presentation/purchase_registration_page.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/presentation/providers/product_list_provider.dart';

class _FakePurchaseRepo implements PurchaseRepository {
  @override
  Future<Result<void, Failure>> save(Purchase purchase) async => const Ok(null);

  @override
  Future<Result<Purchase?, Failure>> findById(String id) async =>
      const Ok(null);

  @override
  Future<Result<List<Purchase>, Failure>> getAll() async => const Ok([]);

  @override
  Future<Result<void, Failure>> delete(String id) async => const Ok(null);

  @override
  Future<Result<void, Failure>> restore(String id) async => const Ok(null);
}

final _store = Store(
  id: 's1',
  name: 'Central Market',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

final _product = Product(
  id: 'p1',
  canonicalName: 'Rice',
  categoryId: 'cat_food',
  defaultUnit: Unit.kg,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

Future<ProviderContainer> _pumpPage(
  WidgetTester tester, {
  required SyncPurchaseStockCallback onSync,
}) async {
  final container = ProviderContainer(
    overrides: [
      purchaseRepositoryProvider.overrideWithValue(_FakePurchaseRepo()),
      storeListProvider.overrideWith((_) async => [_store]),
      productListProvider.overrideWith((_) async => [_product]),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PurchaseRegistrationPage(onSyncPurchaseToStock: onSync),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  final notifier = container.read(purchaseRegistrationProvider.notifier);
  notifier.setStore(_store);
  notifier.addEmptyItem();
  await tester.pumpAndSettle();
  final draftId = container.read(purchaseRegistrationProvider).items.first.id;
  notifier.updateItem(
    DraftPurchaseItem(
      id: draftId,
      product: _product,
      quantity: const Quantity(1000, Unit.kg),
      unitPrice: const Money(500),
      totalPrice: const Money(500),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('toggle defaults off and skips stock sync callback', (
    tester,
  ) async {
    var called = false;
    final container = await _pumpPage(
      tester,
      onSync: (_) async {
        called = true;
        return false;
      },
    );

    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('purchase_update_stock_switch')),
    );
    expect(toggle.value, isFalse);

    await container.read(purchaseRegistrationProvider.notifier).save();
    await tester.pumpAndSettle();

    expect(called, isFalse);
  });

  testWidgets('toggle on invokes callback and shows warning on issues', (
    tester,
  ) async {
    final received = <DraftPurchaseItem>[];
    final container = await _pumpPage(
      tester,
      onSync: (items) async {
        received.addAll(items);
        return true;
      },
    );

    await tester.ensureVisible(
      find.byKey(const Key('purchase_update_stock_switch')),
    );
    await tester.tap(find.byKey(const Key('purchase_update_stock_switch')));
    await tester.pumpAndSettle();

    await container.read(purchaseRegistrationProvider.notifier).save();
    await tester.pumpAndSettle();

    expect(received.length, 1);
    expect(received.first.product?.id, 'p1');
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.purchaseStockSyncWarning), findsOneWidget);
  });
}
