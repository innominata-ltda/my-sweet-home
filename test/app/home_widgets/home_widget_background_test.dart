import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_background.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';

import '../../fakes/fake_home_widget_port.dart';

void main() {
  tearDown(() {
    homeWidgetBackgroundDispatcher.clear();
    setHomeWidgetBackgroundHandler(null);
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

      await homeWidgetBackgroundCallback(null);
      await homeWidgetBackgroundCallback(Uri.parse('https://example.com'));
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
  });
}
