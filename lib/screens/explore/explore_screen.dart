import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/destination.dart';
import '../../data/models/trip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/category_selector.dart';
import '../../widgets/destination_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/featured_destination_card.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/search_bar.dart';
import '../../widgets/section_header.dart';
import '../main_shell.dart';
import '../trip/trip_details_screen.dart';
import '../../widgets/login_required_view.dart';
import 'destination_details_screen.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DestinationProvider>();
    final online = context.watch<ConnectivityService>().isOnline;

    Future<void> toggle(Destination d) async {
      if (context.read<AuthProvider>().isGuest) {
        await showGuestLoginPrompt(context);
        return;
      }
      final wasSaved = provider.isSaved(d.id);
      try {
        await provider.toggleSaved(d.id);
        if (context.mounted)
          showAppSnack(
              context, wasSaved ? 'Removed from saved' : 'Saved ${d.name}');
      } catch (_) {
        if (context.mounted)
          showAppSnack(context, 'Could not update saved destinations',
              error: true);
      }
    }

    void open(Destination d, {String? heroTag}) =>
        openDestination(context, d, heroTag: heroTag);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => provider.load(),
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: _Header()),
              const SliverToBoxAdapter(child: _NextTripBanner()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Spacing.screen, Spacing.lg, Spacing.screen, Spacing.md),
                  child: AppSearchBar(
                      initialValue: provider.query,
                      onChanged: provider.setQuery),
                ),
              ),
              SliverToBoxAdapter(
                child: CategorySelector(
                  categories: provider.categories,
                  selectedSlug: provider.categorySlug,
                  onSelected: provider.setCategory,
                ),
              ),
              if (!online && provider.lastUpdated != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Spacing.screen, Spacing.md, Spacing.screen, 0),
                    child: Text(
                      'Offline · destinations saved ${Formatters.relative(provider.lastUpdated!)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              if (!provider.initialised && provider.all.isEmpty)
                const SliverFillRemaining(
                    hasScrollBody: false,
                    child: LoadingState(message: 'Loading destinations…'))
              else if (provider.all.isEmpty && provider.error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorState(
                    title: 'No destinations yet',
                    message: provider.error!,
                    onRetry: () => provider.load(),
                  ),
                )
              else if (provider.isFiltering)
                ..._results(context, provider, open, toggle)
              else
                ..._discover(context, provider, open, toggle),
              const SliverToBoxAdapter(child: SizedBox(height: Spacing.xxl)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _results(
    BuildContext context,
    DestinationProvider provider,
    void Function(Destination, {String? heroTag}) open,
    Future<void> Function(Destination) toggle,
  ) {
    final items = provider.filtered;
    return [
      SliverToBoxAdapter(
        child: SectionHeader(
          title: '${items.length} result${items.length == 1 ? '' : 's'}',
          actionLabel: 'Clear',
          onAction: provider.clearFilters,
        ),
      ),
      if (items.isEmpty)
        const SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.search_off,
            title: 'No matches',
            message:
                'Try another place, region or activity — for example "tea", "surf" or "Kandy".',
          ),
        )
      else
        _grid(items, provider, open, toggle),
    ];
  }

  List<Widget> _discover(
    BuildContext context,
    DestinationProvider provider,
    void Function(Destination, {String? heroTag}) open,
    Future<void> Function(Destination) toggle,
  ) {
    final featured = provider.featured;
    final popular = provider.popular;
    return [
      if (featured.isNotEmpty) ...[
        const SliverToBoxAdapter(
            child: SectionHeader(
                title: 'Featured', subtitle: 'Iconic places to start with')),
        SliverToBoxAdapter(
          child: _FeaturedCarousel(
            items: featured,
            isSaved: provider.isSaved,
            onOpen: (d) => open(d, heroTag: 'featured-${d.id}'),
            onToggle: toggle,
          ),
        ),
      ],
      const SliverToBoxAdapter(child: _AiBanner()),
      const SliverToBoxAdapter(
          child: SectionHeader(title: 'Popular right now')),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
            itemCount: popular.length,
            separatorBuilder: (_, __) => const SizedBox(width: Spacing.md),
            itemBuilder: (context, i) => DestinationCard(
              width: 180,
              destination: popular[i],
              isSaved: provider.isSaved(popular[i].id),
              onTap: () => open(popular[i]),
              onToggleSaved: () => toggle(popular[i]),
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: SectionHeader(
            title: 'All destinations',
            subtitle: '${provider.all.length} places across Sri Lanka'),
      ),
      _grid(provider.all, provider, open, toggle),
    ];
  }

  Widget _grid(
    List<Destination> items,
    DestinationProvider provider,
    void Function(Destination, {String? heroTag}) open,
    Future<void> Function(Destination) toggle,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisExtent: 236,
          crossAxisSpacing: Spacing.md,
          mainAxisSpacing: Spacing.md,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => DestinationCard(
            destination: items[i],
            isSaved: provider.isSaved(items[i].id),
            onTap: () => open(items[i]),
            onToggleSaved: () => toggle(items[i]),
          ),
          childCount: items.length,
        ),
      ),
    );
  }
}

