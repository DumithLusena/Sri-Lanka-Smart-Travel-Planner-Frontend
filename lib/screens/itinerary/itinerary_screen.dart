import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/itinerary.dart';
import '../../data/models/trip.dart';
import '../../data/repositories/offline_first.dart';
import '../../providers/trip_workspace.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/itinerary_timeline.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/section_header.dart';
import '../ai/ai_planner_screen.dart';
import 'activity_form_sheet.dart';

class ItineraryScreen extends StatefulWidget {
  const ItineraryScreen({super.key});

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  int? _selectedDay;
  bool _reorderMode = false;

  int _defaultDay(Trip trip, int dayCount) {
    if (trip.status == TripStatus.ongoing) {
      final d = Formatters.daysInclusive(trip.startDate, DateTime.now());
      return d.clamp(1, dayCount).toInt();
    }
    return 1;
  }

  Future<void> _guard(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      if (success != null && mounted) showAppSnack(context, success);
    } on ConflictException catch (e) {
      if (mounted) showAppSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showAppSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _openForm(TripWorkspace ws, int day,
      {ItineraryActivity? initial}) async {
    final it = ws.itinerary ?? await ws.ensureItinerary();
    if (!mounted) return;
    final result = await showActivityForm(
      context,
      itineraryId: it.id,
      dayCount: ws.days.length,
      defaultDay: day,
      initial: initial,
      tripDestinationIds: ws.trip!.destinationIds,
    );
    if (result == null || !mounted) return;
    if (result.delete) {
      await _guard(() => ws.deleteActivity(result.activity),
          success: 'Activity deleted');
      return;
    }
    var activity = result.activity;
    final isNew = initial == null;
    if (initial == null || initial.dayNumber != activity.dayNumber) {
      final pos = await ws.repository.nextPosition(it.id, activity.dayNumber);
      activity = activity.copyWith(position: pos);
    }
    await _guard(() => ws.saveActivity(activity, isNew: isNew),
        success: isNew ? 'Activity added' : 'Activity updated');
    if (mounted) setState(() => _selectedDay = activity.dayNumber);
  }

  Future<void> _rename(TripWorkspace ws) async {
    final controller = TextEditingController(text: ws.itinerary!.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename itinerary'),
        content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Title')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.length < 2) return;
    await _guard(() => ws.renameItinerary(title, ws.itinerary!.summary),
        success: 'Itinerary renamed');
  }

  Future<void> _delete(TripWorkspace ws) async {
    final ok = await confirmDialog(context,
        title: 'Delete itinerary?',
        message: 'All activities in this itinerary will be removed.');
    if (!ok) return;
    await _guard(ws.deleteItinerary, success: 'Itinerary deleted');
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<TripWorkspace>();
    if (ws.loading) return const Scaffold(body: LoadingState());
    final trip = ws.trip;
    if (trip == null)
      return const Scaffold(body: Center(child: Text('Trip not found')));
    final it = ws.itinerary;
    final days = ws.days;
    final day = (_selectedDay ?? _defaultDay(trip, days.length))
        .clamp(1, days.isEmpty ? 1 : days.length)
        .toInt();
    final current = days.isEmpty ? null : days[day - 1];
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(it?.title ?? 'Itinerary',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (it != null)
            IconButton(
              tooltip: _reorderMode ? 'Done reordering' : 'Reorder activities',
              icon: Icon(_reorderMode ? Icons.check : Icons.swap_vert),
              onPressed: () => setState(() => _reorderMode = !_reorderMode),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'rename':
                  _rename(ws);
                case 'ai':
                  Navigator.of(context)
                      .push(MaterialPageRoute(
                          builder: (_) => AiPlannerScreen(
                              prefill: PlannerPrefill(trip: trip))))
                      .then((_) => ws.load());
                case 'delete':
                  _delete(ws);
              }
            },
            itemBuilder: (_) => [
              if (it != null)
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
              const PopupMenuItem(
                  value: 'ai', child: Text('Regenerate with AI')),
              if (it != null)
                const PopupMenuItem(
                    value: 'delete', child: Text('Delete itinerary')),
            ],
          ),
        ],
      ),
      floatingActionButton: _reorderMode
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add-activity-fab',
              onPressed: () => _openForm(ws, day),
              icon: const Icon(Icons.add),
              label: Text('Add to day $day'),
            ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          if (it != null && it.source != ItinerarySource.manual)
            _Disclaimer(itinerary: it),
          if (it?.summary != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, Spacing.md, Spacing.screen, 0),
              child: Text(it!.summary!, style: theme.textTheme.bodyMedium),
            ),
          const SizedBox(height: Spacing.md),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(width: Spacing.sm),
              itemBuilder: (context, i) {
                final d = days[i];
                final selected = d.dayNumber == day;
                return Semantics(
                  selected: selected,
                  button: true,
                  label:
                      'Day ${d.dayNumber}, ${d.activities.length} activities',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.md),
                    onTap: () => setState(() => _selectedDay = d.dayNumber),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 74,
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(
                            color: selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Day ${d.dayNumber}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                  color: selected
                                      ? theme.colorScheme.onPrimary
                                      : theme.colorScheme.onSurface)),
                          if (d.date != null)
                            Text('${d.date!.day}/${d.date!.month}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: selected
                                        ? theme.colorScheme.onPrimary
                                            .withValues(alpha: 0.85)
                                        : null)),
                          if (d.activities.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 3),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.warmAmber
                                    : theme.colorScheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (current != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, Spacing.lg, Spacing.screen, Spacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Day ${current.dayNumber}',
                            style: theme.textTheme.titleLarge),
                        if (current.date != null)
                          Text(Formatters.shortDate(current.date!),
                              style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  if (current.estimatedCost > 0)
                    Text(
                        '~${Formatters.money(current.estimatedCost, currency: trip.currency)}',
                        style: theme.textTheme.labelLarge),
                ],
              ),
            ),
            if (_reorderMode && current.activities.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Spacing.screen, 0, Spacing.screen, Spacing.sm),
                child: Text('Drag the handles to reorder. Tap ✓ when done.',
                    style: theme.textTheme.bodySmall),
              ),
            if (current.activities.isEmpty)
              EmptyState(
                icon: Icons.event_note_outlined,
                title: 'Nothing planned for day ${current.dayNumber}',
                message: 'Add sights, meals and travel legs to build your day.',
                actionLabel: 'Add activity',
                onAction: () => _openForm(ws, current.dayNumber),
              )
            else
              Padding(
                padding: const EdgeInsets.only(
                    left: Spacing.md, right: Spacing.screen),
                child: ItineraryTimeline(
                  activities: current.activities,
                  currency: trip.currency,
                  reorderable: _reorderMode,
                  onReorder: (oldIndex, newIndex) => _guard(() => ws
                      .reorderWithinDay(current.dayNumber, oldIndex, newIndex)),
                  onTap: _reorderMode
                      ? null
                      : (a) => _openForm(ws, a.dayNumber, initial: a),
                  onToggleCompleted: _reorderMode
                      ? null
                      : (a) => _guard(() => ws.toggleCompleted(a)),
                  trailingBuilder: (a) => PopupMenuButton<int>(
                    tooltip: 'Move to another day',
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (target) => _guard(
                        () => ws.moveToDay(a, target),
                        success: 'Moved to day $target'),
                    itemBuilder: (_) => [
                      for (final d in days)
                        if (d.dayNumber != a.dayNumber)
                          PopupMenuItem(
                              value: d.dayNumber,
                              child: Text('Move to day ${d.dayNumber}')),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.itinerary});

  final Itinerary itinerary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(
          Spacing.screen, Spacing.sm, Spacing.screen, 0),
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: AppColors.warmAmber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(color: AppColors.warmAmber.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.amberDark),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              itinerary.disclaimer ??
                  'This plan contains estimates that have not been verified. Check details with official sources.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
