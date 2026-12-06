import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/uuid.dart';
import '../../core/utils/validators.dart';
import '../../data/models/trip.dart';
import '../../data/repositories/offline_first.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/section_header.dart';
import 'destination_picker_sheet.dart';
import 'trip_details_screen.dart';

class TripFormScreen extends StatefulWidget {
  const TripFormScreen(
      {super.key, this.trip, this.initialDestinationIds = const []});

  final Trip? trip;
  final List<int> initialDestinationIds;

  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title =
      TextEditingController(text: widget.trip?.title ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.trip?.description ?? '');
  late final TextEditingController _startLocation =
      TextEditingController(text: widget.trip?.startLocation ?? 'Colombo');
  late final TextEditingController _budget = TextEditingController(
    text: widget.trip == null || widget.trip!.budget == 0
        ? ''
        : widget.trip!.budget.toStringAsFixed(0),
  );
  late int _travellers = widget.trip?.travellers ?? 2;
  late DateTime? _start = widget.trip?.startDate;
  late DateTime? _end = widget.trip?.endDate;
  late List<int> _destinationIds = [
    ...(widget.trip?.destinationIds ?? widget.initialDestinationIds)
  ];
  String? _dateError;
  bool _saving = false;

  bool get _isEdit => widget.trip != null;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _startLocation.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
      initialDateRange: _start != null && _end != null
          ? DateTimeRange(start: _start!, end: _end!)
          : null,
      helpText: 'Select trip dates',
    );
    if (range != null) {
      setState(() {
        _start = range.start;
        _end = range.end;
        _dateError = Validators.dateRange(_start, _end);
      });
    }
  }

  Future<void> _pickDestinations() async {
    final result =
        await showDestinationPicker(context, selected: _destinationIds);
    if (result != null) setState(() => _destinationIds = result);
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _dateError = Validators.dateRange(_start, _end));
    if (!valid || _dateError != null) return;

    setState(() => _saving = true);
    final provider = context.read<TripProvider>();
    final budgetText = _budget.text.trim();
    final trip = Trip(
      id: widget.trip?.id ?? Uuid.v4(),
      title: _title.text.trim(),
      description:
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      startLocation: _startLocation.text.trim().isEmpty
          ? null
          : _startLocation.text.trim(),
      startDate: _start!,
      endDate: _end!,
      travellers: _travellers,
      budget: budgetText.isEmpty ? 0 : Validators.parseAmount(budgetText),
      currency: widget.trip?.currency ?? 'LKR',
      destinationIds: _destinationIds,
      version: widget.trip?.version ?? 0,
      createdAt: widget.trip?.createdAt,
    );
    try {
      if (_isEdit) {
        await provider.update(trip);
        if (mounted) Navigator.of(context).pop(true);
      } else {
        await provider.create(trip);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => TripDetailsScreen(tripId: trip.id)));
      }
      if (mounted)
        showAppSnack(context, _isEdit ? 'Trip updated' : 'Trip created');
    } on ConflictException catch (e) {
      if (mounted) {
        showAppSnack(context, e.message, error: true);
        Navigator.of(context).pop(false);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destinations =
        context.watch<DestinationProvider>().byIds(_destinationIds);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit trip' : 'New trip')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, Spacing.md, Spacing.screen, 120),
          children: [
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => Validators.length(v, 2, 120, 'Trip name'),
              decoration: const InputDecoration(
                  labelText: 'Trip name',
                  hintText: 'e.g. Hill country by train',
                  prefixIcon: Icon(Icons.edit_outlined)),
            ),
            const SizedBox(height: Spacing.lg),
            _DateField(
                start: _start, end: _end, error: _dateError, onTap: _pickDates),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _startLocation,
              validator: (v) =>
                  Validators.optionalMax(v, 120, 'Starting location'),
              decoration: const InputDecoration(
                  labelText: 'Starting from',
                  prefixIcon: Icon(Icons.flight_land_outlined)),
            ),
            const SizedBox(height: Spacing.lg),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _budget,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? null
                        : Validators.amount(v,
                            allowZero: true, label: 'Budget'),
                    decoration: const InputDecoration(
                        labelText: 'Budget (LKR)',
                        prefixIcon:
                            Icon(Icons.account_balance_wallet_outlined)),
                  ),
                ),
                const SizedBox(width: Spacing.md),
                TravellerStepper(
                  value: _travellers,
                  onChanged: (v) => setState(() => _travellers = v),
                ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            TextFormField(
              controller: _description,
              maxLines: 3,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Notes (optional)', alignLabelWithHint: true),
            ),
            const SizedBox(height: Spacing.md),
            Row(
              children: [
                Expanded(
                    child: Text('Destinations',
                        style: theme.textTheme.titleMedium)),
                TextButton.icon(
                    onPressed: _pickDestinations,
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('Choose')),
              ],
            ),
            if (destinations.isEmpty)
              Text('No destinations yet — you can add them later.',
                  style: theme.textTheme.bodySmall)
            else
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: true,
                onReorder: (oldIndex, newIndex) => setState(() {
                  if (newIndex > oldIndex) newIndex -= 1;
                  final id = _destinationIds.removeAt(oldIndex);
                  _destinationIds.insert(newIndex, id);
                }),
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    ListTile(
                      key: ValueKey(destinations[i].id),
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(destinations[i].name),
                      subtitle: Text(destinations[i].locationLabel),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(
                            () => _destinationIds.remove(destinations[i].id)),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, Spacing.sm, Spacing.screen, Spacing.md),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_isEdit ? 'Save changes' : 'Create trip'),
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField(
      {required this.start,
      required this.end,
      required this.error,
      required this.onTap});

  final DateTime? start;
  final DateTime? end;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final has = start != null && end != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm + 4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Dates',
          prefixIcon: const Icon(Icons.date_range_outlined),
          errorText: error,
          suffixIcon: const Icon(Icons.expand_more),
        ),
        isEmpty: !has,
        child: has
            ? Text(
                '${Formatters.dateRange(start!, end!)} · ${Formatters.daysInclusive(start!, end!)} days')
            : const SizedBox.shrink(),
      ),
    );
  }
}

class TravellerStepper extends StatelessWidget {
  const TravellerStepper(
      {super.key, required this.value, required this.onChanged, this.max = 50});

  final int value;
  final ValueChanged<int> onChanged;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 54,
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(Radii.sm + 4),
        color: theme.inputDecorationTheme.fillColor,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Fewer travellers',
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Semantics(
            label: '$value travellers',
            child: Row(
              children: [
                const Icon(Icons.group_outlined, size: 18),
                const SizedBox(width: 4),
                Text('$value', style: theme.textTheme.titleMedium),
              ],
            ),
          ),
          IconButton(
            tooltip: 'More travellers',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
