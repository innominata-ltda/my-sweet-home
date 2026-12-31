import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/features/task_presets/presentation/widgets/duplicate_preset_dialog.dart';

void main() {
  testWidgets('DuplicatePresetDialog renders presetTitle in body', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: DuplicatePresetDialog(presetTitle: 'Clean kitchen'),
        ),
      ),
    );

    expect(find.text('Clean kitchen'), findsOneWidget);
  });
}
