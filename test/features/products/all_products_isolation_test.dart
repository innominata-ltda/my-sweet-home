import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';
import 'package:my_sweet_home/features/products/presentation/providers/product_list_provider.dart';

class _MockProductRepository extends Mock implements ProductRepository {}

Product _makeProduct(String id, String name) {
  final now = DateTime.utc(2026, 12, 31);
  return Product(
    id: id,
    canonicalName: name,
    categoryId: 'cat_food',
    defaultUnit: Unit.un,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  test(
    'allProductsProvider ignores active productSearchQueryProvider',
    () async {
      final repo = _MockProductRepository();
      final milk = _makeProduct('p1', 'Milk');
      final bread = _makeProduct('p2', 'Bread');

      when(() => repo.search('')).thenAnswer((_) async => Ok([milk, bread]));
      when(() => repo.search('Milk')).thenAnswer((_) async => Ok([milk]));

      final container = ProviderContainer(
        overrides: [productRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      container.read(productSearchQueryProvider.notifier).setQuery('Milk');

      final filtered = await container.read(productListProvider.future);
      final unfiltered = await container.read(allProductsProvider.future);

      expect(filtered.map((p) => p.id), ['p1']);
      expect(unfiltered.map((p) => p.id), ['p1', 'p2']);
    },
  );
}
