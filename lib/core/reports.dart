import 'currencies.dart';
import 'db/database.dart';
import 'format.dart';

/// Granularity of the financial report (DESIGN.md 8.6: harian, mingguan,
/// bulanan, tahunan).
enum ReportPeriod { daily, weekly, monthly, yearly }

extension ReportPeriodLabel on ReportPeriod {
  String get label => switch (this) {
    ReportPeriod.daily => 'Harian',
    ReportPeriod.weekly => 'Mingguan',
    ReportPeriod.monthly => 'Bulanan',
    ReportPeriod.yearly => 'Tahunan',
  };
}

/// Half-open date range: [start] is inclusive, [end] is exclusive.
class ReportRange {
  const ReportRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);
}

ReportRange reportRange(ReportPeriod period, DateTime anchor) {
  switch (period) {
    case ReportPeriod.daily:
      final start = DateTime(anchor.year, anchor.month, anchor.day);
      return ReportRange(start, start.add(const Duration(days: 1)));
    case ReportPeriod.weekly:
      // Weeks start on Monday.
      final day = DateTime(anchor.year, anchor.month, anchor.day);
      final start = day.subtract(Duration(days: day.weekday - 1));
      return ReportRange(start, start.add(const Duration(days: 7)));
    case ReportPeriod.monthly:
      final start = DateTime(anchor.year, anchor.month, 1);
      return ReportRange(start, DateTime(anchor.year, anchor.month + 1, 1));
    case ReportPeriod.yearly:
      return ReportRange(
        DateTime(anchor.year, 1, 1),
        DateTime(anchor.year + 1, 1, 1),
      );
  }
}

/// Moves the anchor by [delta] periods; negative values go back in time.
DateTime shiftReportAnchor(ReportPeriod period, DateTime anchor, int delta) {
  return switch (period) {
    ReportPeriod.daily => DateTime(
      anchor.year,
      anchor.month,
      anchor.day + delta,
    ),
    ReportPeriod.weekly => DateTime(
      anchor.year,
      anchor.month,
      anchor.day + delta * 7,
    ),
    ReportPeriod.monthly => DateTime(anchor.year, anchor.month + delta, 1),
    ReportPeriod.yearly => DateTime(anchor.year + delta, 1, 1),
  };
}

String reportRangeLabel(ReportPeriod period, ReportRange range) {
  return switch (period) {
    ReportPeriod.daily => formatDate(range.start),
    ReportPeriod.weekly =>
      '${formatDayMonth(range.start)} – ${formatDate(range.end.subtract(const Duration(days: 1)))}',
    ReportPeriod.monthly => formatMonthYear(range.start),
    ReportPeriod.yearly => '${range.start.year}',
  };
}

String _bucketLabel(ReportPeriod period, DateTime start) {
  return switch (period) {
    ReportPeriod.daily => formatShortDate(start),
    ReportPeriod.weekly => formatShortDate(start),
    ReportPeriod.monthly => formatShortMonth(start),
    ReportPeriod.yearly => '${start.year}',
  };
}

/// One bar of the trend chart: totals inside a single period.
class ReportSlice {
  const ReportSlice({
    required this.label,
    required this.start,
    required this.income,
    required this.expense,
  });

  final String label;
  final DateTime start;
  final int income;
  final int expense;
}

/// Total spending of a single category inside the selected period.
class CategorySpend {
  const CategorySpend({
    required this.name,
    required this.amount,
    this.colorValue,
    this.count = 0,
  });

  final String name;
  final int amount;
  final int? colorValue;

  /// Number of expense transactions in this category.
  final int count;
}

/// Per-category expense totals across the trend buckets, oldest first.
class CategoryTrend {
  const CategoryTrend({
    required this.name,
    required this.colorValue,
    required this.amounts,
  });

  final String name;
  final int? colorValue;
  final List<int> amounts;
}

class ReportSummary {
  const ReportSummary({
    required this.range,
    required this.income,
    required this.expense,
    required this.transactionCount,
    required this.previousIncome,
    required this.previousExpense,
    required this.expenseByCategory,
    required this.trend,
    this.previousExpenseByCategory = const [],
    this.categoryTrend = const [],
  });

  final ReportRange range;
  final int income;
  final int expense;
  final int transactionCount;
  final int previousIncome;
  final int previousExpense;
  final List<CategorySpend> expenseByCategory;
  final List<ReportSlice> trend;

  /// Expense totals of the previous period, per category name. Used to show
  /// which categories grew or shrank.
  final List<CategorySpend> previousExpenseByCategory;
  final List<CategoryTrend> categoryTrend;

  int get net => income - expense;

  bool get isEmpty => transactionCount == 0;

  bool get hasTrend => trend.any((s) => s.income > 0 || s.expense > 0);
}

/// Number of periods shown in the trend chart.
const int reportTrendLength = 6;

