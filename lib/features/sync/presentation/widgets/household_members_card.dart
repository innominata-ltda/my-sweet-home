import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

/// Displays household members and allows removing secondary devices.
class HouseholdMembersCard extends ConsumerWidget {
  const HouseholdMembersCard({
    super.key,
    required this.household,
    required this.l10n,
  });

  final Household household;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(householdMembersStreamProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.householdMembersTitle,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: Spacing.xs),
        membersAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(Spacing.md),
            child: AppLoading(),
          ),
          error: (err, _) => Text(l10n.householdMembersLoadError('$err')),
          data: (members) {
            return Column(
              children: members.map((member) {
                final isSelf = member.siteId == household.localSiteId;
                return AppCard(
                  key: Key('member_card_${member.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.sm,
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      child: Icon(AppIcons.wifi, size: 20),
                    ),
                    title: Text(member.name),
                    subtitle: Text(
                      isSelf
                          ? l10n.householdThisDevice
                          : l10n.householdLastSeen(
                              member.lastSeenAt != null
                                  ? member.lastSeenAt!.toIso8601String()
                                  : l10n.householdNeverSynced,
                            ),
                      style: TextStyle(
                        color: isSelf
                            ? Theme.of(context).colorScheme.primary
                            : null,
                        fontWeight: isSelf
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    trailing: isSelf
                        ? null
                        : IconButton(
                            key: Key('remove_member_button_${member.id}'),
                            icon: const Icon(AppIcons.delete),
                            tooltip: l10n.householdRemoveMemberTooltip,
                            onPressed: () =>
                                confirmRemoveMemberDialog(context, ref, member),
                          ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

/// Shows a confirmation dialog and removes a secondary household member.
void confirmRemoveMemberDialog(
  BuildContext context,
  WidgetRef ref,
  Member member,
) {
  final loc = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  showDialog<void>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        key: const Key('confirm_remove_member_dialog'),
        title: Text(loc.householdRemoveMemberDialogTitle(member.name)),
        content: Text(loc.householdRemoveMemberDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(loc.commonCancel),
          ),
          FilledButton(
            key: const Key('confirm_remove_member_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                final useCase = ref.read(removeMemberUseCaseProvider);
                final result = await useCase.execute(memberId: member.id);
                if (result.isErr) {
                  if (!context.mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        formatHouseholdFailure(result.failureOrNull, loc),
                      ),
                    ),
                  );
                  return;
                }
                ref.invalidate(householdMembersStreamProvider);
              } catch (e) {
                if (!context.mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      loc.householdUnexpectedErrorWithDetail(
                        'Tente novamente em instantes.',
                      ),
                    ),
                  ),
                );
              }
            },
            child: Text(loc.householdRemoveMemberConfirm),
          ),
        ],
      );
    },
  );
}
