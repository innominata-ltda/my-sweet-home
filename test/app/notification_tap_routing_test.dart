import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/app.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/notifications/notification_bootstrap.dart';
import 'package:my_sweet_home/data/database/database.dart';

void main() {
  group('MySweetHomeApp notification tap routing', () {
    late AppDatabase db;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.memory();
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'navigates to allowlisted payloads and ignores null/unknown safely',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('home-page')),
            ),
            GoRoute(
              path: '/tarefas',
              builder: (_, _) => const Scaffold(body: Text('tasks-page')),
            ),
            GoRoute(
              path: '/contas',
              builder: (_, _) => const Scaffold(body: Text('bills-page')),
            ),
            GoRoute(
              path: '/settings/casa',
              builder: (_, _) => const Scaffold(body: Text('household-page')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MySweetHomeApp(router: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('home-page'), findsOneWidget);

        dispatchNotificationTap('/tarefas');
        await tester.pumpAndSettle();
        expect(find.text('tasks-page'), findsOneWidget);

        dispatchNotificationTap('/contas');
        await tester.pumpAndSettle();
        expect(find.text('bills-page'), findsOneWidget);

        dispatchNotificationTap('/settings/casa');
        await tester.pumpAndSettle();
        expect(find.text('household-page'), findsOneWidget);

        // Null and unknown payloads must be ignored without crashing or navigating.
        dispatchNotificationTap(null);
        await tester.pumpAndSettle();
        expect(find.text('household-page'), findsOneWidget);

        dispatchNotificationTap('/not-allowed');
        await tester.pumpAndSettle();
        expect(find.text('household-page'), findsOneWidget);

        // Disposing clears the listener registered by MySweetHomeApp.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pump();
        expect(notificationTapHandler, isNull);
      },
    );
  });
}
