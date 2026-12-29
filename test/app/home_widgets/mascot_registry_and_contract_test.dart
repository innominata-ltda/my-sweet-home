import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/mascot/data/mascot_repository_provider.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';
import 'mascot_test_helpers.dart';

void main() {
  final nowUtc = DateTime.utc(2026, 12, 10, 14, 0);

  test('buildAppHomeWidgetSnapshotBuilders wires MascotSnapshotBuilder and hides amounts', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.memory();
    addTearDown(db.close);

    final mascotRepo = ConfigurableMascotRepo(
      config: const MascotConfig(
        animal: MascotAnimal.dog,
        palette: MascotPalette.mint,
        accessory: MascotAccessory.scarf,
        name: 'Biscuit',
      ),
    );
    final summaryRepo = ConfigurableMonthSummaryRepo()
      ..summary = MonthSummary(
        month: YearMonth.of(nowUtc),
        actual: const Money(120000),
        budget: const Money(100000),
        remaining: const Money(-20000),
        byCategory: const <CategorySlice>[],
        monthsOfHistory: 1,
      );
    final port = FakeHomeWidgetPort();
    addTearDown(port.dispose);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        mascotRepositoryProvider.overrideWithValue(mascotRepo),
        monthSummaryRepositoryProvider.overrideWithValue(summaryRepo),
        billRepositoryProvider.overrideWithValue(ConfigurableBillRepo()),
        billPaymentRepositoryProvider.overrideWithValue(
          ConfigurableBillPaymentRepo(),
        ),
        taskRepositoryProvider.overrideWithValue(ConfigurableTaskRepo()),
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
    expect(builders.map((b) => b.kind), contains(HomeWidgetKind.mascotMomo));

    await container
        .read(homeWidgetSyncCoordinatorProvider)
        .syncKind(HomeWidgetKind.mascotMomo);
    expect(port.updatedAndroidNames, ['MascotMomoWidgetProvider']);

    final snap = HomeWidgetSnapshot.tryFromJsonString(
      port.data[HomeWidgetKind.mascotMomo.storageKey] as String?,
    );
    expect(snap, isNotNull);
    expect(snap!.hideValues, isTrue);
    expect(snap.payload['name'], 'Biscuit');
    expect(snap.payload['mood'], 'alert');
    expect(snap.payload['messageKey'], 'budget_exceeded');
    expect(snap.payload['amountText'], '');

    final coord = container.read(homeWidgetSyncCoordinatorProvider);
    mascotRepo.throwOnLoad = true;
    summaryRepo.throwOnSummarize = true;
    await coord.syncKind(HomeWidgetKind.mascotMomo);
    final fallbackRaw =
        port.data[HomeWidgetKind.mascotMomo.storageKey] as String?;
    final fallback = HomeWidgetSnapshot.tryFromJsonString(fallbackRaw);
    expect(fallback!.payload['name'], 'Momo');
    expect(fallback.payload['messageKey'], 'greeting');

    port.throwOnSave = true;
    await coord.syncKind(HomeWidgetKind.mascotMomo);
    expect(port.data[HomeWidgetKind.mascotMomo.storageKey], fallbackRaw);
    expect(port.updateCallCount, 2);
  });

  test(
    'deep links and Android manifest, layout, drawables, string contracts',
    () {
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://mascot')),
        '/mascot/customize',
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://dashboard')),
        '/',
      );

      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      final block = RegExp(
        r'<receiver\b[^>]*android:name="\.widgets\.MascotMomoWidgetProvider"[\s\S]*?</receiver>',
      ).stringMatch(manifest);
      expect(block, isNotNull);
      expect(block, contains('android:exported="true"'));
      expect(block, contains('@xml/widget_mascot_momo_info'));

      final layout = File(
        'android/app/src/main/res/layout/widget_mascot_momo.xml',
      ).readAsStringSync();
      for (final id in [
        'widget_mascot_momo_avatar',
        'widget_mascot_momo_image',
        'widget_mascot_momo_body',
        'widget_mascot_momo_empty',
        'widget_mascot_momo_name',
        'widget_mascot_momo_message',
      ]) {
        expect(layout, contains(id));
      }

      for (final mood in ['happy', 'alert', 'relaxed', 'celebrating']) {
        expect(
          File('android/app/src/main/res/drawable/ic_momo_$mood.xml')
              .existsSync(),
          isTrue,
        );
      }

      final provider = File(
        'android/app/src/main/kotlin/br/com/innominata/mysweethome/widgets/MascotMomoWidgetProvider.kt',
      ).readAsStringSync();
      expect(provider, contains('mshwidget://mascot'));
      expect(provider, contains('mshwidget://dashboard'));
      expect(provider, contains('isNull('));
      expect(provider, contains('optString('));

      final info = File(
        'android/app/src/main/res/xml/widget_mascot_momo_info.xml',
      ).readAsStringSync();
      expect(info, contains('android:minWidth="110dp"'));
      expect(info, contains('android:minHeight="110dp"'));
      expect(info, contains('android:targetCellWidth="2"'));
      expect(info, contains('android:targetCellHeight="2"'));

      final en = File(
        'android/app/src/main/res/values/widget_mascot_momo_strings.xml',
      ).readAsStringSync();
      final pt = File(
        'android/app/src/main/res/values-pt/widget_mascot_momo_strings.xml',
      ).readAsStringSync();
      for (final key in [
        'widget_mascot_momo_title',
        'widget_mascot_momo_msg_overdue_many',
        'widget_mascot_momo_msg_budget_exceeded_generic',
        'widget_mascot_momo_msg_budget_warning_generic',
        'widget_mascot_momo_msg_pending_many',
        'widget_mascot_momo_msg_all_done_many',
        'widget_mascot_momo_msg_greeting',
      ]) {
        expect(en, contains(key));
        expect(pt, contains(key));
      }
    },
  );
}