/// Builds the report for [anchor]'s [period]. Transfers are never counted as
/// income or expense (PRD business rule 6).
ReportSummary buildReport({
  required List<TransactionDetails> transactions,
  required ReportPeriod period,
  required DateTime anchor,
  AmountConverter converter = noConversion,
}) {
  final range = reportRange(period, anchor);
  final previous = reportRange(period, shiftReportAnchor(period, anchor, -1));

  var income = 0;
  var expense = 0;
  var previousIncome = 0;
  var previousExpense = 0;
  var count = 0;
  final categoryAmounts = <String, int>{};
  final categoryColors = <String, int?>{};
  final categoryCounts = <String, int>{};
  final previousCategoryAmounts = <String, int>{};

  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind == TransactionKind.transfer) continue;
    final amount = converter(entry.amount, item.wallet.currencyCode);

    final isIncome = entry.kind == TransactionKind.income;
    if (range.contains(entry.date)) {
      count++;
      if (isIncome) {
        income += amount;
      } else {
        expense += amount;
        final name = item.category?.name ?? 'Tanpa kategori';
        categoryAmounts[name] = (categoryAmounts[name] ?? 0) + amount;
        categoryCounts[name] = (categoryCounts[name] ?? 0) + 1;
        categoryColors[name] = item.category?.colorValue;
      }
    } else if (previous.contains(entry.date)) {
      if (isIncome) {
        previousIncome += amount;
      } else {
        previousExpense += amount;
        final name = item.category?.name ?? 'Tanpa kategori';
        previousCategoryAmounts[name] =
            (previousCategoryAmounts[name] ?? 0) + amount;
      }
    }
  }

  final byCategory =
      categoryAmounts.entries
          .map(
            (item) => CategorySpend(
              name: item.key,
              amount: item.value,
              colorValue: categoryColors[item.key],
              count: categoryCounts[item.key] ?? 0,
            ),
          )
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

  return ReportSummary(
    range: range,
    income: income,
    expense: expense,
    transactionCount: count,
    previousIncome: previousIncome,
    previousExpense: previousExpense,
    expenseByCategory: byCategory,
    previousExpenseByCategory:
        previousCategoryAmounts.entries
            .map(
              (item) => CategorySpend(
                name: item.key,
                amount: item.value,
                colorValue: categoryColors[item.key],
              ),
            )
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount)),
    trend: buildTrend(
      transactions: transactions,
      period: period,
      anchor: anchor,
      converter: converter,
    ),
    categoryTrend: buildCategoryTrend(
      transactions: transactions,
      period: period,
      anchor: anchor,
      converter: converter,
    ),
  );
}

/// Income and expense totals for the last [length] [period] buckets ending at
/// [anchor], oldest first. Transfers are never counted (PRD rule 6).
List<ReportSlice> buildTrend({
  required List<TransactionDetails> transactions,
  required ReportPeriod period,
  required DateTime anchor,
  int length = reportTrendLength,
  AmountConverter converter = noConversion,
}) {
  final trend = <ReportSlice>[];
  for (var offset = length - 1; offset >= 0; offset--) {
    final bucketRange = reportRange(
      period,
      shiftReportAnchor(period, anchor, -offset),
    );
    var bucketIncome = 0;
    var bucketExpense = 0;
    for (final item in transactions) {
      final entry = item.entry;
      if (entry.kind == TransactionKind.transfer) continue;
      if (!bucketRange.contains(entry.date)) continue;
      final amount = converter(entry.amount, item.wallet.currencyCode);
      if (entry.kind == TransactionKind.income) {
        bucketIncome += amount;
      } else {
        bucketExpense += amount;
      }
    }
    trend.add(
      ReportSlice(
        label: _bucketLabel(period, bucketRange.start),
        start: bucketRange.start,
        income: bucketIncome,
        expense: bucketExpense,
      ),
    );
  }
  return trend;
}

/// Top categories' expense totals across the trend buckets, oldest first.
List<CategoryTrend> buildCategoryTrend({
  required List<TransactionDetails> transactions,
  required ReportPeriod period,
  required DateTime anchor,
  int length = reportTrendLength,
  int topN = 4,
  AmountConverter converter = noConversion,
}) {
  // Determine top categories by total expense across all buckets.
  final totals = <String, int>{};
  final colors = <String, int?>{};
  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind != TransactionKind.expense) continue;
    final name = item.category?.name ?? 'Tanpa kategori';
    totals[name] =
        (totals[name] ?? 0) +
        converter(entry.amount, item.wallet.currencyCode);
    colors[name] = item.category?.colorValue;
  }
  final top = totals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final names = top.take(topN).map((e) => e.key).toList();

  final result = <CategoryTrend>[];
  for (final name in names) {
    final amounts = <int>[];
    for (var offset = length - 1; offset >= 0; offset--) {
      final bucketRange = reportRange(
        period,
        shiftReportAnchor(period, anchor, -offset),
      );
      var sum = 0;
      for (final item in transactions) {
        final entry = item.entry;
        if (entry.kind != TransactionKind.expense) continue;
        final catName = item.category?.name ?? 'Tanpa kategori';
        if (catName != name) continue;
        if (!bucketRange.contains(entry.date)) continue;
        sum += converter(entry.amount, item.wallet.currencyCode);
      }
      amounts.add(sum);
    }
    result.add(
      CategoryTrend(name: name, colorValue: colors[name], amounts: amounts),
    );
  }
  return result;
}
