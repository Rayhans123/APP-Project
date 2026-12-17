import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/backup.dart';
import 'package:keuangan/core/db/database.dart';

void main() {
  test('export and restore keeps every table and new transaction fields',
      () async {
    final source = AppDatabase(NativeDatabase.memory());
    final target = AppDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    addTearDown(target.close);

    final walletId = await source.createWallet(
      WalletsCompanion.insert(
        name: 'Rekening USD',
        type: WalletType.bank,
        initialBalance: const Value(1000),
        currencyCode: const Value('USD'),
      ),
    );
    final memberId = await source.createHouseholdMember(
      HouseholdMembersCompanion.insert(name: 'Ani'),
    );
    final categoryId = await source.createCategory(
      CategoriesCompanion.insert(
        name: 'Makanan',
        kind: TransactionKind.expense,
      ),
    );
    await source.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.expense,
        amount: 25,
        walletId: walletId,
        categoryId: Value(categoryId),
        date: DateTime(2026, 12, 1),
        note: const Value('kopi'),
        attachmentPath: const Value('/tmp/receipt.jpg'),
        memberId: Value(memberId),
      ),
    );
    final debtId = await source.createDebt(
      DebtsCompanion.insert(
        name: 'Pinjaman',
        kind: DebtKind.payable,
        amount: 100000,
        dueDate: Value(DateTime(2027, 1, 1)),
      ),
    );
    await source.addDebtPayment(
      DebtPaymentsCompanion.insert(
        debtId: debtId,
        amount: 25000,
        date: DateTime(2026, 12, 2),
      ),
    );
    await source.createInvestment(
      InvestmentsCompanion.insert(
        name: 'Reksa Dana',
        type: InvestmentType.mutualFund,
        investedAmount: 500000,
        currentValue: 550000,
      ),
    );

    final json = await BackupService(source).exportJson();
    final restored = await BackupService(target).restoreFromString(json);
    expect(restored, isTrue);

    final wallets = await target.getWallets();
    expect(wallets.single.name, 'Rekening USD');
    expect(wallets.single.currencyCode, 'USD');

    final transactions = await target
        .watchTransactions(const TransactionFilter())
        .first;
    expect(transactions.single.entry.attachmentPath, '/tmp/receipt.jpg');
    expect(transactions.single.entry.memberId, memberId);
    expect(transactions.single.entry.note, 'kopi');

    expect((await target.watchDebts().first).single.amount, 100000);
    expect((await target.watchDebtPayments().first).single.amount, 25000);
    expect(
      (await target.watchInvestments().first).single.currentValue,
      550000,
    );
    expect((await target.watchHouseholdMembers().first).single.name, 'Ani');
  });

  test('rejects invalid or unsupported backup data', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final service = BackupService(db);

    expect(await service.restoreFromString('not json'), isFalse);
    expect(
      await service.restoreData({'version': 999, 'wallets': <Object>[]}),
      isFalse,
    );
  });
}
