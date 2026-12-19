import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/join_household_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/sync_now_usecase.dart';
import 'package:my_sweet_home/features/sync/presentation/join_preview.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_join_preview_flow.dart';

import '../../../fakes/fake_household_key_store.dart';
import '../../../fakes/fake_household_repository.dart';
import '../../../fakes/fake_settings_repository.dart';

class _StubPairingChannel implements PairingChannel {
  Result<PairingSession, Failure>? joinResult;
  Object? joinError;
  Result<HouseholdKey, Failure>? confirmResult;
  Object? confirmError;

  @override
  Future<Result<Invite, Failure>> openInvite({
    Duration ttl = const Duration(minutes: 10),
    String? lanHost,
    int? lanPort,
    String? remoteSyncFolderId,
  }) => throw UnimplementedError();

  @override
  Future<Result<PairingSession, Failure>> join(Invite invite) async {
    if (joinError != null) throw joinError!;
    return joinResult ??
        Ok(
          PairingSession(
            sessionId: 'sess-1',
            invite: invite,
            guestPublicKey: List.generate(32, (i) => (i + 2) & 0xff),
            sasCode: invite.sasCode,
          ),
        );
  }

  @override
  Future<Result<HouseholdKey, Failure>> confirm(
    PairingSession session, {
    required bool accepted,
  }) async {
    if (confirmError != null) throw confirmError!;
    return confirmResult ?? Ok(HouseholdKey(List.generate(32, (i) => i)));
  }
}

class _StubSyncTransport implements SyncTransportPort {
  Result<SyncReport, Failure>? syncResult;
  Object? syncError;

  @override
  Future<Result<SyncReport, Failure>> syncNow() async {
    if (syncError != null) throw syncError!;
    return syncResult ??
        const Ok(SyncReport(sentChangesCount: 0, appliedChangesCount: 0));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Invite _invite({List<int>? publicKey, List<int>? sealedKey}) => Invite(
  householdId: 'h-1',
  householdName: 'Casa Teste',
  publicKey: publicKey ?? List.generate(32, (i) => i + 1),
  sealedKey: sealedKey,
  expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
);

void main() {
  late FakeHouseholdRepository fakeRepo;
  late FakeSettingsRepository fakeSettings;
  late FakeHouseholdKeyStore fakeKeyStore;
  late _StubPairingChannel pairing;
  late _StubSyncTransport transport;

  setUp(() {
    fakeRepo = FakeHouseholdRepository();
    fakeSettings = FakeSettingsRepository();
    fakeKeyStore = FakeHouseholdKeyStore(
      HouseholdKey(List.generate(32, (i) => i)),
    );
    pairing = _StubPairingChannel();
    transport = _StubSyncTransport();
  });

  tearDown(() => fakeRepo.dispose());

  Future<AppLocalizations> triggerJoin(WidgetTester tester, String code) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          householdRepositoryProvider.overrideWithValue(fakeRepo),
          householdKeyStoreProvider.overrideWithValue(fakeKeyStore),
          settingsRepositoryProvider.overrideWithValue(fakeSettings),
          joinHouseholdUseCaseProvider.overrideWithValue(
            JoinHouseholdUseCase(repository: fakeRepo),
          ),
          pairingChannelProvider.overrideWithValue(pairing),
          syncNowUseCaseProvider.overrideWithValue(SyncNowUseCase(transport)),
        ],
        child: MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => ElevatedButton(
                key: const Key('trigger_join'),
                onPressed: () => openHouseholdJoinPreview(
                  context: context,
                  ref: ref,
                  loc: AppLocalizations.of(context),
                  code: code,
                  deviceName: 'Device',
                  onRemoteFolderUpdated: (_) {},
                  onJoined: () {},
                ),
                child: const Text('Join'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('trigger_join')));
    await tester.pumpAndSettle();
    return AppLocalizations.of(
      tester.element(find.byKey(const Key('trigger_join'))),
    );
  }

  testWidgets('aborts with SnackBar when channel.join returns Err', (
    tester,
  ) async {
    pairing.joinResult = const Err(NetworkFailure(isOffline: true));
    await triggerJoin(tester, _invite().toQrString());
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('aborts with expired SnackBar on InviteExpiredFailure', (
    tester,
  ) async {
    pairing.joinResult = const Err(InviteExpiredFailure());
    final l10n = await triggerJoin(tester, _invite().toQrString());
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.text(l10n.householdErrorInviteExpired), findsOneWidget);
  });

  testWidgets('aborts with SnackBar when channel.join throws', (tester) async {
    pairing.joinError = StateError('boom');
    await triggerJoin(tester, _invite().toQrString());
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('aborts with SnackBar when confirm returns Err', (tester) async {
    pairing.confirmResult = const Err(NetworkFailure(isOffline: false));
    await triggerJoin(
      tester,
      _invite(sealedKey: List.generate(32, (i) => i + 5)).toQrString(),
    );
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('aborts with SnackBar when confirm throws', (tester) async {
    pairing.confirmError = Exception('confirm failed');
    await triggerJoin(
      tester,
      _invite(sealedKey: List.generate(32, (i) => i + 5)).toQrString(),
    );
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('aborts with SnackBar on non-32-byte legacy publicKey', (
    tester,
  ) async {
    final l10n = await triggerJoin(
      tester,
      _invite(publicKey: [1, 2, 3]).toQrString(),
    );
    expect(find.byType(JoinPreviewDialog), findsNothing);
    expect(find.text(l10n.householdInvalidInviteError), findsOneWidget);
  });

  testWidgets('shows SnackBar when post-join syncNow returns Err', (
    tester,
  ) async {
    transport.syncResult = const Err(NetworkFailure(isOffline: true));
    final l10n = await triggerJoin(tester, _invite().toQrString());
    final btn = find.text('Entrar na casa');
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.householdSyncFailure(l10n.householdErrorNoInternet)),
      findsOneWidget,
    );
  });

  testWidgets('shows SnackBar when post-join syncNow throws', (tester) async {
    transport.syncError = StateError('sync exploded');
    await triggerJoin(tester, _invite().toQrString());
    final btn = find.text('Entrar na casa');
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
