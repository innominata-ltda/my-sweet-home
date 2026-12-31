import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/features/recipes/data/repositories/drift_recipe_repository.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';

import '../../fakes/fake_clock.dart';

void main() {
  late AppDatabase db;
  late DriftRecipeRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = DriftRecipeRepository(db, FakeClock(DateTime.utc(2026, 1, 1)));
  });

  tearDown(() => db.close());

  test(
    'search folds accents for matching and sorts with folded collation',
    () async {
      await repo.upsert(
        const NewRecipe(
          title: 'Bolo',
          ingredients: [],
          prepText: 'Bake',
          timeMinutes: 30,
          servings: 4,
        ),
      );
      await repo.upsert(
        const NewRecipe(
          title: '\u00c1gua Saborizada',
          ingredients: [],
          prepText: 'Mix',
          timeMinutes: 5,
          servings: 2,
        ),
      );
      await repo.upsert(
        const NewRecipe(
          title: 'P\u00e3o Caseiro',
          ingredients: [],
          prepText: 'Bake',
          timeMinutes: 60,
          servings: 6,
        ),
      );

      final all = (await repo.search()).valueOrNull!;
      expect(all.map((r) => r.title).toList(), [
        '\u00c1gua Saborizada',
        'Bolo',
        'P\u00e3o Caseiro',
      ]);

      final pao = (await repo.search(query: 'pao')).valueOrNull!;
      expect(pao.map((r) => r.title).toList(), ['P\u00e3o Caseiro']);

      final agua = (await repo.search(query: 'AGUA')).valueOrNull!;
      expect(agua.map((r) => r.title).toList(), ['\u00c1gua Saborizada']);
    },
  );
}
