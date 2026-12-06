import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/destination.dart';
import '../../data/models/itinerary.dart';
import '../../data/repositories/offline_first.dart';
import '../../data/repositories/trip_repository.dart';
import '../../data/sync/sync_service.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../providers/trip_workspace.dart';
import '../../widgets/budget_summary_card.dart';
import '../../widgets/destination_image.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/trip_card.dart';
import '../ai/ai_planner_screen.dart';
import '../budget/budget_screen.dart';
import '../explore/destination_details_screen.dart';
import '../itinerary/itinerary_screen.dart';
import 'destination_picker_sheet.dart';
import 'trip_form_screen.dart';

void openTrip(BuildContext context, String tripId) {
  Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TripDetailsScreen(tripId: tripId)));
}

class TripDetailsScreen extends StatelessWidget {
  const TripDetailsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TripWorkspace>(
      create: (ctx) => TripWorkspace(
        tripId: tripId,
        repository: ctx.read<TripRepository>(),
        sync: ctx.read<SyncService>(),
      )..load(),
      child: const _TripDetailsView(),
    );
  }
}

void pushWithWorkspace(BuildContext context, Widget screen) {
  final ws = context.read<TripWorkspace>();
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) =>
        ChangeNotifierProvider<TripWorkspace>.value(value: ws, child: screen),
  ));
}

class _TripDetailsView extends StatelessWidget {
  const _TripDetailsView();

