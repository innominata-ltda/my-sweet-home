import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/components/app_button.dart';
import 'package:my_sweet_home/design_system/components/app_empty_state.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/presentation/bundle/bundle_import_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/bundle/bundle_share_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/household_tutorial_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/leave_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_drive_dialogs.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_header_card.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_invite_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_join_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_members_card.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_pairing_dialogs.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_quick_actions.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_sync_card.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_sync_status_card.dart';

/// Shared household management screen (P2P sync) (RF-120..127, CA-4.1..4.4).
class HouseholdScreen extends ConsumerStatefulWidget {
  const HouseholdScreen({super.key, this.initialInviteUri});

  final String? initialInviteUri;

  @override
  ConsumerState<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends ConsumerState<HouseholdScreen> {
  bool _syncing = false;
  bool _householdSyncRemote = false;
  bool _calendarOwner = true;
  bool _preferencesLoaded = false;
  String? _remoteSyncFolderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final invite = widget.initialInviteUri;
      if (mounted && invite != null && invite.isNotEmpty) {
        _openJoinDialog(context, null, initialInvite: invite);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_preferencesLoaded) {
      _loadPreferences();
    }
  }

  Future<void> _loadPreferences() async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      final remote = await settings.isHouseholdSyncRemoteAllowed();
      final remoteFolderId = await settings.getRemoteSyncFolderId();
      bool isOwner = true;
      try {
        final guard = ref.read(calendarOwnerGuardProvider);
        isOwner = await guard.canLinkGoogleCalendar();
      } catch (_) {}