class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel(
      {required this.items,
      required this.isSaved,
      required this.onOpen,
      required this.onToggle});

  final List<Destination> items;
  final bool Function(int id) isSaved;
  final ValueChanged<Destination> onOpen;
  final Future<void> Function(Destination) onToggle;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  final _controller = PageController(viewportFraction: 0.86);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return Column(
      children: [
        SizedBox(
          height: 340,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(
                  left: i == 0 ? Spacing.screen : Spacing.sm,
                  right: Spacing.sm),
              child: FeaturedDestinationCard(
                destination: items[i],
                isSaved: widget.isSaved(items[i].id),
                onTap: () => widget.onOpen(items[i]),
                onToggleSaved: () => widget.onToggle(items[i]),
              ),
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthProvider>().user;
    final avatarUrl = user?.avatarUrl;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          Spacing.screen, Spacing.lg, Spacing.screen, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ayubowan${user == null ? '' : ', ${user.firstName}'}',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text('Where to next?',
                      style: theme.textTheme.headlineMedium),
                ),
                Text(greeting, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Open profile',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () =>
                  context.read<ShellController>().go(ShellController.profile),
              child: CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.warmAmber,
                backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                    ? NetworkImage(avatarUrl)
                    : null,
                child: avatarUrl == null || avatarUrl.isEmpty
                    ? Text(user?.initials ?? '?',
                        style: const TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700))
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextTripBanner extends StatelessWidget {
  const _NextTripBanner();

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthProvider>().isGuest) return const SizedBox.shrink();
    final trip = context.watch<TripProvider>().nextTrip;
    if (trip == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final ongoing = trip.status == TripStatus.ongoing;
    final days = trip.daysUntilStart(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          Spacing.screen, Spacing.lg, Spacing.screen, 0),
      child: Material(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(Radii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.md),
          onTap: () => openTrip(context, trip.id),
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Row(
              children: [
                Icon(ongoing ? Icons.flight_takeoff : Icons.event_available,
                    color: theme.colorScheme.onPrimary),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ongoing
                            ? 'Happening now'
                            : (days == 1
                                ? 'Starts tomorrow'
                                : 'Starts in $days days'),
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onPrimary
                                .withValues(alpha: 0.85)),
                      ),
                      Text(trip.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: theme.colorScheme.onPrimary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: theme.colorScheme.onPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AiBanner extends StatelessWidget {
  const _AiBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          Spacing.screen, Spacing.xl, Spacing.screen, 0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.lg),
          gradient: const LinearGradient(
              colors: [AppColors.tealDark, AppColors.deepTeal]),
        ),
        padding: const EdgeInsets.all(Spacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Plan a trip in seconds',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('Tell the AI planner your dates, budget and interests.',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85))),
                  const SizedBox(height: Spacing.md),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.warmAmber,
                      foregroundColor: AppColors.ink,
                      minimumSize: const Size(0, 42),
                    ),
                    onPressed: () async {
                      if (context.read<AuthProvider>().isGuest) {
                        await showGuestLoginPrompt(context);
                      } else {
                        context
                            .read<ShellController>()
                            .go(ShellController.planner);
                      }
                    },
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('Try AI Planner'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.md),
            Icon(Icons.map_outlined,
                size: 72, color: Colors.white.withValues(alpha: 0.25)),
          ],
        ),
      ),
    );
  }
}
