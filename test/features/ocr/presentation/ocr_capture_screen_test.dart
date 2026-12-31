import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_capture_screen.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';

void main() {
  testWidgets('benchmark button visibility follows kDebugMode', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: lightTheme(),
          home: const OcrCaptureScreen(cameraPreview: SizedBox.shrink()),
        ),
      ),
    );

    expect(
      find.byTooltip('Benchmark de Precisão OCR'),
      kDebugMode ? findsOneWidget : findsNothing,
    );
  });
}
