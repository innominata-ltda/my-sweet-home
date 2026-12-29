import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/recipes/data/recipe_repository_provider.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_containers.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_recipe_repository.dart';
import '../../fakes/fake_settings_repository.dart';

class _FaultableRecipeRepo extends FakeRecipeRepository {
  _FaultableRecipeRepo(super.clock);

  bool fail = false;
  bool throwErr = false;

  @override
  Future<Result<List<Recipe>, Failure>> search({
    String? query,
    Set<String> tags = const {},
    bool? favorite,
  }) async {
    if (throwErr) throw StateError('db locked');
    if (fail) return const Err(StorageFailure(detail: 'db error'));
    return super.search(query: query, tags: tags, favorite: favorite);
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime.utc(2026, 12, 2, 10);

  Future<(FakeHomeWidgetPort, _FaultableRecipeRepo, ProviderContainer)> scope([
    String? route,
  ]) async {
    final db = AppDatabase.memory();
    final repo = _FaultableRecipeRepo(FakeClock(now));
    await repo.upsert(
      const NewRecipe(
        id: 'r-2',
        title: 'Bread',
        ingredients: [],
        prepText: '',
        timeMinutes: 90,
        servings: 2,
      ),
    );
    await repo.upsert(
      const NewRecipe(
        id: 'r-1',
        title: 'Cake',
        ingredients: [],
        prepText: '',
        timeMinutes: 45,
        servings: 2,
        isFavorite: true,
      ),
    );
    final port = FakeHomeWidgetPort();
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        recipeRepositoryProvider.overrideWithValue(repo),
        homeWidgetPortProvider.overrideWithValue(port),
        settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
        clockProvider.overrideWithValue(FakeClock(now)),
        homeWidgetSnapshotBuildersProvider.overrideWith(
          buildAppHomeWidgetSnapshotBuilders,
        ),
        if (route != null) initialRouteProvider.overrideWithValue(route),
      ],
    );
    addTearDown(db.close);
    addTearDown(port.dispose);
    addTearDown(c.dispose);
    return (port, repo, c);
  }

  test(
    'buildAppHomeWidgetSnapshotBuilders syncs favorite recipes via coordinator',
    () async {
      final (port, repo, c) = await scope();
      final kinds = c
          .read(homeWidgetSnapshotBuildersProvider)
          .map((b) => b.kind);
      expect(kinds, contains(HomeWidgetKind.favoriteRecipes));

      await c.read(homeWidgetSyncCoordinatorProvider).syncAll();
      final key = HomeWidgetKind.favoriteRecipes.storageKey;
      final raw = port.data[key] as String?;
      expect(raw, isNotNull);
      expect(raw, isNot(contains(r'R$')));
      final items =
          (HomeWidgetSnapshot.tryFromJsonString(raw)!.payload['items']! as List)
              .cast<Map<String, Object?>>();
      expect(items.map((e) => '${e['id']}:${e['prepTimeLabel']}'), [
        'r-1:45min',
        'r-2:1h 30min',
      ]);
      expect(
        port.updatedAndroidNames,
        contains('FavoriteRecipesWidgetProvider'),
      );

      final updatesBefore = port.updateCallCount;
      repo.fail = true;
      await c
          .read(homeWidgetSyncCoordinatorProvider)
          .syncKind(HomeWidgetKind.favoriteRecipes);
      repo.fail = false;
      repo.throwErr = true;
      await c
          .read(homeWidgetSyncCoordinatorProvider)
          .syncKind(HomeWidgetKind.favoriteRecipes);
      expect(port.data[key], raw);
      expect(port.updateCallCount, updatesBefore);
    },
  );

  testWidgets('GoRouter resolves recipe deep links and fallback', (t) async {
    for (final (uri, route) in const [
      ('mshwidget://recipes', '/receitas'),
      ('mshwidget://recipes/r-1', '/receitas/r-1'),
      ('mshwidget://recipes/%20', '/receitas'),
      ('mshwidget://recipes/', '/receitas'),
    ]) {
      expect(HomeWidgetDeepLink.resolveRoute(Uri.parse(uri)), route);
    }

    final (_, _, c) = await scope('mshwidget://recipes/r-1');
    final router = c.read(appRouterProvider);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await t.pumpAndSettle();
    final detail = t.widget<RecipeDetailContainer>(
      find.byType(RecipeDetailContainer),
    );
    expect(detail.recipeId, 'r-1');

    for (final uri in ['mshwidget://recipes', 'mshwidget://recipes/%20']) {
      router.go(uri);
      await t.pumpAndSettle();
      expect(find.byType(RecipeListContainer), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });

  test('Android manifest, XML, strings parity, and Kotlin contracts', () {
    const mainDir = 'android/app/src/main';
    const resDir = '$mainDir/res';
    String check(String path, String joined) {
      final text = File(path).readAsStringSync();
      for (final p in joined.split(';')) {
        expect(text, contains(p), reason: '$path missing $p');
      }
      return text;
    }

    final manifest = check(
      '$mainDir/AndroidManifest.xml',
      'android:allowBackup="false";QuickActionsWidgetProvider;MonthBalanceWidgetProvider;DueBillsWidgetProvider;TodayTasksWidgetProvider;ShoppingListWidgetProvider;MascotMomoWidgetProvider;StockAlertWidgetProvider;EconomyGoalWidgetProvider',
    );
    final receiverMatch = RegExp(
      r'<receiver\b[^>]*android:name="\.widgets\.FavoriteRecipesWidgetProvider"[\s\S]*?</receiver>',
    ).firstMatch(manifest);
    expect(receiverMatch, isNotNull);
    expect(receiverMatch!.group(0), contains('android:exported="true"'));
    expect(receiverMatch.group(0), contains('APPWIDGET_UPDATE'));
    expect(
      receiverMatch.group(0),
      contains('@xml/widget_favorite_recipes_info'),
    );
    check(
      '$resDir/xml/widget_favorite_recipes_info.xml',
      'minWidth="250dp";minHeight="110dp";minResizeWidth="180dp";minResizeHeight="110dp";resizeMode="horizontal|vertical";updatePeriodMillis="1800000";targetCellWidth="4";targetCellHeight="2";@layout/widget_favorite_recipes',
    );
    final layout = check(
      '$resDir/layout/widget_favorite_recipes.xml',
      'widget_favorite_recipes_header;widget_favorite_recipes_badge;widget_favorite_recipes_overflow;widget_favorite_recipes_empty',
    );
    expect(layout, isNot(contains('?android:')));
    for (var i = 0; i < 4; i++) {
      expect(layout, contains('row_recipe_$i'));
      expect(layout, contains('recipe_fav_$i'));
      expect(layout, contains('recipe_title_$i'));
      expect(layout, contains('recipe_time_$i'));
    }
    check(
      '$mainDir/kotlin/br/com/innominata/mysweethome/widgets/FavoriteRecipesWidgetProvider.kt',
      'BaseHomeWidgetProvider();msh_widget_favorite_recipes;mshwidget://recipes;Uri.encode;widget_favorite_recipes_root;widget_favorite_recipes_header;widget_favorite_recipes_overflow;widget_favorite_recipes_empty',
    );

    final en = check(
      '$resDir/values/widget_favorite_recipes_strings.xml',
      'Add your first recipe',
    );
    final pt = check(
      '$resDir/values-pt/widget_favorite_recipes_strings.xml',
      'Adicione sua primeira receita',
    );
    final re = RegExp(r'<string\s+name="([^"]+)"');
    final enKeys = re.allMatches(en).map((m) => m.group(1)!).toSet();
    expect(enKeys, isNotEmpty);
    expect(re.allMatches(pt).map((m) => m.group(1)!).toSet(), equals(enKeys));
  });
}
