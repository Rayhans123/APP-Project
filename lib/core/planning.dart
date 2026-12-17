import 'currencies.dart';
import 'db/database.dart';
import 'reports.dart' show ReportRange;

enum BudgetStatus { normal, warning, exceeded }

extension BudgetStatusLabel on BudgetStatus {
  String get label => switch (this) {
    BudgetStatus.normal => 'Normal',
    BudgetStatus.warning => 'Mendekati batas',
    BudgetStatus.exceeded => 'Melebihi batas',
  };
}

extension BudgetPeriodLabel on BudgetPeriod {
  String get label => switch (this) {
    BudgetPeriod.weekly => 'Mingguan',
    BudgetPeriod.monthly => 'Bulanan',
    BudgetPeriod.yearly => 'Tahunan',
  };
}

/// The budget window that [anchor] falls into.
ReportRange budgetPeriodRange(BudgetPeriod period, DateTime anchor) {
  switch (period) {
    case BudgetPeriod.weekly:
      final day = DateTime(anchor.year, anchor.month, anchor.day);
      final start = day.subtract(Duration(days: day.weekday - 1));
      return ReportRange(start, start.add(const Duration(days: 7)));
    case BudgetPeriod.monthly:
      return ReportRange(
        DateTime(anchor.year, anchor.month, 1),
        DateTime(anchor.year, anchor.month + 1, 1),
      );
    case BudgetPeriod.yearly:
      return ReportRange(
        DateTime(anchor.year, 1, 1),
        DateTime(anchor.year + 1, 1, 1),
      );
  }
}

/// Effective window for [budget], clamped to its start and end date.
/// Returns `null` when the budget is not active at [anchor].
ReportRange? budgetWindow(Budget budget, DateTime anchor) {
  final periodRange = budgetPeriodRange(budget.period, anchor);

  var start = periodRange.start;
  final startDate = DateTime(
    budget.startDate.year,
    budget.startDate.month,
    budget.startDate.day,
  );
  if (startDate.isAfter(start)) start = startDate;

  var end = periodRange.end;
  final endDate = budget.endDate;
  if (endDate != null) {
    final hardEnd = DateTime(endDate.year, endDate.month, endDate.day + 1);
    if (hardEnd.isBefore(end)) end = hardEnd;
  }

  if (!start.isBefore(end)) return null;
  return ReportRange(start, end);
}

class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.category,
    required this.window,
    required this.spent,
    required this.limit,
    this.rolloverAmount = 0,
  });

  final Budget budget;
  final Category? category;
  final ReportRange? window;
  final int spent;

  /// Spending limit converted to the primary currency, including any unused
  /// budget carried over from previous periods.
  final int limit;

  /// Part of [limit] that comes from unused budget of earlier periods.
  final int rolloverAmount;

  /// Tag the budget is limited to, or an empty string when the whole category
  /// counts.
  String get tag => budget.tag.trim();

  bool get isTagBudget => tag.isNotEmpty;

  int get remaining => limit - spent;

  bool get isActive => window != null;

  /// Share of the limit already used; can be greater than one.
  double get ratio => limit <= 0 ? (spent > 0 ? 1 : 0) : spent / limit;

  int get percent => (ratio * 100).round();

  BudgetStatus get status {
    if (spent > limit) return BudgetStatus.exceeded;
    if (ratio >= 0.8) return BudgetStatus.warning;
    return BudgetStatus.normal;
  }
}

/// Spending of each budget inside its window. Only expenses of the matching
/// category count; income and transfers never consume a budget.
List<BudgetProgress> computeBudgetProgress({
  required List<Budget> budgets,
  required List<Category> categories,
  required List<TransactionDetails> transactions,
  required DateTime anchor,
  AmountConverter converter = noConversion,
}) {
  final categoryById = {
    for (final category in categories) category.id: category,
  };

  return [
    for (final budget in budgets)
      _progressFor(
        budget,
        categoryById[budget.categoryId],
        transactions,
        anchor,
        converter,
      ),
  ];
}

