import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/balance.dart';
import 'package:keuangan/core/csv_import.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/debts.dart';
import 'package:keuangan/core/investments.dart';
import 'package:keuangan/core/planning.dart';
import 'package:keuangan/core/splits.dart';
import 'package:keuangan/core/tag_rules.dart';

void main() {
  final date = DateTime(2026, 2, 10);

  TransactionDetails tx(
    int amount, {
    required DateTime when,
    int categoryId = 1,
    String currency = 'IDR',
  }) => TransactionDetails(
    entry: TransactionEntry(
      id: 1,
      kind: TransactionKind.expense,
      amount: amount,
      walletId: 1,
      toWalletId: null,
      categoryId: categoryId,
      date: when,
      note: '',
      tags: '',
      attachmentPath: '',
      memberId: null,
      createdAt: when,
    ),
    wallet: Wallet(
      id: 1,
      name: 'Dompet',
      type: WalletType.cash,
      iconKey: null,
      initialBalance: 0,
      colorValue: null,
      currencyCode: currency,
      archived: false,
      createdAt: when,
    ),
  );

  test('currency per feature is converted for summaries', () {
    int usdToIdr(int amount, String code) =>
        code == 'USD' ? amount * 16000 : amount;

    final debt = Debt(
      id: 1,
      name: 'Pinjaman',
      kind: DebtKind.receivable,
      amount: 100,
      currencyCode: 'USD',
      dueDate: null,
      note: '',
      archived: false,
      createdAt: date,
    );
    expect(
      summarizeDebts(
        computeDebtProgress(debts: [debt], payments: const []),
        converter: usdToIdr,
      ).receivable,
      1600000,
    );

    final investment = Investment(
      id: 1,
      name: 'Saham',
      type: InvestmentType.stock,
      investedAmount: 10,
      currentValue: 15,
      currencyCode: 'USD',
      note: '',
      archived: false,
      createdAt: date,
    );
    final summary = summarizeInvestments(
      [investment],
      converter: usdToIdr,
    );
    expect(summary.totalInvested, 160000);
    expect(summary.totalValue, 240000);

    final budget = Budget(
      id: 1,
      categoryId: 1,
      amount: 100,
      currencyCode: 'USD',
      rollover: false,
      period: BudgetPeriod.monthly,
      tag: '',
      startDate: DateTime(2026, 1, 1),
      endDate: null,
      archived: false,
      createdAt: date,
    );
    final progress = computeBudgetProgress(
      budgets: [budget],
      categories: const [],
      transactions: [tx(160000, when: date)],
      anchor: date,
      converter: usdToIdr,
    ).single;
    expect(progress.limit, 1600000);
    expect(progress.spent, 160000);

    final goal = SavingsGoal(
      id: 1,
      name: 'Liburan',
      targetAmount: 100,
      initialAmount: 20,
      currencyCode: 'USD',
      deadline: null,
      note: '',
      archived: false,
      createdAt: date,
    );
    final savings = computeSavingsProgress(
      goals: [goal],
      contributions: const [],
    );
    expect(totalSaved(savings, converter: usdToIdr), 320000);
    expect(totalTarget(savings, converter: usdToIdr), 1600000);
  });

  test('budget rollover carries unused amount from earlier periods', () {
    final budget = Budget(
      id: 1,
      categoryId: 1,
      amount: 300000,
      currencyCode: 'IDR',
      rollover: true,
      period: BudgetPeriod.monthly,
      tag: '',
      startDate: DateTime(2026, 1, 1),
      endDate: null,
      archived: false,
      createdAt: DateTime(2026, 1, 1),
    );
    final progress = computeBudgetProgress(
      budgets: [budget],
      categories: const [],
      transactions: [
        tx(100000, when: DateTime(2026, 1, 15)),
        tx(50000, when: DateTime(2026, 2, 5)),
      ],
      anchor: date,
    ).single;
    expect(progress.rolloverAmount, 200000);
    expect(progress.limit, 500000);
    expect(progress.spent, 50000);
  });

  test('CSV preset skips preamble and reads DB/CR markers', () {
    const content = 'BCA Rekening Koran\n'
        'Periode: Februari 2026\n'
        'Tanggal Transaksi;Keterangan;Mutasi\n'
        '01/02/2026;Indomaret;50000 DB\n'
        '02/02/2026;Gaji;100000 CR\n';
    final rows = CsvImportServiceTest.parse(content);
    final header = findCsvHeader(rows)!;
    expect(header.index, 2);
    expect(detectCsvPreset(content), 'BCA');
    final parsed = readCsvRows(
      [rows[header.index], ...rows.skip(header.index + 1)],
      header.layout,
    );
    expect(parsed, hasLength(2));
    expect(parsed[0].kind, TransactionKind.expense);
    expect(parsed[1].kind, TransactionKind.income);
    expect(parsed[0].amount, 50000);
  });

  test('category rule matches note and kind', () {
    final categories = [
      Category(
        id: 1,
        name: 'Belanja',
        kind: TransactionKind.expense,
        iconKey: 'shopping',
        colorValue: null,
        archived: false,
      ),
      Category(
        id: 2,
        name: 'Gaji',
        kind: TransactionKind.income,
        iconKey: 'salary',
        colorValue: null,
        archived: false,
      ),
    ];
    final rules = [
      CategoryRule(
        id: 1,
        pattern: 'indomaret',
        categoryId: 1,
        active: true,
        createdAt: date,
      ),
      CategoryRule(
        id: 2,
        pattern: 'gaji',
        categoryId: 2,
        active: true,
        createdAt: date,
      ),
    ];
    expect(
      categoryFromRules(
        note: 'Belanja di INDOMARET',
        kind: TransactionKind.expense,
        rules: rules,
        categories: categories,
      ),
      1,
    );
    expect(
      categoryFromRules(
        note: 'gaji bulanan',
        kind: TransactionKind.expense,
        rules: rules,
        categories: categories,
      ),
      isNull,
    );
  });

  test('split bills compute member balances and even shares', () {
    expect(evenShares(1000, 3), [334, 333, 333]);
    final bills = [
      HouseholdSplitBill(
        id: 1,
        title: 'Makan',
        totalAmount: 300,
        payerMemberId: 1,
        date: date,
        note: '',
        archived: false,
        createdAt: date,
      ),
    ];
    final shares = [
      HouseholdSplitShare(
        id: 1,
        splitBillId: 1,
        memberId: 1,
        amount: 100,
        settled: false,
      ),
      HouseholdSplitShare(
        id: 2,
        splitBillId: 1,
        memberId: 2,
        amount: 100,
        settled: false,
      ),
      HouseholdSplitShare(
        id: 3,
        splitBillId: 1,
        memberId: 3,
        amount: 100,
        settled: true,
      ),
    ];
    final balances = computeSplitBalances(bills, shares);
    final byMember = {for (final b in balances) b.memberId: b.net};
    expect(byMember[1], 200);
    expect(byMember[2], -100);
    expect(byMember.containsKey(3), isFalse);
  });

  test('savings contribution moves wallet balance and can be undone', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final sourceId = await db.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet',
        type: WalletType.cash,
        initialBalance: const Value(1000000),
      ),
    );
    final goalId = await db.createSavingsGoal(
      SavingsGoalsCompanion.insert(name: 'Dana darurat', targetAmount: 500000),
    );
    await db.contributeToSavings(
      goalId: goalId,
      amount: 250000,
      date: date,
      walletId: sourceId,
    );

    var wallets = await db.getWallets();
    var entries = await db.watchTransactions(const TransactionFilter()).first;
    var balances = computeWalletBalances(
      wallets,
      entries.map((item) => item.entry),
    );
    final byName = {for (final b in balances) b.wallet.name: b.balance};
    expect(byName['Dompet'], 750000);
    expect(byName['Tabungan Target'], 250000);

    final contribution =
        (await db.watchContributions().first).single;
    expect(contribution.entryId, isNotNull);
    await db.deleteContribution(contribution.id);
    wallets = await db.getWallets();
    entries = await db.watchTransactions(const TransactionFilter()).first;
    balances = computeWalletBalances(
      wallets,
      entries.map((item) => item.entry),
    );
    expect(balances.firstWhere((b) => b.wallet.id == sourceId).balance, 1000000);
    expect(entries, isEmpty);
  });
}

/// Small helper to decode CSV the same way the importer does in tests.
class CsvImportServiceTest {
  static List<List<dynamic>> parse(String content) {
    // Manual split is enough for the simple semicolon fixture above.
    return content
        .trim()
        .split('\n')
        .map((line) => line.split(';').map((cell) => cell.trim()).toList())
        .toList();
  }
}
