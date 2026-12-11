import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/itinerary.dart';
import '../../data/models/trip.dart';
import '../../data/repositories/trip_repository.dart';
import '../../providers/ai_planner_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/itinerary_timeline.dart';
import '../../widgets/section_header.dart';
import '../trip/trip_details_screen.dart';

class AiPlanResultScreen extends StatefulWidget {
  const AiPlanResultScreen({super.key, this.targetTrip});

  final Trip? targetTrip;

  @override
  State<AiPlanResultScreen> createState() => _AiPlanResultScreenState();
}

class _AiPlanResultScreenState extends State<AiPlanResultScreen> {
  bool _saving = false;

  Future<void> _save() async {
    final planner = context.read<AiPlannerProvider>();
    final tripProvider = context.read<TripProvider>();
    final repo = context.read<TripRepository>();
    final candidates = tripProvider.trips
        .where((t) => t.status != TripStatus.completed)
        .toList();

    final choice = await showModalBottomSheet<_SaveChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SaveSheet(
        defaultTitle: planner.result!.plan.title,
        trips: candidates,
        preselected: widget.targetTrip,
      ),
    );
    if (choice == null || !mounted) return;

    if (choice.trip != null &&
        await repo.itineraryForTrip(choice.trip!.id) != null) {
      if (!mounted) return;
      final ok = await confirmDialog(
        context,
        title: 'Replace itinerary?',
        message:
            '"${choice.trip!.title}" already has an itinerary. Saving will replace it with this plan.',
        confirmLabel: 'Replace',
      );
      if (!ok) return;
    }

