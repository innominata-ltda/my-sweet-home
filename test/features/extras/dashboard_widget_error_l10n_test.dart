import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/features/extras/presentation/shopping_list_widget.dart';
import 'package:my_sweet_home/features/extras/presentation/shopping_list_widget_controller.dart';
import 'package:my_sweet_home/features/extras/presentation/today_tasks_widget.dart';
import 'package:my_sweet_home/features/extras/presentation/today_tasks_widget_controller.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart' as tm;
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

class _FlakyTaskRepo implements TaskRepository {
  _FlakyTaskRepo(this.failCount);
  final int failCount;
  int calls = 0;

  @override
  Future<Result<List<tm.Task>, Failure>> inRange(tm.DateTimeRange r) async {
    calls++;
    return calls <= failCount
        ? const Err(StorageFailure(detail: 'RAW_TASK_DB_ERROR'))
        : const Ok([]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FlakyShoppingRepo implements ShoppingListRepository {
  _FlakyShoppingRepo(this.failCount);
  final int failCount;
  int calls = 0;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async {
    calls++;
    return calls <= failCount
        ? const Err(StorageFailure(detail: 'RAW_SHOPPING_DB_ERROR'))
        : const Ok([]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapLocalized(Locale locale, Widget child) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets(
    'TodayTasksWidget localizes errors without raw failure and retries',
    (tester) async {
      final repo = _FlakyTaskRepo(2);
      final controller = TodayTasksWidgetController(taskRepository: repo);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapLocalized(
          const Locale('en'),
          TodayTasksWidget(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Could not load today's tasks."), findsOneWidget);
      expect(find.textContaining('RAW_TASK_DB_ERROR'), findsNothing);
      final retryBtn = find.byKey(const Key('today_tasks_widget_retry_button'));
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
      expect(find.text("Could not load today's tasks."), findsOneWidget);

      await tester.tap(retryBtn);
      await tester.pumpAndSettle();
      expect(repo.calls, 3);
      expect(find.text('No tasks for today'), findsOneWidget);
    },
  );

  testWidgets('TodayTasksWidget renders Portuguese error copy', (tester) async {
    final controller = TodayTasksWidgetController(
      taskRepository: _FlakyTaskRepo(1),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrapLocalized(
        const Locale('pt'),
        TodayTasksWidget(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível carregar as tarefas de hoje.'),
      findsOneWidget,
    );
    expect(find.textContaining('RAW_TASK_DB_ERROR'), findsNothing);
  });

  testWidgets(
    'ShoppingListWidget localizes errors without raw failure and retries',
    (tester) async {
      final repo = _FlakyShoppingRepo(1);
      final controller = ShoppingListWidgetController(
        shoppingListRepository: repo,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapLocalized(
          const Locale('en'),
          ShoppingListWidget(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load your shopping lists.'), findsOneWidget);
      expect(find.textContaining('RAW_SHOPPING_DB_ERROR'), findsNothing);
      await tester.tap(
        find.byKey(const Key('shopping_list_widget_retry_button')),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
      expect(find.text('No shopping lists'), findsOneWidget);
    },
  );

  testWidgets('ShoppingListWidget renders Portuguese error copy', (
    tester,
  ) async {
    final controller = ShoppingListWidgetController(
      shoppingListRepository: _FlakyShoppingRepo(1),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrapLocalized(
        const Locale('pt'),
        ShoppingListWidget(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível carregar suas listas de compras.'),
      findsOneWidget,
    );
    expect(find.textContaining('RAW_SHOPPING_DB_ERROR'), findsNothing);
  });

  testWidgets('SettingsPage uses distinct icons for Tutorial and Language', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapLocalized(const Locale('en'), const SettingsPage()),
    );
    await tester.pumpAndSettle();
    final tutorialIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('settings_tutorial_tile')),
        matching: find.byType(Icon),
      ),
    );
    final languageIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('settings_language_tile')),
        matching: find.byType(Icon),
      ),
    );
    expect(tutorialIcon.icon, AppIcons.help);
    expect(languageIcon.icon, AppIcons.language);
    expect(tutorialIcon.icon, isNot(equals(languageIcon.icon)));
  });
}
