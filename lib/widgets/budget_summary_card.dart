import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../data/models/expense.dart';
import 'trip_card.dart';

class BudgetSummaryCard extends StatelessWidget {
  const BudgetSummaryCard(
      {super.key,
      required this.summary,
      this.onEditBudget,
      this.compact = false});

  final BudgetSummary summary;
  final VoidCallback? onEditBudget;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = summary.currency;
    final remainingColor =
        summary.isOverBudget ? AppColors.danger : theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.lg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.brightness == Brightness.dark
              ? [AppColors.darkSurfaceHigh, AppColors.darkSurface]
              : [const Color(0xFFE3F2EF), Colors.white],
        ),
        border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child:
                      Text('Trip budget', style: theme.textTheme.titleMedium)),
              if (onEditBudget != null)
                TextButton.icon(
                  onPressed: onEditBudget,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(summary.hasBudget ? 'Edit' : 'Set budget'),
                ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          if (summary.hasBudget) ...[
            Text(Formatters.money(summary.remaining.abs(), currency: c),
                style: theme.textTheme.headlineMedium
                    ?.copyWith(color: remainingColor)),
            Text(summary.isOverBudget ? 'over budget' : 'remaining',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.md),
            BudgetBar(fraction: summary.usedFraction ?? 0, height: 10),
            const SizedBox(height: Spacing.md),
          ] else ...[
            Text(Formatters.money(summary.totalSpent, currency: c),
                style: theme.textTheme.headlineMedium),
            Text('spent so far · no budget set',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.md),
          ],
          Row(
            children: [
              _Figure(
                  label: 'Budget',
                  value: summary.hasBudget
                      ? Formatters.compactMoney(summary.budget, currency: c)
                      : '—'),
              _Figure(
                  label: 'Spent',
                  value:
                      Formatters.compactMoney(summary.totalSpent, currency: c)),
              if (!compact)
                _Figure(
                  label: 'Per day',
                  value: summary.averageDailySpend == null
                      ? (summary.dailyBudget == null
                          ? '—'
                          : Formatters.compactMoney(summary.dailyBudget!,
                              currency: c))
                      : Formatters.compactMoney(summary.averageDailySpend!,
                          currency: c),
                  hint:
                      summary.averageDailySpend == null ? 'budget' : 'average',
                ),
            ],
          ),
          if (summary.health == BudgetHealth.warning ||
              summary.health == BudgetHealth.over) ...[
            const SizedBox(height: Spacing.md),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 18,
                    color: summary.isOverBudget
                        ? AppColors.danger
                        : AppColors.amberDark),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    summary.isOverBudget
                        ? 'You have exceeded this trip\'s budget.'
                        : 'You have used ${((summary.usedFraction ?? 0) * 100).round()}% of your budget.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hint == null ? label : '$label ($hint)',
              style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}
