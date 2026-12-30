import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_distributor.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/remove_member_usecase.dart';

import '../../fakes/fake_household_key_store.dart';
import '../../fakes/fake_household_repository.dart';

class _RecordingKeyDistributor implements HouseholdKeyDistributor {
  String? lastHouseholdId;
  HouseholdKey? lastKey;
  List<Member> lastRecipients = const [];
  Result<void, Failure> result = const Ok(null);

  @override
  Future<Result<void, Failure>> distribute({
    required String householdId,
    required HouseholdKey newKey,
    required List<Member> recipients,
  }) async {
    lastHouseholdId = householdId;
    lastKey = newKey;
    lastRecipients = recipients;
    return result;
  }
}

void main() {
  group('RemoveMemberUseCase key rotation distribution', () {
    late FakeHouseholdRepository repo;
    late FakeHouseholdKeyStore keyStore;
    late _RecordingKeyDistributor distributor;
    late RemoveMemberUseCase useCase;

    final now = DateTime.utc(2026, 12, 30);

    setUp(() {
      final household = Household(
        id: 'h-1',
        name: 'Home',
        localSiteId: 'site-host',
        sharedAreas: {SyncArea.catalog, SyncArea.home},
        createdAt: now,
        joinedAt: now,
        active: true,
      );
      final members = [
        Member(
          id: 'm-host',
          householdId: 'h-1',
          siteId: 'site-host',
          name: 'Host',
          joinedAt: now,
          active: true,
        ),
        Member(
          id: 'm-removed',
          householdId: 'h-1',
          siteId: 'site-removed',
          name: 'Removed',
          joinedAt: now,
          active: true,
        ),
        Member(
          id: 'm-active',
          householdId: 'h-1',
          siteId: 'site-active',
          name: 'Active Peer',
          joinedAt: now,
          active: true,
        ),
      ];
      repo = FakeHouseholdRepository(
        initialHousehold: household,
        initialMembers: members,
      );
      keyStore = FakeHouseholdKeyStore(HouseholdKey(List.filled(32, 1)));
      distributor = _RecordingKeyDistributor();
      useCase = RemoveMemberUseCase(
        repository: repo,
        keyStore: keyStore,
        keyDistributor: distributor,
        keyGenerator: () => List.filled(32, 9),
      );
    });

    tearDown(() => repo.dispose());

    test('distributes rotated key only to remaining active peers', () async {
      final res = await useCase.execute(memberId: 'm-removed');
      expect(res.isOk, isTrue);
      expect(res.valueOrNull, equals(HouseholdKey(List.filled(32, 9))));
      expect(distributor.lastHouseholdId, equals('h-1'));
      expect(distributor.lastKey, equals(HouseholdKey(List.filled(32, 9))));
      expect(
        distributor.lastRecipients.map((m) => m.id).toList(),
        equals(['m-active']),
      );
    });

    test('propagates Err when key distribution fails', () async {
      distributor.result = const Err(NetworkFailure(isOffline: true));
      final res = await useCase.execute(memberId: 'm-removed');
      expect(res.isErr, isTrue);
      expect(res.failureOrNull, isA<NetworkFailure>());
    });
  });
}
