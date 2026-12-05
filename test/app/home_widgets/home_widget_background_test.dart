import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_background.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/data/database/database.dart'
    hide ShoppingItem, ShoppingList;
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';

import '../../fakes/fake_home_widget_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    homeWidgetBackgroundDispatcher.clear();
    setHomeWidgetBackgroundHandler(null);
    setHomeWidgetBackgroundBootstrap();
  });

  group('homeWidgetBackgroundCallback', () {
    test('dispatches matching actions through default dispatcher', () async {
      HomeWidgetAction? received;
      homeWidgetBackgroundDispatcher.register('tasks', 'complete', (
        action,
      ) async {
        received = action;
      });

      await homeWidgetBackgroundCallback(
        Uri.parse('mshwidget://action/tasks/complete?id=42'),
      );

      expect(received, isNotNull);
      expect(received!.domain, 'tasks');
      expect(received!.verb, 'complete');
      expect(received!.params['id'], '42');

      var openerCalled = false;
      setHomeWidgetBackgroundBootstrap(
        vaultOpener: () async {
          openerCalled = true;
          return VaultKeyUnavailable();
        },
      );
      await homeWidgetBackgroundCallback(null);
      await homeWidgetBackgroundCallback(Uri.parse('https://example.com'));
      expect(openerCalled, isFalse);
    });

    test('supports overriding and restoring the background handler', () async {
      Uri? capturedUri;
      Future<void> customHandler(Uri? uri) async {
        capturedUri = uri;
      }

      setHomeWidgetBackgroundHandler(customHandler);
      expect(homeWidgetBackgroundHandler, same(customHandler));

      final target = Uri.parse('mshwidget://action/shopping/toggle?id=7');
      await homeWidgetBackgroundCallback(target);
      expect(capturedUri, target);

      setHomeWidgetBackgroundHandler(null);
      expect(homeWidgetBackgroundHandler, isNot(same(customHandler)));
    });

    test(
      'isolates handler exceptions without crashing background isolate',
      () async {
        setHomeWidgetBackgroundHandler(
          (_) => Future<void>.error(StateError('background failure')),
        );

        await expectLater(
          homeWidgetBackgroundCallback(
            Uri.parse('mshwidget://action/tasks/complete?id=1'),
          ),
          completes,
        );
      },
    );

    test('works when registered through FakeHomeWidgetPort', () async {
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);
      Uri? invokedWith;
      setHomeWidgetBackgroundHandler((uri) async {
        invokedWith = uri;
      });

      await port.registerInteractivityCallback(homeWidgetBackgroundCallback);
      final target = Uri.parse('mshwidget://action/bills/mark_paid?id=99');
      await port.registeredCallback!(target);

      expect(invokedWith, target);
    });

    test('bootstraps cold background isolate, persists shopping check, and refreshes widget', () async {
      final db = AppDatabase.memory();
      final seedContainer = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      try {
        final repo = seedContainer.read(shoppingListRepositoryProvider);
        final createdAt = DateTime.utc(2026, 12, 1);
        await repo.save(
          ShoppingList(
            id: 'default',
            name: 'Market',
            createdAt: createdAt,
            items: const <ShoppingItem>[
              ShoppingItem(id: 'item-1', rawText: 'Milk', parsedName: 'Milk'),
            ],
          ),
        );
      } finally {
        seedContainer.dispose();
      }

      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);

      setHomeWidgetBackgroundBootstrap(
        vaultOpener: () async => VaultReady(db),
        overrides: [homeWidgetPortProvider.overrideWithValue(port)],
      );

      await homeWidgetBackgroundCallback(
        Uri.parse('mshwidget://action/shopping/check?id=item-1&listId=default'),
      );

      final savedRaw =
          port.data[HomeWidgetKind.shoppingList.storageKey] as String?;
      expect(savedRaw, isNotNull);
      final decoded = jsonDecode(savedRaw!) as Map<String, dynamic>;
      final payload = decoded['payload'] as Map<String, dynamic>;
      expect(payload['totalUnchecked'], 0);
      expect(payload['items'], isEmpty);
      expect(
        port.updatedAndroidNames,
        contains(HomeWidgetKind.shoppingList.androidProviderName),
      );

      await expectLater(db.select(db.shoppingItems).get(), throwsStateError);
    });

    test('handles VaultKeyUnavailable cleanly without throwing', () async {
      final port = FakeHomeWidgetPort();
      addTearDown(port.dispose);

      setHomeWidgetBackgroundBootstrap(
        vaultOpener: () async => VaultKeyUnavailable(),
        overrides: [homeWidgetPortProvider.overrideWithValue(port)],
      );

      await expectLater(
        homeWidgetBackgroundCallback(
          Uri.parse('mshwidget://action/tasks/complete?id=task-1'),
        ),
        completes,
      );
      expect(port.data, isEmpty);
    });
  });
}
