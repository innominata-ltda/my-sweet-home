import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/app_lifecycle_coordinator.dart';

void main() {
  group('AppLifecycleCoordinator', () {
    test('dispatches every lifecycle event in registration order', () async {
      final events = <String>[];
      final coordinator = AppLifecycleCoordinator(
        participants: [
          AppLifecycleParticipant(
            onInit: () => events.add('a:init'),
            onResume: () => events.add('a:resume'),
            onInactive: () => events.add('a:inactive'),
            onPause: () => events.add('a:pause'),
            onDispose: () => events.add('a:dispose'),
          ),
          const AppLifecycleParticipant(),
          AppLifecycleParticipant(
            onInit: () async {
              await Future<void>.delayed(Duration.zero);
              events.add('b:init');
            },
            onResume: () async => events.add('b:resume'),
            onInactive: () async => events.add('b:inactive'),
            onPause: () async => events.add('b:pause'),
            onDispose: () async => events.add('b:dispose'),
          ),
        ],
      );

      await coordinator.init();
      await coordinator.onInactive();
      await coordinator.onPause();
      await coordinator.onResume();
      await coordinator.dispose();

      expect(events, [
        'a:init',
        'b:init',
        'a:inactive',
        'b:inactive',
        'a:pause',
        'b:pause',
        'a:resume',
        'b:resume',
        'a:dispose',
        'b:dispose',
      ]);
    });

    test('isolates synchronous errors across all lifecycle events', () async {
      final events = <String>[];
      final errors = <Object>[];

      final coordinator = AppLifecycleCoordinator(
        onError: (error, _) => errors.add(error),
        participants: [
          AppLifecycleParticipant(
            onInit: () => throw StateError('init sync'),
            onResume: () => throw StateError('resume sync'),
            onInactive: () => throw StateError('inactive sync'),
            onPause: () => throw StateError('pause sync'),
            onDispose: () => throw StateError('dispose sync'),
          ),
          AppLifecycleParticipant(
            onInit: () => events.add('ok:init'),
            onResume: () => events.add('ok:resume'),
            onInactive: () => events.add('ok:inactive'),
            onPause: () => events.add('ok:pause'),
            onDispose: () => events.add('ok:dispose'),
          ),
        ],
      );

      await coordinator.init();
      await coordinator.onInactive();
      await coordinator.onPause();
      await coordinator.onResume();
      await coordinator.dispose();

      expect(events, [
        'ok:init',
        'ok:inactive',
        'ok:pause',
        'ok:resume',
        'ok:dispose',
      ]);
      expect(errors, hasLength(5));
      expect(errors.every((error) => error is StateError), isTrue);
    });

    test(
      'isolates asynchronous errors without blocking healthy hooks',
      () async {
        final events = <String>[];
        final errors = <Object>[];

        final coordinator = AppLifecycleCoordinator(
          onError: (error, _) => errors.add(error),
          participants: [
            AppLifecycleParticipant(
              onInit: () => Future<void>.error(StateError('init async')),
              onResume: () async => throw StateError('resume async'),
              onInactive: () async => throw StateError('inactive async'),
              onPause: () async => throw StateError('pause async'),
              onDispose: () => Future<void>.error(StateError('dispose async')),
            ),
            AppLifecycleParticipant(
              onInit: () => events.add('ok:init'),
              onResume: () async {
                await Future<void>.delayed(Duration.zero);
                events.add('ok:resume');
              },
              onInactive: () => events.add('ok:inactive'),
              onPause: () => events.add('ok:pause'),
              onDispose: () => events.add('ok:dispose'),
            ),
          ],
        );

        await coordinator.init();
        await coordinator.onInactive();
        await coordinator.onPause();
        await coordinator.onResume();
        await coordinator.dispose();

        expect(events, [
          'ok:init',
          'ok:inactive',
          'ok:pause',
          'ok:resume',
          'ok:dispose',
        ]);
        expect(errors, hasLength(5));
      },
    );

    test(
      'starts all hooks synchronously before awaiting async completions',
      () async {
        final completer = Completer<void>();
        final events = <String>[];
        final coordinator = AppLifecycleCoordinator(
          participants: [
            AppLifecycleParticipant(
              onInit: () {
                events.add('first:start');
                return completer.future.then((_) => events.add('first:end'));
              },
            ),
            AppLifecycleParticipant(onInit: () => events.add('second:sync')),
          ],
        );

        final initFuture = coordinator.init();
        expect(events, ['first:start', 'second:sync']);

        completer.complete();
        await initFuture;
        expect(events, ['first:start', 'second:sync', 'first:end']);
      },
    );

    test('silently swallows errors when no onError handler is set', () async {
      var healthyCalled = false;
      final coordinator = AppLifecycleCoordinator(
        participants: [
          AppLifecycleParticipant(
            onInit: () => throw StateError('sync failure'),
            onResume: () async => throw StateError('async failure'),
          ),
          AppLifecycleParticipant(onInit: () => healthyCalled = true),
        ],
      );

      await coordinator.init();
      await coordinator.onResume();

      expect(healthyCalled, isTrue);
    });
  });
}
