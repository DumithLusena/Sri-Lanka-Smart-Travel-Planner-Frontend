import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/sync_models.dart';
import '../../data/sync/sync_service.dart';
import '../../providers/trip_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

class OfflineDataScreen extends StatefulWidget {
  const OfflineDataScreen({super.key});

  @override
  State<OfflineDataScreen> createState() => _OfflineDataScreenState();
}

class _OfflineDataScreenState extends State<OfflineDataScreen> {
  List<SyncOperation> _queue = const [];
  List<SyncConflict> _conflicts = const [];
  int _counts = -1;
  bool _loading = true;

  Future<void> _load() async {
    final sync = context.read<SyncService>();
    final queue = await sync.local.queue.all();
    final conflicts = await sync.conflicts();
    if (!mounted) return;
    setState(() {
      _queue = queue;
      _conflicts = conflicts;
      _loading = false;
    });
  }

  String _entityLabel(String entity) => switch (entity) {
        SyncEntity.trip => 'Trip',
        SyncEntity.itinerary => 'Itinerary',
        SyncEntity.activity => 'Activity',
        SyncEntity.expense => 'Expense',
        SyncEntity.savedDestination => 'Saved destination',
        _ => entity,
      };

  IconData _actionIcon(SyncAction a) => switch (a) {
        SyncAction.create => Icons.add_circle_outline,
        SyncAction.update => Icons.edit_outlined,
        SyncAction.delete => Icons.delete_outline,
      };

  Future<void> _resolve(SyncConflict c, bool keepMine) async {
    final sync = context.read<SyncService>();
    final trips = context.read<TripProvider>();
    if (keepMine) {
      await sync.keepMine(c);
    } else {
      await sync.useServerVersion(c);
    }
    await trips.load();
    await _load();
    if (mounted)
      showAppSnack(context,
          keepMine ? 'Your version will be synced' : 'Kept the latest version');
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final online = context.watch<ConnectivityService>().isOnline;
    final key = sync.pendingCount * 1000 +
        sync.conflictCount * 10 +
        (sync.isSyncing ? 1 : 0);
    if (key != _counts) {
      _counts = key;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Offline data & sync')),
      body: RefreshIndicator(
        onRefresh: () async {
          await sync.syncNow();
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              Spacing.screen, 0, Spacing.screen, Spacing.xxl),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          !online
                              ? Icons.cloud_off_outlined
                              : sync.isSyncing
                                  ? Icons.sync
                                  : Icons.cloud_done_outlined,
                          color: online
                              ? theme.colorScheme.primary
                              : theme.colorScheme.error,
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: Text(
                            !online
                                ? 'Offline — changes are stored on this device'
                                : (sync.isSyncing ? 'Syncing…' : 'Online'),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.sm),
                    Text(
                      sync.lastSyncAt == null
                          ? 'Never synced on this device'
                          : 'Last synced ${Formatters.relative(sync.lastSyncAt!)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (sync.lastError != null) ...[
                      const SizedBox(height: Spacing.xs),
                      Text('Last error: ${sync.lastError}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: Spacing.md),
                    Wrap(
                      spacing: Spacing.sm,
                      runSpacing: Spacing.sm,
                      children: [
                        FilledButton.icon(
                          onPressed: online && !sync.isSyncing
                              ? () => sync.syncNow()
                              : null,
                          icon: const Icon(Icons.sync),
                          label: const Text('Sync now'),
                        ),
                        if (sync.failedCount > 0)
                          OutlinedButton.icon(
                            onPressed: () => sync.retryFailed(),
                            icon: const Icon(Icons.replay),
                            label: Text('Retry ${sync.failedCount} failed'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SectionHeader(
              title: 'Needs attention',
              subtitle: 'Changes that conflicted with the server',
              padding:
                  const EdgeInsets.only(top: Spacing.xl, bottom: Spacing.md),
            ),
            if (_conflicts.isEmpty)
              Text('No conflicts.', style: theme.textTheme.bodyMedium)
            else
              for (final c in _conflicts)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded,
                                color: AppColors.amberDark),
                            const SizedBox(width: Spacing.sm),
                            Expanded(
                              child: Text(
                                  '${_entityLabel(c.entity)}${c.title == null ? '' : ': ${c.title}'}',
                                  style: theme.textTheme.titleSmall),
                            ),
                          ],
                        ),
                        const SizedBox(height: Spacing.xs),
                        Text(c.description, style: theme.textTheme.bodySmall),
                        Text(Formatters.relative(c.createdAt),
                            style: theme.textTheme.labelSmall),
                        const SizedBox(height: Spacing.md),
                        Wrap(
                          spacing: Spacing.sm,
                          children: [
                            if (c.canKeepMine)
                              OutlinedButton(
                                  onPressed: () => _resolve(c, true),
                                  child: const Text('Keep mine')),
                            FilledButton(
                              onPressed: () => _resolve(c, false),
                              child: Text(
                                  c.canKeepMine ? 'Use latest' : 'Dismiss'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            SectionHeader(
              title: 'Waiting to sync',
              subtitle:
                  '${_queue.length} queued change${_queue.length == 1 ? '' : 's'}',
              padding:
                  const EdgeInsets.only(top: Spacing.xl, bottom: Spacing.md),
            ),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_queue.isEmpty)
              const EmptyState(
                icon: Icons.cloud_done_outlined,
                title: 'All changes synced',
                message:
                    'Edits you make offline will wait here and upload automatically when you reconnect.',
              )
            else ...[
              for (final op in _queue) ...[
                Card(
                  child: ListTile(
                    leading: Icon(_actionIcon(op.action)),
                    title: Text(
                        '${_entityLabel(op.entity)} · ${op.action.name}${op.data?['title'] != null ? ' · ${op.data!['title']}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      [
                        'Queued ${Formatters.relative(op.createdAt)}',
                        if (op.attempts > 0)
                          '${op.attempts} attempt${op.attempts == 1 ? '' : 's'}',
                        if (op.status == SyncOpStatus.failed) 'failed',
                        if (op.lastError != null) op.lastError!,
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: op.status == SyncOpStatus.failed
                        ? Icon(Icons.error_outline,
                            color: theme.colorScheme.error)
                        : op.status == SyncOpStatus.inFlight
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.schedule),
                  ),
                ),
                const SizedBox(height: Spacing.sm),
              ],
              TextButton.icon(
                style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    title: 'Discard unsynced changes?',
                    message:
                        'Queued changes will be deleted and your data reloaded from the server.',
                    confirmLabel: 'Discard',
                  );
                  if (!ok) return;
                  await sync.discardPending();
                  if (context.mounted)
                    await context.read<TripProvider>().load();
                  await _load();
                },
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('Discard all pending changes'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
