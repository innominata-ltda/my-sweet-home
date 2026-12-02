import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/domain/repositories/recipe_repository.dart';

/// Builds the JSON snapshot payload for [HomeWidgetKind.favoriteRecipes].
///
/// Prioritizes favorite recipes while preserving relative order in each
/// bucket, backfills remaining slots up to [maxVisibleItems] with non-favorite
/// recipes, and emits prep-time badges for the 4x2 Android widget.
class FavoriteRecipesSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a snapshot builder backed by [recipeRepository].
  const FavoriteRecipesSnapshotBuilder({required this.recipeRepository});

  /// Maximum number of recipe rows rendered in the home screen widget.
  static const int maxVisibleItems = 4;

  /// Repository queried for saved recipes.
  final RecipeRepository recipeRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.favoriteRecipes;

  /// Formats [minutes] into a compact prep-time badge label.
  static String prepTimeLabel(int minutes) {
    if (minutes <= 0) {
      return '';
    }
    if (minutes < 60) {
      return '${minutes}min';
    }
    final h = minutes ~/ 60;
    final rem = minutes % 60;
    return rem == 0 ? '${h}h' : '${h}h ${rem}min';
  }

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final Result<List<Recipe>, Failure> result;
    try {
      result = await recipeRepository.search();
    } on Object {
      return null;
    }

    final List<Recipe> all;
    switch (result) {
      case Err():
        return null;
      case Ok(:final value):
        all = value;
    }

    final favorites = <Recipe>[];
    final nonFavorites = <Recipe>[];
    for (final recipe in all) {
      if (recipe.isFavorite) {
        favorites.add(recipe);
      } else {
        nonFavorites.add(recipe);
      }
    }

    final ordered = <Recipe>[...favorites, ...nonFavorites];
    final visibleMaps = ordered
        .take(maxVisibleItems)
        .map(
          (recipe) => <String, Object?>{
            'id': recipe.id,
            'title': recipe.title,
            'prepTimeLabel': prepTimeLabel(recipe.timeMinutes),
            'isFavorite': recipe.isFavorite,
          },
        )
        .toList(growable: false);

    final totalCount = all.length;
    final overflowCount = totalCount > maxVisibleItems
        ? totalCount - maxVisibleItems
        : 0;

    return <String, Object?>{
      'totalCount': totalCount,
      'overflowCount': overflowCount,
      'items': visibleMaps,
    };
  }
}
