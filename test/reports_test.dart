import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/reports.dart';

final _wallet = Wallet(
  id: 1,
  name: 'Dompet Utama',
  type: WalletType.cash,
  initialBalance: 0,
  currencyCode: 'IDR',
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

final _food = Category(
  id: 1,
  name: 'Makanan',
  kind: TransactionKind.expense,
  iconKey: 'food',
  colorValue: 0xFFFF987F,
  archived: false,
);

final _salary = Category(
  id: 2,
  name: 'Gaji',
  kind: TransactionKind.income,
  iconKey: 'salary',
  colorValue: 0xFF35C995,
  archived: false,
);

TransactionDetails _entry(
  TransactionKind kind,
  int amount,
  DateTime date, {
  Category? category,
  int id = 1,
}) => TransactionDetails(
  entry: TransactionEntry(
    id: id,
    kind: kind,
    amount: amount,
    walletId: _wallet.id,
    categoryId: category?.id,
    date: date,
    note: '',
    tags: '',
    attachmentPath: '',
    createdAt: date,
  ),
  wallet: _wallet,
  category: category,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  test('monthly range covers the whole month', () {
    final range = reportRange(ReportPeriod.monthly, DateTime(2026, 11, 25));

    expect(range.start, DateTime(2026, 11, 1));
    expect(range.end, DateTime(2026, 12, 1));
    expect(range.contains(DateTime(2026, 11, 30, 23, 59)), isTrue);
    expect(range.contains(DateTime(2026, 12, 1)), isFalse);
    expect(range.contains(DateTime(2026, 10, 31)), isFalse);
  });

  test('weekly range starts on Monday and yearly on January', () {
    final week = reportRange(ReportPeriod.weekly, DateTime(2026, 11, 25));
    expect(week.start, DateTime(2026, 11, 23));
    expect(week.end, DateTime(2026, 11, 30));

    final year = reportRange(ReportPeriod.yearly, DateTime(2026, 11, 25));
    expect(year.start, DateTime(2026, 1, 1));
    expect(year.end, DateTime(2027, 1, 1));
  });

  test('summarises income and expense and ignores transfers', () {
    final report = buildReport(
      period: ReportPeriod.monthly,
      anchor: DateTime(2026, 11, 15),
      transactions: [
        _entry(
          TransactionKind.income,
          500000,
          DateTime(2026, 11, 2),
          category: _salary,
        ),
        _entry(
          TransactionKind.expense,
          25000,
          DateTime(2026, 11, 3),
          category: _food,
        ),
        _entry(
          TransactionKind.expense,
          15000,
          DateTime(2026, 11, 4),
          category: _food,
        ),
        _entry(TransactionKind.transfer, 100000, DateTime(2026, 11, 5)),
        _entry(
          TransactionKind.expense,
          90000,
          DateTime(2026, 10, 30),
          category: _food,
        ),
      ],
    );

    expect(report.income, 500000);
    expect(report.expense, 40000);
    expect(report.net, 460000);
    expect(report.transactionCount, 3);
    expect(report.previousExpense, 90000);
    expect(report.previousIncome, 0);
    expect(report.expenseByCategory.single.name, 'Makanan');
    expect(report.expenseByCategory.single.amount, 40000);
  });

  test('trend has six buckets ending with the selected period', () {
    final report = buildReport(
      period: ReportPeriod.monthly,
      anchor: DateTime(2026, 11, 15),
      transactions: [
        _entry(
          TransactionKind.expense,
          20000,
          DateTime(2026, 6, 10),
          category: _food,
        ),
        _entry(
          TransactionKind.expense,
          30000,
          DateTime(2026, 11, 10),
          category: _food,
        ),
      ],
    );

    expect(report.trend.length, reportTrendLength);
    expect(report.trend.first.start, DateTime(2026, 6, 1));
    expect(report.trend.last.start, DateTime(2026, 11, 1));
    expect(report.trend.first.expense, 20000);
    expect(report.trend.last.expense, 30000);
    expect(report.trend[1].expense, 0);
  });

  test('empty period reports zero totals', () {
    final report = buildReport(
      period: ReportPeriod.daily,
      anchor: DateTime(2026, 12, 3),
      transactions: const [],
    );

    expect(report.isEmpty, isTrue);
    expect(report.hasTrend, isFalse);
    expect(report.income, 0);
    expect(report.expense, 0);
    expect(report.expenseByCategory, isEmpty);
    expect(reportRangeLabel(ReportPeriod.daily, report.range), '03 Des 2026');
  });
}
