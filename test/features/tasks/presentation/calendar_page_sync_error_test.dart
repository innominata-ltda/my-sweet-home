import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart' hide DateTimeRange;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/task_sync_service.dart';
import 'package:my_sweet_home/features/tasks/presentation/calendar_page.dart';

import '../../../fakes/fake_clock.dart';
import '../../../fakes/fake_settings_repository.dart';

class _MockTaskSyncService extends Mock implements TaskSyncService {}

class _EmptyTaskRepository extends Mock implements TaskRepository {
  @override
  Future<Result<List<Task>, Failure>> inRange(DateTimeRange r) async =>
      const Ok(<Task>[]);

  @override
  Future<Result<List<Task>, Failure>> withoutDueDate() async =>
      const Ok(<Task>[]);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUpAll(() {
    registerFallbackValue(
      DateTimeRange(
        start: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 1, 2),
      ),
    );
  });

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpAndTapGoogleSync(
    WidgetTester tester, {
    required Failure failure,
  }) async {
    final mockSync = _MockTaskSyncService();
    when(
      () => mockSync.sync(
        window: any(named: 'window'),
        lastSyncAt: any(named: 'lastSyncAt'),
        syncFutureOnly: any(named: 'syncFutureOnly'),
      ),
    ).thenAnswer((_) async => Err(failure));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          taskRepositoryProvider.overrideWithValue(_EmptyTaskRepository()),
          clockProvider.overrideWithValue(FakeClock(DateTime.utc(2026, 12, 2))),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          taskSyncServiceProvider.overrideWithValue(mockSync),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('pt')],
          home: CalendarPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.google));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'CalendarPage renders readable CalendarFailure message instead of Instance of',
    (tester) async {
      await pumpAndTapGoogleSync(
        tester,
        failure: const CalendarFailure(
          'Google Sign-In client configuration error: serverClientId must be provided on Android',
        ),
      );

      expect(
        find.textContaining('serverClientId must be provided on Android'),
        findsNothing,
      );
      expect(
        find.textContaining('Falha na integração com o calendário.'),
        findsOneWidget,
      );
      expect(find.textContaining('Instance of'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    },
  );

  testWidgets('CalendarPage maps network CalendarFailure safely', (
    tester,
  ) async {
    await pumpAndTapGoogleSync(
      tester,
      failure: const CalendarFailure('socket timeout', isNetworkError: true),
    );
    expect(find.textContaining('Instance of'), findsNothing);
    expect(find.textContaining('socket timeout'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('CalendarPage maps PermissionFailure safely', (tester) async {
    await pumpAndTapGoogleSync(
      tester,
      failure: const PermissionFailure(permission: 'calendar_sync'),
    );
    expect(find.textContaining('Instance of'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
