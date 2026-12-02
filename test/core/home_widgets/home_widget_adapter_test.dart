import 'dart:async';

import 'package:flutter/services.dart' hide DiagnosticLevel;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/home_widgets/adapters/home_widget_adapter.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_diagnostic_log.dart';

Future<void> _noopCallback(Uri? uri) async {}

class _ThrowingDiagnosticLog implements DiagnosticLogPort {
  @override
  Future<void> record(DiagnosticEntry entry) =>
      Future<void>.error(StateError('diagnostic write failed'));

  @override
  Future<List<DiagnosticEntry>> entries() async => const <DiagnosticEntry>[];

  @override
  Future<void> wipe() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returns safe defaults on unsupported platforms', () async {
    var called = false;
    final adapter = HomeWidgetAdapter(
      isSupportedOverride: false,
      saveWidgetData: <T>(k, v) async => (called = true),
      getWidgetData: <T>(k, {defaultValue}) async {
        called = true;
        return defaultValue;
      },
      updateWidget: ({name, androidName, iOSName, qualifiedAndroidName}) async {
        return (called = true);
      },
      setAppGroupId: (_) async => (called = true),
      initiallyLaunchedFromHomeWidget: () async {
        called = true;
        return Uri.parse('mshwidget://bills');
      },
      widgetClickedStream: () {
        called = true;
        return Stream<Uri?>.value(Uri.parse('mshwidget://bills'));
      },
      registerInteractivityCallback: (_) async => (called = true),
    );

