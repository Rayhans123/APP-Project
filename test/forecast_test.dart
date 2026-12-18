import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/forecast.dart';

final _wallet = Wallet(
  id: 1,
  name: 'Dompet Utama',
  type: WalletType.cash,
  initialBalance: 0,
  currencyCode: 'IDR',
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

TransactionDetails _entry(
  TransactionKind kind,
  int amount,
  DateTime date, {
  int id = 1,
}) => TransactionDetails(
  entry: TransactionEntry(
    id: id,
    kind: kind,
    amount: amount,
    walletId: _wallet.id,
    date: date,
    note: '',
    tags: '',
    attachmentPath: '',
    createdAt: date,
  ),
  wallet: _wallet,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  test('averages the last complete months and projects the balance', () {
    final forecast = buildForecast(
      transactions: [
        // September, October, November totals 3.000.000 / 1.500.000.
        _entry(TransactionKind.income, 1000000, DateTime(2026, 9, 2), id: 1),
        _entry(TransactionKind.expense, 500000, DateTime(2026, 9, 10), id: 2),
        _entry(TransactionKind.income, 1000000, DateTime(2026, 10, 2), id: 3),
        _entry(TransactionKind.expense, 500000, DateTime(2026, 10, 10), id: 4),
        _entry(TransactionKind.income, 1000000, DateTime(2026, 11, 2), id: 5),
        _entry(TransactionKind.expense, 500000, DateTime(2026, 11, 10), id: 6),
      ],
      currentBalance: 2000000,
      anchor: DateTime(2026, 12, 3),
    );

    expect(forecast.averageIncome, 1000000);
    expect(forecast.averageExpense, 500000);
    expect(forecast.monthlyNet, 500000);
    expect(forecast.historyTransactionCount, 6);
    expect(forecast.hasData, isTrue);

    // Current month is shown as actual, the next three months as estimates.
    expect(forecast.points.length, 4);
    expect(forecast.points.first.balance, 2000000);
    expect(forecast.points.first.isEstimate, isFalse);
    expect(forecast.points[1].balance, 2500000);
    expect(forecast.points[1].isEstimate, isTrue);
    expect(forecast.points.last.balance, 3500000);
    expect(forecast.projectedBalance, 3500000);
    expect(forecast.historyLabel, contains('2026'));
  });

  test('transfers and the current month do not change the estimate', () {
    final forecast = buildForecast(
      transactions: [
        _entry(TransactionKind.transfer, 900000, DateTime(2026, 10, 5), id: 1),
        _entry(TransactionKind.income, 300000, DateTime(2026, 12, 2), id: 2),
      ],
      currentBalance: 100000,
      anchor: DateTime(2026, 12, 3),
    );

    expect(forecast.historyTransactionCount, 0);
    expect(forecast.averageIncome, 0);
    expect(forecast.monthlyNet, 0);
    expect(forecast.hasData, isFalse);
    expect(forecast.projectedBalance, 100000);
  });

  test('a month without activity still counts in the average', () {
    final forecast = buildForecast(
      transactions: [
        _entry(TransactionKind.expense, 900000, DateTime(2026, 9, 5), id: 1),
      ],
      currentBalance: 1500000,
      anchor: DateTime(2026, 12, 3),
    );

    // Three months of history, so the single month is spread over three.
    expect(forecast.averageExpense, 300000);
    expect(forecast.monthlyNet, -300000);
    expect(forecast.points.last.balance, 1500000 - 900000);
  });
}
