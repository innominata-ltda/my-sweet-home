import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/features/shopping/data/drift_shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/domain/services/shopping_item_parser.dart';

final shoppingItemParserProvider = Provider<ShoppingItemParser>((ref) {
  return const DefaultShoppingItemParser();
});

final shoppingListRepositoryProvider = Provider<ShoppingListRepository>((ref) {
  return DriftShoppingListRepository(
    ref.watch(databaseProvider),
    ref.watch(shoppingItemParserProvider),
    ref.watch(clockProvider),
  );
});
