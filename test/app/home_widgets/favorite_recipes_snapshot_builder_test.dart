import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/favorite_recipes_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/domain/repositories/recipe_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _StubRecipeRepository implements RecipeRepository {
  List<Recipe> recipes = const <Recipe>[];
  Failure? searchFailure;
  bool throwOnSearch = false;

  @override
  Future<Result<List<Recipe>, Failure>> search({
    String? query,
    Set<String> tags = const {},
    bool? favorite,
  }) async {
    if (throwOnSearch) {
      throw StateError('Simulated recipe search failure');
    }
    if (searchFailure != null) {
      return Err(searchFailure!);
    }
    return Ok(recipes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Recipe _recipe(String id, String title, [int mins = 0, bool fav = false]) =>
    Recipe(
      id: id,
      title: title,
      ingredients: const [],
      prepText: '',
      timeMinutes: mins,
      servings: 2,
      isFavorite: fav,
    );

void main() {
  final now = DateTime.utc(2026, 12, 2, 10);

  test(
    'prioritizes favorites preserving relative order, backfills, and caps at 4',
    () async {
      final repo = _StubRecipeRepository()
        ..recipes = [
          _recipe('n1', 'Zucchini Pasta', 25),
          _recipe('f1', 'Banana Bread', 60, true),
          _recipe('n2', 'Apple Pie', 75),
          _recipe('f2', 'Carrot Cake', 45, true),
          _recipe('n3', 'Soup', 120),
        ];
      final builder = FavoriteRecipesSnapshotBuilder(recipeRepository: repo);
      expect(builder.kind, HomeWidgetKind.favoriteRecipes);

      final payload = (await builder.buildPayload(
        hideValues: false,
        nowUtc: now,
      ))!;
      expect(payload['totalCount'], 5);
      expect(payload['overflowCount'], 1);
      expect(payload['items'], [
        {
          'id': 'f1',
          'title': 'Banana Bread',
          'prepTimeLabel': '1h',
          'isFavorite': true,
        },
        {
          'id': 'f2',
          'title': 'Carrot Cake',
          'prepTimeLabel': '45min',
          'isFavorite': true,
        },
        {
          'id': 'n1',
          'title': 'Zucchini Pasta',
          'prepTimeLabel': '25min',
          'isFavorite': false,
        },
        {
          'id': 'n2',
          'title': 'Apple Pie',
          'prepTimeLabel': '1h 15min',
          'isFavorite': false,
        },
      ]);
    },
  );

  test(
    'caps at 4 when more than 4 favorites exist and ignores hideValues',
    () async {
      final repo = _StubRecipeRepository()
        ..recipes = [
          for (var i = 1; i <= 5; i++) _recipe('f$i', 'Fav $i', i * 10, true),
          _recipe('n1', 'Non-fav', 15),
        ];
      final builder = FavoriteRecipesSnapshotBuilder(recipeRepository: repo);

      final payload = (await builder.buildPayload(
        hideValues: true,
        nowUtc: now,
      ))!;
      expect(payload['totalCount'], 6);
      expect(payload['overflowCount'], 2);
      final items = payload['items']! as List;
      expect(items.map((e) => (e as Map)['id']), ['f1', 'f2', 'f3', 'f4']);
      expect((items.first as Map)['title'], 'Fav 1');
    },
  );

  test('formats prep-time labels for zero, minutes, hours, and h+min', () {
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(-5), '');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(0), '');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(1), '1min');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(59), '59min');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(60), '1h');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(120), '2h');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(65), '1h 5min');
    expect(FavoriteRecipesSnapshotBuilder.prepTimeLabel(135), '2h 15min');
  });

  test(
    'handles empty state, Err failure, exception, and preserves cache',
    () async {
      final repo = _StubRecipeRepository();
      final builder = FavoriteRecipesSnapshotBuilder(recipeRepository: repo);

      expect(await builder.buildPayload(hideValues: false, nowUtc: now), {
        'totalCount': 0,
        'overflowCount': 0,
        'items': <Object?>[],
      });

      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final coord = HomeWidgetSyncCoordinator(
        widgetPort: port,
        settingsRepository: FakeSettingsRepository(),
        clock: FakeClock(now),
        builders: [builder],
      );
      await coord.syncAll();
      final raw = port.data[HomeWidgetKind.favoriteRecipes.storageKey];

      repo.searchFailure = const StorageFailure(detail: 'db error');
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: now),
        isNull,
      );
      await coord.syncAll();
      expect(port.data[HomeWidgetKind.favoriteRecipes.storageKey], raw);
      expect(port.updateCallCount, 1);

      repo.searchFailure = null;
      repo.throwOnSearch = true;
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: now),
        isNull,
      );
    },
  );
}
