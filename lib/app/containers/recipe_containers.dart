import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/recipes/data/recipe_repository_provider.dart';
import 'package:my_sweet_home/features/recipes/domain/services/ingredient_scaler.dart';
import 'package:my_sweet_home/features/recipes/domain/usecases/recipe_stock_matcher.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_detail_controller.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_list_controller.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_list_screen.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_providers.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/stock/data/stock_repository_provider.dart';

class RecipeListContainer extends ConsumerStatefulWidget {
  const RecipeListContainer({super.key});

  @override
  ConsumerState<RecipeListContainer> createState() =>
      _RecipeListContainerState();
}

class _RecipeListContainerState extends ConsumerState<RecipeListContainer> {
  late final RecipeListController _controller;

  @override
  void initState() {
    super.initState();
    _controller = RecipeListController(ref.read(recipeRepositoryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RecipeListScreen(controller: _controller);
  }
}

class RecipeDetailContainer extends ConsumerStatefulWidget {
  final String recipeId;

  const RecipeDetailContainer({super.key, required this.recipeId});

  @override
  ConsumerState<RecipeDetailContainer> createState() =>
      _RecipeDetailContainerState();
}

class _RecipeDetailContainerState extends ConsumerState<RecipeDetailContainer> {
  late final RecipeDetailController _controller;
  List<PantryStockSnapshot> _stockItems = const [];
  Map<String, String> _productNamesById = const {};

  @override
  void initState() {
    super.initState();
    _controller = RecipeDetailController(
      ref.read(recipeRepositoryProvider),
      widget.recipeId,
    );
    unawaited(_loadStockContext());
  }

  Future<void> _loadStockContext() async {
    final stockRes = await ref.read(stockRepositoryProvider).getStockItems();
    final productsRes = await ref
        .read(productRepositoryProvider)
        .search('', limit: 500);
    if (!mounted) return;
    setState(() {
      if (stockRes.isOk) {
        _stockItems = stockRes.valueOrNull!
            .map(
              (item) => PantryStockSnapshot(
                productId: item.productId,
                quantity: item.quantity,
              ),
            )
            .toList(growable: false);
      }
      if (productsRes.isOk) {
        _productNamesById = {
          for (final product in productsRes.valueOrNull!)
            product.id: product.canonicalName,
        };
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RecipeDetailScreen(
      controller: _controller,
      scaler: const StandardIngredientScaler(),
      sendIngredientsUseCase: ref.watch(
        sendIngredientsToShoppingListUseCaseProvider,
      ),
      shoppingListRepository: ref.watch(shoppingListRepositoryProvider),
      stockItems: _stockItems,
      productNamesById: _productNamesById,
    );
  }
}
