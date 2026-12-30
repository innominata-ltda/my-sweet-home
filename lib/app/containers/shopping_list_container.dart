import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/presentation/shopping_list_screen.dart';

/// Route container that supplies live category lookup maps for Market Mode.
class ShoppingListContainer extends ConsumerStatefulWidget {
  const ShoppingListContainer({
    super.key,
    required this.listId,
    this.onRegisterItems,
  });

  final String listId;
  final void Function(List<ShoppingItem> items)? onRegisterItems;

  @override
  ConsumerState<ShoppingListContainer> createState() =>
      _ShoppingListContainerState();
}

class _ShoppingListContainerState extends ConsumerState<ShoppingListContainer> {
  Map<String, String> _productCategoryById = const {};
  Map<String, String> _categoryLabelById = const {};

  @override
  void initState() {
    super.initState();
    unawaited(_loadCategoryMaps());
  }

  Future<void> _loadCategoryMaps() async {
    try {
      final productsRes = await ref
          .read(productRepositoryProvider)
          .search('', limit: 500);
      final categoriesRes = await ref.read(categoryRepositoryProvider).all();
      if (!mounted) return;
      setState(() {
        if (productsRes.isOk) {
          _productCategoryById = {
            for (final p in productsRes.valueOrNull!) p.id: p.categoryId,
          };
        }
        if (categoriesRes.isOk) {
          _categoryLabelById = {
            for (final c in categoriesRes.valueOrNull!) c.id.value: c.name,
          };
        }
      });
    } catch (_) {
      // Headless widget tests without databaseProvider render with default maps.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShoppingListScreen(
      listId: widget.listId,
      onRegisterItems: widget.onRegisterItems,
      productCategoryById: _productCategoryById,
      categoryLabelById: _categoryLabelById,
    );
  }
}
