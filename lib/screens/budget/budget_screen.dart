import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../data/models/expense.dart';
import '../../data/repositories/offline_first.dart';
import '../../providers/trip_provider.dart';
import '../../providers/trip_workspace.dart';
import '../../widgets/budget_summary_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/spending_chart.dart';
import 'expense_form_sheet.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  ExpenseCategory? _filter;

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      if (!mounted) return;
      await context.read<TripProvider>().load();
      if (mounted) showAppSnack(context, success);
    } on ConflictException catch (e) {
      if (mounted) showAppSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showAppSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _editBudget(TripWorkspace ws) async {
    final trip = ws.trip!;
    final controller = TextEditingController(
        text: trip.budget == 0 ? '' : trip.budget.toStringAsFixed(0));
    final formKey = GlobalKey<FormState>();
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trip budget'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) =>
                Validators.amount(v, allowZero: true, label: 'Budget'),
            decoration: InputDecoration(
                labelText: 'Total budget', prefixText: '${trip.currency} '),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate())
                Navigator.pop(ctx, Validators.parseAmount(controller.text));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    await _run(() => ws.setBudget(value), 'Budget updated');
  }

  Future<void> _openExpense(TripWorkspace ws, {Expense? initial}) async {
    final result =
        await showExpenseForm(context, trip: ws.trip!, initial: initial);
    if (result == null) return;
    await _run(() => ws.saveExpense(result, isNew: initial == null),
        initial == null ? 'Expense added' : 'Expense updated');
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<TripWorkspace>();
    if (ws.loading || ws.trip == null)
      return const Scaffold(body: LoadingState());
    final summary = ws.budget!;
    final theme = Theme.of(context);
    final expenses = _filter == null
        ? ws.expenses
        : ws.expenses.where((e) => e.category == _filter).toList();

    final groups = <DateTime, List<Expense>>{};
    for (final e in expenses) {
      groups.putIfAbsent(Formatters.dateOnly(e.expenseDate), () => []).add(e);
    }
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
          title: Text('Budget · ${ws.trip!.title}',
              maxLines: 1, overflow: TextOverflow.ellipsis)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-expense-fab',
        onPressed: () => _openExpense(ws),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Spacing.screen, Spacing.sm, Spacing.screen, 120),
        children: [
          BudgetSummaryCard(
              summary: summary, onEditBudget: () => _editBudget(ws)),
          const SizedBox(height: Spacing.lg),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Spending by category',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: Spacing.md),
                  SpendingDonut(summary: summary),
                  if (summary.byDate.isNotEmpty) ...[
                    const SizedBox(height: Spacing.xl),
                    Row(
                      children: [
                        Expanded(
                            child: Text('Daily spending',
                                style: theme.textTheme.titleMedium)),
                        if (summary.dailyBudget != null)
                          Row(
                            children: [
                              Container(
                                  width: 10,
                                  height: 10,
                                  color: AppColors.warmAmber),
                              const SizedBox(width: 4),
                              Text('over daily budget',
                                  style: theme.textTheme.labelSmall),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: Spacing.md),
                    DailySpendBars(summary: summary),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: Spacing.sm),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: _filter == null,
                    labelStyle: TextStyle(
                        color: _filter == null
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface),
                    onSelected: (_) => setState(() => _filter = null),
                  ),
                ),
                for (final c in ExpenseCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(right: Spacing.sm),
                    child: FilterChip(
                      avatar: Icon(AppIcons.expense(c),
                          size: 16,
                          color: _filter == c
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.primary),
                      label: Text(
                          '${c.label} · ${Formatters.compactMoney(summary.byCategory[c] ?? 0, currency: '').trim()}'),
                      labelStyle: TextStyle(
                          color: _filter == c
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface),
                      selected: _filter == c,
                      onSelected: (_) =>
                          setState(() => _filter = _filter == c ? null : c),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.md),
          if (expenses.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: _filter == null
                  ? 'No expenses yet'
                  : 'No ${_filter!.label.toLowerCase()} expenses',
              message:
                  'Record what you spend to see your remaining budget — this works offline too.',
              actionLabel: 'Add expense',
              onAction: () => _openExpense(ws),
            )
          else
            for (final date in dates) ...[
              Padding(
                padding:
                    const EdgeInsets.only(top: Spacing.md, bottom: Spacing.sm),
                child: Row(
                  children: [
                    Expanded(
                        child: Text(Formatters.shortDate(date),
                            style: theme.textTheme.titleSmall)),
                    Text(
                      Formatters.money(
                          groups[date]!.fold<double>(0, (s, e) => s + e.amount),
                          currency: summary.currency),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              for (final e in groups[date]!)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.sm),
                  child: Dismissible(
                    key: ValueKey(e.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: Spacing.xl),
                      decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(Radii.md)),
                      child:
                          const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    confirmDismiss: (_) => confirmDialog(context,
                        title: 'Delete expense?',
                        message: '"${e.title}" will be removed.'),
                    onDismissed: (_) =>
                        _run(() => ws.deleteExpense(e), 'Expense deleted'),
                    child: Card(
                      child: ListTile(
                        onTap: () => _openExpense(ws, initial: e),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.chart[e.category.index]
                              .withValues(alpha: 0.15),
                          child: Icon(AppIcons.expense(e.category),
                              color: AppColors.chart[e.category.index]),
                        ),
                        title: Text(e.title),
                        subtitle: Text(
                            e.notes == null
                                ? e.category.label
                                : '${e.category.label} · ${e.notes}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        trailing: Text(
                            Formatters.money(e.amount,
                                currency: summary.currency, showCents: true),
                            style: theme.textTheme.titleSmall),
                      ),
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}
