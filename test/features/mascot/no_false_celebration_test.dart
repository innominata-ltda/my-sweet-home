import 'package:flutter/material.dart' hide DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/dashboard/presentation/recipes_dashboard_card.dart';
import 'package:my_sweet_home/app/dashboard/presentation/today_tasks_widget_controller.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/design_system/components/cute_checkbox.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/celebration_overlay.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/domain/repositories/recipe_repository.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/presentation/day_view.dart';

class _MockRecipeRepository extends Mock implements RecipeRepository {}

class _MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      DateTimeRange(start: DateTime(2026), end: DateTime(2026, 1, 2)),
    );
  });

  testWidgets('RecipesDashboardCard renders error state on Err', (
    tester,
  ) async {
    final repo = _MockRecipeRepository();
    when(() => repo.search(favorite: true)).thenAnswer(
      (_) async =>
          const Err<List<Recipe>, Failure>(StorageFailure(detail: 'db error')),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: RecipesDashboardCard(repository: repo)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Erro ao carregar receitas favoritas.'), findsOneWidget);
    expect(find.text('Nenhuma receita favoritada ainda.'), findsNothing);
  });

  testWidgets('DayView does not celebrate when onToggleComplete fails', (
    tester,
  ) async {
    final day = DateTime(2026, 6, 15);
    final task = Task(
      id: 't1',
      title: 'Wash dishes',
      dueAt: DateTime(2026, 6, 15, 10),
      allDay: false,
      isCompleted: false,
      syncState: SyncState.synced,
      createdAt: day,
      updatedAt: day,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DayView(
            date: day,
            tasks: [task],
            onToggleComplete: (_, _) async => false,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(CuteCheckbox));
    await tester.pump();
    expect(find.byType(CelebrationOverlay), findsNothing);
  });

  test(
    'TodayTasksWidgetController.toggleComplete returns false on Err',
    () async {
      final repo = _MockTaskRepository();
      when(() => repo.inRange(any())).thenAnswer((_) async => const Ok([]));
      when(() => repo.complete(any())).thenAnswer(
        (_) async => const Err<Task, Failure>(StorageFailure(detail: 'fail')),
      );

      final controller = TodayTasksWidgetController(taskRepository: repo);
      addTearDown(controller.dispose);
      await Future<void>.delayed(Duration.zero);

      final ok = await controller.toggleComplete('t1');
      expect(ok, isFalse);
    },
  );
}