int _spentInWindow({
  required Budget budget,
  required List<TransactionDetails> transactions,
  required ReportRange window,
  required String tag,
  required AmountConverter converter,
}) {
  var spent = 0;
  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind != TransactionKind.expense) continue;
    if (entry.categoryId != budget.categoryId) continue;
    if (!window.contains(entry.date)) continue;
    if (tag.isNotEmpty && !transactionHasTag(entry.tags, tag)) continue;
    spent += converter(entry.amount, item.wallet.currencyCode);
  }
  return spent;
}

BudgetProgress _progressFor(
  Budget budget,
  Category? category,
  List<TransactionDetails> transactions,
  DateTime anchor,
  AmountConverter converter,
) {
  final window = budgetWindow(budget, anchor);
  final tag = budget.tag.trim().toLowerCase();
  final baseLimit = converter(budget.amount, budget.currencyCode);
  var spent = 0;
  var carried = 0;

  if (window != null) {
    spent = _spentInWindow(
      budget: budget,
      transactions: transactions,
      window: window,
      tag: tag,
      converter: converter,
    );

    if (budget.rollover) {
      // Walk back through earlier periods and add every unused remainder.
      var cursor = window.start.subtract(const Duration(days: 1));
      for (var step = 0; step < 120; step++) {
        final previous = budgetWindow(budget, cursor);
        if (previous == null) break;
        final previousSpent = _spentInWindow(
          budget: budget,
          transactions: transactions,
          window: previous,
          tag: tag,
          converter: converter,
        );
        final leftover = baseLimit - previousSpent;
        if (leftover > 0) carried += leftover;
        final nextCursor = previous.start.subtract(const Duration(days: 1));
        if (!nextCursor.isBefore(cursor)) break;
        cursor = nextCursor;
      }
    }
  }

  return BudgetProgress(
    budget: budget,
    category: category,
    window: window,
    spent: spent,
    limit: baseLimit + carried,
    rolloverAmount: carried,
  );
}

/// True when the comma-separated [tags] column of an entry contains [tag].
bool transactionHasTag(String tags, String tag) {
  final wanted = tag.trim().toLowerCase();
  if (wanted.isEmpty) return true;
  for (final part in tags.split(',')) {
    if (part.trim().toLowerCase() == wanted) return true;
  }
  return false;
}

/// Every distinct tag used by [transactions], sorted alphabetically.
List<String> collectTags(List<TransactionDetails> transactions) {
  final found = <String>{};
  for (final item in transactions) {
    for (final part in item.entry.tags.split(',')) {
      final tag = part.trim();
      if (tag.isNotEmpty) found.add(tag);
    }
  }
  final list = found.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return list;
}

class SavingsProgress {
  const SavingsProgress({required this.goal, required this.contributed});

  final SavingsGoal goal;
  final int contributed;

  /// Initial amount plus every contribution.
  int get total => goal.initialAmount + contributed;

  int get remaining {
    final left = goal.targetAmount - total;
    return left > 0 ? left : 0;
  }

  bool get achieved => total >= goal.targetAmount;

  double get ratio => goal.targetAmount <= 0
      ? 0
      : (total / goal.targetAmount).clamp(0, 1).toDouble();

  int get percent => (ratio * 100).round();
}

List<SavingsProgress> computeSavingsProgress({
  required List<SavingsGoal> goals,
  required List<SavingsContribution> contributions,
}) {
  final contributedByGoal = <int, int>{};
  for (final contribution in contributions) {
    contributedByGoal[contribution.goalId] =
        (contributedByGoal[contribution.goalId] ?? 0) + contribution.amount;
  }

  return [
    for (final goal in goals)
      SavingsProgress(goal: goal, contributed: contributedByGoal[goal.id] ?? 0),
  ];
}

int totalSaved(
  List<SavingsProgress> items, {
  AmountConverter converter = noConversion,
}) => items.fold<int>(
  0,
  (sum, item) => sum + converter(item.total, item.goal.currencyCode),
);

/// Total target of [items] converted to the primary currency.
int totalTarget(List<SavingsProgress> items, {
  AmountConverter converter = noConversion,
}) => items.fold<int>(
  0,
  (sum, item) => sum + converter(item.goal.targetAmount, item.goal.currencyCode),
);
