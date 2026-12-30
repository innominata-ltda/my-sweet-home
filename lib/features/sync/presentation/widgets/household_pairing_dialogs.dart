import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

/// Opens the dialog for creating a new shared household.
void showCreateHouseholdDialog({
  required BuildContext context,
  required AppLocalizations? l10n,
  required VoidCallback onCreateSuccess,
}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) =>
        CreateHouseholdDialog(l10n: l10n, onCreateSuccess: onCreateSuccess),
  );
}

/// Stateful dialog for creating shared household with feedback and error handling (T-B01, RF-120).
class CreateHouseholdDialog extends ConsumerStatefulWidget {
  final AppLocalizations? l10n;
  final VoidCallback onCreateSuccess;

  const CreateHouseholdDialog({
    super.key,
    required this.l10n,
    required this.onCreateSuccess,
  });

  @override
  ConsumerState<CreateHouseholdDialog> createState() =>
      _CreateHouseholdDialogState();
}

class _CreateHouseholdDialogState extends ConsumerState<CreateHouseholdDialog> {
  final _houseNameController = TextEditingController();
  final _deviceNameController = TextEditingController();
  bool _initialized = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final loc = widget.l10n ?? AppLocalizations.of(context);
      _houseNameController.text = loc.householdDefaultHouseName;
      _deviceNameController.text = loc.householdDefaultDeviceNameAlt;
    }
  }

  @override
  void dispose() {
    _houseNameController.dispose();
    _deviceNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final loc = widget.l10n ?? AppLocalizations.of(context);
    final houseName = _houseNameController.text.trim();
    final deviceName = _deviceNameController.text.trim();

    if (houseName.isEmpty) {
      setState(() => _errorMessage = loc.householdEmptyHouseNameError);
      return;
    }
    if (deviceName.isEmpty) {
      setState(() => _errorMessage = loc.householdEmptyDeviceNameError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final useCase = ref.read(createHouseholdUseCaseProvider);
      final result = await useCase.execute(
        householdName: houseName,
        deviceName: deviceName,
        sharedAreas: {SyncArea.catalog, ...SyncArea.functionalAreas},
      );
      if (!mounted) return;
      if (result.isErr) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = formatHouseholdFailure(result.failureOrNull, loc);
        });
        return;
      }
      Navigator.of(context).pop();
      widget.onCreateSuccess();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = loc.householdUnexpectedErrorWithDetail(
            'Tente novamente em instantes.',
          );
        });
      }
    }
  }

  void _clearError() {
    if (_errorMessage != null) setState(() => _errorMessage = null);
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.l10n ?? AppLocalizations.of(context);
    return PopScope(
      canPop: !_isSubmitting,
      child: AlertDialog(
        title: Text(loc.householdCreateButton),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('household_name_input'),
                controller: _houseNameController,
                enabled: !_isSubmitting,
                decoration: InputDecoration(
                  labelText: loc.householdHouseNameLabel,
                ),
                onChanged: (_) => _clearError(),
              ),
              const SizedBox(height: Spacing.sm),
              TextField(
                key: const Key('device_name_input'),
                controller: _deviceNameController,
                enabled: !_isSubmitting,
                decoration: InputDecoration(
                  labelText: loc.householdDeviceNameLabel,
                ),
                onChanged: (_) => _clearError(),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: Spacing.sm),
                Text(
                  _errorMessage!,
                  key: const Key('create_household_error_text'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                  ),
                ),
              ],
              if (_isSubmitting) ...[
                const SizedBox(height: Spacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AppLoading.spinner(),
                    const SizedBox(width: Spacing.sm),
                    Flexible(
                      child: Text(
                        loc.householdCreatingProgress,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('cancel_create_household_button'),
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: Text(loc.commonCancel),
          ),
          FilledButton(
            key: const Key('confirm_create_household_button'),
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: AppLoading.spinner(size: 16),
                  )
                : Text(loc.householdCreateShortButton),
          ),
        ],
      ),
    );
  }
}
