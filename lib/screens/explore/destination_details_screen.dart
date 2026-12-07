import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/destination.dart';
import '../../data/models/trip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/destination_card.dart';
import '../../widgets/destination_image.dart';
import '../../widgets/login_required_view.dart';
import '../../widgets/section_header.dart';
import '../ai/ai_planner_screen.dart';
import '../trip/trip_details_screen.dart';
import '../trip/trip_form_screen.dart';

void openDestination(BuildContext context, Destination d, {String? heroTag}) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) =>
        DestinationDetailsScreen(destinationId: d.id, heroTag: heroTag),
  ));
}

class DestinationDetailsScreen extends StatelessWidget {
  const DestinationDetailsScreen(
      {super.key, required this.destinationId, this.heroTag});

  final int destinationId;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DestinationProvider>();
    final d = provider.byId(destinationId);
    if (d == null) {
      return Scaffold(
          appBar: AppBar(),
          body:
              const Center(child: Text('Destination not available offline.')));
    }
    final theme = Theme.of(context);
    final saved = provider.isSaved(d.id);
    final image = DestinationImage(destination: d, showFallbackLabel: true);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            stretch: true,
            backgroundColor: theme.colorScheme.surface,
            foregroundColor: Colors.white,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.35),
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: Spacing.md),
                child: SaveButton(
                  isSaved: saved,
                  onPressed: () async {
                    if (context.read<AuthProvider>().isGuest) {
                      await showGuestLoginPrompt(context);
                      return;
                    }
                    await provider.toggleSaved(d.id);
                    if (context.mounted)
                      showAppSnack(context,
                          saved ? 'Removed from saved' : 'Saved to your list');
                  },
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  heroTag == null ? image : Hero(tag: heroTag!, child: image),
                  const DecoratedBox(
                      decoration:
                          BoxDecoration(gradient: AppColors.heroOverlay)),
                  Positioned(
                    left: Spacing.screen,
                    right: Spacing.screen,
                    bottom: Spacing.lg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.name,
                            style: theme.textTheme.headlineMedium
                                ?.copyWith(color: Colors.white)),
                        Row(
                          children: [
                            const Icon(Icons.place,
                                size: 16, color: Colors.white70),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text('${d.locationLabel} Province',
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(color: Colors.white70)),
                            ),
                            RatingPill(rating: d.rating),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, Spacing.lg, Spacing.screen, 0),
              child: Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  _InfoChip(
                      icon: AppIcons.category(d.category.icon),
                      label: d.category.name),
                  _InfoChip(
                      icon: Icons.schedule,
                      label:
                          '${d.recommendedDurationDays} day${d.recommendedDurationDays > 1 ? 's' : ''} suggested'),
                  _InfoChip(
                      icon: Icons.payments_outlined,
                      label:
                          '~${Formatters.money(d.avgDailyCostLkr)} / person / day'),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, Spacing.xl, Spacing.screen, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('About', style: theme.textTheme.titleLarge),
                  const SizedBox(height: Spacing.sm),
                  Text(d.description, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: Spacing.xl),
                  _Panel(
                    icon: Icons.wb_sunny_outlined,
                    title: 'Best time to visit',
                    body: d.bestTimeToVisit,
                  ),
                  if (d.highlights.isNotEmpty) ...[
                    const SizedBox(height: Spacing.xl),
                    Text('Highlights', style: theme.textTheme.titleLarge),
                    const SizedBox(height: Spacing.sm),
                    for (final h in d.highlights)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle,
                                size: 20, color: theme.colorScheme.primary),
                            const SizedBox(width: Spacing.md),
                            Expanded(
                                child:
                                    Text(h, style: theme.textTheme.bodyLarge)),
                          ],
                        ),
                      ),
                  ],
                  if (d.travelTips != null) ...[
                    const SizedBox(height: Spacing.xl),
                    _Panel(
                        icon: Icons.lightbulb_outline,
                        title: 'Travel tip',
                        body: d.travelTips!,
                        accent: true),
                  ],
                  const SizedBox(height: Spacing.xl),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.map_outlined),
                    title: const Text('Open in map'),
                    subtitle: Text(
                        '${d.latitude.toStringAsFixed(4)}, ${d.longitude.toStringAsFixed(4)}'),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () => _openMap(context, d),
                  ),
                  Text(
                    'Costs are indicative estimates for planning. Check opening times, entry fees and seasonal closures with official sources.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (d.imageAttribution != null) ...[
                    const SizedBox(height: Spacing.sm),
                    Text(d.imageAttribution!,
                        style: theme.textTheme.labelSmall),
                  ],
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, Spacing.sm, Spacing.screen, Spacing.md),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addToTrip(context, d),
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Add to trip'),
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    if (context.read<AuthProvider>().isGuest) {
                      await showGuestLoginPrompt(context);
                    } else {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => AiPlannerScreen(
                            prefill: PlannerPrefill(destination: d)),
                      ));
                    }
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Plan with AI'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openMap(BuildContext context, Destination destination) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${destination.name}, ${destination.locationLabel}, Sri Lanka',
      'center': '${destination.latitude},${destination.longitude}',
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        showAppSnack(context, 'Could not open the map', error: true);
      }
    } on PlatformException {
      if (context.mounted) {
        showAppSnack(context, 'Could not open the map', error: true);
      }
    }
  }

  Future<void> _addToTrip(BuildContext context, Destination d) async {
    if (context.read<AuthProvider>().isGuest) {
      await showGuestLoginPrompt(context);
      return;
    }
    final tripProvider = context.read<TripProvider>();
    final trips = [
      ...tripProvider.byStatus(TripStatus.ongoing),
      ...tripProvider.byStatus(TripStatus.upcoming),
    ];
    final choice = await showModalBottomSheet<Object>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.screen, 0, Spacing.screen, Spacing.sm),
              child: Text('Add ${d.name} to…',
                  style: Theme.of(ctx).textTheme.titleLarge),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: const Text('A new trip'),
              onTap: () => Navigator.pop(ctx, 'new'),
            ),
            for (final t in trips)
              ListTile(
                leading: const Icon(Icons.luggage_outlined),
                title: Text(t.title),
                subtitle: Text(Formatters.dateRange(t.startDate, t.endDate)),
                trailing: t.destinationIds.contains(d.id)
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'new') {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => TripFormScreen(initialDestinationIds: [d.id])));
      return;
    }
    final trip = choice as Trip;
    if (trip.destinationIds.contains(d.id)) {
      showAppSnack(context, '${d.name} is already in ${trip.title}');
      return;
    }
    try {
      await tripProvider.update(
          trip.copyWith(destinationIds: [...trip.destinationIds, d.id]));
      if (!context.mounted) return;
      showAppSnack(
        context,
        'Added to ${trip.title}',
        action: SnackBarAction(
            label: 'View', onPressed: () => openTrip(context, trip.id)),
      );
    } catch (e) {
      if (context.mounted) showAppSnack(context, e.toString(), error: true);
    }
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(
      {required this.icon,
      required this.title,
      required this.body,
      this.accent = false});

  final IconData icon;
  final String title;
  final String body;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent ? AppColors.warmAmber : theme.colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent ? AppColors.amberDark : color),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
