import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/economy_goal_snapshot_builder.dart';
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
import 'package:my_sweet_home/features/extras/data/savings_goal_repository_provider.dart';
import 'package:my_sweet_home/features/extras/domain/models/savings_goal.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/savings_goal_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _RepoGoal implements SavingsGoalRepository {
  bool fail = false;
  @override
  Future<Result<SavingsGoal?, Failure>> getGoal(YearMonth m) async => fail
      ? const Err(StorageFailure(detail: 'g'))
      : Ok(SavingsGoal(month: m, target: const Money(100000)));
  @override
  Future<Result<SavingsGoal, Failure>> setGoal(YearMonth m, Money t) =>
      throw UnimplementedError();
}

class _RepoSum implements MonthSummaryRepository {
  bool fail = false;
  @override
  Future<Result<MonthSummary, Failure>> summarize(YearMonth m) async => fail
      ? const Err(StorageFailure(detail: 's'))
      : Ok(
          MonthSummary(
            month: m,
            actual: const Money(140000),
            budget: const Money(200000),
            remaining: const Money(60000),
            byCategory: const [],
            monthsOfHistory: 1,
          ),
        );
}

String _read(String p) => File(p).readAsStringSync();
void _hasAll(String s, String tokens) =>
    tokens.split(',').forEach((x) => expect(s, contains(x)));
Set<String> _strKeys(String p) =>
    RegExp(r'<string\s+name="([^"]+)"')
        .allMatches(_read(p))
        .map((m) => m.group(1)!)
        .toSet();

void main() {
  final now = DateTime.utc(2026, 12, 1, 14, 0);
  const key = 'msh_widget_economy_goal';
  const res = 'android/app/src/main/res';

  group('EconomyGoal coordinator, registry, and contracts', () {
    test('coordinator publishes and preserves cache on Err', () async {
      final goalRepo = _RepoGoal();
      final sumRepo = _RepoSum();
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final coord = HomeWidgetSyncCoordinator(
        widgetPort: port,
        settingsRepository: FakeSettingsRepository(),
        clock: FakeClock(now),
        builders: [
          EconomyGoalSnapshotBuilder(
            savingsGoalRepository: goalRepo,
            monthSummaryRepository: sumRepo,
          ),
        ],
      );

      await coord.syncAll();
      final raw = port.data[key] as String?;
      expect(port.updatedAndroidNames, ['EconomyGoalWidgetProvider']);
      final payload = (jsonDecode(raw!) as Map)['payload'] as Map;
      expect([payload['status'], payload['percent']], ['active', 60]);

      for (final failGoal in [true, false]) {
        goalRepo.fail = failGoal;
        sumRepo.fail = !failGoal;
        await coord.syncAll();
        expect([port.data[key], port.updateCallCount], [raw, 1]);
      }
    });

    test('registry wires builder with AppDatabase and masks values', () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      final hideRepo = FakeSettingsRepository(hideValuesEnabled: true);
      final buildersProv = homeWidgetSnapshotBuildersProvider;
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          savingsGoalRepositoryProvider.overrideWithValue(_RepoGoal()),
          monthSummaryRepositoryProvider.overrideWithValue(_RepoSum()),
          homeWidgetPortProvider.overrideWithValue(port),
          settingsRepositoryProvider.overrideWithValue(hideRepo),
          clockProvider.overrideWithValue(FakeClock(now)),
          buildersProv.overrideWith(buildAppHomeWidgetSnapshotBuilders),
        ],
      );
      addTearDown(c.dispose);

      final kinds = c.read(buildersProv).map((b) => b.kind);
      expect(kinds, contains(HomeWidgetKind.economyGoal));
      await c.read(homeWidgetSyncCoordinatorProvider).syncAll();
      final s = HomeWidgetSnapshot.tryFromJsonString(port.data[key] as String?);
      final p = s!.payload;
      const m = HomeWidgetPrivacyMask.maskedValue;
      expect(
        [
          s.hideValues,
          p['status'],
          p['percent'],
          p['progressBar'],
          p['savedText'],
          p['targetText'],
        ],
        [true, 'active', 60, 60, m, m],
      );
    });

    test('deep link, manifest, XML, strings parity, and provider', () {
      final u = Uri(scheme: 'mshwidget', host: 'economy');
      expect(HomeWidgetDeepLink.resolveRoute(u), '/economia');
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:allowBackup="false"'));
      const prev =
          'QuickActions,MonthBalance,DueBills,TodayTasks,ShoppingList,MascotMomo,StockAlert';
      for (final w in prev.split(',')) {
        expect(manifest, contains('.widgets.${w}WidgetProvider'));
      }
      final rx = RegExp(
        r'<receiver\b[^>]*EconomyGoalWidgetProvider[\s\S]*?</receiver>',
      );
      final block = rx.stringMatch(manifest);
      expect(block, isNotNull);
      _hasAll(
        block!,
        'android:exported="true",android.appwidget.action.APPWIDGET_UPDATE,@xml/widget_economy_goal_info',
      );

      _hasAll(
        _read('$res/xml/widget_economy_goal_info.xml'),
        'minWidth="110dp",minHeight="110dp",minResizeWidth="110dp",'
        'minResizeHeight="110dp",resizeMode="horizontal|vertical",'
        'updatePeriodMillis="1800000",targetCellWidth="2",targetCellHeight="2"',
      );

      final layout = _read('$res/layout/widget_economy_goal.xml');
      expect(layout, isNot(contains('?android:')));
      _hasAll(
        layout,
        '@android:style/Widget.ProgressBar.Horizontal,android:progressTint',
      );
      const ids =
          'root,percent_badge,progress_active,progress_completed,'
          'progress_exceeded,saved_value,target,empty';
      for (final id in ids.split(',')) {
        expect(layout, contains('widget_economy_goal_$id'));
      }

      final en = _strKeys('$res/values/widget_economy_goal_strings.xml');
      final pt = _strKeys('$res/values-pt/widget_economy_goal_strings.xml');
      expect([en.isNotEmpty, pt], [true, en]);

      const kt =
          'android/app/src/main/kotlin/br/com/innominata/mysweethome/widgets/'
          'EconomyGoalWidgetProvider.kt';
      _hasAll(_read(kt), 'BaseHomeWidgetProvider(),$key,mshwidget://economy');
    });
  });
}
