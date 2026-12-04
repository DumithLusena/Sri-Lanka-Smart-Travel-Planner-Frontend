import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/uuid.dart';
import '../../core/utils/validators.dart';
import '../../data/models/expense.dart';
import '../../data/models/trip.dart';

Future<Expense?> showExpenseForm(BuildContext context,
    {required Trip trip, Expense? initial}) {
  return showModalBottomSheet<Expense>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ExpenseForm(trip: trip, initial: initial),
  );
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({required this.trip, this.initial});

  final Trip trip;
  final Expense? initial;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _amount = TextEditingController(
      text: widget.initial == null
          ? ''
          : widget.initial!.amount.toStringAsFixed(2));
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late ExpenseCategory _category =
      widget.initial?.category ?? ExpenseCategory.food;
  late DateTime _date = widget.initial?.expenseDate ?? _defaultDate();

  DateTime _defaultDate() {
    final today = Formatters.dateOnly(DateTime.now());
    if (today.isBefore(widget.trip.startDate)) return widget.trip.startDate;
    if (today.isAfter(widget.trip.endDate)) return widget.trip.endDate;
    return today;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: widget.trip.startDate.subtract(const Duration(days: 90)),
      lastDate: widget.trip.endDate.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      Expense(
        id: widget.initial?.id ?? Uuid.v4(),
        tripId: widget.trip.id,
        category: _category,
        title: _title.text.trim(),
        amount: Validators.parseAmount(_amount.text),
        expenseDate: _date,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        version: widget.initial?.version ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
                Spacing.screen, 0, Spacing.screen, Spacing.xl),
            children: [
              Text(widget.initial == null ? 'Add expense' : 'Edit expense',
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: Spacing.lg),
              TextFormField(
                controller: _amount,
                autofocus: widget.initial == null,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: theme.textTheme.headlineSmall,
                validator: (v) => Validators.amount(v),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  prefixText: '${widget.trip.currency} ',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              Text('Category', style: theme.textTheme.labelLarge),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.xs,
                children: [
                  for (final c in ExpenseCategory.values)
                    ChoiceChip(
                      avatar: Icon(AppIcons.expense(c),
                          size: 16,
                          color: _category == c
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.primary),
                      label: Text(c.label),
                      labelStyle: TextStyle(
                          color: _category == c
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.lg),
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => Validators.length(v, 1, 120, 'Description'),
                decoration: const InputDecoration(
                    labelText: 'What was it for?',
                    hintText: 'e.g. Train to Ella',
                    prefixIcon: Icon(Icons.edit_outlined)),
              ),
              const SizedBox(height: Spacing.lg),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(Radii.sm + 4),
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: 'Date',
                      prefixIcon: Icon(Icons.event_outlined)),
                  child: Text(Formatters.date(_date)),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              TextFormField(
                controller: _notes,
                maxLength: 500,
                decoration:
                    const InputDecoration(labelText: 'Notes (optional)'),
              ),
              const SizedBox(height: Spacing.sm),
              FilledButton(
                  onPressed: _submit,
                  child: Text(
                      widget.initial == null ? 'Add expense' : 'Save changes')),
            ],
          ),
        ),
      ),
    );
  }
}