      if (mounted) {
        setState(() {
          _householdSyncRemote = remote;
          _remoteSyncFolderId = remoteFolderId;
          _calendarOwner = isOwner;
          _preferencesLoaded = true;
        });
      }
    } catch (_) {
      // Ignore in tests without complete Drift repository
    }
  }

  Future<void> _toggleRemoteSync(bool value) async {
    final previous = _householdSyncRemote;
    setState(() => _householdSyncRemote = value);
    try {
      final settings = ref.read(settingsRepositoryProvider);
      await settings.setHouseholdSyncRemoteAllowed(value);
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() => _householdSyncRemote = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.householdUnexpectedErrorWithDetail(
                'Tente novamente em instantes.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _toggleCalendarOwner(bool value) async {
    final previous = _calendarOwner;
    setState(() => _calendarOwner = value);
    try {
      final guard = ref.read(calendarOwnerGuardProvider);
      if (value) {
        await guard.claimCalendarOwnership();
      } else {
        await guard.releaseCalendarOwnership();
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() => _calendarOwner = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.householdUnexpectedErrorWithDetail(
                'Tente novamente em instantes.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      final l10n = AppLocalizations.of(context);
      Future<Result<SyncReport, Failure>> syncFuture;
      try {
        final coordinator = ref.read(householdSyncCoordinatorProvider);
        syncFuture = coordinator.syncNow();
      } catch (_) {
        syncFuture = ref.read(syncNowUseCaseProvider).execute();
      }
      final report = await syncFuture;
      if (mounted) {
        if (report.isErr) {
          final err = report.failureOrNull;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.householdSyncFailure(formatHouseholdFailure(err, l10n)),
              ),
            ),
          );
        } else {
          final r = report.valueOrNull!;
          if (r.peersContactedCount > 0) {
            final summary =
                (r.appliedChangesCount > 0 && r.sentChangesCount > 0)
                ? l10n.householdSyncBothSuffix(
                    r.sentChangesCount,
                    r.appliedChangesCount,
                  )
                : (r.appliedChangesCount > 0)
                ? l10n.householdSyncAppliedSuffix(r.appliedChangesCount)
                : l10n.householdSyncSentSuffix(r.sentChangesCount);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  l10n.householdSyncPeersCompleted(
                    r.peersContactedCount,
                    summary,
                  ),
                ),
              ),
            );
          } else if (r.sentChangesCount > 0 || r.appliedChangesCount > 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  l10n.householdSyncCompleted(
                    r.sentChangesCount,
                    r.appliedChangesCount,
                  ),
                ),
              ),
            );
          } else if (_householdSyncRemote) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.householdCloudSyncNoChanges)),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.householdSyncNoPeersFound)),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.householdSyncUnexpectedError(
                'Tente novamente em instantes.',
              ),
            ),
          ),
        );
      }
    }
    if (mounted) {
      ref.invalidate(householdPendingChangesProvider);
      setState(() => _syncing = false);
    }
  }

  Future<void> _maybeShowFirstTimeTutorial() async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      final seen = await settings.isHouseholdTutorialCompleted();
      if (!seen && mounted) {
        await _showTutorialDialog(context);
      }
    } catch (_) {}
  }

  Future<void> _showTutorialDialog(BuildContext context) async {
    if (!mounted) return;
    await showDialog<bool>(
      context: context,
      builder: (ctx) => HouseholdTutorialDialog(
        initialRemoteSyncEnabled: _householdSyncRemote,
        onComplete: (enableRemote) async {
          await _toggleRemoteSync(enableRemote);
          try {
            final settings = ref.read(settingsRepositoryProvider);
            await settings.setHouseholdTutorialCompleted(true);
          } catch (_) {}
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final householdAsync = ref.watch(householdStreamProvider);

    ref.listen<AsyncValue<Household?>>(householdStreamProvider, (prev, next) {
      final household = next.value;
      if (household != null) {
        try {
          ref.read(lanSyncTransportProvider).start();
        } catch (_) {}
      } else {
        try {
          ref.read(lanSyncTransportProvider).stop();
        } catch (_) {}
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.householdTitle ?? 'Casa compartilhada'),
        leading: const BackButton(),
        actions: [
          IconButton(
            key: const Key('household_tutorial_button'),
            icon: const Icon(AppIcons.info),
            tooltip: l10n?.householdHowSyncWorksTooltip,
            onPressed: () => _showTutorialDialog(context),
          ),
        ],
      ),
      body: householdAsync.when(
        loading: () => const Center(child: AppLoading()),
        error: (err, _) => Center(
          child: Text(
            l10n!.householdLoadError('$err'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
        data: (household) {
          if (household == null) {
            return _buildEmptyState(context, l10n);
          }
          return _buildHouseholdContent(context, household, l10n);
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppLocalizations? l10n) {
    return Padding(
      padding: const EdgeInsets.all(Spacing.lg),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppEmptyState.mascot(
              mascotExpression: MascotExpression.waving,
              title: l10n?.householdEmptyTitle ?? 'Compartilhe a sua casa',
              description: l10n?.householdEmptyDescription ?? 'Sincronize com quem mora com você sem intermediários, sem criar conta e com segurança de ponta a ponta na rede local.',
            ),
            const SizedBox(height: Spacing.xl),
            AppButton.primary(
              key: const Key('create_household_button'),
              label: l10n?.householdCreateButton ?? 'Criar casa',
              icon: const Icon(AppIcons.add),
              fullWidth: true,
              onPressed: () => showCreateHouseholdDialog(
                context: context,
                l10n: l10n,
                onCreateSuccess: _maybeShowFirstTimeTutorial,
              ),
            ),
            const SizedBox(height: Spacing.md),
            AppButton.secondary(
              key: const Key('join_household_button'),
              label: l10n?.householdJoinButton ?? 'Entrar numa casa',
              icon: const Icon(AppIcons.qrScanner),
              fullWidth: true,
              onPressed: () => _openJoinDialog(context, l10n),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHouseholdContent(
    BuildContext context,
    Household household,
    AppLocalizations? l10n,
  ) {
    final pendingChangesAsync = ref.watch(householdPendingChangesProvider);
    final hasPending = pendingChangesAsync.value ?? false;

    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        // 1. Header with name and synchronization state (CA-6.1)
        HouseholdHeaderCard(
          household: household,
          hasPending: hasPending,
          l10n: l10n,
        ),
        HouseholdSyncStatusCard(onRetry: _syncNow),
        const SizedBox(height: Spacing.md),

        // 2. Quick actions (Sync, Invite device, Bundles)
        HouseholdQuickActions(
          l10n: l10n,
          syncing: _syncing,
          onSyncNow: _syncNow,
          onInviteDevice: () => showInviteDeviceDialog(
            context: context,
            ref: ref,
            household: household,
          ),
          onGenerateBundle: () => showDialog<void>(
            context: context,
            builder: (_) => BundleShareDialog(
              onGenerateBundle: () async {
                final res = await ref
                    .read(bundleSyncTransportProvider)
                    .generateBundle();
                return res.valueOrNull;
              },
              onShareBundle: (bytes) async {
                final dir = await getTemporaryDirectory();
                final file = File('${dir.path}/household_sync.mshsync');
                await file.writeAsBytes(bytes, flush: true);
                await SharePlus.instance.share(
                  ShareParams(
                    files: [XFile(file.path)],
                    text: l10n?.householdBundleShareTitle,
                  ),
                );
              },
            ),
          ),
          onImportBundle: () => showDialog<void>(
            context: context,
            builder: (_) => const BundleImportDialog(),
          ),
        ),
        const SizedBox(height: Spacing.md),

        HouseholdSyncCard(
          l10n: l10n!,
          remoteSyncEnabled: _householdSyncRemote,
          remoteSyncFolderId: _remoteSyncFolderId,
          calendarOwner: _calendarOwner,
          onToggleRemoteSync: _toggleRemoteSync,
          onShareDriveFolder: () => showShareDriveFolderDialog(
            context: context,
            ref: ref,
            currentFolderId: _remoteSyncFolderId,
            onFolderIdUpdated: _setRemoteFolderId,
          ),
          onLinkDriveFolder: () => showLinkDriveFolderDialog(
            context: context,
            ref: ref,
            currentFolderId: _remoteSyncFolderId,
            onFolderIdUpdated: _setRemoteFolderId,
          ),
          onToggleCalendarOwner: _toggleCalendarOwner,
        ),
        const SizedBox(height: Spacing.lg),

        // 3. Section: Household members
        HouseholdMembersCard(household: household, l10n: l10n),
        const SizedBox(height: Spacing.lg),

        // 4. Section: Shared areas
        HouseholdAreasCard(household: household, l10n: l10n),
        const SizedBox(height: Spacing.xl),

        // 5. Leave household button (T-15, RF-126)
        AppButton.danger(
          key: const Key('leave_household_button'),
          label: l10n.householdLeaveButton,
          icon: const Icon(AppIcons.deleteForever),
          fullWidth: true,
          onPressed: () {
            final messenger = ScaffoldMessenger.of(context);
            showDialog<void>(
              context: context,
              builder: (ctx) => LeaveHouseholdDialog(
                onConfirm: ({required bool keepCopy}) async {
                  final useCase = ref.read(leaveHouseholdUseCaseProvider);
                  try {
                    final result = await useCase.execute(keepCopy: keepCopy);
                    if (result.isErr && mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            formatHouseholdFailure(result.failureOrNull, l10n),
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            formatHouseholdFailure(
                              HouseholdFailure(l10n.householdLeaveButton, e),
                              l10n,
                            ),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            );
          },
        ),
      ],
    );
  }

  void _setRemoteFolderId(String folderId) {
    if (mounted) setState(() => _remoteSyncFolderId = folderId);
  }

  void _openJoinDialog(
    BuildContext context,
    AppLocalizations? l10n, {
    String? initialInvite,
  }) => showJoinHouseholdDialog(
    context: context,
    ref: ref,
    l10n: l10n,
    initialInvite: initialInvite,
    onRemoteFolderUpdated: _setRemoteFolderId,
    onJoined: _maybeShowFirstTimeTutorial,
  );
}
