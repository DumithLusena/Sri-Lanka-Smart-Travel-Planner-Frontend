import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/app_icons.dart';
import '../core/utils/formatters.dart';
import '../data/models/expense.dart';

class SpendingDonut extends StatelessWidget {
  const SpendingDonut({super.key, required this.summary});

  final BudgetSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = ExpenseCategory.values
        .map((c) => MapEntry(c, summary.byCategory[c] ?? 0))
        .toList();
    final total = summary.totalSpent;

    return Row(
      children: [
        SizedBox(
          width: 132,
          height: 132,
          child: Semantics(
            label:
                'Spending by category chart. Total ${Formatters.money(total, currency: summary.currency)}',
            child: CustomPaint(
              painter: _DonutPainter(
                values: entries.map((e) => e.value).toList(),
                colors: AppColors.chart,
                track: theme.colorScheme.surfaceContainerHighest,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Spent', style: theme.textTheme.labelSmall),
                    Text(Formatters.compactMoney(total, currency: '').trim(),
                        style: theme.textTheme.titleMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Spacing.lg),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: AppColors.chart[i], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Icon(AppIcons.expense(entries[i].key),
                          size: 15, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Expanded(
                          child: Text(entries[i].key.label,
                              style: theme.textTheme.bodySmall)),
                      Text(
                        total > 0
                            ? '${summary.percentOfSpend(entries[i].key).round()}%'
                            : '–',
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(
      {required this.values, required this.colors, required this.track});

  final List<double> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = (values[i] / total) * math.pi * 2;
      canvas.drawArc(rect, start, math.max(sweep - 0.03, 0.01), false,
          paint..color = colors[i % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.values != values || old.track != track;
}

class DailySpendBars extends StatelessWidget {
  const DailySpendBars({super.key, required this.summary});

  final BudgetSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = summary.byDate.entries.toList();
    final shown =
        entries.length > 10 ? entries.sublist(entries.length - 10) : entries;
    if (shown.isEmpty) return const SizedBox.shrink();
    final maxValue = shown.map((e) => e.value).fold<double>(0, math.max);
    final daily = summary.dailyBudget;

    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in shown)
            Expanded(
              child: Tooltip(
                message:
                    '${Formatters.shortDate(e.key)}: ${Formatters.money(e.value, currency: summary.currency)}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                          Formatters.compactMoney(e.value, currency: '').trim(),
                          style:
                              theme.textTheme.labelSmall?.copyWith(fontSize: 9),
                          maxLines: 1),
                      const SizedBox(height: 2),
                      Container(
                        height:
                            maxValue == 0 ? 2 : 100 * (e.value / maxValue) + 2,
                        decoration: BoxDecoration(
                          color: daily != null && e.value > daily
                              ? AppColors.warmAmber
                              : theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('${e.key.day}/${e.key.month}',
                          style: theme.textTheme.labelSmall
                              ?.copyWith(fontSize: 10)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