  Future<void> _delete(BuildContext context, TripWorkspace ws) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete trip?',
      message:
          'This removes "${ws.trip!.title}", its itinerary and all expenses on every device.',
    );
    if (!ok || !context.mounted) return;
    await ws.deleteTrip();
    if (!context.mounted) return;
    await context.read<TripProvider>().load();
    if (context.mounted) {
      Navigator.of(context).pop();
      showAppSnack(context, 'Trip deleted');
    }
  }

  Future<void> _edit(BuildContext context, TripWorkspace ws) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TripFormScreen(trip: ws.trip)));
    await ws.load();
  }

  Future<void> _manageDestinations(
      BuildContext context, TripWorkspace ws) async {
    final result =
        await showDestinationPicker(context, selected: ws.trip!.destinationIds);
    if (result == null) return;
    try {
      await ws.updateTrip(ws.trip!.copyWith(destinationIds: result));
      if (context.mounted) await context.read<TripProvider>().load();
    } on ConflictException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<TripWorkspace>();
    if (ws.loading) return const Scaffold(body: LoadingState());
    if (ws.missing || ws.trip == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.delete_outline,
          title: 'Trip not found',
          message: 'This trip was deleted, possibly on another device.',
        ),
      );
    }
    final trip = ws.trip!;
    final theme = Theme.of(context);
    final destinations =
        context.watch<DestinationProvider>().byIds(trip.destinationIds);
    final budget = ws.budget!;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 230,
            foregroundColor: Colors.white,
            backgroundColor: AppColors.deepTeal,
            actions: [
              IconButton(
                  tooltip: 'Edit trip',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, ws)),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (v) {
                  if (v == 'delete') _delete(context, ws);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                          leading: Icon(Icons.delete_outline),
                          title: Text('Delete trip'))),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(
                  start: 56, bottom: 14, end: 96),
              title: Text(trip.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white)),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (destinations.isNotEmpty)
                    DestinationImage(destination: destinations.first)
                  else
                    const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                      AppColors.tealDark,
                      AppColors.deepTeal
                    ]))),
                  const DecoratedBox(
                      decoration:
                          BoxDecoration(gradient: AppColors.heroOverlay)),
                  Positioned(
                      left: Spacing.screen,
                      top: 96,
                      child: StatusChip(status: trip.status)),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, Spacing.lg, Spacing.screen, 0),
              child: Wrap(
                spacing: Spacing.lg,
                runSpacing: Spacing.sm,
                children: [
                  _Fact(
                      icon: Icons.date_range_outlined,
                      text: Formatters.dateRange(trip.startDate, trip.endDate)),
                  _Fact(
                      icon: Icons.timelapse, text: '${trip.durationDays} days'),
                  _Fact(
                      icon: Icons.group_outlined,
                      text:
                          '${trip.travellers} traveller${trip.travellers == 1 ? '' : 's'}'),
                  if (trip.startLocation != null)
                    _Fact(
                        icon: Icons.flight_land_outlined,
                        text: 'From ${trip.startLocation}'),
                  if (!trip.isSynced)
                    const _Fact(
                        icon: Icons.cloud_upload_outlined,
                        text: 'Not synced yet'),
                ],
              ),
            ),
          ),
          if (trip.description != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    Spacing.screen, Spacing.md, Spacing.screen, 0),
                child:
                    Text(trip.description!, style: theme.textTheme.bodyMedium),
              ),
            ),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Destinations',
              actionLabel: destinations.isEmpty ? 'Add' : 'Manage',
              onAction: () => _manageDestinations(context, ws),
            ),
          ),
          SliverToBoxAdapter(
            child: destinations.isEmpty
                ? Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: Spacing.screen),
                    child: Text(
                        'No destinations yet. Add places you plan to visit.',
                        style: theme.textTheme.bodySmall),
                  )
                : SizedBox(
                    height: 112,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.screen),
                      scrollDirection: Axis.horizontal,
                      itemCount: destinations.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: Spacing.md),
                      itemBuilder: (context, i) => _DestinationThumb(
                          destination: destinations[i], index: i + 1),
                    ),
                  ),
          ),
          SliverToBoxAdapter(
            child: SectionHeader(
                title: 'Budget',
                actionLabel: 'Expenses',
                onAction: () =>
                    pushWithWorkspace(context, const BudgetScreen())),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
              child: GestureDetector(
                onTap: () => pushWithWorkspace(context, const BudgetScreen()),
                child: BudgetSummaryCard(summary: budget, compact: true),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Itinerary',
              actionLabel: ws.itinerary == null ? null : 'Open',
              onAction: ws.itinerary == null
                  ? null
                  : () => pushWithWorkspace(context, const ItineraryScreen()),
            ),
          ),
          SliverToBoxAdapter(child: _ItineraryPreview(ws: ws)),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: theme.colorScheme.primary),
        const SizedBox(width: 5),
        Text(text, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _DestinationThumb extends StatelessWidget {
  const _DestinationThumb({required this.destination, required this.index});

  final Destination destination;
  final int index;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: () => openDestination(context, destination),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DestinationImage(
                destination: destination,
                borderRadius: BorderRadius.circular(Radii.md)),
            DecoratedBox(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.md),
                  gradient: AppColors.heroOverlay),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 8,
              child: Text('$index. ${destination.name}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItineraryPreview extends StatelessWidget {
  const _ItineraryPreview({required this.ws});

  final TripWorkspace ws;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final it = ws.itinerary;
    if (it == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No itinerary yet', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Generate a day-by-day plan with AI or build your own.',
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: Spacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(
                              builder: (_) => AiPlannerScreen(
                                  prefill: PlannerPrefill(trip: ws.trip)),
                            ))
                            .then((_) => ws.load()),
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: const Text('Use AI'),
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ws.ensureItinerary();
                          if (context.mounted)
                            pushWithWorkspace(context, const ItineraryScreen());
                        },
                        icon:
                            const Icon(Icons.edit_calendar_outlined, size: 18),
                        label: const Text('Build'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final days = ws.days;
    final firstDayWithItems =
        days.where((d) => d.activities.isNotEmpty).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.md),
          onTap: () => pushWithWorkspace(context, const ItineraryScreen()),
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child:
                            Text(it.title, style: theme.textTheme.titleMedium)),
                    _SourceBadge(source: it.source),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                    '${ws.activities.length} activities across ${days.length} days',
                    style: theme.textTheme.bodySmall),
                if (firstDayWithItems.isNotEmpty) ...[
                  const SizedBox(height: Spacing.md),
                  for (final a in firstDayWithItems.first.activities.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(AppIcons.activity(a.activityType),
                              size: 18, color: theme.colorScheme.primary),
                          const SizedBox(width: Spacing.sm),
                          SizedBox(
                            width: 64,
                            child: Text(Formatters.time12h(a.startTime),
                                style: theme.textTheme.labelSmall),
                          ),
                          Expanded(
                              child: Text(a.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: Spacing.md),
                Row(
                  children: [
                    Text('Open itinerary',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: theme.colorScheme.primary)),
                    Icon(Icons.chevron_right, color: theme.colorScheme.primary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final ItinerarySource source;

  @override
  Widget build(BuildContext context) {
    final isAi = source == ItinerarySource.ai;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (isAi ? AppColors.warmAmber : AppColors.deepTeal)
            .withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isAi ? Icons.auto_awesome : Icons.edit_note, size: 13),
          const SizedBox(width: 3),
          Text(source.label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class ItinerarySourceBadge extends StatelessWidget {
  const ItinerarySourceBadge({super.key, required this.source});

  final ItinerarySource source;

  @override
  Widget build(BuildContext context) => _SourceBadge(source: source);
}
