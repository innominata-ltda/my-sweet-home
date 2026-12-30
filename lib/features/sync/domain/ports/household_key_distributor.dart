library;

import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

/// Port responsible for distributing a rotated [HouseholdKey] to remaining
/// active household members after member removal.
abstract interface class HouseholdKeyDistributor {
  /// Queues or delivers [newKey] to all active [recipients] in [householdId].
  Future<Result<void, Failure>> distribute({
    required String householdId,
    required HouseholdKey newKey,
    required List<Member> recipients,
  });
}
