import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_quick_actions.dart';

import '../../../fakes/fake_household_repository.dart';

class _FailingAreasRepository extends FakeHouseholdRepository {
  _FailingAreasRepository({super.initialHousehold});

  @override
  Future<Result<void, Failure>> updateSharedAreas(Set<SyncArea> areas) async {
    return const Err(HouseholdFailure('Failed to save areas'));
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 19);

  Household makeHousehold(Set<SyncArea> areas) => Household(
    id: 'hh-1',
    name: 'Test Home',
    localSiteId: 'site-1',
    sharedAreas: areas,
    createdAt: now,
    joinedAt: now,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    required Household household,
    required FakeHouseholdRepository repo,
    Size size = const Size(400, 800),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [householdRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: lightTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Builder(
                  builder: (context) => HouseholdAreasCard(
                    household: household,
                    l10n: AppLocalizations.of(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders all 7 granular switches and catalog auto-sync note', (
    tester,
  ) async {
    final household = makeHousehold({
      SyncArea.catalog,
      SyncArea.home,
      SyncArea.finance,
    });
    final repo = FakeHouseholdRepository(initialHousehold: household);
    addTearDown(repo.dispose);

    await pumpCard(tester, household: household, repo: repo);

    for (final area in SyncArea.functionalAreas) {
      final finder = find.byKey(Key('area_toggle_${area.name}'));
      expect(finder, findsOneWidget);
      final tile = tester.widget<SwitchListTile>(finder);
      expect(tile.value, isTrue);
    }
    expect(find.byKey(const Key('area_catalog_note')), findsOneWidget);
  });

  testWidgets('toggling shopping off persists via SetAreasUseCase', (
    tester,
  ) async {
    final household = makeHousehold({
      SyncArea.catalog,
      SyncArea.shopping,
      SyncArea.tasks,
    });
    final repo = FakeHouseholdRepository(initialHousehold: household);
    addTearDown(repo.dispose);

    await pumpCard(tester, household: household, repo: repo);

    await tester.tap(find.byKey(const Key('area_toggle_shopping')));
    await tester.pumpAndSettle();

    expect(repo.household!.sharedAreas, contains(SyncArea.tasks));
    expect(repo.household!.sharedAreas, isNot(contains(SyncArea.shopping)));
  });

  testWidgets('disabling last active domain shows error SnackBar', (
    tester,
  ) async {
    final household = makeHousehold({SyncArea.catalog, SyncArea.shopping});
    final repo = FakeHouseholdRepository(initialHousehold: household);
    addTearDown(repo.dispose);

    await pumpCard(tester, household: household, repo: repo);

    await tester.tap(find.byKey(const Key('area_toggle_shopping')));
    await tester.pumpAndSettle();

    expect(repo.household!.sharedAreas, contains(SyncArea.shopping));
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('repository failure shows formatted error SnackBar', (
    tester,
  ) async {
    final household = makeHousehold({
      SyncArea.catalog,
      SyncArea.shopping,
      SyncArea.tasks,
    });
    final repo = _FailingAreasRepository(initialHousehold: household);
    addTearDown(repo.dispose);

    await pumpCard(tester, household: household, repo: repo);

    await tester.tap(find.byKey(const Key('area_toggle_shopping')));
    await tester.pumpAndSettle();

    expect(find.text('Failed to save areas'), findsOneWidget);
  });

  testWidgets('renders without overflow at 320x640 with 1.3x text scale', (
    tester,
  ) async {
    final household = makeHousehold({
      SyncArea.catalog,
      ...SyncArea.functionalAreas,
    });
    final repo = FakeHouseholdRepository(initialHousehold: household);
    addTearDown(repo.dispose);

    await pumpCard(
      tester,
      household: household,
      repo: repo,
      size: const Size(320, 640),
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
  });
}
