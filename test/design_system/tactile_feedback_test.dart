import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/widgets/quick_action_fab.dart';
import 'package:my_sweet_home/design_system/components/app_button.dart';
import 'package:my_sweet_home/design_system/components/cute_checkbox.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/celebration_overlay.dart';

void main() {
  final hapticCalls = <String>[];

  setUp(() {
    hapticCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls.add('${call.arguments}');
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('AppButton renders AnimatedScale when animations are enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Scaffold(
            body: AppButton.primary(label: 'Save', onPressed: () {}),
          ),
        ),
      ),
    );

    expect(find.byType(AnimatedScale), findsOneWidget);
  });

  testWidgets('AppButton omits AnimatedScale when reduced motion is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: AppButton.primary(label: 'Save', onPressed: () {}),
          ),
        ),
      ),
    );

    expect(find.byType(AnimatedScale), findsNothing);
  });

  testWidgets('CuteCheckbox triggers selectionClick on tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CuteCheckbox(value: false, onChanged: (_) {})),
      ),
    );

    await tester.tap(find.byType(CuteCheckbox));
    await tester.pump();

    expect(hapticCalls, contains('HapticFeedbackType.selectionClick'));
  });

  testWidgets('QuickActionFab triggers lightImpact on toggle', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: QuickActionFab(
            isOpen: false,
            onToggle: () {},
            onClose: () {},
            tooltip: 'Open',
            closeTooltip: 'Close',
            actions: const [],
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('home_quick_action_fab')));
    await tester.pump();

    expect(hapticCalls, contains('HapticFeedbackType.lightImpact'));
  });

  testWidgets('CelebrationOverlay triggers mediumImpact when shown', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: CelebrationOverlay(duration: Duration.zero)),
      ),
    );
    await tester.pump();

    expect(hapticCalls, contains('HapticFeedbackType.mediumImpact'));
  });
}