    expect(await adapter.saveWidgetData('k', 'v'), isFalse);
    expect(await adapter.getWidgetData<String>('k', defaultValue: 'f'), 'f');
    expect(await adapter.updateWidget(androidName: 'Provider'), isFalse);
    await adapter.setAppGroupId('group.test');
    expect(await adapter.initiallyLaunchedFromHomeWidget(), isNull);
    await expectLater(adapter.widgetClicked, emitsDone);
    await adapter.registerInteractivityCallback(_noopCallback);
    expect(called, isFalse);
  });

  test('forwards calls and resolves Android prefixes', () async {
    String? lastAndroid, lastQualified, lastIos, capturedGroup;
    Future<void> Function(Uri?)? capturedCb;
    final controller = StreamController<Uri?>.broadcast();
    addTearDown(controller.close);

    final adapter = HomeWidgetAdapter(
      isSupportedOverride: true,
      saveWidgetData: <T>(k, v) async => v == 'ok',
      getWidgetData: <T>(k, {defaultValue}) async =>
          k == 'hit' ? ('val' as T) : null,
      updateWidget: ({name, androidName, iOSName, qualifiedAndroidName}) async {
        lastAndroid = androidName;
        lastQualified = qualifiedAndroidName;
        lastIos = iOSName;
        return androidName != null || qualifiedAndroidName != null;
      },
      setAppGroupId: (g) async {
        capturedGroup = g;
        return true;
      },
      initiallyLaunchedFromHomeWidget: () async =>
          Uri.parse('mshwidget://tasks'),
      widgetClickedStream: () => controller.stream,
      registerInteractivityCallback: (cb) async {
        capturedCb = cb;
        return true;
      },
    );

    expect(await adapter.saveWidgetData('k', 'ok'), isTrue);
    expect(await adapter.saveWidgetData('k', 'no'), isFalse);
    expect(await adapter.getWidgetData<String>('hit'), 'val');
    expect(await adapter.getWidgetData<String>('miss', defaultValue: 'd'), 'd');

    expect(
      await adapter.updateWidget(
        androidName: 'QuickActionsWidgetProvider',
        iOSName: 'QuickActionsWidget',
      ),
      isTrue,
    );
    expect(lastAndroid, 'widgets.QuickActionsWidgetProvider');
    expect(lastQualified, isNull);
    expect(lastIos, 'QuickActionsWidget');

    const fqcn = 'br.com.app.widgets.DueBillsWidgetProvider';
    expect(await adapter.updateWidget(androidName: fqcn), isTrue);
    expect(lastAndroid, isNull);
    expect(lastQualified, fqcn);

    expect(await adapter.updateWidget(iOSName: 'OnlyIosWidget'), isFalse);
    expect(lastAndroid, isNull);
    expect(lastQualified, isNull);
    expect(lastIos, 'OnlyIosWidget');

    await adapter.setAppGroupId('group.msh');
    expect(capturedGroup, 'group.msh');
    final launchUri = await adapter.initiallyLaunchedFromHomeWidget();
    expect(launchUri, Uri.parse('mshwidget://tasks'));

    final clickFuture = adapter.widgetClicked.first;
    controller.add(Uri.parse('mshwidget://expenses'));
    expect(await clickFuture, Uri.parse('mshwidget://expenses'));

    await adapter.registerInteractivityCallback(_noopCallback);
    expect(capturedCb, same(_noopCallback));
  });

  test('isolates platform exceptions and synchronous errors', () async {
    final adapter = HomeWidgetAdapter(
      isSupportedOverride: true,
      saveWidgetData: <T>(k, v) async => throw StateError('save'),
      getWidgetData: <T>(k, {defaultValue}) async =>
          throw PlatformException(code: 'get'),
      updateWidget: ({name, androidName, iOSName, qualifiedAndroidName}) async {
        throw StateError('update');
      },
      setAppGroupId: (_) async => throw StateError('group'),
      initiallyLaunchedFromHomeWidget: () async => throw StateError('launch'),
      widgetClickedStream: () => throw StateError('stream'),
      registerInteractivityCallback: (_) async => throw StateError('register'),
    );

    expect(await adapter.saveWidgetData('k', 'v'), isFalse);
    expect(await adapter.getWidgetData<String>('k', defaultValue: 'f'), 'f');
    expect(await adapter.updateWidget(androidName: 'Provider'), isFalse);
    await adapter.setAppGroupId('group.msh');
    expect(await adapter.initiallyLaunchedFromHomeWidget(), isNull);
    await expectLater(adapter.widgetClicked, emitsDone);
    await adapter.registerInteractivityCallback(_noopCallback);
  });

  test('delegates default hooks through home_widget channels', () async {
    const methodChannel = MethodChannel('home_widget');
    const eventChannel = EventChannel('home_widget/updates');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final methods = <String>[];

    messenger.setMockMethodCallHandler(methodChannel, (call) async {
      methods.add(call.method);
      return switch (call.method) {
        'getWidgetData' => 'cached',
        'initiallyLaunchedFromHomeWidget' => 'mshwidget://bills',
        _ => true,
      };
    });
    messenger.setMockStreamHandler(
      eventChannel,
      MockStreamHandler.inline(
        onListen: (_, events) {
          events.success('mshwidget://shopping');
          events.endOfStream();
        },
      ),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(methodChannel, null);
      messenger.setMockStreamHandler(eventChannel, null);
    });

    final adapter = HomeWidgetAdapter(isSupportedOverride: true);
    expect(await adapter.saveWidgetData('k', 'v'), isTrue);
    expect(await adapter.getWidgetData<String>('k'), 'cached');
    expect(await adapter.updateWidget(androidName: 'DueBillsWidget'), isTrue);
    await adapter.setAppGroupId('group.msh');
    final launchUri = await adapter.initiallyLaunchedFromHomeWidget();
    expect(launchUri, Uri.parse('mshwidget://bills'));
    expect(
      await adapter.widgetClicked.first,
      Uri.parse('mshwidget://shopping'),
    );
    await adapter.registerInteractivityCallback(_noopCallback);
    expect(methods, [
      'saveWidgetData',
      'getWidgetData',
      'updateWidget',
      'setAppGroupId',
      'initiallyLaunchedFromHomeWidget',
      'registerBackgroundCallback',
    ]);
  });

  test(
    'logs PlatformException failures to DiagnosticLogPort across all methods',
    () async {
      final log = FakeDiagnosticLog();
      final fixedNow = DateTime.utc(2026, 12, 1, 21, 0);
      final adapter = HomeWidgetAdapter(
        isSupportedOverride: true,
        diagnosticLog: log,
        clock: FakeClock(fixedNow),
        saveWidgetData: <T>(k, v) async =>
            throw PlatformException(code: 'save'),
        getWidgetData: <T>(k, {defaultValue}) async =>
            throw PlatformException(code: 'get'),
        updateWidget:
            ({name, androidName, iOSName, qualifiedAndroidName}) async {
              throw PlatformException(code: 'update');
            },
        setAppGroupId: (_) async => throw PlatformException(code: 'group'),
        initiallyLaunchedFromHomeWidget: () async =>
            throw PlatformException(code: 'launch'),
        widgetClickedStream: () => throw PlatformException(code: 'stream'),
        registerInteractivityCallback: (_) async =>
            throw PlatformException(code: 'register'),
      );

      expect(await adapter.saveWidgetData('k', 'v'), isFalse);
      expect(await adapter.getWidgetData<String>('k', defaultValue: 'f'), 'f');
      expect(await adapter.updateWidget(androidName: 'Provider'), isFalse);
      await adapter.setAppGroupId('group.msh');
      expect(await adapter.initiallyLaunchedFromHomeWidget(), isNull);
      await expectLater(adapter.widgetClicked, emitsDone);
      await adapter.registerInteractivityCallback(_noopCallback);
      await pumpEventQueue();

      final entries = await log.entries();
      expect(entries.map((e) => e.origin).toList(), <String>[
        'home_widgets.adapter.saveWidgetData',
        'home_widgets.adapter.getWidgetData',
        'home_widgets.adapter.updateWidget',
        'home_widgets.adapter.setAppGroupId',
        'home_widgets.adapter.initiallyLaunchedFromHomeWidget',
        'home_widgets.adapter.widgetClicked',
        'home_widgets.adapter.registerInteractivityCallback',
      ]);
      for (final entry in entries) {
        expect(entry.level, DiagnosticLevel.warning);
        expect(entry.errorType, 'PlatformException');
        expect(entry.atUtc, fixedNow);
      }

      final resilientAdapter = HomeWidgetAdapter(
        isSupportedOverride: true,
        diagnosticLog: _ThrowingDiagnosticLog(),
        clock: FakeClock(fixedNow),
        saveWidgetData: <T>(k, v) async =>
            throw PlatformException(code: 'save'),
      );
      expect(await resilientAdapter.saveWidgetData('k', 'v'), isFalse);
    },
  );
}
