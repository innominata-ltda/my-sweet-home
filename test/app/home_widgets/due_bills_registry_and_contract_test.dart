import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/due_bills_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_registry.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/core/time/year_month.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';
import 'due_bills_test_helpers.dart';

void main() {
  late FaultyBillRepository billRepo;
  late FaultyBillPaymentRepository paymentRepo;
  late DueBillsSnapshotBuilder builder;
  final nowUtc = DateTime.utc(2026, 5, 10, 14, 30);

  setUp(() {
    billRepo = FaultyBillRepository();
    paymentRepo = FaultyBillPaymentRepository();
    builder = DueBillsSnapshotBuilder(
      billRepository: billRepo,
      paymentRepository: paymentRepo,
    );
  });

  group('DueBills coordinator, registry, and contracts', () {
    test(
      'coordinator publishes snapshot and preserves cache on Err fault',
      () async {
        final bill = await addTestBill(
          billRepo,
          'Condo',
          amount: const Money(45000),
        );
        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-condo',
            billId: bill.id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
        ]);

        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);
        final coordinator = HomeWidgetSyncCoordinator(
          widgetPort: port,
          settingsRepository: FakeSettingsRepository(),
          clock: FakeClock(nowUtc),
          builders: [builder],
        );

        await coordinator.syncAll();
        final rawInitial =
            port.data[HomeWidgetKind.dueBills.storageKey] as String?;
        expect(rawInitial, isNotNull);
        expect(port.updatedAndroidNames, ['DueBillsWidgetProvider']);
        final decoded = jsonDecode(rawInitial!) as Map<String, Object?>;
        expect((decoded['payload'] as Map<String, Object?>)['totalCount'], 1);

        paymentRepo.failMonth = YearMonth.of(nowUtc);
        await coordinator.syncAll();
        expect(port.data[HomeWidgetKind.dueBills.storageKey], rawInitial);
        expect(port.updateCallCount, 1);
      },
    );

    test(
      'buildAppHomeWidgetSnapshotBuilders wires DueBillsSnapshotBuilder',
      () async {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
        final db = AppDatabase.memory();
        addTearDown(db.close);

        final bill = await addTestBill(
          billRepo,
          'Water',
          amount: const Money(8900),
        );
        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-water',
            billId: bill.id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
        ]);

        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            billRepositoryProvider.overrideWithValue(billRepo),
            billPaymentRepositoryProvider.overrideWithValue(paymentRepo),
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
        expect(builders.map((b) => b.kind), contains(HomeWidgetKind.dueBills));

        await container.read(homeWidgetSyncCoordinatorProvider).syncAll();
        final snapshot = HomeWidgetSnapshot.tryFromJsonString(
          port.data[HomeWidgetKind.dueBills.storageKey] as String?,
        );
        expect(snapshot!.hideValues, isTrue);
        expect(dueBillItemsOf(snapshot.payload).single['amountText'], '••••');
      },
    );

    test(
      'resolves mshwidget://bills and validates Android manifest and XML',
      () {
        expect(
          HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://bills')),
          '/contas',
        );
        final manifest = File('android/app/src/main/AndroidManifest.xml')
            .readAsStringSync();
        expect(manifest, contains('android:allowBackup="false"'));
        expect(manifest, contains('.widgets.DueBillsWidgetProvider'));
        expect(manifest, contains('android.appwidget.action.APPWIDGET_UPDATE'));
        expect(manifest, contains('@xml/widget_due_bills_info'));

        expect(manifest, contains('WidgetListRemoteViewsService'));
        expect(manifest, contains('android.permission.BIND_REMOTEVIEWS'));

        final layout = File(
          'android/app/src/main/res/layout/widget_due_bills.xml',
        ).readAsStringSync();
        expect(layout, contains('<ListView'));
        expect(layout, contains('widget_due_bills_list'));
        expect(layout, contains('widget_due_bills_overflow'));
        expect(layout, contains('widget_due_bills_empty'));

        final itemLayout = File(
          'android/app/src/main/res/layout/widget_list_item_bill.xml',
        ).readAsStringSync();
        expect(itemLayout, contains('widget_list_bill_row'));
        expect(itemLayout, contains('android:ellipsize="end"'));
        expect(itemLayout, contains('android:maxLines="1"'));

        final info = File(
          'android/app/src/main/res/xml/widget_due_bills_info.xml',
        ).readAsStringSync();
        expect(info, contains('android:minWidth="250dp"'));
        expect(info, contains('android:minHeight="110dp"'));
        expect(info, contains('android:resizeMode="horizontal|vertical"'));

        final enStrings = File(
          'android/app/src/main/res/values/widget_due_bills_strings.xml',
        ).readAsStringSync();
        final ptStrings = File(
          'android/app/src/main/res/values-pt/widget_due_bills_strings.xml',
        ).readAsStringSync();
        for (final key in [
          'widget_due_bills_title',
          'widget_due_bills_empty',
          'widget_due_bills_urgency_overdue',
          'widget_due_bills_urgency_today',
          'widget_due_bills_urgency_upcoming',
          'widget_due_bills_overflow',
        ]) {
          expect(enStrings, contains(key));
          expect(ptStrings, contains(key));
        }

        final providerKt = File(
          'android/app/src/main/kotlin/br/com/innominata/mysweethome/widgets/DueBillsWidgetProvider.kt',
        ).readAsStringSync();
        expect(providerKt, contains('BaseHomeWidgetProvider()'));
        expect(providerKt, contains('msh_widget_due_bills'));
        expect(providerKt, contains('mshwidget://bills'));
      },
    );
  });
}
