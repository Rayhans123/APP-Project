import 'db/database.dart';
import 'format.dart';
import 'notifications.dart';
import 'planning.dart';
import 'recurring.dart';

/// Last status notified for each budget, so a warning is sent once when the
/// budget crosses a limit, not on every data change.
final Map<int, BudgetStatus> _lastBudgetStatus = {};

/// Sends local notifications for items that need attention right now.
Future<void> runNotificationChecks(
  AppDatabase db, {
  bool recurring = true,
  bool budget = true,
}) async {
  final now = DateTime.now();

  // 1. Recurring transactions that are due.
  if (recurring) {
    final rules = await db.watchRecurringTransactions().first;
    for (final rule in rules) {
      if (!rule.active) continue;
      final dates = recurringDueDates(
        nextDueDate: rule.nextDueDate,
        frequency: rule.frequency,
        through: now,
        endDate: rule.endDate,
      );
      if (dates.isEmpty) continue;
      await NotificationService.instance.show(
        id: 1000 + rule.id,
        title: 'Transaksi berulang jatuh tempo',
        body:
            '${rule.note.isEmpty ? 'Transaksi berulang' : rule.note}: '
            '${dates.length} transaksi menunggu.',
      );
    }
  }

  // 2. Budgets that are near or over their limit.
  if (!budget) return;
  final budgets = await db.watchBudgets().first;
  final categories = await db.watchCategories().first;
  final transactions = await db
      .watchTransactions(const TransactionFilter())
      .first;
  final progress = computeBudgetProgress(
    budgets: budgets,
    categories: categories,
    transactions: transactions,
    anchor: now,
  );
  await checkBudgetNotifications(progress);
}

/// The warning shown for a budget, or `null` when it is within limits.
class BudgetAlert {
  const BudgetAlert({required this.title, required this.body});

  final String title;
  final String body;
}

BudgetAlert? budgetAlertFor(BudgetProgress item) {
  if (!item.isActive) return null;
  final status = item.status;
  if (status == BudgetStatus.normal) return null;

  final name = item.category?.name ?? 'Anggaran';
  final period = switch (item.budget.period) {
    BudgetPeriod.weekly => 'minggu ini',
    BudgetPeriod.monthly => 'bulan ini',
    BudgetPeriod.yearly => 'tahun ini',
  };
  final detail =
      'terpakai ${formatRupiah(item.spent)} dari '
      '${formatRupiah(item.limit)} (${item.percent}%) $period.';
  return BudgetAlert(
    title: status == BudgetStatus.exceeded
        ? 'Anggaran terlampaui'
        : 'Anggaran mendekati batas',
    body: '$name: $detail',
  );
}

/// Warns when a budget reaches 80% of its limit, and again when it exceeds it.
Future<void> checkBudgetNotifications(List<BudgetProgress> progress) async {
  for (final item in progress) {
    final id = 2000 + item.budget.id;
    final status = item.isActive ? item.status : BudgetStatus.normal;
    final previous = _lastBudgetStatus[item.budget.id];
    _lastBudgetStatus[item.budget.id] = status;
    if (status == previous) continue;

    final alert = budgetAlertFor(item);
    if (alert == null) {
      await NotificationService.instance.cancel(id);
      continue;
    }
    await NotificationService.instance.show(
      id: id,
      title: alert.title,
      body: alert.body,
    );
  }
}
