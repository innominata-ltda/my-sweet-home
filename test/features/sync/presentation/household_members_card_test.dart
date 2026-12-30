import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/remove_member_usecase.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_members_card.dart';

class _FakeRemoveMemberUseCase extends Fake implements RemoveMemberUseCase {
  _FakeRemoveMemberUseCase(this._onExecute);

  final Future<Result<HouseholdKey, Failure>> Function(String memberId)
  _onExecute;

  @override
  Future<Result<HouseholdKey, Failure>> execute({required String memberId}) =>
      _onExecute(memberId);
}

final _now = DateTime(2026, 12, 19, 10);

final _household = Household(
  id: 'hh-1',
  name: 'Our Home',
  localSiteId: 'site-self',
  sharedAreas: {SyncArea.home},
  createdAt: _now,
  joinedAt: _now,
);

final _selfMember = Member(
  id: 'm-self',
  householdId: 'hh-1',
  siteId: 'site-self',
  name: 'This Phone',
  joinedAt: _now,
);

final _otherMember = Member(
  id: 'm-other',
  householdId: 'hh-1',
  siteId: 'site-other',
  name: 'Tablet',
  joinedAt: _now,
);

Widget _wrap({
  required RemoveMemberUseCase removeMemberUseCase,
  required VoidCallback onMembersStreamCreated,
}) {
  return ProviderScope(
    overrides: [
      removeMemberUseCaseProvider.overrideWithValue(removeMemberUseCase),
      householdMembersStreamProvider.overrideWith((ref) {
        onMembersStreamCreated();
        return Stream.value([_selfMember, _otherMember]);
      }),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: lightTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => HouseholdMembersCard(
            household: _household,
            l10n: AppLocalizations.of(context),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openAndConfirmRemoval(WidgetTester tester) async {
  await tester.tap(find.byKey(Key('remove_member_button_${_otherMember.id}')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('confirm_remove_member_button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('invalidates members stream without snackbar on Ok', (
    tester,
  ) async {
    String? removedId;
    var streamBuilds = 0;

    final fakeUseCase = _FakeRemoveMemberUseCase((memberId) async {
      removedId = memberId;
      return Ok(HouseholdKey(List<int>.filled(32, 1)));
    });

    await tester.pumpWidget(
      _wrap(
        removeMemberUseCase: fakeUseCase,
        onMembersStreamCreated: () => streamBuilds++,
      ),
    );
    await tester.pumpAndSettle();
    expect(streamBuilds, 1);

    await _openAndConfirmRemoval(tester);

    expect(removedId, _otherMember.id);
    expect(streamBuilds, 2);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('shows snackbar with formatted failure message on Err', (
    tester,
  ) async {
    var streamBuilds = 0;
    final fakeUseCase = _FakeRemoveMemberUseCase(
      (_) async => const Err(HouseholdFailure('Removal blocked')),
    );

    await tester.pumpWidget(
      _wrap(
        removeMemberUseCase: fakeUseCase,
        onMembersStreamCreated: () => streamBuilds++,
      ),
    );
    await tester.pumpAndSettle();

    await _openAndConfirmRemoval(tester);

    expect(streamBuilds, 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Removal blocked'), findsOneWidget);
  });

  testWidgets('shows unexpected error snackbar when use case throws', (
    tester,
  ) async {
    var streamBuilds = 0;
    final fakeUseCase = _FakeRemoveMemberUseCase(
      (_) async => throw StateError('boom'),
    );

    await tester.pumpWidget(
      _wrap(
        removeMemberUseCase: fakeUseCase,
        onMembersStreamCreated: () => streamBuilds++,
      ),
    );
    await tester.pumpAndSettle();

    await _openAndConfirmRemoval(tester);

    expect(streamBuilds, 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.text('Unexpected error: Tente novamente em instantes.'),
      findsOneWidget,
    );
  });
}
