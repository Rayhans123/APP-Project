import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/household.dart';
import 'package:keuangan/core/investments.dart';

void main() {
  test('computes gain, return ratio and summary for investments', () {
    final items = [
      Investment(
        id: 1,
        name: 'Saham A',
        type: InvestmentType.stock,
        investedAmount: 1000000,
        currentValue: 1250000,
        currencyCode: 'IDR',
        note: '',
        archived: false,
        createdAt: DateTime(2026, 1, 1),
      ),
      Investment(
        id: 2,
        name: 'Kripto B',
        type: InvestmentType.crypto,
        investedAmount: 500000,
        currentValue: 400000,
        currencyCode: 'IDR',
        note: '',
        archived: false,
        createdAt: DateTime(2026, 1, 1),
      ),
      Investment(
        id: 3,
        name: 'Arsip',
        type: InvestmentType.other,
        investedAmount: 100,
        currentValue: 200,
        currencyCode: 'IDR',
        note: '',
        archived: true,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final first = InvestmentProgress(items[0]);
    expect(first.gain, 250000);
    expect(first.returnPercent, 25);
    expect(first.isGain, isTrue);

    final second = InvestmentProgress(items[1]);
    expect(second.gain, -100000);
    expect(second.returnPercent, -20);
    expect(second.isGain, isFalse);

    final summary = summarizeInvestments(items);
    expect(summary.totalInvested, 1500000);
    expect(summary.totalValue, 1650000);
    expect(summary.gain, 150000);
    expect(summary.returnPercent, 10);
  });

  test('summarizes household spending per member for the month', () {
    final wallet = Wallet(
      id: 1,
      name: 'Dompet',
      type: WalletType.cash,
      initialBalance: 0,
      currencyCode: 'IDR',
      archived: false,
      createdAt: DateTime(2026, 1, 1),
    );
    TransactionDetails entry(
      int id,
      TransactionKind kind,
      int amount,
      DateTime date, {
      int? memberId,
    }) => TransactionDetails(
      entry: TransactionEntry(
        id: id,
        kind: kind,
        amount: amount,
        walletId: 1,
        memberId: memberId,
        date: date,
        note: '',
        tags: '',
        attachmentPath: '',
        createdAt: date,
      ),
      wallet: wallet,
    );

    final members = [
      HouseholdMember(
        id: 1,
        name: 'Ani',
        colorValue: null,
        archived: false,
        createdAt: DateTime(2026, 1, 1),
      ),
      HouseholdMember(
        id: 2,
        name: 'Budi',
        colorValue: null,
        archived: false,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];
    final transactions = [
      entry(1, TransactionKind.expense, 50000, DateTime(2026, 12, 1), memberId: 1),
      entry(2, TransactionKind.expense, 30000, DateTime(2026, 12, 2), memberId: 2),
      entry(3, TransactionKind.expense, 20000, DateTime(2026, 12, 2)),
      entry(4, TransactionKind.income, 100000, DateTime(2026, 12, 3), memberId: 1),
      // Other month must be ignored.
      entry(5, TransactionKind.expense, 99999, DateTime(2026, 11, 1), memberId: 1),
      // Transfers must never count.
      entry(6, TransactionKind.transfer, 40000, DateTime(2026, 12, 4), memberId: 1),
    ];

    final summary = summarizeHousehold(
      members: members,
      transactions: transactions,
      anchor: DateTime(2026, 12, 15),
    );

    expect(summary.totalSpent, 100000);
    // Sorted by spending: Ani (50k), Budi (30k), unassigned (20k).
    expect(summary.perMember.length, 3);
    expect(summary.perMember[0].member?.name, 'Ani');
    expect(summary.perMember[0].spent, 50000);
    expect(summary.perMember[0].income, 100000);
    expect(summary.perMember[1].member?.name, 'Budi');
    expect(summary.perMember[1].spent, 30000);
    expect(summary.perMember[2].member, isNull);
    expect(summary.perMember[2].spent, 20000);
  });
}
