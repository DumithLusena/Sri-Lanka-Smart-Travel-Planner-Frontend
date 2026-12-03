import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/app_icons.dart';
import '../data/models/destination.dart';
import 'destination_card.dart';
import 'destination_image.dart';

class FeaturedDestinationCard extends StatelessWidget {
  const FeaturedDestinationCard({
    super.key,
    required this.destination,
    required this.isSaved,
    required this.onTap,
    required this.onToggleSaved,
  });

  final Destination destination;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback onToggleSaved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label:
          '${destination.name}, ${destination.locationLabel}. ${destination.shortDescription}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Material(
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: 'featured-${destination.id}',
                  child: DestinationImage(
                      destination: destination, showFallbackLabel: true),
                ),
                const DecoratedBox(
                    decoration: BoxDecoration(gradient: AppColors.heroOverlay)),
                Positioned(
                    top: 14,
                    right: 14,
                    child:
                        SaveButton(isSaved: isSaved, onPressed: onToggleSaved)),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.warmAmber,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppIcons.category(destination.category.icon),
                            size: 14, color: AppColors.ink),
                        const SizedBox(width: 4),
                        Text(destination.category.name,
                            style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: Spacing.lg,
                  right: Spacing.lg,
                  bottom: Spacing.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(destination.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(destination.shortDescription,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.9))),
                      const SizedBox(height: Spacing.sm),
                      Row(
                        children: [
                          const Icon(Icons.place,
                              size: 15, color: Colors.white70),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(destination.locationLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: Colors.white70)),
                          ),
                          RatingPill(rating: destination.rating),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
