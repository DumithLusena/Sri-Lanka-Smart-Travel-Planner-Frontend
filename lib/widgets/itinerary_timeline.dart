import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/app_icons.dart';
import '../core/utils/formatters.dart';
import '../data/models/itinerary.dart';

class ItineraryTimeline extends StatelessWidget {
  const ItineraryTimeline({
    super.key,
    required this.activities,
    this.currency = 'LKR',
    this.onTap,
    this.onToggleCompleted,
    this.reorderable = false,
    this.onReorder,
    this.trailingBuilder,
  });

  final List<ItineraryActivity> activities;
  final String currency;
  final ValueChanged<ItineraryActivity>? onTap;
  final ValueChanged<ItineraryActivity>? onToggleCompleted;
  final bool reorderable;
  final ReorderCallback? onReorder;
  final Widget Function(ItineraryActivity)? trailingBuilder;

  @override
  Widget build(BuildContext context) {
    if (reorderable && onReorder != null) {
      return ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: activities.length,
        onReorder: onReorder!,
        itemBuilder: (context, i) => KeyedSubtree(
          key: ValueKey(activities[i].id),
          child: _TimelineTile(
            activity: activities[i],
            isFirst: i == 0,
            isLast: i == activities.length - 1,
            currency: currency,
            onTap: onTap,
            onToggleCompleted: onToggleCompleted,
            trailing: ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.drag_indicator,
                    semanticLabel: 'Drag to reorder'),
              ),
            ),
          ),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < activities.length; i++)
          _TimelineTile(
            activity: activities[i],
            isFirst: i == 0,
            isLast: i == activities.length - 1,
            currency: currency,
            onTap: onTap,
            onToggleCompleted: onToggleCompleted,
            trailing: trailingBuilder?.call(activities[i]),
          ),
      ],
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.activity,
    required this.isFirst,
    required this.isLast,
    required this.currency,
    this.onTap,
    this.onToggleCompleted,
    this.trailing,
  });

  final ItineraryActivity activity;
  final bool isFirst;
  final bool isLast;
  final String currency;
  final ValueChanged<ItineraryActivity>? onTap;
  final ValueChanged<ItineraryActivity>? onToggleCompleted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = activity;
    final lineColor = theme.colorScheme.outlineVariant;
    final dotColor =
        a.isCompleted ? AppColors.success : theme.colorScheme.primary;
    final time = [
      Formatters.time12h(a.startTime),
      Formatters.time12h(a.endTime)
    ].where((t) => t.isNotEmpty).join(' – ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                    width: 2,
                    height: 14,
                    color: isFirst ? Colors.transparent : lineColor),
                Semantics(
                  button: onToggleCompleted != null,
                  label: a.isCompleted ? 'Mark as not done' : 'Mark as done',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onToggleCompleted == null
                        ? null
                        : () => onToggleCompleted!(a),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: a.isCompleted
                            ? AppColors.success
                            : dotColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(color: dotColor, width: 1.5),
                      ),
                      child: Icon(
                        a.isCompleted
                            ? Icons.check
                            : AppIcons.activity(a.activityType),
                        size: 16,
                        color: a.isCompleted ? Colors.white : dotColor,
                      ),
                    ),
                  ),
                ),
                Expanded(
                    child: Container(
                        width: 2,
                        color: isLast ? Colors.transparent : lineColor)),
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Spacing.md),
              child: Material(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(Radii.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.md),
                  onTap: onTap == null ? null : () => onTap!(a),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(
                        Spacing.md, Spacing.md, Spacing.xs, Spacing.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.md),
                      border: Border.all(
                          color: theme.colorScheme.outlineVariant
                              .withValues(alpha: 0.6)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (time.isNotEmpty)
                                Text(time,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                        color: theme.colorScheme.primary)),
                              Text(
                                a.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  decoration: a.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              if (a.description != null &&
                                  a.description!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(a.description!,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall),
                              ],
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                children: [
                                  if (a.locationName != null)
                                    _Meta(
                                        icon: Icons.place_outlined,
                                        text: a.locationName!),
                                  if (a.estimatedCost > 0)
                                    _Meta(
                                        icon: Icons.payments_outlined,
                                        text:
                                            '~${Formatters.compactMoney(a.estimatedCost, currency: currency)}'),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (trailing != null) trailing!,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: style?.color),
        const SizedBox(width: 3),
        Flexible(
            child: Text(text, style: style, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
