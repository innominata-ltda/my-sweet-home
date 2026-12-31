import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';

part 'product_list_provider.g.dart';

@riverpod
class ProductSearchQuery extends _$ProductSearchQuery {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }
}

/// Unfiltered product catalog independent of [productSearchQueryProvider].
///
/// Use this provider in modal pickers, OCR review, and cross-feature screens
/// so an active search on `ProductsPage` does not hide products elsewhere.
@riverpod
Future<List<Product>> allProducts(Ref ref) async {
  final repository = ref.watch(productRepositoryProvider);
  final result = await repository.search('');
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
}

@riverpod
Future<List<Product>> productList(Ref ref) async {
  final query = ref.watch(productSearchQueryProvider);
  final repository = ref.watch(productRepositoryProvider);

  if (query.isEmpty) {
    // For simplicity, without query return latest products, or empty list to force search.
    // SPEC-002 does not specify whether initial list is empty, but "product screen: list" suggests
    // listing products (or index) or at least searching.
    // Vamos buscar tudo com limite
    final result = await repository.search('');
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw failure,
    };
  }

  final result = await repository.search(query);
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
}
