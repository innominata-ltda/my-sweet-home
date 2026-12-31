import 'package:flutter/material.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/design_system/components/app_confirm_sheet.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';

class CreateBillDialog extends StatefulWidget {
  const CreateBillDialog({
    super.key,
    required this.onSave,
    this.categories = const [],
    this.initialCategoryId,
  });

  final void Function(
    String title,
    int amountCents,
    int dueDay,
    CategoryId categoryId, [
    RecurrenceRule? recurrence,
  ])
  onSave;
  final List<Category> categories;
  final CategoryId? initialCategoryId;

  @override
  State<CreateBillDialog> createState() => _CreateBillDialogState();
}

class _CreateBillDialogState extends State<CreateBillDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _dueDayController = TextEditingController(text: '10');
  late CategoryId _selectedCategoryId;
  String _recurrenceCycle = 'FREQ=MONTHLY;INTERVAL=1';
  bool _isDirty = false;

  bool _computeDirty() =>
      _titleController.text.trim().isNotEmpty ||
      _amountController.text.trim().isNotEmpty ||
      _dueDayController.text.trim() != '10' ||
      _recurrenceCycle != 'FREQ=MONTHLY;INTERVAL=1';

  void _syncDirty() {
    final dirty = _computeDirty();
    if (dirty != _isDirty && mounted) {
      setState(() => _isDirty = dirty);
    }
  }

  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await AppConfirmSheet.show(
      context,
      title: l10n.commonDiscardTitle,
      message: l10n.commonDiscardMessage,
      confirmLabel: l10n.commonDiscardAction,
      cancelLabel: l10n.commonKeepEditing,
      isDanger: true,
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedCategoryId =
        widget.initialCategoryId ??
        (widget.categories.isNotEmpty
            ? widget.categories.first.id
            : const CategoryId('cat_housing'));
    _titleController.addListener(_syncDirty);
    _amountController.addListener(_syncDirty);
    _dueDayController.addListener(_syncDirty);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _dueDayController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final title = _titleController.text.trim();
      final parsedAmount = Money.tryParseFlexible(_amountController.text);
      if (parsedAmount == null || parsedAmount.cents < 0) return;
      final amountCents = parsedAmount.cents;
      final dueDay = int.parse(_dueDayController.text);
      final recurrence =
          RecurrenceRule.tryParse(_recurrenceCycle) ??
          RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!;
      widget.onSave(
        title,
        amountCents,
        dueDay,
        _selectedCategoryId,
        recurrence,
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dialog = AlertDialog(
      title: Text(l10n.billsNewDialogTitle),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: l10n.billsTitleFieldLabel,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.billsTitleRequired
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: l10n.billsAmountFieldLabel,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return l10n.commonEnterAmount;
                  }
                  final parsed = Money.tryParseFlexible(v);
                  if (parsed == null || parsed.cents < 0) {
                    return l10n.commonInvalidValue;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _dueDayController,
                decoration: InputDecoration(
                  labelText: l10n.billsDueDayFieldLabel,
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final day = int.tryParse(v ?? '');
                  if (day == null || day < 1 || day > 31) {
                    return l10n.billsDueDayInvalid;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _recurrenceCycle,
                decoration: InputDecoration(
                  labelText: l10n.billsFrequencyLabel,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'FREQ=MONTHLY;INTERVAL=1',
                    child: Text(l10n.billsFrequencyMonthly),
                  ),
                  DropdownMenuItem(
                    value: 'FREQ=WEEKLY;INTERVAL=2',
                    child: Text(l10n.billsFrequencyBiweekly),
                  ),
                  DropdownMenuItem(
                    value: 'FREQ=WEEKLY;INTERVAL=1',
                    child: Text(l10n.billsFrequencyWeekly),
                  ),
                  DropdownMenuItem(
                    value: 'FREQ=YEARLY;INTERVAL=1',
                    child: Text(l10n.billsFrequencyAnnual),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _recurrenceCycle = val;
                      _isDirty = _computeDirty();
                    });
                  }
                },
              ),
              if (widget.categories.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<CategoryId>(
                  isExpanded: true,
                  initialValue:
                      widget.categories.any((c) => c.id == _selectedCategoryId)
                      ? _selectedCategoryId
                      : widget.categories.first.id,
                  decoration: InputDecoration(
                    labelText: l10n.billsCategoryLabel,
                  ),
                  items: widget.categories.map((c) {
                    return DropdownMenuItem(value: c.id, child: Text(c.name));
                  }).toList(),
                  onChanged: (catId) {
                    if (catId != null) {
                      setState(() {
                        _selectedCategoryId = catId;
                      });
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        ElevatedButton(onPressed: _submit, child: Text(l10n.billsSaveButton)),
      ],
    );
    return PopScope<Object?>(
      key: const Key('create_bill_pop_scope'),
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: dialog,
    );
  }
}
