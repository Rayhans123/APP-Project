import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/balance.dart';
import 'package:keuangan/core/db/database.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.seedDefaultCategories();
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> createWallet(String name, {int initialBalance = 0}) {
    return db.createWallet(
      WalletsCompanion.insert(
        name: name,
        type: WalletType.cash,
        initialBalance: Value(initialBalance),
      ),
    );
  }

  Future<Category> category(String name) async {
    final categories = await db.watchCategories().first;
    return categories.firstWhere((c) => c.name == name);
  }

  test('seeds default categories exactly once', () async {
    expect(await db.countCategories(), 13);
    await db.seedDefaultCategories();
    expect(await db.countCategories(), 13);
  });

  test('stores transactions and filters history by kind and search', () async {
    final walletId = await createWallet('Dompet Utama', initialBalance: 100000);
    final food = await category('Makanan');
    final salary = await category('Gaji');

    await db.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.income,
        amount: 50000,
        walletId: walletId,
        categoryId: Value(salary.id),
        date: DateTime(2026, 11, 25),
        note: const Value('gaji november'),
      ),
    );
    await db.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.expense,
        amount: 25000,
        walletId: walletId,
        categoryId: Value(food.id),
        date: DateTime(2026, 11, 26),
        note: const Value('makan siang'),
      ),
    );

    final all = await db.watchTransactions(const TransactionFilter()).first;
    expect(all.length, 2);
    // Newest first.
    expect(all.first.entry.note, 'makan siang');
    expect(all.first.category?.name, 'Makanan');

    final incomeOnly = await db
        .watchTransactions(
          const TransactionFilter(kind: TransactionKind.income),
        )
        .first;
    expect(incomeOnly.length, 1);

    final search = await db
        .watchTransactions(const TransactionFilter(search: 'gaji'))
        .first;
    expect(search.length, 1);
    expect(search.single.entry.amount, 50000);

    final balances = computeWalletBalances(
      await db.getWallets(),
      all.map((item) => item.entry),
    );
    expect(balances.single.balance, 125000);
  });

  test('transfer moves balance and shows in both wallets', () async {
    final a = await createWallet('Dompet A', initialBalance: 200000);
    final b = await createWallet('Dompet B', initialBalance: 10000);

    await db.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.transfer,
        amount: 40000,
        walletId: a,
        toWalletId: Value(b),
        date: DateTime(2026, 11, 25),
      ),
    );

    final all = await db.watchTransactions(const TransactionFilter()).first;
    final balances = computeWalletBalances(
      await db.getWallets(),
      all.map((item) => item.entry),
    );
    expect(balances[0].balance, 160000);
    expect(balances[1].balance, 50000);

    // Visible in the history of both wallets.
    final walletA = await db
        .watchTransactions(TransactionFilter(walletId: a))
        .first;
    final walletB = await db
        .watchTransactions(TransactionFilter(walletId: b))
        .first;
    expect(walletA.length, 1);
    expect(walletB.length, 1);

    // Not counted as income or expense.
    final income = await db
        .watchTransactions(
          const TransactionFilter(kind: TransactionKind.income),
        )
        .first;
    final expense = await db
        .watchTransactions(
          const TransactionFilter(kind: TransactionKind.expense),
        )
        .first;
    expect(income, isEmpty);
    expect(expense, isEmpty);
  });

  test('deleting a transaction removes it from history and balance', () async {
    final walletId = await createWallet('Dompet Utama', initialBalance: 100000);
    final food = await category('Makanan');
    final id = await db.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.expense,
        amount: 30000,
        walletId: walletId,
        categoryId: Value(food.id),
        date: DateTime(2026, 11, 25),
      ),
    );

    await db.deleteTransaction(id);

    final all = await db.watchTransactions(const TransactionFilter()).first;
    expect(all, isEmpty);
    expect(
      computeWalletBalances(await db.getWallets(), const []).single.balance,
      100000,
    );
  });

  test('stores budgets and savings goals with their contributions', () async {
    final food = await category('Makanan');
    final budgetId = await db.createBudget(
      BudgetsCompanion.insert(
        categoryId: food.id,
        amount: 300000,
        period: BudgetPeriod.monthly,
        startDate: DateTime(2026, 11, 1),
      ),
    );

    final goalId = await db.createSavingsGoal(
      SavingsGoalsCompanion.insert(name: 'Dana darurat', targetAmount: 1000000),
    );
    await db.addContribution(
      SavingsContributionsCompanion.insert(
        goalId: goalId,
        amount: 250000,
        date: DateTime(2026, 11, 10),
      ),
    );

    expect((await db.watchBudgets().first).single.id, budgetId);
    expect((await db.watchSavingsGoals().first).single.name, 'Dana darurat');
    expect((await db.watchContributions().first).single.amount, 250000);

    await db.setBudgetArchived(budgetId, true);
    expect(await db.watchBudgets().first, isEmpty);
    expect((await db.watchBudgets(includeArchived: true).first).length, 1);

    // Deleting a goal removes its contributions but keeps budgets.
    await db.deleteSavingsGoal(goalId);
    expect(await db.watchContributions().first, isEmpty);
    expect(await db.watchSavingsGoals(includeArchived: true).first, isEmpty);
    expect((await db.watchBudgets(includeArchived: true).first).length, 1);
  });

  test('upgrades a version 1 database with the planning tables', () async {
    final directory = await Directory.systemTemp.createTemp('keuangan_test');
    final file = File('${directory.path}/keuangan.sqlite');
    addTearDown(() async {
      if (directory.existsSync()) await directory.delete(recursive: true);
    });

    // Build a database with the version 1 schema (no later tables).
    final original = AppDatabase(NativeDatabase(file));
    await original.seedDefaultCategories();
    await original.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet Lama',
        type: WalletType.cash,
        initialBalance: const Value(150000),
      ),
    );
    await original.customStatement('DROP TABLE recurring_transactions');
    await original.customStatement('DROP TABLE savings_contributions');
    await original.customStatement('DROP TABLE savings_goals');
    await original.customStatement('DROP TABLE budgets');
    await original.customStatement('DROP TABLE tag_rules');
    await original.customStatement('DROP TABLE debt_payments');
    await original.customStatement('DROP TABLE debts');
    await original.customStatement('DROP TABLE investments');
    await original.customStatement('DROP TABLE household_members');
    await original.customStatement(
      'ALTER TABLE transaction_entries DROP COLUMN tags',
    );
    await original.customStatement(
      'ALTER TABLE transaction_entries DROP COLUMN attachment_path',
    );
    await original.customStatement(
      'ALTER TABLE transaction_entries DROP COLUMN member_id',
    );
    await original.customStatement('ALTER TABLE wallets DROP COLUMN icon_key');
    await original.customStatement(
      'ALTER TABLE wallets DROP COLUMN currency_code',
    );
    await original.customStatement('PRAGMA user_version = 1');
    await original.close();

    final upgraded = AppDatabase(NativeDatabase(file));
    addTearDown(upgraded.close);

    // Existing data survives the migration.
    expect((await upgraded.getWallets()).single.name, 'Dompet Lama');
    expect(await upgraded.countCategories(), 13);

    // The new tables exist and can be used.
    final categories = await upgraded.watchCategories().first;
    final food = categories.firstWhere((c) => c.name == 'Makanan');
    final budgetId = await upgraded.createBudget(
      BudgetsCompanion.insert(
        categoryId: food.id,
        amount: 200000,
        period: BudgetPeriod.monthly,
        startDate: DateTime(2026, 12, 1),
      ),
    );
    final goalId = await upgraded.createSavingsGoal(
      SavingsGoalsCompanion.insert(name: 'Liburan', targetAmount: 500000),
    );
    await upgraded.addContribution(
      SavingsContributionsCompanion.insert(
        goalId: goalId,
        amount: 100000,
        date: DateTime(2026, 12, 2),
      ),
    );
    await upgraded.createRecurring(
      RecurringTransactionsCompanion.insert(
        kind: TransactionKind.expense,
        amount: 25000,
        walletId: (await upgraded.getWallets()).single.id,
        categoryId: Value(food.id),
        frequency: RecurrenceFrequency.weekly,
        startDate: DateTime(2026, 12, 1),
        nextDueDate: DateTime(2026, 12, 1),
      ),
    );

    expect((await upgraded.watchBudgets().first).single.id, budgetId);
    expect((await upgraded.watchContributions().first).single.goalId, goalId);
    expect(
      (await upgraded.watchRecurringTransactions().first).single.frequency,
      RecurrenceFrequency.weekly,
    );

    final version = await upgraded
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.data.values.first, 8);
  });
}
