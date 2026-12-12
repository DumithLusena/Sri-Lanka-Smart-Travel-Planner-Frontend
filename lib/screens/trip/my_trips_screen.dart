import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/trip.dart';
import '../../data/sync/sync_service.dart';
import '../../providers/destination_provider.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/trip_card.dart';
import '../main_shell.dart';
import 'trip_details_screen.dart';
import 'trip_form_screen.dart';

class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TripProvider>();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Trips'),
          actions: [
            IconButton(
              tooltip: 'Sync now',
              icon: const Icon(Icons.sync),
              onPressed: () => provider.refresh(),
            ),
          ],
          bottom: TabBar(
            labelStyle:
                Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13),
            unselectedLabelStyle:
                Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13),
            tabs: [
              Tab(
                  text:
                      'Upcoming (${provider.byStatus(TripStatus.upcoming).length})'),
              Tab(
                  text:
                      'Ongoing (${provider.byStatus(TripStatus.ongoing).length})'),
              Tab(
                  text:
                      'Completed (${provider.byStatus(TripStatus.completed).length})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'new-trip-fab',
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const TripFormScreen())),
          icon: const Icon(Icons.add),
          label: const Text('New trip'),
        ),
        body: provider.loading
            ? const LoadingState(message: 'Loading your trips…')
            : const TabBarView(
                children: [
                  _TripList(status: TripStatus.upcoming),
                  _TripList(status: TripStatus.ongoing),
                  _TripList(status: TripStatus.completed),
                ],
              ),
      ),
    );
  }
}

class _TripList extends StatefulWidget {
  const _TripList({required this.status});

  final TripStatus status;

  @override
  State<_TripList> createState() => _TripListState();
}

class _TripListState extends State<_TripList> {
  Set<String> _pendingIds = const {};
  int _seenRevision = -1;

  Future<void> _loadPending(SyncService sync) async {
    final ids = await sync.local.queue.entityIdsWithPendingOps('trip');
    if (mounted) setState(() => _pendingIds = ids);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TripProvider>();
    final destinations = context.watch<DestinationProvider>();
    final sync = context.watch<SyncService>();
    final key = sync.pendingCount * 100000 + sync.dataRevision;
    if (key != _seenRevision) {
      _seenRevision = key;
      _loadPending(sync);
    }
    final trips = provider.byStatus(widget.status);

    if (trips.isEmpty) {
      final (title, message) = switch (widget.status) {
        TripStatus.upcoming => (
            'No upcoming trips',
            'Create a trip or let the AI Planner build one for you.'
          ),
        TripStatus.ongoing => (
            'Nothing in progress',
            'Trips appear here while you are travelling.'
          ),
        TripStatus.completed => (
            'No completed trips yet',
            'Your past adventures will be kept here.'
          ),
      };
      return RefreshIndicator(
        onRefresh: provider.refresh,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            EmptyState(
              icon: Icons.luggage_outlined,
              title: title,
              message: message,
              actionLabel:
                  widget.status == TripStatus.upcoming ? 'Plan with AI' : null,
              onAction: widget.status == TripStatus.upcoming
                  ? () => context
                      .read<ShellController>()
                      .go(ShellController.planner)
                  : null,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
            Spacing.screen, Spacing.lg, Spacing.screen, 100),
        itemCount: trips.length,
        separatorBuilder: (_, __) => const SizedBox(height: Spacing.lg),
        itemBuilder: (context, i) {
          final t = trips[i];
          return TripCard(
            trip: t,
            destinations: destinations.byIds(t.destinationIds),
            spent: provider.spentFor(t.id),
            hasPendingChanges: _pendingIds.contains(t.id),
            onTap: () => openTrip(context, t.id),
          );
        },
      ),
    );
  }
}
