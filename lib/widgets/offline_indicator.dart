import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/network/connectivity_service.dart';
import '../core/theme/app_colors.dart';
import '../data/sync/sync_service.dart';

class OfflineIndicator extends StatelessWidget {
  const OfflineIndicator({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final online = context.watch<ConnectivityService>().isOnline;
    final sync = context.watch<SyncService>();
    final pending = sync.pendingCount;

    String? text;
    IconData icon = Icons.cloud_off;
    Color bg = AppColors.ink;
    Color fg = Colors.white;

    if (!online) {
      text = pending > 0
          ? 'Offline · $pending change${pending == 1 ? '' : 's'} will sync when you reconnect'
          : 'Offline · showing saved data';
    } else if (sync.isSyncing) {
      text = 'Syncing your changes…';
      icon = Icons.sync;
      bg = AppColors.deepTeal;
    } else if (sync.conflictCount > 0) {
      text =
          '${sync.conflictCount} change${sync.conflictCount == 1 ? '' : 's'} need your attention';
      icon = Icons.warning_amber_rounded;
      bg = AppColors.warmAmber;
      fg = AppColors.ink;
    } else if (pending > 0) {
      text = '$pending change${pending == 1 ? '' : 's'} waiting to sync';
      icon = Icons.cloud_upload_outlined;
      bg = AppColors.amberDark;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true,
              button: onTap != null,
              child: Material(
                color: bg,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        Icon(icon, size: 16, color: fg),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(text,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: fg),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ),
                        if (onTap != null)
                          Icon(Icons.chevron_right, size: 18, color: fg),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
