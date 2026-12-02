import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/dashboard_screen.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/expenses/presentation/quick_add_expense_container.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_capture_screen.dart';
import 'package:my_sweet_home/features/shopping/presentation/shopping_list_screen.dart';
import 'package:my_sweet_home/features/tasks/presentation/calendar_page.dart';

void main() {
  const actions = ['expense', 'ocr', 'shopping', 'tasks'];

  group('Quick Actions HomeWidgetDeepLink.resolveRoute', () {
    test('maps all 4 quick-action URIs and falls back to / on invalid', () {
      const expected = <String, String>{
        'mshwidget://quick/expense': '/despesas/nova',
        'mshwidget://quick/ocr': '/ocr',
        'mshwidget://quick/shopping': '/listas',
        'mshwidget://quick/tasks': '/tarefas',
        'mshwidget://quick/invalid': '/',
        'mshwidget://quick': '/',
      };
      for (final entry in expected.entries) {
        expect(
          HomeWidgetDeepLink.resolveRoute(Uri.parse(entry.key)),
          entry.value,
          reason: 'Unexpected route for ${entry.key}',
        );
      }
    });
  });

  group('Quick Actions appRouterProvider navigation', () {
    late AppDatabase db;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.memory();
    });

    tearDown(() async => db.close());

    testWidgets('routes all 4 quick-action URIs and invalid fallback', (
      tester,
    ) async {
      final cases = <(String uri, String path, Type screen)>[
        (
          'mshwidget://quick/expense',
          '/despesas/nova',
          QuickAddExpenseContainer,
        ),
        ('mshwidget://quick/ocr', '/ocr', OcrCaptureScreen),
        ('mshwidget://quick/shopping', '/listas', ShoppingListScreen),
        ('mshwidget://quick/tasks', '/tarefas', CalendarPage),
        ('mshwidget://quick/invalid', '/', DashboardScreen),
      ];

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialRouteProvider.overrideWithValue(cases.first.$1),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(appRouterProvider, (_, _) {});
      addTearDown(sub.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: lightTheme(),
            locale: const Locale('pt'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: container.read(appRouterProvider),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final router = container.read(appRouterProvider);
      expect(router.state.uri.path, cases.first.$2);
      expect(find.byType(cases.first.$3), findsOneWidget);

      for (final (uri, expectedPath, expectedScreen) in cases.skip(1)) {
        router.go(uri);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, expectedPath, reason: 'URI $uri');
        expect(find.byType(expectedScreen), findsOneWidget, reason: 'URI $uri');
      }
    });
  });

  group('Quick Actions Android manifest, layout, and resources', () {
    test('AndroidManifest declares QuickActionsWidgetProvider safely', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);

      final block = RegExp(
        r'<receiver[\s\S]*?android:name="\.widgets\.QuickActionsWidgetProvider"[\s\S]*?</receiver>',
      ).stringMatch(manifest);
      expect(block, isNotNull);
      expect(block!.contains('android:exported="true"'), isTrue);
      expect(
        block.contains('android.appwidget.action.APPWIDGET_UPDATE'),
        isTrue,
      );
      expect(
        block.contains('android:resource="@xml/widget_quick_actions_info"'),
        isTrue,
      );
    });

    test(
      'widget info, layout, drawables, strings, and provider match spec',
      () {
        final info = File(
          'android/app/src/main/res/xml/widget_quick_actions_info.xml',
        ).readAsStringSync();
        for (final attr in [
          'android:initialLayout="@layout/widget_quick_actions"',
          'android:minWidth="250dp"',
          'android:minHeight="40dp"',
          'android:minResizeWidth="110dp"',
          'android:minResizeHeight="40dp"',
          'android:resizeMode="horizontal|vertical"',
          'android:updatePeriodMillis="0"',
        ]) {
          expect(info.contains(attr), isTrue, reason: 'Missing $attr');
        }

        final layout = File(
          'android/app/src/main/res/layout/widget_quick_actions.xml',
        ).readAsStringSync();
        expect(layout.contains('@style/WidgetContainer'), isTrue);
        expect(layout.contains('@color/widget_'), isTrue);

        final en = File(
          'android/app/src/main/res/values/widget_quick_actions_strings.xml',
        ).readAsStringSync();
        final pt = File(
          'android/app/src/main/res/values-pt/widget_quick_actions_strings.xml',
        ).readAsStringSync();
        final provider = File(
          'android/app/src/main/kotlin/br/com/innominata/mysweethome/widgets/QuickActionsWidgetProvider.kt',
        ).readAsStringSync();

        expect(
          provider.contains(
            'class QuickActionsWidgetProvider : BaseHomeWidgetProvider()',
          ),
          isTrue,
        );
        expect(provider.contains('R.layout.widget_quick_actions'), isTrue);
        for (final key in [
          'widget_quick_actions_name',
          'widget_quick_actions_description',
        ]) {
          expect(en.contains('name="$key"'), isTrue);
          expect(pt.contains('name="$key"'), isTrue);
        }

        for (final action in actions) {
          expect(layout.contains('@+id/btn_quick_$action'), isTrue);
          expect(layout.contains('@+id/btn_quick_${action}_grid'), isTrue);
          expect(
            layout.contains(
              'android:contentDescription="@string/widget_quick_${action}_cd"',
            ),
            isTrue,
          );
          expect(layout.contains('@drawable/ic_widget_$action'), isTrue);
          expect(
            File('android/app/src/main/res/drawable/ic_widget_$action.xml')
                .existsSync(),
            isTrue,
          );
          expect(en.contains('name="widget_quick_${action}_label"'), isTrue);
          expect(en.contains('name="widget_quick_${action}_cd"'), isTrue);
          expect(pt.contains('name="widget_quick_${action}_label"'), isTrue);
          expect(pt.contains('name="widget_quick_${action}_cd"'), isTrue);
          expect(provider.contains('mshwidget://quick/$action'), isTrue);
        }
      },
    );
  });
}