    setState(() => _saving = true);
    try {
      final tripId = await planner.saveToTrip(
          existing: choice.trip, newTripTitle: choice.newTitle);
      await tripProvider.load();
      if (!mounted) return;
      showAppSnack(context, 'Itinerary saved to your trip');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => TripDetailsScreen(tripId: tripId)),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not save: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planner = context.watch<AiPlannerProvider>();
    final result = planner.result;
    final theme = Theme.of(context);
    if (result == null)
      return const Scaffold(body: Center(child: Text('No plan generated.')));
    final plan = result.plan;
    final request = planner.request;
    final budget = request?.budget ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Your itinerary')),
      body: ListView(
        padding:
            const EdgeInsets.fromLTRB(Spacing.screen, 0, Spacing.screen, 140),
        children: [
          Row(
            children: [
              _Badge(isAi: result.isAi, model: result.model),
              const Spacer(),
              Text(
                  '${plan.days.length} days · ${plan.activityCount} activities',
                  style: theme.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: Spacing.md),
          Text(plan.title, style: theme.textTheme.headlineSmall),
          if (plan.summary != null) ...[
            const SizedBox(height: Spacing.sm),
            Text(plan.summary!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: Spacing.lg),
          _Notice(
            icon: Icons.verified_outlined,
            color: AppColors.warmAmber,
            text: plan.disclaimer,
          ),
          for (final w in plan.warnings) ...[
            const SizedBox(height: Spacing.sm),
            _Notice(
                icon: Icons.warning_amber_rounded,
                color: AppColors.amberDark,
                text: w),
          ],
          const SizedBox(height: Spacing.lg),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Estimated cost',
                            style: theme.textTheme.labelSmall),
                        Text(
                            Formatters.money(plan.estimatedTotalCost,
                                currency: plan.currency),
                            style: theme.textTheme.titleLarge),
                      ],
                    ),
                  ),
                  if (budget > 0)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Your budget', style: theme.textTheme.labelSmall),
                        Text(Formatters.money(budget),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: plan.estimatedTotalCost > budget
                                  ? AppColors.danger
                                  : theme.colorScheme.primary,
                            )),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (plan.budgetNotes != null) ...[
            const SizedBox(height: Spacing.sm),
            Text(plan.budgetNotes!, style: theme.textTheme.bodySmall),
          ],
          for (final day in plan.days) ...[
            const SizedBox(height: Spacing.xl),
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text('${day.dayNumber}',
                      style: TextStyle(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(day.theme, style: theme.textTheme.titleMedium),
                      Text(
                        [
                          if (day.date != null) Formatters.shortDate(day.date!),
                          if (day.baseLocation != null) day.baseLocation!
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            ItineraryTimeline(
              currency: plan.currency,
              activities: [
                for (final a in day.activities)
                  ItineraryActivity(
                    id: 'preview-${day.dayNumber}-${a.position}',
                    itineraryId: 'preview',
                    dayNumber: day.dayNumber,
                    position: a.position,
                    title: a.title,
                    description: a.description,
                    startTime: a.startTime,
                    endTime: a.endTime,
                    locationName: a.locationName,
                    destinationId: a.destinationId,
                    estimatedCost: a.estimatedCost,
                    activityType: a.activityType,
                  ),
              ],
            ),
          ],
          if (plan.travelTips.isNotEmpty) ...[
            const SizedBox(height: Spacing.xl),
            Text('Travel tips', style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.sm),
            for (final t in plan.travelTips)
              _Bullet(icon: Icons.lightbulb_outline, text: t),
          ],
          if (plan.uncertainNotes.isNotEmpty) ...[
            const SizedBox(height: Spacing.xl),
            Text('Please double-check', style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.sm),
            for (final t in plan.uncertainNotes)
              _Bullet(icon: Icons.help_outline, text: t),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, Spacing.sm, Spacing.screen, Spacing.md),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.tune),
                  label: const Text(
                    'Adjust',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.bookmark_add_outlined),
                  label: const Text(
                    'Save to trip',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveChoice {
  const _SaveChoice.newTrip(this.newTitle) : trip = null;

  const _SaveChoice.existing(Trip this.trip) : newTitle = null;
  final Trip? trip;
  final String? newTitle;
}

class _SaveSheet extends StatefulWidget {
  const _SaveSheet(
      {required this.defaultTitle, required this.trips, this.preselected});

  final String defaultTitle;
  final List<Trip> trips;
  final Trip? preselected;

  @override
  State<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<_SaveSheet> {
  late final _title = TextEditingController(text: widget.defaultTitle);
  late String? _selectedId = widget.preselected?.id;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, 0, Spacing.screen, Spacing.xl),
          children: [
            Text('Save itinerary', style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.md),
            RadioMenuTileFallback(
              selected: _selectedId == null,
              title: 'Create a new trip',
              onTap: () => setState(() => _selectedId = null),
            ),
            if (_selectedId == null)
              Padding(
                padding:
                    const EdgeInsets.only(left: Spacing.xl, bottom: Spacing.md),
                child: TextField(
                    controller: _title,
                    decoration: const InputDecoration(labelText: 'Trip name')),
              ),
            for (final t in widget.trips)
              RadioMenuTileFallback(
                selected: _selectedId == t.id,
                title: t.title,
                subtitle: Formatters.dateRange(t.startDate, t.endDate),
                onTap: () => setState(() => _selectedId = t.id),
              ),
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: () {
                if (_selectedId == null) {
                  Navigator.pop(context, _SaveChoice.newTrip(_title.text));
                } else {
                  Navigator.pop(
                      context,
                      _SaveChoice.existing(
                          widget.trips.firstWhere((t) => t.id == _selectedId)));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class RadioMenuTileFallback extends StatelessWidget {
  const RadioMenuTileFallback(
      {super.key,
      required this.selected,
      required this.title,
      required this.onTap,
      this.subtitle});

  final bool selected;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? scheme.primary : scheme.onSurfaceVariant),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.isAi, this.model});

  final bool isAi;
  final String? model;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isAi ? AppColors.deepTeal : AppColors.inkMuted,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isAi ? Icons.auto_awesome : Icons.map_outlined,
              size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(isAi ? 'AI generated' : 'Basic plan (no AI)',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: Spacing.sm),
            Expanded(
                child: Text(text,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface))),
          ],
        ),
      );
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: Spacing.sm),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
