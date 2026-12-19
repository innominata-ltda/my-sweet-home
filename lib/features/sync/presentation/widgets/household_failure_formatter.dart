import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';

/// Formats a household sync failure into a localized user-facing message.
String formatHouseholdFailure(Failure? err, AppLocalizations l10n) {
  if (err == null) return l10n.householdErrorUnknown;
  if (err is HouseholdFailure) return err.message;
  if (err is StorageFailure) {
    final detail = err.detail.trim();
    if (detail.contains('/') ||
        detail.contains(r'\') ||
        detail.contains('Exception') ||
        detail.contains('Sqlite')) {
      return l10n.householdErrorStorageDetail;
    }
    return detail.isNotEmpty ? detail : l10n.householdErrorStorageAccess;
  }
  if (err is ValidationFailure) return err.fields.values.join('; ');
  if (err is NetworkFailure) {
    return err.isOffline
        ? l10n.householdErrorNoInternet
        : l10n.householdErrorNetwork;
  }
  if (err is PermissionFailure) {
    return l10n.householdErrorPermissionRequired(err.permission);
  }
  if (err is CancelledFailure) {
    return err.reason ?? l10n.householdErrorCancelled;
  }
  return l10n.householdErrorGeneric;
}
