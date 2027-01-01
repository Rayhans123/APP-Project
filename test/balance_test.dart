import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/balance.dart';
import 'package:keuangan/core/currencies.dart';
import 'package:keuangan/core/db/database.dart';

Wallet _wallet(int id, {int initialBalance = 0}) => Wallet(
  id: id,
  name: 'Dompet $id',
  type: WalletType.cash,
  initialBalance: initialBalance,
  currencyCode: 'IDR',
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

TransactionEntry _entry(
  TransactionKind kind,
  int amount, {
  required int walletId,
  int? toWalletId,
  int id = 1,
}) => TransactionEntry(
  id: id,
  kind: kind,
  amount: amount,
  walletId: walletId,
  toWalletId: toWalletId,
  date: DateTime(2026, 11, 25),
  note: '',
  tags: '',
  attachmentPath: '',
  createdAt: DateTime(2026, 11, 25),
);

void main() {
  test('income adds and expense subtracts from the wallet balance', () {
    final wallets = [
      _wallet(1, initialBalance: 100000),
      _wallet(2, initialBalance: 50000),
    ];
    final entries = [
      _entry(TransactionKind.income, 50000, walletId: 1),
      _entry(TransactionKind.expense, 30000, walletId: 1),
    ];

    final balances = computeWalletBalances(wallets, entries);

    expect(balances[0].balance, 120000);
    expect(balances[1].balance, 50000);
  });

  test('transfer moves balance between wallets without changing the total', () {
    final wallets = [
      _wallet(1, initialBalance: 200000),
      _wallet(2, initialBalance: 10000),
    ];
    final entries = [
      _entry(TransactionKind.transfer, 40000, walletId: 1, toWalletId: 2),
    ];

    final balances = computeWalletBalances(wallets, entries);

    expect(balances[0].balance, 160000);
    expect(balances[1].balance, 50000);
    expect(balances.fold<int>(0, (sum, item) => sum + item.balance), 210000);
  });

  test(
    'expense can drive a wallet balance negative and is reported as such',
    () {
      final wallets = [_wallet(1, initialBalance: 10000)];
      final entries = [_entry(TransactionKind.expense, 25000, walletId: 1)];

      expect(computeWalletBalances(wallets, entries).single.balance, -15000);
    },
  );

  test('total balance converts every wallet into the global currency', () {
    final wallets = [
      _wallet(1, initialBalance: 100000),
      Wallet(
        id: 2,
        name: 'USD',
        type: WalletType.bank,
        initialBalance: 10,
        currencyCode: 'USD',
        archived: false,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];
    final balances = computeWalletBalances(wallets, const []);
    final rates = fallbackRatesFor('IDR');
    final total = computeTotalBalance(
      balances,
      (amount, code) => toPrimaryAmount(
        amount: amount,
        code: code,
        primary: 'IDR',
        rates: rates,
      ),
    );

    // 10 USD at the built-in IDR rate plus 100.000 IDR.
    expect(
      total,
      100000 + (10 * fallbackRate(code: 'USD', primary: 'IDR')!).round(),
    );
  });
}
