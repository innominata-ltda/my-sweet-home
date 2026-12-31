import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/app.dart';
import 'package:my_sweet_home/app/bootstrap.dart';
import 'package:my_sweet_home/app/database_recovery_screen.dart';
import 'package:my_sweet_home/app/error_boundary.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/l10n/active_localizations_provider.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/app/task_presets/task_preset_di_overrides.dart';
import 'package:my_sweet_home/app/tasks/calendar_bills_di_overrides.dart';
import 'package:my_sweet_home/features/task_presets/data/task_preset_providers.dart';
import 'package:my_sweet_home/app/sync/sync_di_overrides.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/notifications/notification_bootstrap.dart';
import 'package:my_sweet_home/core/recurrence/materializer.dart';
import 'package:my_sweet_home/data/settings/drift_settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:my_sweet_home/data/seed_loader.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_materializer.dart';
import 'package:my_sweet_home/features/bills/domain/due_date_policy.dart';
import 'package:my_sweet_home/features/expenses/data/recurrence/expense_materializer.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeLocalNotifications(
    FlutterLocalNotificationsPlugin(),
    onNotificationTap: (response) => dispatchNotificationTap(response.payload),
  );

  setupGlobalErrorHandling();

  try {
    final vault = DefaultDatabaseVault();
    final opening = await vault.open();

    switch (opening) {
      case VaultReady(:final db):
        await _runAppWithDatabase(db);
      case VaultConversionFailed(:final plaintextDb):
        runApp(
          DatabaseRecoveryScreen(
            opening: opening,
            vault: vault,
            onContinueWithPlaintext: () => _runAppWithDatabase(plaintextDb),
          ),
        );
      case VaultKeyUnavailable():
        runApp(
          DatabaseRecoveryScreen(
            opening: opening,
            vault: vault,
            onRestartComplete: () async => main(),
          ),
        );
    }
  } catch (_) {
    runApp(const ErrorBoundaryScreen());
  }
}

Future<void> _runAppWithDatabase(AppDatabase db) async {
  const clock = SystemClock();
  const idGen = UuidV7Generator();

  final seedLoader = SeedLoader(db, idGen, clock);
  await seedLoader.loadIfNeeded();

  final expenseMat = ExpenseMaterializer(db: db, idGenerator: idGen);
  final billRepo = DriftBillRepository(db, idGenerator: idGen);
  final paymentRepo = DriftBillPaymentRepository(db);
  final billMat = BillMaterializer(
    billRepo: billRepo,
    paymentRepo: paymentRepo,
    dueDatePolicy: const StandardDueDatePolicy(),
  );

  final materializerUseCase = DefaultMaterializeRecurrences(
    materializers: [expenseMat, billMat],
    clock: clock,
  );
  final trashPolicy = DriftTrashPolicy.system(db: db);

  await bootstrap(materializerUseCase, trashPolicy: trashPolicy);

  var initialRoute = '/';
  try {
    final onboardingCompleted = await DriftSettingsRepository(db)
        .isOnboardingCompleted();
    if (!onboardingCompleted) {
      initialRoute = '/onboarding';
    }
  } catch (_) {}

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialRouteProvider.overrideWithValue(initialRoute),
        homeWidgetSnapshotBuildersProvider.overrideWith(
          buildAppHomeWidgetSnapshotBuilders,
        ),
        homeWidgetActionDispatcherProvider.overrideWith(
          buildAppHomeWidgetActionDispatcher,
        ),
        taskCreatedHookProvider.overrideWith(buildAppTaskCreatedHook),
        derivedDataRebuildersProvider.overrideWith(
          buildAppDerivedDataRebuilders,
        ),
        householdBackupPortProvider.overrideWith(buildAppHouseholdBackupPort),
        activeAppLocalizationsProvider.overrideWith(
          (ref) =>
              resolveNotificationLocalizations(ref.watch(appLocaleProvider)),
        ),
        ...calendarBillsDiOverrides,
      ],
      child: const MySweetHomeApp(),
    ),
  );
}
