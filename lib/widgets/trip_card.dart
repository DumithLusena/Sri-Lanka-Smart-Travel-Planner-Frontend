import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../data/models/destination.dart';
import '../data/models/trip.dart';
import 'destination_image.dart';

class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.destinations,
    required this.spent,
    required this.onTap,
    this.hasPendingChanges = false,
  });

  final Trip trip;
  final List<Destination> destinations;
  final double spent;
  final VoidCallback onTap;
  final bool hasPendingChanges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = trip.status;
    final cover = destinations.isNotEmpty ? destinations.first : null;
    final progress = trip.budget > 0 ? (spent / trip.budget) : null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 128,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover != null)
                    DestinationImage(destination: cover)
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: [AppColors.deepTeal, AppColors.tealLight]),
                      ),
                      child: Center(
                          child: Icon(Icons.luggage_outlined,
                              color: Colors.white70, size: 42)),
                    ),
                  const DecoratedBox(
                      decoration:
                          BoxDecoration(gradient: AppColors.heroOverlay)),
                  Positioned(
                      left: 12, top: 12, child: StatusChip(status: status)),
                  if (hasPendingChanges)
                    const Positioned(
                      right: 12,
                      top: 12,
                      child: Tooltip(
                        message: 'Waiting to sync',
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.cloud_upload_outlined,
                              size: 16, color: AppColors.amberDark),
                        ),
                      ),
                    ),
                  Positioned(
                    left: Spacing.lg,
                    right: Spacing.lg,
                    bottom: 10,
                    child: Text(trip.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(color: Colors.white)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined,
                          size: 15, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${Formatters.dateRange(trip.startDate, trip.endDate)} · ${trip.durationDays} day${trip.durationDays == 1 ? '' : 's'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Icon(Icons.group_outlined,
                          size: 16, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text('${trip.travellers}',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                  if (destinations.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      destinations.map((d) => d.name).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  if (progress != null) ...[
                    const SizedBox(height: Spacing.md),
                    BudgetBar(fraction: progress),
                    const SizedBox(height: 6),
                    Text(
                      '${Formatters.money(spent, currency: trip.currency)} of ${Formatters.money(trip.budget, currency: trip.currency)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      TripStatus.upcoming => (
          AppColors.warmAmber,
          AppColors.ink,
          Icons.schedule
        ),
      TripStatus.ongoing => (
          AppColors.deepTeal,
          Colors.white,
          Icons.flight_takeoff
        ),
      TripStatus.completed => (
          Colors.white,
          AppColors.ink,
          Icons.check_circle_outline
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(status.label,
              style: TextStyle(
                  color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.fraction, this.height = 8});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = fraction > 1
        ? AppColors.danger
        : fraction >= 0.8
            ? AppColors.warmAmber
            : Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Budget used ${(fraction * 100).round()} percent',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: fraction.clamp(0.0, 1.0).toDouble(),
          minHeight: height,
          color: color,
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
    );
  }
}
