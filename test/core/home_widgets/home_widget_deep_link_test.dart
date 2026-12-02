import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';

import '../../fakes/fake_home_widget_port.dart';

void main() {
  group('HomeWidgetDeepLink.isWidgetUri', () {
    test('returns true only for mshwidget scheme', () {
      expect(HomeWidgetDeepLink.scheme, 'mshwidget');
      expect(HomeWidgetDeepLink.isWidgetUri(null), isFalse);
      expect(
        HomeWidgetDeepLink.isWidgetUri(Uri.parse('https://example.com/bills')),
        isFalse,
      );
      expect(
        HomeWidgetDeepLink.isWidgetUri(Uri.parse('mshsync://invite')),
        isFalse,
      );
      expect(
        HomeWidgetDeepLink.isWidgetUri(Uri.parse('mshwidget://bills')),
        isTrue,
      );
      expect(
        HomeWidgetDeepLink.isWidgetUri(Uri.parse('MSHWIDGET://dashboard')),
        isTrue,
      );
    });
  });

  group('HomeWidgetDeepLink.resolveRoute', () {
    test('returns null for non-widget URIs and action host URIs', () {
      expect(HomeWidgetDeepLink.resolveRoute(null), isNull);
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('https://example.com')),
        isNull,
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshsync://invite')),
        isNull,
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(
          Uri.parse('mshwidget://action/tasks/complete?id=1'),
        ),
        isNull,
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://action')),
        isNull,
      );
    });

    test('maps every documented widget deep link to its app route', () {
      const cases = <String, String>{
        'mshwidget://': '/',
        'mshwidget://dashboard': '/',
        'mshwidget://quick/expense': '/despesas/nova',
        'mshwidget://quick/expense/': '/despesas/nova',
        'mshwidget://quick/ocr': '/ocr',
        'mshwidget://quick/shopping': '/listas',
        'mshwidget://quick/tasks': '/tarefas',
        'mshwidget://quick': '/',
        'mshwidget://quick/unknown': '/',
        'mshwidget://expenses': '/despesas',
        'mshwidget://budget': '/orcamento',
        'mshwidget://bills': '/contas',
        'mshwidget://tasks': '/tarefas',
        'mshwidget://shopping': '/listas',
        'mshwidget://mascot': '/mascot/customize',
        'mshwidget://stock': '/estoque',
        'mshwidget://economy': '/economia',
        'mshwidget://recipes': '/receitas',
        'mshwidget://recipes/': '/receitas',
        'mshwidget://recipes/%20': '/receitas',
        'mshwidget://recipes/rec-42': '/receitas/rec-42',
        'mshwidget://recipes/my%20recipe%2F1': '/receitas/my%20recipe%2F1',
        'mshwidget://checklist': '/checklist',
      };

      for (final entry in cases.entries) {
        expect(
          HomeWidgetDeepLink.resolveRoute(Uri.parse(entry.key)),
          entry.value,
          reason: 'Failed mapping for ${entry.key}',
        );
      }
    });

    test('falls back to root route for unknown widget targets', () {
      expect(
        HomeWidgetDeepLink.resolveRoute(Uri.parse('mshwidget://mystery')),
        '/',
      );
      expect(
        HomeWidgetDeepLink.resolveRoute(
          Uri.parse('mshwidget://unknown/path?from=widget'),
        ),
        '/',
      );
    });
  });

  group('FakeHomeWidgetPort deep-link events', () {
    test(
      'exposes initial launch URI and click stream until disposed',
      () async {
        final fake = FakeHomeWidgetPort(
          initialUri: Uri.parse('mshwidget://bills'),
        );

        expect(
          await fake.initiallyLaunchedFromHomeWidget(),
          Uri.parse('mshwidget://bills'),
        );

        final received = <Uri?>[];
        final sub = fake.widgetClicked.listen(received.add);
        fake.emitClick(Uri.parse('mshwidget://tasks'));
        await Future<void>.delayed(Duration.zero);
        expect(received, <Uri?>[Uri.parse('mshwidget://tasks')]);

        await sub.cancel();
        await fake.dispose();
        fake.emitClick(Uri.parse('mshwidget://ignored'));
      },
    );
  });
}
