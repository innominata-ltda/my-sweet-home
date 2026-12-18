import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_sync_status_card.dart';

Widget _wrap({
  required HouseholdSyncStatus status,
  required VoidCallback onRetry,
  Size size = const Size(400, 800),
  double textScale = 1.0,
}) {
  return ProviderScope(
    overrides: [
      householdSyncStatusProvider.overrideWith((ref) => Stream.value(status)),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: lightTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(body: HouseholdSyncStatusCard(onRetry: onRetry)),
      ),
    ),
  );
}

void main() {
  testWidgets('hides card when idle with no history or error', (tester) async {
    await tester.pumpWidget(
      _wrap(status: const HouseholdSyncStatus(), onRetry: () {}),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('household_sync_status_card')), findsNothing);
  });

  testWidgets('shows live phase labels during connecting, sending, receiving', (
    tester,
  ) async {
    for (final entry in {
      HouseholdSyncPhase.connecting: 'Connecting...',
      HouseholdSyncPhase.sending: 'Sending changes...',
      HouseholdSyncPhase.receiving: 'Receiving changes...',
    }.entries) {
      await tester.pumpWidget(
        KeyedSubtree(
          key: ValueKey(entry.key),
          child: _wrap(
            status: HouseholdSyncStatus(
              state: HouseholdSyncState.syncing,
              phase: entry.key,
            ),
            onRetry: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const Key('household_sync_phase_label')),
        findsOneWidget,
      );
      expect(find.text(entry.value), findsOneWidget);
    }
  });

  testWidgets('renders localized per-area summary after sync completes', (
    tester,
  ) async {
    final syncedAt = DateTime(2026, 12, 18, 14, 5);
    await tester.pumpWidget(
      _wrap(
        status: HouseholdSyncStatus(
          phase: HouseholdSyncPhase.synced,
          lastSyncedAt: syncedAt,
          lastReport: const SyncReport(
            sentChangesCount: 3,
            appliedChangesCount: 1,
            sentByTable: {'shopping_items': 2, 'bills': 1},
            appliedByTable: {'tasks': 1},
          ),
        ),
        onRetry: () {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Last synced at 14:05'), findsOneWidget);
    expect(
      find.byKey(const Key('household_sync_summary_sent')),
      findsOneWidget,
    );
    expect(find.textContaining('2 shopping'), findsOneWidget);
    expect(find.textContaining('1 bills'), findsOneWidget);
    expect(
      find.byKey(const Key('household_sync_summary_received')),
      findsOneWidget,
    );
    expect(find.textContaining('1 tasks'), findsOneWidget);
  });

  testWidgets('renders empty summary when no changes sent or received', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        status: HouseholdSyncStatus(
          phase: HouseholdSyncPhase.synced,
          lastSyncedAt: DateTime(2026, 12, 18, 9, 30),
          lastReport: const SyncReport(),
        ),
        onRetry: () {},
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('household_sync_summary_empty')),
      findsOneWidget,
    );
  });

  testWidgets('shows error message and triggers retry on narrow 320dp screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var retries = 0;
    await tester.pumpWidget(
      _wrap(
        status: const HouseholdSyncStatus(
          state: HouseholdSyncState.error,
          phase: HouseholdSyncPhase.error,
          lastError: NetworkFailure(isOffline: true),
        ),
        onRetry: () => retries++,
        size: const Size(320, 640),
        textScale: 1.3,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final retryFinder = find.byKey(const Key('household_sync_retry_button'));
    expect(retryFinder, findsOneWidget);
    await tester.tap(retryFinder);
    expect(retries, 1);
  });
}
