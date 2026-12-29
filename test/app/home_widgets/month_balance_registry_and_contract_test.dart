import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/month_balance_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _ConfigurableMonthSummaryRepo implements MonthSummaryRepository {
  bool fail = false;

  @override
  Future<Result<MonthSummary, Failure>> summarize(YearMonth month) async {
    if (fail) {
      return const Err(StorageFailure(detail: 'summary read failed'));
    }
    return Ok(
      MonthSummary(
        month: month,
        actual: const Money(75000),
        budget: const Money(150000),
        remaining: const Money(75000),
        byCategory: const <CategorySlice>[],
        monthsOfHistory: 1,
      ),
    );
  }
}

void main() {
  final nowUtc = DateTime.utc(2026, 12, 1, 14, 0);

  group('MonthBalance coordinator, registry, and contracts', () {
    test(
      'coordinator publishes snapshot and preserves cache on Err fault',
      () async {
        final repo = _ConfigurableMonthSummaryRepo();
        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);
        final coordinator = HomeWidgetSyncCoordinator(
          widgetPort: port,
          settingsRepository: FakeSettingsRepository(),
          clock: FakeClock(nowUtc),
          builders: [MonthBalanceSnapshotBuilder(monthSummaryRepository: repo)],
        );

        await coordinator.syncAll();
        final rawInitial =
            port.data[HomeWidgetKind.monthBalance.storageKey] as String?;
        expect(rawInitial, isNotNull);
        expect(port.updatedAndroidNames, ['MonthBalanceWidgetProvider']);
        final decoded = jsonDecode(rawInitial!) as Map<String, Object?>;
        expect((decoded['payload'] as Map<String, Object?>)['status'], 'ok');

        repo.fail = true;
        await coordinator.syncAll();
        expect(port.data[HomeWidgetKind.monthBalance.storageKey], rawInitial);
        expect(port.updateCallCount, 1);
      },
    );

    test(
      'buildAppHomeWidgetSnapshotBuilders wires MonthBalanceSnapshotBuilder',
      () async {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
        final db = AppDatabase.memory();
        addTearDown(db.close);

        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            monthSummaryRepositoryProvider.overrideWithValue(
              _ConfigurableMonthSummaryRepo(),
            ),
            homeWidgetPortProvider.overrideWithValue(port),
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(hideValuesEnabled: true),
            ),
            clockProvider.overrideWithValue(FakeClock(nowUtc)),
            homeWidgetSnapshotBuildersProvider.overrideWith(
              buildAppHomeWidgetSnapshotBuilders,
            ),
          ],
        );
        addTearDown(container.dispose);

        final builders = container.read(homeWidgetSnapshotBuildersProvider);
        expect(
          builders.map((b) => b.kind),
          contains(HomeWidgetKind.monthBalance),
        );

        await container.read(homeWidgetSyncCoordinatorProvider).syncAll();
        final snapshot = HomeWidgetSnapshot.tryFromJsonString(
          port.data[HomeWidgetKind.monthBalance.storageKey] as String?,
        );
        expect(snapshot!.hideValues, isTrue);
        expect(
          snapshot.payload['spentText'],
          HomeWidgetPrivacyMask.maskedValue,
        );
        expect(
          snapshot.payload['remainingText'],
          HomeWidgetPrivacyMask.maskedValue,
        );
        expect(
          snapshot.payload['budgetText'],
          HomeWidgetPrivacyMask.maskedValue,
        );
      },
    );

    test('deep links and Android manifest, layout, and string contracts', () {
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://expenses')),
        '/despesas',
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://budget')),
        '/orcamento',
      );

      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('.widgets.QuickActionsWidgetProvider'));
      final block = RegExp(
        r'<receiver\b[^>]*android:name="\.widgets\.MonthBalanceWidgetProvider"[\s\S]*?</receiver>',
      ).stringMatch(manifest);
      expect(block, isNotNull);
      expect(block, contains('android:exported="true"'));
      expect(block, contains('@xml/widget_month_balance_info'));

      final layout = File(
        'android/app/src/main/res/layout/widget_month_balance.xml',
      ).readAsStringSync();
      for (final id in [
        'widget_month_balance_root',
        'widget_month_balance_budget_badge',
        'widget_month_balance_spent_value',
        'widget_month_balance_progress_ok',
        'widget_month_balance_progress_warning',
        'widget_month_balance_progress_exceeded',
        'widget_month_balance_remaining',
        'widget_month_balance_budget_limit',
        'widget_month_balance_empty',
      ]) {
        expect(layout, contains(id));
      }

      final en = File(
        'android/app/src/main/res/values/widget_month_balance_strings.xml',
      ).readAsStringSync();
      final pt = File(
        'android/app/src/main/res/values-pt/widget_month_balance_strings.xml',
      ).readAsStringSync();
      for (final key in [
        'widget_month_balance_title',
        'widget_month_balance_spent_label',
        'widget_month_balance_remaining_format',
        'widget_month_balance_exceeded_format',
        'widget_month_balance_budget_format',
        'widget_month_balance_no_budget',
      ]) {
        expect(en, contains(key));
        expect(pt, contains(key));
      }
    });
  });
}
