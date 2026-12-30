import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/recipes/domain/models/ingredient.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/domain/services/ingredient_scaler.dart';
import 'package:my_sweet_home/features/recipes/domain/usecases/recipe_stock_matcher.dart';
import 'package:my_sweet_home/features/recipes/domain/usecases/send_ingredients_to_shopping_list_usecase.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_detail_controller.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_recipe_repository.dart';
import '../../fakes/sequential_id_generator.dart';

class _FakeShoppingRepo implements ShoppingListRepository {
  _FakeShoppingRepo(this.list);
  ShoppingList list;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async => Ok([list]);
  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async => Ok(list);
  @override
  Future<Result<void, Failure>> save(ShoppingList updated) async {
    list = updated;
    return const Ok(null);
  }
}

void main() {
  test(
    'SendIngredientsToShoppingListUseCase filters via onlyIngredients',
    () async {
      final shoppingRepo = _FakeShoppingRepo(
        ShoppingList(
          id: 'list-1',
          name: 'Groceries',
          items: const [],
          createdAt: DateTime.utc(2026, 12, 28),
        ),
      );
      final useCase = SendIngredientsToShoppingListUseCase(
        shoppingRepo,
        SequentialIdGenerator(),
      );
      const rice = Ingredient(
        name: 'Rice',
        quantity: Quantity(1000, Unit.kg),
        productId: 'p-rice',
      );
      const beans = Ingredient(
        name: 'Beans',
        quantity: Quantity(500, Unit.g),
        productId: 'p-beans',
      );
      const recipe = Recipe(
        id: 'r1',
        title: 'Rice & Beans',
        ingredients: [rice, beans],
        prepText: 'Cook',
        timeMinutes: 30,
        servings: 2,
      );

      final res = await useCase(
        listId: 'list-1',
        recipe: recipe,
        targetServings: 2,
        onlyIngredients: const [beans],
      );
      expect(res.isOk, isTrue);
      expect(shoppingRepo.list.items.map((i) => i.parsedName), ['Beans']);
    },
  );

  testWidgets('shows badges and sends only missing ingredients', (
    tester,
  ) async {
    final recipeRepo = FakeRecipeRepository(FakeClock(DateTime.utc(2026, 12)));
    final created = (await recipeRepo.upsert(
      const NewRecipe(
        title: 'Pasta',
        ingredients: [
          Ingredient(
            name: 'Pasta',
            quantity: Quantity(500, Unit.g),
            productId: 'p-pasta',
          ),
          Ingredient(
            name: 'Tomato Sauce',
            quantity: Quantity(300, Unit.g),
            productId: 'p-sauce',
          ),
        ],
        prepText: 'Boil',
        timeMinutes: 20,
        servings: 2,
      ),
    )).valueOrNull!;
    final shoppingRepo = _FakeShoppingRepo(
      ShoppingList(
        id: 'list-1',
        name: 'Groceries',
        items: const [],
        createdAt: DateTime.utc(2026, 12, 28),
      ),
    );
    final controller = RecipeDetailController(recipeRepo, created.id);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: RecipeDetailScreen(
          controller: controller,
          scaler: const StandardIngredientScaler(),
          shoppingListRepository: shoppingRepo,
          sendIngredientsUseCase: SendIngredientsToShoppingListUseCase(
            shoppingRepo,
            SequentialIdGenerator(),
          ),
          stockItems: const [
            PantryStockSnapshot(
              productId: 'p-pasta',
              quantity: Quantity(1000, Unit.g),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.recipeStockAvailable), findsOneWidget);
    expect(find.text(l10n.recipeStockMissing), findsOneWidget);
    expect(find.byKey(const Key('recipe_ready_to_cook_banner')), findsNothing);
    expect(find.text(l10n.recipeSendMissingIngredientsButton), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('send_ingredients_to_shopping_button')),
    );
    await tester.pumpAndSettle();

    expect(shoppingRepo.list.items.map((i) => i.parsedName), ['Tomato Sauce']);
  });

  testWidgets('shows Ready to cook banner when all ingredients are in stock', (
    tester,
  ) async {
    final recipeRepo = FakeRecipeRepository(FakeClock(DateTime.utc(2026, 12)));
    final created = (await recipeRepo.upsert(
      const NewRecipe(
        title: 'Toast',
        ingredients: [
          Ingredient(
            name: 'Bread',
            quantity: Quantity(2, Unit.un),
            productId: 'p-bread',
          ),
        ],
        prepText: 'Toast it',
        timeMinutes: 5,
        servings: 1,
      ),
    )).valueOrNull!;
    final controller = RecipeDetailController(recipeRepo, created.id);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: RecipeDetailScreen(
          controller: controller,
          scaler: const StandardIngredientScaler(),
          stockItems: const [
            PantryStockSnapshot(
              productId: 'p-bread',
              quantity: Quantity(4, Unit.un),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('recipe_ready_to_cook_banner')),
      findsOneWidget,
    );
    expect(find.text(l10n.recipeStockReadyToCook), findsOneWidget);
  });

  testWidgets('shows Unknown badge on incompatible stock unit dimension', (
    tester,
  ) async {
    final recipeRepo = FakeRecipeRepository(FakeClock(DateTime.utc(2026, 12)));
    final created = (await recipeRepo.upsert(
      const NewRecipe(
        title: 'Soup',
        ingredients: [
          Ingredient(
            name: 'Broth',
            quantity: Quantity(500, Unit.ml),
            productId: 'p-broth',
          ),
        ],
        prepText: 'Heat',
        timeMinutes: 10,
        servings: 2,
      ),
    )).valueOrNull!;
    final controller = RecipeDetailController(recipeRepo, created.id);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: RecipeDetailScreen(
          controller: controller,
          scaler: const StandardIngredientScaler(),
          stockItems: const [
            PantryStockSnapshot(
              productId: 'p-broth',
              quantity: Quantity(2, Unit.kg),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.recipeStockUnknown), findsOneWidget);
    expect(find.text(l10n.recipeStockMissing), findsNothing);
  });
}
