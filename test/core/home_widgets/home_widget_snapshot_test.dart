import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';

import '../../fakes/fake_home_widget_port.dart';

void main() {
  group('HomeWidgetKind', () {
    test('defines all 10 widget kinds with unique platform identifiers', () {
      const specs = <(HomeWidgetKind, String, String)>[
        (HomeWidgetKind.quickActions, 'quick_actions', 'QuickActions'),
        (HomeWidgetKind.monthBalance, 'month_balance', 'MonthBalance'),
        (HomeWidgetKind.dueBills, 'due_bills', 'DueBills'),
        (HomeWidgetKind.todayTasks, 'today_tasks', 'TodayTasks'),
        (HomeWidgetKind.shoppingList, 'shopping_list', 'ShoppingList'),
        (HomeWidgetKind.mascotMomo, 'mascot_momo', 'MascotMomo'),
        (HomeWidgetKind.stockAlert, 'stock_alert', 'StockAlert'),
        (HomeWidgetKind.economyGoal, 'economy_goal', 'EconomyGoal'),
        (HomeWidgetKind.favoriteRecipes, 'favorite_recipes', 'FavoriteRecipes'),
        (
          HomeWidgetKind.firstHomeChecklist,
          'first_home_checklist',
          'FirstHomeChecklist',
        ),
      ];

      expect(HomeWidgetKind.values, hasLength(10));
      for (final (kind, snake, pascal) in specs) {
        expect(kind.storageKey, 'msh_widget_$snake');
        expect(kind.androidProviderName, '${pascal}WidgetProvider');
        expect(kind.iOSKindName, '${pascal}Widget');
      }
      expect(specs.map((s) => s.$1.storageKey).toSet(), hasLength(10));
      expect(specs.map((s) => s.$1.androidProviderName).toSet(), hasLength(10));
      expect(specs.map((s) => s.$1.iOSKindName).toSet(), hasLength(10));
    });
  });

  group('HomeWidgetSnapshot', () {
    test('normalizes timestamp to UTC and freezes payload map', () {
      final localTime = DateTime(2026, 12, 1, 14, 30);
      final snapshot = HomeWidgetSnapshot(
        updatedAtUtc: localTime,
        hideValues: false,
        payload: <String, Object?>{'count': 3, 'title': 'Bills'},
      );

      expect(snapshot.schemaVersion, HomeWidgetSnapshot.currentSchemaVersion);
      expect(snapshot.updatedAtUtc.isUtc, isTrue);
      expect(snapshot.updatedAtUtc, localTime.toUtc());
      expect(() => snapshot.payload['extra'] = true, throwsUnsupportedError);
    });

    test('round-trips JSON and converts non-UTC timestamps to UTC', () {
      final original = HomeWidgetSnapshot(
        updatedAtUtc: DateTime.utc(2026, 12, 1, 18, 45, 10),
        hideValues: true,
        payload: <String, Object?>{
          'balanceText': HomeWidgetPrivacyMask.maskedValue,
          'pendingCount': 4,
          'items': <Object?>['Milk', 'Coffee'],
        },
      );

      final decoded = HomeWidgetSnapshot.tryFromJsonString(
        original.toJsonString(),
      );
      expect(decoded, isNotNull);
      expect(decoded!.toJson(), original.toJson());
      expect(decoded.updatedAtUtc.isUtc, isTrue);

      const offsetRaw =
          '{"schemaVersion":1,"updatedAtUtc":"2026-12-01T15:00:00-03:00",'
          '"hideValues":false,"payload":{}}';
      final offsetParsed = HomeWidgetSnapshot.tryFromJsonString(offsetRaw);
      expect(offsetParsed?.updatedAtUtc, DateTime.utc(2026, 12, 1, 18));
      expect(offsetParsed?.updatedAtUtc.isUtc, isTrue);
    });

    test('returns null on null, blank, malformed, or unsupported inputs', () {
      const invalidCases = <String?>[
        null,
        '',
        '   ',
        '{not-json',
        '[]',
        '42',
        '{"updatedAtUtc":"2026-12-01T12:00:00Z","hideValues":false,"payload":{}}',
        '{"schemaVersion":"1","updatedAtUtc":"2026-12-01T12:00:00Z","hideValues":false,"payload":{}}',
        '{"schemaVersion":2,"updatedAtUtc":"2026-12-01T12:00:00Z","hideValues":false,"payload":{}}',
        '{"schemaVersion":1,"updatedAtUtc":123,"hideValues":false,"payload":{}}',
        '{"schemaVersion":1,"updatedAtUtc":"bad-date","hideValues":false,"payload":{}}',
        '{"schemaVersion":1,"updatedAtUtc":"2026-12-01T12:00:00Z","hideValues":"yes","payload":{}}',
        '{"schemaVersion":1,"updatedAtUtc":"2026-12-01T12:00:00Z","hideValues":false,"payload":[]}',
      ];
      for (final raw in invalidCases) {
        expect(HomeWidgetSnapshot.tryFromJsonString(raw), isNull);
      }
    });
  });

  group('HomeWidgetPrivacyMask', () {
    test('masks values only when hideValues is true', () {
      expect(HomeWidgetPrivacyMask.maskedValue, '••••');
      expect(
        HomeWidgetPrivacyMask.formatOrMask(r'R$ 1.234,56', hideValues: true),
        '••••',
      );
      expect(
        HomeWidgetPrivacyMask.formatOrMask(r'R$ 1.234,56', hideValues: false),
        r'R$ 1.234,56',
      );
    });
  });

  group('FakeHomeWidgetPort storage & updates', () {
    test(
      'persists, clears, records updates, and injects storage faults',
      () async {
        final fake = FakeHomeWidgetPort();
        addTearDown(fake.dispose);

        expect(
          await fake.getWidgetData<String?>('missing', defaultValue: 'none'),
          'none',
        );
        expect(
          await fake.saveWidgetData(
            HomeWidgetKind.dueBills.storageKey,
            '{"v":1}',
          ),
          isTrue,
        );
        expect(
          await fake.getWidgetData<int>(
            HomeWidgetKind.dueBills.storageKey,
            defaultValue: 7,
          ),
          7,
        );
        await fake.saveWidgetData<String>(
          HomeWidgetKind.dueBills.storageKey,
          null,
        );
        expect(
          await fake.getWidgetData<String?>(
            HomeWidgetKind.dueBills.storageKey,
            defaultValue: 'cleared',
          ),
          'cleared',
        );

        await fake.setAppGroupId('group.com.example.msh');
        expect(fake.configuredAppGroupId, 'group.com.example.msh');
        await fake.updateWidget(
          androidName: HomeWidgetKind.dueBills.androidProviderName,
          iOSName: HomeWidgetKind.dueBills.iOSKindName,
        );
        expect(fake.updateCallCount, 1);
        expect(fake.updatedAndroidNames, <String>['DueBillsWidgetProvider']);
        expect(fake.updatedIOSNames, <String>['DueBillsWidget']);

        fake.throwOnSave = true;
        await expectLater(fake.saveWidgetData('k', 'v'), throwsException);
        fake.throwOnGet = true;
        await expectLater(fake.getWidgetData<String>('k'), throwsException);
        fake.throwOnUpdate = true;
        await expectLater(fake.updateWidget(androidName: 'A'), throwsException);
        fake.throwOnSetAppGroup = true;
        await expectLater(fake.setAppGroupId('g'), throwsException);
      },
    );
  });
}
