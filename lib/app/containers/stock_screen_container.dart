import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/stock/presentation/stock_screen.dart';

/// Composition-root container wiring [StockScreen] with product lookup/creation
/// and default shopping list additions.
class StockScreenContainer extends ConsumerWidget {
  const StockScreenContainer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StockScreen(
      onResolveOrCreateProductId: ({required name, required unit}) async {
        final productRepo = ref.read(productRepositoryProvider);
        final searchRes = await productRepo.search(name);
        final existing = searchRes.valueOrNull
            ?.where((p) => p.canonicalName.toLowerCase() == name.toLowerCase())
            .firstOrNull;
        if (existing != null) return existing.id;
        final created = await productRepo.create(
          NewProduct(
            canonicalName: name,
            categoryId: 'cat_food',
            defaultUnit: unit,
          ),
        );
        return created.valueOrNull?.id ?? name;
      },
      onAddToShoppingList:
          ({
            required productId,
            required displayName,
            required unit,
            required defaultListName,
          }) async {
            final now = ref.read(clockProvider).nowUtc();
            final repo = ref.read(shoppingListRepositoryProvider);
            final listRes = await repo.getById('default');
            final currentList =
                listRes.valueOrNull ??
                ShoppingList(
                  id: 'default',
                  name: defaultListName,
                  items: const [],
                  createdAt: now,
                );
            final newItem = ShoppingItem(
              id: 'stock-${now.microsecondsSinceEpoch}',
              rawText: '1 $displayName',
              parsedName: displayName,
              parsedQuantity: Quantity(1000, unit),
              productId: productId,
            );
            final saveRes = await repo.save(
              currentList.copyWith(items: [...currentList.items, newItem]),
            );
            return saveRes.isErr
                ? Err(saveRes.failureOrNull!)
                : Ok(currentList.name);
          },
    );
  }
}
