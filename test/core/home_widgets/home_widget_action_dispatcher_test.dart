import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';

import '../../fakes/fake_home_widget_port.dart';

void main() {
  group('HomeWidgetAction.tryParse', () {
    test('parses valid action URI with query parameters', () {
      final action = HomeWidgetAction.tryParse(
        Uri.parse('mshwidget://action/tasks/complete?id=task-1&source=widget'),
      );

      expect(action, isNotNull);
      expect(action!.domain, 'tasks');
      expect(action.verb, 'complete');
      expect(action.params, <String, String>{
        'id': 'task-1',
        'source': 'widget',
      });
      expect(() => action.params['injected'] = 'x', throwsUnsupportedError);
    });

    test('parses action URI without query parameters or trailing slash', () {
      final action = HomeWidgetAction.tryParse(
        Uri.parse('mshwidget://action/shopping/toggle/'),
      );

      expect(action, isNotNull);
      expect(action!.domain, 'shopping');
      expect(action.verb, 'toggle');
      expect(action.params, isEmpty);
    });

    test('returns null for malformed or non-action URIs', () {
      final invalidUris = <Uri?>[
        null,
        Uri.parse('https://action/tasks/complete'),
        Uri.parse('mshsync://action/tasks/complete'),
        Uri.parse('mshwidget://tasks/complete'),
        Uri.parse('mshwidget://dashboard'),
        Uri.parse('mshwidget://action'),
        Uri.parse('mshwidget://action/tasks'),
        Uri.parse('mshwidget://action/%20/complete'),
        Uri.parse('mshwidget://action/tasks/complete/extra'),
      ];

      for (final uri in invalidUris) {
        expect(
          HomeWidgetAction.tryParse(uri),
          isNull,
          reason: 'Expected null for $uri',
        );
      }
    });
  });

  group('HomeWidgetActionDispatcher', () {
    late HomeWidgetActionDispatcher dispatcher;

    setUp(() {
      dispatcher = HomeWidgetActionDispatcher();
    });

    test('dispatches matching action and returns true', () async {
      HomeWidgetAction? received;
      dispatcher.register('tasks', 'complete', (action) async {
        received = action;
      });

      final handled = await dispatcher.dispatch(
        Uri.parse('mshwidget://action/tasks/complete?id=t-99'),
      );

      expect(handled, isTrue);
      expect(received, isNotNull);
      expect(received!.domain, 'tasks');
      expect(received!.verb, 'complete');
      expect(received!.params['id'], 't-99');
    });

    test('replaces prior handler for the same domain and verb', () async {
      var firstCount = 0;
      var secondCount = 0;

      dispatcher.register('shopping', 'toggle', (_) async {
        firstCount++;
      });
      dispatcher.register('shopping', 'toggle', (_) async {
        secondCount++;
      });

      final handled = await dispatcher.dispatch(
        Uri.parse('mshwidget://action/shopping/toggle?id=item-1'),
      );

      expect(handled, isTrue);
      expect(firstCount, 0);
      expect(secondCount, 1);
    });

    test('returns false for malformed or unregistered actions', () async {
      dispatcher.register('tasks', 'complete', (_) async {});

      expect(await dispatcher.dispatch(null), isFalse);
      expect(
        await dispatcher.dispatch(Uri.parse('mshwidget://tasks')),
        isFalse,
      );
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/tasks/delete?id=1'),
        ),
        isFalse,
      );
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/bills/pay?id=1'),
        ),
        isFalse,
      );
    });

    test('isolates handler exceptions and errors without throwing', () async {
      dispatcher.register('tasks', 'complete', (_) async {
        throw Exception('database locked');
      });
      dispatcher.register('bills', 'pay', (_) async {
        throw StateError('vault locked');
      });

      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/tasks/complete?id=1'),
        ),
        isFalse,
      );
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/bills/pay?id=2'),
        ),
        isFalse,
      );
    });

    test('wires interactivity callback through FakeHomeWidgetPort', () async {
      final fake = FakeHomeWidgetPort();
      addTearDown(fake.dispose);
      dispatcher.register('tasks', 'complete', (_) async {});

      await fake.registerInteractivityCallback(dispatcher.dispatch);
      await fake.registeredCallback?.call(
        Uri.parse('mshwidget://action/tasks/complete?id=1'),
      );

      fake.throwOnRegister = true;
      await expectLater(
        fake.registerInteractivityCallback(dispatcher.dispatch),
        throwsException,
      );
    });

    test('triggers post-action refresh for registered refreshKind', () async {
      final refreshed = <HomeWidgetKind>[];
      final refreshDispatcher = HomeWidgetActionDispatcher(
        onRefreshWidget: (kind) async => refreshed.add(kind),
      );
      refreshDispatcher.register(
        'tasks',
        'complete',
        (_) async {},
        refreshKind: HomeWidgetKind.todayTasks,
      );
      refreshDispatcher.register('shopping', 'noop', (_) async {});

      expect(
        await refreshDispatcher.dispatch(
          Uri.parse('mshwidget://action/tasks/complete?id=t-1'),
        ),
        isTrue,
      );
      expect(
        await refreshDispatcher.dispatch(
          Uri.parse('mshwidget://action/shopping/noop'),
        ),
        isTrue,
      );
      expect(refreshed, <HomeWidgetKind>[HomeWidgetKind.todayTasks]);
    });

    test(
      'isolates post-action refresh errors and skips refresh on failure',
      () async {
        var refreshCalls = 0;
        final refreshDispatcher = HomeWidgetActionDispatcher(
          onRefreshWidget: (_) async {
            refreshCalls++;
            throw StateError('refresh failed');
          },
        );
        refreshDispatcher.register(
          'tasks',
          'complete',
          (_) async {},
          refreshKind: HomeWidgetKind.todayTasks,
        );
        refreshDispatcher.register(
          'bills',
          'pay',
          (_) async => throw StateError('handler failed'),
          refreshKind: HomeWidgetKind.dueBills,
        );

        expect(
          await refreshDispatcher.dispatch(
            Uri.parse('mshwidget://action/tasks/complete?id=t-1'),
          ),
          isTrue,
        );
        expect(refreshCalls, 1);

        expect(
          await refreshDispatcher.dispatch(
            Uri.parse('mshwidget://action/bills/pay?id=b-1'),
          ),
          isFalse,
        );
        expect(refreshCalls, 1);
      },
    );

    test('supports unregister and clear', () async {
      dispatcher.register('tasks', 'complete', (_) async {});
      dispatcher.register('shopping', 'toggle', (_) async {});

      dispatcher.unregister('tasks', 'complete');
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/tasks/complete?id=1'),
        ),
        isFalse,
      );
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/shopping/toggle?id=2'),
        ),
        isTrue,
      );

      dispatcher.clear();
      expect(
        await dispatcher.dispatch(
          Uri.parse('mshwidget://action/shopping/toggle?id=2'),
        ),
        isFalse,
      );
    });
  });
}
