import 'package:flutter/material.dart' hide DiagnosticLevel;

import '../core/diagnostics/diagnostic_log_port.dart';
import '../core/time/clock.dart';
import '../design_system/icons/app_icons.dart';

/// Sets up global error handling so build exceptions do not display
/// the red screen (Gray Box of Death), but rather a user-friendly error screen
/// without exposing internal details (RN-421, CA-4.3),
/// recording the failure in diagnostic log if [log] is provided (RN-432).
void setupGlobalErrorHandling({
  DiagnosticLogPort? log,
  Clock clock = const SystemClock(),
}) {
  ErrorWidget.builder = (FlutterErrorDetails details) {
    if (log != null) {
      log.record(
        DiagnosticEntry.fromError(
          atUtc: clock.nowUtc(),
          level: DiagnosticLevel.error,
          origin: 'ui.error_boundary',
          error: details.exception,
          stack: details.stack,
        ),
      );
    }
    return const ErrorBoundaryScreen();
  };
}

/// Friendly screen displayed when an unhandled UI error occurs.
class ErrorBoundaryScreen extends StatelessWidget {
  const ErrorBoundaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Pure Material is used here to ensure error displays even if theme or navigation is broken.
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (innerContext) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    AppIcons.error,
                    size: 64,
                    color: Theme.of(innerContext).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ops! Ocorreu um erro inesperado.',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Por favor, reinicie o aplicativo.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
