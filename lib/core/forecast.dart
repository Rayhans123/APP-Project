import 'currencies.dart';
import 'db/database.dart';
import 'format.dart';
import 'reports.dart';

/// Number of complete months used to average historical cash flow.
const int forecastHistoryMonths = 3;

/// Number of months projected ahead.
const int forecastProjectionMonths = 3;

class ForecastPoint {
  const ForecastPoint({
    required this.start,
    required this.label,
    required this.balance,
    required this.isEstimate,
  });

  final DateTime start;
  final String label;
  final int balance;

  /// False for the first point, which is the current actual balance.
  final bool isEstimate;
}

class ForecastSummary {
  const ForecastSummary({
    required this.currentBalance,
    required this.averageIncome,
    required this.averageExpense,
    required this.historyRange,
    required this.historyTransactionCount,
    required this.points,
  });

  final int currentBalance;
  final int averageIncome;
  final int averageExpense;

  /// The complete months the averages are based on.
  final ReportRange historyRange;
  final int historyTransactionCount;

  /// Current month followed by the projected months.
  final List<ForecastPoint> points;

  int get monthlyNet => averageIncome - averageExpense;

  int get projectedBalance =>
      points.isEmpty ? currentBalance : points.last.balance;

  String get historyLabel =>
      '${formatShortMonth(historyRange.start)} - '
      '${formatShortMonth(historyRange.end.subtract(const Duration(days: 1)))} '
      '${historyRange.end.year}';

  /// Historical data is needed before an estimate means anything.
  bool get hasData => historyTransactionCount > 0;
}

/// Simple estimate: the average monthly net cash flow of the last complete
/// months is applied to the current balance. Transfers are ignored because
/// they never change the total balance.
ForecastSummary buildForecast({
  required List<TransactionDetails> transactions,
  required int currentBalance,
  required DateTime anchor,
  int historyMonths = forecastHistoryMonths,
  int projectionMonths = forecastProjectionMonths,
  AmountConverter converter = noConversion,
}) {
  final historyStart = DateTime(anchor.year, anchor.month - historyMonths, 1);
  final historyEnd = DateTime(anchor.year, anchor.month, 1);
  final historyRange = ReportRange(historyStart, historyEnd);

  var income = 0;
  var expense = 0;
  var count = 0;
  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind == TransactionKind.transfer) continue;
    if (!historyRange.contains(entry.date)) continue;
    count++;
    final amount = converter(entry.amount, item.wallet.currencyCode);
    if (entry.kind == TransactionKind.income) {
      income += amount;
    } else {
      expense += amount;
    }
  }

  final averageIncome = (income / historyMonths).round();
  final averageExpense = (expense / historyMonths).round();
  final net = averageIncome - averageExpense;

  final points = <ForecastPoint>[
    for (var offset = 0; offset <= projectionMonths; offset++)
      ForecastPoint(
        start: DateTime(anchor.year, anchor.month + offset, 1),
        label: formatShortMonth(
          DateTime(anchor.year, anchor.month + offset, 1),
        ),
        balance: currentBalance + net * offset,
        isEstimate: offset > 0,
      ),
  ];

  return ForecastSummary(
    currentBalance: currentBalance,
    averageIncome: averageIncome,
    averageExpense: averageExpense,
    historyRange: historyRange,
    historyTransactionCount: count,
    points: points,
  );
}
