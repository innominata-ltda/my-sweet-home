import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/text/normalizer.dart';
import 'package:my_sweet_home/features/recipes/domain/models/ingredient.dart';

/// Minimal pantry stock snapshot used for recipe availability matching.
final class PantryStockSnapshot {
  const PantryStockSnapshot({required this.productId, required this.quantity});

  final String productId;
  final Quantity quantity;
}

/// Availability status of a recipe ingredient against current pantry stock.
enum IngredientStockStatus { available, insufficient, missing, unknown }

/// Cross-reference result for a single recipe ingredient.
final class IngredientStockMatch {
  const IngredientStockMatch({
    required this.ingredient,
    required this.status,
    this.stockItem,
  });

  final Ingredient ingredient;
  final IngredientStockStatus status;
  final PantryStockSnapshot? stockItem;

  bool get shouldSendToList => status != IngredientStockStatus.available;
}

/// Pure matcher comparing recipe ingredients against pantry stock snapshots.
abstract final class RecipeStockMatcher {
  static List<IngredientStockMatch> matchAll({
    required List<Ingredient> ingredients,
    required List<PantryStockSnapshot> stockItems,
    Map<String, String> productNamesById = const {},
    double scaleFactor = 1.0,
  }) {
    final byProductId = {for (final item in stockItems) item.productId: item};
    final byNormalizedName = <String, PantryStockSnapshot>{};
    for (final item in stockItems) {
      final rawName = productNamesById[item.productId];
      if (rawName != null && rawName.trim().isNotEmpty) {
        byNormalizedName[normalizeProductName(rawName)] = item;
      }
    }

    return ingredients
        .map((ingredient) {
          final stock =
              (ingredient.productId != null
                  ? byProductId[ingredient.productId!]
                  : null) ??
              byNormalizedName[normalizeProductName(ingredient.name)];

          if (stock == null) {
            return IngredientStockMatch(
              ingredient: ingredient,
              status: IngredientStockStatus.missing,
            );
          }

          final needed = ingredient.quantity;
          if (needed == null) {
            return IngredientStockMatch(
              ingredient: ingredient,
              status: stock.quantity.valueMilli > 0
                  ? IngredientStockStatus.available
                  : IngredientStockStatus.missing,
              stockItem: stock,
            );
          }

          if (needed.unit.dimension != stock.quantity.unit.dimension) {
            return IngredientStockMatch(
              ingredient: ingredient,
              status: IngredientStockStatus.unknown,
              stockItem: stock,
            );
          }

          final neededBaseMilli =
              (needed.valueMilli * needed.unit.milliPerUnit * scaleFactor)
                  .round();
          final stockBaseMilli =
              stock.quantity.valueMilli * stock.quantity.unit.milliPerUnit;

          return IngredientStockMatch(
            ingredient: ingredient,
            status: stockBaseMilli >= neededBaseMilli
                ? IngredientStockStatus.available
                : IngredientStockStatus.insufficient,
            stockItem: stock,
          );
        })
        .toList(growable: false);
  }

  /// Returns true when every ingredient is available in stock.
  static bool isReadyToCook(List<IngredientStockMatch> matches) =>
      matches.isNotEmpty &&
      matches.every((m) => m.status == IngredientStockStatus.available);

  /// Returns only ingredients that are missing, insufficient, or unknown.
  static List<Ingredient> missingIngredients(
    List<IngredientStockMatch> matches,
  ) => matches
      .where((m) => m.shouldSendToList)
      .map((m) => m.ingredient)
      .toList(growable: false);
}
