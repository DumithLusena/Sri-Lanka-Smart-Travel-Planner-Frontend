import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/uuid.dart';
import '../../core/utils/validators.dart';
import '../../data/models/destination.dart';
import '../../data/models/itinerary.dart';
import '../../providers/destination_provider.dart';

class ActivityFormResult {
  const ActivityFormResult.save(this.activity) : delete = false;

  const ActivityFormResult.delete(this.activity) : delete = true;
  final ItineraryActivity activity;
  final bool delete;
}

Future<ActivityFormResult?> showActivityForm(
  BuildContext context, {
  required String itineraryId,
  required int dayCount,
  required int defaultDay,
  required List<int> tripDestinationIds,
  ItineraryActivity? initial,
}) {
  return showModalBottomSheet<ActivityFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ActivityForm(
      itineraryId: itineraryId,
      dayCount: dayCount,
      defaultDay: defaultDay,
      initial: initial,
      tripDestinationIds: tripDestinationIds,
    ),
  );
}

class _ActivityForm extends StatefulWidget {
  const _ActivityForm({
    required this.itineraryId,
    required this.dayCount,
    required this.defaultDay,
    required this.tripDestinationIds,
    this.initial,
  });

  final String itineraryId;
  final int dayCount;
  final int defaultDay;
  final List<int> tripDestinationIds;
  final ItineraryActivity? initial;

  @override
  State<_ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends State<_ActivityForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _description =
      TextEditingController(text: widget.initial?.description ?? '');
  late final _location =
      TextEditingController(text: widget.initial?.locationName ?? '');
  late final _cost = TextEditingController(
    text: (widget.initial?.estimatedCost ?? 0) == 0
        ? ''
        : widget.initial!.estimatedCost.toStringAsFixed(0),
  );
  late ActivityType _type =
      widget.initial?.activityType ?? ActivityType.sightseeing;
  late int _day = widget.initial?.dayNumber ?? widget.defaultDay;
  late String? _start = widget.initial?.startTime;
  late String? _end = widget.initial?.endTime;
  late int? _destinationId = widget.initial?.destinationId;
  late bool _completed = widget.initial?.isCompleted ?? false;
  String? _timeError;

  bool get _isEdit => widget.initial != null;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final current = isStart ? _start : _end;
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    if (current != null) {
      final parts = current.split(':');
      initial =
          TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        _start = value;
      } else {
        _end = value;
      }
      _timeError = Validators.timeRange(_start, _end);
    });
  }

  void _submit() {
    setState(() => _timeError = Validators.timeRange(_start, _end));
    if (!_formKey.currentState!.validate() || _timeError != null) return;
    final base = widget.initial;
    final activity = ItineraryActivity(
      id: base?.id ?? Uuid.v4(),
      itineraryId: widget.itineraryId,
      dayNumber: _day,
      position: base?.position ?? 0,
      title: _title.text.trim(),
      description:
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      startTime: _start,
      endTime: _end,
      locationName:
          _location.text.trim().isEmpty ? null : _location.text.trim(),
      destinationId: _destinationId,
      estimatedCost:
          _cost.text.trim().isEmpty ? 0 : Validators.parseAmount(_cost.text),
      activityType: _type,
      isCompleted: _completed,
      version: base?.version ?? 0,
    );
    Navigator.pop(context, ActivityFormResult.save(activity));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destProvider = context.watch<DestinationProvider>();
    final linked = <Destination>[
      ...destProvider.byIds(widget.tripDestinationIds),
      if (_destinationId != null &&
          !widget.tripDestinationIds.contains(_destinationId))
        ...destProvider.byIds([_destinationId!]),
    ];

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
              Row(
                children: [
                  Expanded(
                      child: Text(_isEdit ? 'Edit activity' : 'Add activity',
                          style: theme.textTheme.titleLarge)),
                  if (_isEdit)
                    IconButton(
                      tooltip: 'Delete activity',
                      icon: Icon(Icons.delete_outline,
                          color: theme.colorScheme.error),
                      onPressed: () => Navigator.pop(
                          context, ActivityFormResult.delete(widget.initial!)),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _title,
                autofocus: !_isEdit,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => Validators.length(v, 1, 150, 'Title'),
                decoration: const InputDecoration(
                    labelText: 'What are you doing?',
                    prefixIcon: Icon(Icons.edit_outlined)),
              ),
              const SizedBox(height: Spacing.md),
              Text('Type', style: theme.textTheme.labelLarge),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.xs,
                children: [
                  for (final t in ActivityType.values)
                    ChoiceChip(
                      avatar: Icon(AppIcons.activity(t),
                          size: 16,
                          color: _type == t
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.primary),
                      label: Text(t.label),
                      selected: _type == t,
                      labelStyle: TextStyle(
                          color: _type == t
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface),
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              Row(
                children: [
                  Text('Day', style: theme.textTheme.labelLarge),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Previous day',
                    onPressed: _day > 1 ? () => setState(() => _day--) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Day $_day of ${widget.dayCount}',
                      style: theme.textTheme.titleSmall),
                  IconButton(
                    tooltip: 'Next day',
                    onPressed: _day < widget.dayCount
                        ? () => setState(() => _day++)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                      child: _TimeButton(
                          label: 'Start',
                          value: _start,
                          onTap: () => _pickTime(true),
                          onClear: () => setState(() => _start = null))),
                  const SizedBox(width: Spacing.md),
                  Expanded(
                      child: _TimeButton(
                          label: 'End',
                          value: _end,
                          onTap: () => _pickTime(false),
                          onClear: () => setState(() => _end = null))),
                ],
              ),
              if (_timeError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_timeError!,
                      style: TextStyle(
                          color: theme.colorScheme.error, fontSize: 12)),
                ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _location,
                validator: (v) => Validators.optionalMax(v, 150, 'Location'),
                decoration: const InputDecoration(
                    labelText: 'Location (optional)',
                    prefixIcon: Icon(Icons.place_outlined)),
              ),
              if (linked.isNotEmpty) ...[
                const SizedBox(height: Spacing.sm),
                Wrap(
                  spacing: Spacing.sm,
                  children: [
                    for (final d in linked)
                      FilterChip(
                        label: Text(d.name),
                        selected: _destinationId == d.id,
                        onSelected: (sel) => setState(() {
                          _destinationId = sel ? d.id : null;
                          if (sel && _location.text.trim().isEmpty)
                            _location.text = d.name;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _cost,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? null
                    : Validators.amount(v, allowZero: true, label: 'Cost'),
                decoration: const InputDecoration(
                    labelText: 'Estimated cost (LKR, optional)',
                    prefixIcon: Icon(Icons.payments_outlined)),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _description,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(
                    labelText: 'Notes (optional)', alignLabelWithHint: true),
              ),
              if (_isEdit)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Completed'),
                  value: _completed,
                  onChanged: (v) => setState(() => _completed = v),
                ),
              const SizedBox(height: Spacing.md),
              FilledButton(
                  onPressed: _submit,
                  child: Text(_isEdit ? 'Save activity' : 'Add activity')),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton(
      {required this.label,
      required this.value,
      required this.onTap,
      required this.onClear});

  final String label;
  final String? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm + 4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.schedule),
          suffixIcon: value == null
              ? null
              : IconButton(
                  tooltip: 'Clear $label time',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClear),
        ),
        isEmpty: value == null,
        child: value == null
            ? const SizedBox.shrink()
            : Text(Formatters.time12h(value)),
      ),
    );
  }
}
