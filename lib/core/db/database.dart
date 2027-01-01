import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

enum TransactionKind { income, expense, transfer }

enum WalletType { cash, bank, ewallet, savings, other }

/// A debt the user owes (payable) or is owed (receivable).
enum DebtKind { receivable, payable }

/// Category of an investment holding.
enum InvestmentType { stock, mutualFund, crypto, gold, deposit, other }

/// Recurrence of a category budget.
enum BudgetPeriod { weekly, monthly, yearly }

/// How often a recurring entry is created.
enum RecurrenceFrequency { daily, weekly, monthly, yearly }

class Wallets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get type => intEnum<WalletType>()();
  TextColumn get iconKey => text().nullable()();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  IntColumn get colorValue => integer().nullable()();

  /// ISO currency code of the wallet balance, e.g. `IDR` or `USD`.
  TextColumn get currencyCode => text().withDefault(const Constant('IDR'))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get kind => intEnum<TransactionKind>()();
  TextColumn get iconKey => text().withDefault(const Constant('food'))();
  IntColumn get colorValue => integer().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

class TransactionEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get kind => intEnum<TransactionKind>()();
  IntColumn get amount => integer()();
  IntColumn get walletId => integer().references(Wallets, #id)();
  IntColumn get toWalletId => integer().nullable().references(Wallets, #id)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get tags => text().withDefault(const Constant(''))();

  /// Local file path of a receipt photo, or an empty string when none.
  TextColumn get attachmentPath => text().withDefault(const Constant(''))();

  /// Household member who recorded the transaction, when set.
  IntColumn get memberId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Money the user owes or is owed. The remaining amount is the original
/// [amount] minus every payment in [DebtPayments].
class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get kind => intEnum<DebtKind>()();
  IntColumn get amount => integer()();
  TextColumn get currencyCode => text().withDefault(const Constant('IDR'))();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// One payment towards a debt.
class DebtPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get debtId =>
      integer().references(Debts, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// An investment holding: money put in versus its current market value.
class Investments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get type => intEnum<InvestmentType>()();
  IntColumn get investedAmount => integer()();
  IntColumn get currentValue => integer()();
  TextColumn get currencyCode => text().withDefault(const Constant('IDR'))();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// A person in the household whose transactions feed the shared budgets.
class HouseholdMembers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get colorValue => integer().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Spending limit for one category, evaluated per [BudgetPeriod].
/// When [tag] is not empty the budget only counts transactions that carry
/// that tag, which allows a sub-budget inside one category.
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get amount => integer()();
  TextColumn get currencyCode => text().withDefault(const Constant('IDR'))();
  BoolColumn get rollover => boolean().withDefault(const Constant(false))();
  IntColumn get period => intEnum<BudgetPeriod>()();
  TextColumn get tag => text().withDefault(const Constant(''))();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Savings target. Progress is the initial amount plus every contribution.
class SavingsGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get targetAmount => integer()();
  IntColumn get initialAmount => integer().withDefault(const Constant(0))();
  TextColumn get currencyCode => text().withDefault(const Constant('IDR'))();
  DateTimeColumn get deadline => dateTime().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Money set aside for a goal. Contributions are records, never income, so
/// moving money that already belongs to the user is not counted twice.
class SavingsContributions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId =>
      integer().references(SavingsGoals, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()();
  IntColumn get walletId => integer().nullable()();
  IntColumn get entryId => integer().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Schedule used to create an income or expense entry periodically.
class RecurringTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get kind => intEnum<TransactionKind>()();
  IntColumn get amount => integer()();
  IntColumn get walletId => integer().references(Wallets, #id)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get frequency => intEnum<RecurrenceFrequency>()();

  /// First occurrence, kept for reference after the schedule advances.
  DateTimeColumn get startDate => dateTime()();

  /// Next occurrence that has not been posted yet.
  DateTimeColumn get nextDueDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Gives a tag to new transactions automatically when their note matches
/// [pattern] (case-insensitive).
class TagRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get pattern => text().withLength(min: 1, max: 60)();
  TextColumn get tag => text().withLength(min: 1, max: 30)();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Gives a category automatically when the note matches [pattern].
class CategoryRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get pattern => text().withLength(min: 1, max: 60)();
  IntColumn get categoryId => integer().references(Categories, #id)();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// A shared bill split between household members.
class HouseholdSplitBills extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 80)();
  IntColumn get totalAmount => integer()();
  IntColumn get payerMemberId => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// One member's share of a split bill. [settled] means it has been paid back.
class HouseholdSplitShares extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get splitBillId =>
      integer().references(HouseholdSplitBills, #id, onDelete: KeyAction.cascade)();
  IntColumn get memberId => integer()();
  IntColumn get amount => integer()();
  BoolColumn get settled => boolean().withDefault(const Constant(false))();
}

/// A saved transaction used as a quick-entry template.
class TransactionTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get kind => intEnum<TransactionKind>()();
  IntColumn get amount => integer()();
  IntColumn get walletId => integer().nullable().references(Wallets, #id)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get tags => text().withDefault(const Constant(''))();
  IntColumn get memberId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Filter used by the transaction history screen.
class TransactionFilter {
  const TransactionFilter({
    this.kind,
    this.walletId,
    this.categoryId,
    this.from,
    this.to,
    this.search = '',
  });

  final TransactionKind? kind;
  final int? walletId;
  final int? categoryId;
  final DateTime? from;
  final DateTime? to;
  final String search;

  bool get isEmpty =>
      kind == null &&
      walletId == null &&
      categoryId == null &&
      from == null &&
      to == null &&
      search.trim().isEmpty;

  TransactionFilter copyWith({
    TransactionKind? kind,
    int? walletId,
    int? categoryId,
    DateTime? from,
    DateTime? to,
    String? search,
    bool clearKind = false,
    bool clearWallet = false,
    bool clearCategory = false,
    bool clearRange = false,
  }) {
    return TransactionFilter(
      kind: clearKind ? null : (kind ?? this.kind),
      walletId: clearWallet ? null : (walletId ?? this.walletId),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      from: clearRange ? null : (from ?? this.from),
      to: clearRange ? null : (to ?? this.to),
      search: search ?? this.search,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TransactionFilter &&
      other.kind == kind &&
      other.walletId == walletId &&
      other.categoryId == categoryId &&
      other.from == from &&
      other.to == to &&
      other.search == search;

  @override
  int get hashCode => Object.hash(kind, walletId, categoryId, from, to, search);
}

class TransactionDetails {
  const TransactionDetails({
    required this.entry,
    required this.wallet,
    this.category,
    this.toWallet,
  });

  final TransactionEntry entry;
  final Wallet wallet;
  final Category? category;
  final Wallet? toWallet;

  bool get isTransfer => entry.kind == TransactionKind.transfer;
}

class WalletBalance {
  const WalletBalance({required this.wallet, required this.balance});

  final Wallet wallet;
  final int balance;
}

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    TransactionEntries,
    Budgets,
    SavingsGoals,
    SavingsContributions,
    RecurringTransactions,
    TagRules,
    Debts,
    DebtPayments,
    Investments,
    HouseholdMembers,
    CategoryRules,
    HouseholdSplitBills,
    HouseholdSplitShares,
    TransactionTemplates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  static QueryExecutor _open() => driftDatabase(
    name: 'keuangan',
    // Files are copied into web/ so the same app runs in a browser.
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.dart.js'),
    ),
  );

  @override
  int get schemaVersion => 9;

  /// Indexes used by wallet balances and the transaction history filters.
  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transaction_entries_date '
      'ON transaction_entries(date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transaction_entries_wallet '
      'ON transaction_entries(wallet_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transaction_entries_to_wallet '
      'ON transaction_entries(to_wallet_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transaction_entries_category '
      'ON transaction_entries(category_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transaction_entries_kind '
      'ON transaction_entries(kind)',
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(budgets);
        await m.createTable(savingsGoals);
        await m.createTable(savingsContributions);
      }
      if (from < 3) {
        await m.createTable(recurringTransactions);
      }
      if (from < 4) {
        await m.addColumn(transactionEntries, transactionEntries.tags);
      }
      if (from < 5) {
        // A database older than 2 got its budgets table above, already with the
        // tag column, so the column is only added for later versions.
        if (from >= 2) {
          await m.addColumn(budgets, budgets.tag);
        }
        await m.createTable(tagRules);
      }
      if (from < 6) {
        await m.addColumn(wallets, wallets.iconKey);
      }
      if (from < 7) {
        await _createIndexes();
      }
      if (from < 8) {
        await m.createTable(debts);
        await m.createTable(debtPayments);
        await m.createTable(investments);
        await m.createTable(householdMembers);
        await m.addColumn(wallets, wallets.currencyCode);
        await m.addColumn(
          transactionEntries,
          transactionEntries.attachmentPath,
        );
        await m.addColumn(transactionEntries, transactionEntries.memberId);
      }
      if (from < 9) {
        // Tables created earlier in this upgrade already use the new schema.
        if (from >= 8) {
          await m.addColumn(debts, debts.currencyCode);
          await m.addColumn(investments, investments.currencyCode);
        }
        if (from >= 2) {
          await m.addColumn(budgets, budgets.currencyCode);
          await m.addColumn(budgets, budgets.rollover);
          await m.addColumn(savingsGoals, savingsGoals.currencyCode);
          await m.addColumn(
            savingsContributions,
            savingsContributions.walletId,
          );
          await m.addColumn(
            savingsContributions,
            savingsContributions.entryId,
          );
        }
        await m.createTable(categoryRules);
        await m.createTable(householdSplitBills);
        await m.createTable(householdSplitShares);
        await m.createTable(transactionTemplates);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Stream<List<Wallet>> watchWallets({bool includeArchived = true}) {
    final query = select(wallets)
      ..where(
        (w) =>
            includeArchived ? const Constant(true) : w.archived.equals(false),
      )
      ..orderBy([(w) => OrderingTerm.asc(w.createdAt)]);
    return query.watch();
  }

  Future<List<Wallet>> getWallets({bool includeArchived = false}) async {
    final query = select(wallets)
      ..where(
        (w) =>
            includeArchived ? const Constant(true) : w.archived.equals(false),
      )
      ..orderBy([(w) => OrderingTerm.asc(w.createdAt)]);
    return query.get();
  }

  Future<int> createWallet(WalletsCompanion entry) =>
      into(wallets).insert(entry);

  Future<void> updateWallet(Wallet wallet) => update(wallets).replace(wallet);

  Future<void> setWalletArchived(int id, bool archived) =>
      (update(wallets)..where((w) => w.id.equals(id))).write(
        WalletsCompanion(archived: Value(archived)),
      );

  /// Deletes a wallet and every record that belongs to it: transactions,
  /// savings contributions linked to those transactions, recurring rules,
  /// and templates. Templates keep working with no wallet selected.
  Future<void> deleteWallet(int id) async {
    await transaction(() async {
      final entries = await (select(transactionEntries)..where(
            (t) => t.walletId.equals(id) | t.toWalletId.equals(id),
          ))
          .get();
      final entryIds = entries.map((e) => e.id).toList();
      if (entryIds.isNotEmpty) {
        await (delete(savingsContributions)..where(
              (c) => c.entryId.isIn(entryIds),
            ))
            .go();
      }
      await (delete(savingsContributions)..where((c) => c.walletId.equals(id)))
          .go();
      await (delete(transactionEntries)..where(
            (t) => t.walletId.equals(id) | t.toWalletId.equals(id),
          ))
          .go();
      await (delete(recurringTransactions)..where((r) => r.walletId.equals(id)))
          .go();
      await (update(transactionTemplates)..where((t) => t.walletId.equals(id)))
          .write(const TransactionTemplatesCompanion(walletId: Value(null)));
      await (delete(wallets)..where((w) => w.id.equals(id))).go();
    });
  }

  Stream<List<Category>> watchCategories({bool includeArchived = true}) {
    final query = select(categories)
      ..where(
        (c) =>
            includeArchived ? const Constant(true) : c.archived.equals(false),
      )
      ..orderBy([(c) => OrderingTerm.asc(c.id)]);
    return query.watch();
  }

  Future<int> createCategory(CategoriesCompanion entry) =>
      into(categories).insert(entry);

  Future<void> updateCategory(Category category) =>
      update(categories).replace(category);

  Future<void> setCategoryArchived(int id, bool archived) =>
      (update(categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(archived: Value(archived)),
      );

  Future<int> createTransaction(TransactionEntriesCompanion entry) =>
      into(transactionEntries).insert(entry);

  Future<void> updateTransaction(TransactionEntry entry) =>
      update(transactionEntries).replace(entry);

  Future<void> updateTransactionFields(
    int id,
    TransactionEntriesCompanion data,
  ) => (update(transactionEntries)..where((t) => t.id.equals(id))).write(data);

  Future<void> deleteTransaction(int id) =>
      (delete(transactionEntries)..where((t) => t.id.equals(id))).go();

  Stream<List<TransactionDetails>> watchTransactions(
    TransactionFilter filter, {
    int? limit,
  }) {
    final toWallet = alias(wallets, 'to_wallet');
    final query = select(transactionEntries).join([
      innerJoin(wallets, wallets.id.equalsExp(transactionEntries.walletId)),
      leftOuterJoin(
        categories,
        categories.id.equalsExp(transactionEntries.categoryId),
      ),
      leftOuterJoin(
        toWallet,
        toWallet.id.equalsExp(transactionEntries.toWalletId),
      ),
    ]);

    if (filter.kind != null) {
      query.where(transactionEntries.kind.equalsValue(filter.kind!));
    }
    if (filter.walletId != null) {
      query.where(
        transactionEntries.walletId.equals(filter.walletId!) |
            transactionEntries.toWalletId.equals(filter.walletId!),
      );
    }
    if (filter.categoryId != null) {
      query.where(transactionEntries.categoryId.equals(filter.categoryId!));
    }
    if (filter.from != null) {
      query.where(transactionEntries.date.isBiggerOrEqualValue(filter.from!));
    }
    if (filter.to != null) {
      // Inclusive end date.
      final end = DateTime(
        filter.to!.year,
        filter.to!.month,
        filter.to!.day,
      ).add(const Duration(days: 1));
      query.where(transactionEntries.date.isSmallerThanValue(end));
    }
    final search = filter.search.trim();
    if (search.isNotEmpty) {
      query.where(
        transactionEntries.note.contains(search) |
            transactionEntries.tags.contains(search) |
            wallets.name.contains(search) |
            categories.name.contains(search),
      );
    }

    query.orderBy([
      OrderingTerm.desc(transactionEntries.date),
      OrderingTerm.desc(transactionEntries.id),
    ]);
    if (limit != null) query.limit(limit);

    return query.watch().map(
      (rows) => rows.map((row) {
        return TransactionDetails(
          entry: row.readTable(transactionEntries),
          wallet: row.readTable(wallets),
          category: row.readTableOrNull(categories),
          toWallet: row.readTableOrNull(toWallet),
        );
      }).toList(),
    );
  }

  Future<TransactionDetails?> getTransactionDetails(int id) async {
    final toWallet = alias(wallets, 'to_wallet');
    final query = select(transactionEntries).join([
      innerJoin(wallets, wallets.id.equalsExp(transactionEntries.walletId)),
      leftOuterJoin(
        categories,
        categories.id.equalsExp(transactionEntries.categoryId),
      ),
      leftOuterJoin(
        toWallet,
        toWallet.id.equalsExp(transactionEntries.toWalletId),
      ),
    ])..where(transactionEntries.id.equals(id));

    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return TransactionDetails(
      entry: row.readTable(transactionEntries),
      wallet: row.readTable(wallets),
      category: row.readTableOrNull(categories),
      toWallet: row.readTableOrNull(toWallet),
    );
  }

  Stream<List<Budget>> watchBudgets({bool includeArchived = false}) {
    final query = select(budgets)
      ..where(
        (b) =>
            includeArchived ? const Constant(true) : b.archived.equals(false),
      )
      ..orderBy([(b) => OrderingTerm.asc(b.createdAt)]);
    return query.watch();
  }

  Future<int> createBudget(BudgetsCompanion entry) =>
      into(budgets).insert(entry);

  Future<void> updateBudget(Budget budget) => update(budgets).replace(budget);

  Future<void> deleteBudget(int id) =>
      (delete(budgets)..where((b) => b.id.equals(id))).go();

  Future<void> setBudgetArchived(int id, bool archived) =>
      (update(budgets)..where((b) => b.id.equals(id))).write(
        BudgetsCompanion(archived: Value(archived)),
      );

  Stream<List<SavingsGoal>> watchSavingsGoals({bool includeArchived = false}) {
    final query = select(savingsGoals)
      ..where(
        (g) =>
            includeArchived ? const Constant(true) : g.archived.equals(false),
      )
      ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]);
    return query.watch();
  }

  Future<int> createSavingsGoal(SavingsGoalsCompanion entry) =>
      into(savingsGoals).insert(entry);

  Future<void> updateSavingsGoal(SavingsGoal goal) =>
      update(savingsGoals).replace(goal);

  Future<void> deleteSavingsGoal(int id) async {
    await transaction(() async {
      final contributions = await (select(
        savingsContributions,
      )..where((c) => c.goalId.equals(id))).get();
      for (final item in contributions) {
        final entryId = item.entryId;
        if (entryId != null) {
          await (delete(
            transactionEntries,
          )..where((t) => t.id.equals(entryId))).go();
        }
      }
      await (delete(
        savingsContributions,
      )..where((c) => c.goalId.equals(id))).go();
      await (delete(savingsGoals)..where((g) => g.id.equals(id))).go();
    });
  }

  Future<void> setSavingsGoalArchived(int id, bool archived) =>
      (update(savingsGoals)..where((g) => g.id.equals(id))).write(
        SavingsGoalsCompanion(archived: Value(archived)),
      );

  Stream<List<SavingsContribution>> watchContributions() {
    final query = select(savingsContributions)
      ..orderBy([(c) => OrderingTerm.desc(c.date)]);
    return query.watch();
  }

  Future<int> addContribution(SavingsContributionsCompanion entry) =>
      into(savingsContributions).insert(entry);

  /// Adds a contribution. When [walletId] is set, the same amount is moved
  /// from that wallet into a dedicated savings wallet as a transfer, so wallet
  /// balances follow the saved money without counting it as an expense.
  Future<void> contributeToSavings({
    required int goalId,
    required int amount,
    required DateTime date,
    String note = '',
    int? walletId,
  }) async {
    await transaction(() async {
      int? entryId;
      if (walletId != null) {
        final source = await (select(
          wallets,
        )..where((w) => w.id.equals(walletId))).getSingle();
        final existing = await (select(wallets)
              ..where(
                (w) =>
                    w.name.equals('Tabungan Target') &
                    w.type.equalsValue(WalletType.savings) &
                    w.currencyCode.equals(source.currencyCode),
              )
              ..limit(1))
            .getSingleOrNull();
        final destinationId =
            existing?.id ??
            await into(wallets).insert(
              WalletsCompanion.insert(
                name: 'Tabungan Target',
                type: WalletType.savings,
                currencyCode: Value(source.currencyCode),
                iconKey: const Value('savings'),
              ),
            );
        entryId = await into(transactionEntries).insert(
          TransactionEntriesCompanion.insert(
            kind: TransactionKind.transfer,
            amount: amount,
            walletId: walletId,
            toWalletId: Value(destinationId),
            date: date,
            note: const Value('Setoran target tabungan'),
          ),
        );
      }
      await into(savingsContributions).insert(
        SavingsContributionsCompanion.insert(
          goalId: goalId,
          amount: amount,
          date: date,
          note: Value(note),
          walletId: Value(walletId),
          entryId: Value(entryId),
        ),
      );
    });
  }

  Future<void> deleteContribution(int id) async {
    await transaction(() async {
      final row = await (select(
        savingsContributions,
      )..where((c) => c.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      final entryId = row.entryId;
      if (entryId != null) {
        await (delete(
          transactionEntries,
        )..where((t) => t.id.equals(entryId))).go();
      }
      await (delete(
        savingsContributions,
      )..where((c) => c.id.equals(id))).go();
    });
  }

  Stream<List<RecurringTransaction>> watchRecurringTransactions({
    bool includeInactive = true,
  }) {
    final query = select(recurringTransactions)
      ..where(
        (r) => includeInactive ? const Constant(true) : r.active.equals(true),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.nextDueDate)]);
    return query.watch();
  }

  Future<int> createRecurring(RecurringTransactionsCompanion entry) =>
      into(recurringTransactions).insert(entry);

  Future<void> updateRecurring(RecurringTransaction rule) =>
      update(recurringTransactions).replace(rule);

  Future<void> setRecurringActive(int id, bool active) =>
      (update(recurringTransactions)..where((r) => r.id.equals(id))).write(
        RecurringTransactionsCompanion(active: Value(active)),
      );

  Future<void> deleteRecurring(int id) =>
      (delete(recurringTransactions)..where((r) => r.id.equals(id))).go();

  Stream<List<TagRule>> watchTagRules({bool includeInactive = true}) {
    final query = select(tagRules)
      ..where(
        (r) => includeInactive ? const Constant(true) : r.active.equals(true),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.id)]);
    return query.watch();
  }

  Future<List<TagRule>> getTagRules({bool includeInactive = false}) async {
    final query = select(tagRules)
      ..where(
        (r) => includeInactive ? const Constant(true) : r.active.equals(true),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.id)]);
    return query.get();
  }

  Future<int> createTagRule(TagRulesCompanion entry) =>
      into(tagRules).insert(entry);

  Future<void> updateTagRule(TagRule rule) => update(tagRules).replace(rule);

  Future<void> setTagRuleActive(int id, bool active) =>
      (update(tagRules)..where((r) => r.id.equals(id))).write(
        TagRulesCompanion(active: Value(active)),
      );

  Future<void> deleteTagRule(int id) =>
      (delete(tagRules)..where((r) => r.id.equals(id))).go();

  Stream<List<Debt>> watchDebts({bool includeArchived = false}) {
    final query = select(debts)
      ..where(
        (d) =>
            includeArchived ? const Constant(true) : d.archived.equals(false),
      )
      ..orderBy([(d) => OrderingTerm.asc(d.createdAt)]);
    return query.watch();
  }

  Future<int> createDebt(DebtsCompanion entry) => into(debts).insert(entry);

  Future<void> updateDebt(Debt debt) => update(debts).replace(debt);

  Future<void> deleteDebt(int id) async {
    await transaction(() async {
      await (delete(debtPayments)..where((p) => p.debtId.equals(id))).go();
      await (delete(debts)..where((d) => d.id.equals(id))).go();
    });
  }

  Future<void> setDebtArchived(int id, bool archived) =>
      (update(debts)..where((d) => d.id.equals(id))).write(
        DebtsCompanion(archived: Value(archived)),
      );

  Stream<List<DebtPayment>> watchDebtPayments({int? debtId}) {
    final query = select(debtPayments);
    if (debtId != null) {
      query.where((p) => p.debtId.equals(debtId));
    }
    query.orderBy([
      (p) => OrderingTerm.desc(p.date),
      (p) => OrderingTerm.desc(p.id),
    ]);
    return query.watch();
  }

  Future<int> addDebtPayment(DebtPaymentsCompanion entry) =>
      into(debtPayments).insert(entry);

  Future<void> deleteDebtPayment(int id) =>
      (delete(debtPayments)..where((p) => p.id.equals(id))).go();

  Stream<List<Investment>> watchInvestments({bool includeArchived = false}) {
    final query = select(investments)
      ..where(
        (i) =>
            includeArchived ? const Constant(true) : i.archived.equals(false),
      )
      ..orderBy([(i) => OrderingTerm.asc(i.createdAt)]);
    return query.watch();
  }

  Future<int> createInvestment(InvestmentsCompanion entry) =>
      into(investments).insert(entry);

  Future<void> updateInvestment(Investment investment) =>
      update(investments).replace(investment);

  Future<void> deleteInvestment(int id) =>
      (delete(investments)..where((i) => i.id.equals(id))).go();

  Future<void> setInvestmentArchived(int id, bool archived) =>
      (update(investments)..where((i) => i.id.equals(id))).write(
        InvestmentsCompanion(archived: Value(archived)),
      );

  Stream<List<HouseholdMember>> watchHouseholdMembers({
    bool includeArchived = false,
  }) {
    final query = select(householdMembers)
      ..where(
        (m) =>
            includeArchived ? const Constant(true) : m.archived.equals(false),
      )
      ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]);
    return query.watch();
  }

  Future<int> createHouseholdMember(HouseholdMembersCompanion entry) =>
      into(householdMembers).insert(entry);

  Future<void> updateHouseholdMember(HouseholdMember member) =>
      update(householdMembers).replace(member);

  Future<void> deleteHouseholdMember(int id) async {
    await transaction(() async {
      await (update(transactionEntries)..where((t) => t.memberId.equals(id)))
          .write(const TransactionEntriesCompanion(memberId: Value(null)));
      await (delete(
        householdMembers,
      )..where((m) => m.id.equals(id))).go();
    });
  }

  Future<void> setHouseholdMemberArchived(int id, bool archived) =>
      (update(householdMembers)..where((m) => m.id.equals(id))).write(
        HouseholdMembersCompanion(archived: Value(archived)),
      );

  Stream<List<CategoryRule>> watchCategoryRules({bool includeInactive = true}) {
    final query = select(categoryRules)
      ..where(
        (r) => includeInactive ? const Constant(true) : r.active.equals(true),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.id)]);
    return query.watch();
  }

  Future<List<CategoryRule>> getCategoryRules({
    bool includeInactive = false,
  }) async {
    final query = select(categoryRules)
      ..where(
        (r) => includeInactive ? const Constant(true) : r.active.equals(true),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.id)]);
    return query.get();
  }

  Future<int> createCategoryRule(CategoryRulesCompanion entry) =>
      into(categoryRules).insert(entry);

  Future<void> updateCategoryRule(CategoryRule rule) =>
      update(categoryRules).replace(rule);

  Future<void> setCategoryRuleActive(int id, bool active) =>
      (update(categoryRules)..where((r) => r.id.equals(id))).write(
        CategoryRulesCompanion(active: Value(active)),
      );

  Future<void> deleteCategoryRule(int id) =>
      (delete(categoryRules)..where((r) => r.id.equals(id))).go();

  Stream<List<HouseholdSplitBill>> watchSplitBills({
    bool includeArchived = false,
  }) {
    final query = select(householdSplitBills)
      ..where(
        (b) =>
            includeArchived ? const Constant(true) : b.archived.equals(false),
      )
      ..orderBy([
        (b) => OrderingTerm.desc(b.date),
        (b) => OrderingTerm.desc(b.id),
      ]);
    return query.watch();
  }

  Stream<List<HouseholdSplitShare>> watchSplitShares() {
    final query = select(householdSplitShares)
      ..orderBy([(s) => OrderingTerm.asc(s.id)]);
    return query.watch();
  }

  Future<int> createSplitBill(
    HouseholdSplitBillsCompanion bill,
    List<HouseholdSplitSharesCompanion> shares,
  ) async {
    return transaction(() async {
      final id = await into(householdSplitBills).insert(bill);
      for (final share in shares) {
        await into(householdSplitShares).insert(
          share.copyWith(splitBillId: Value(id)),
        );
      }
      return id;
    });
  }

  Future<void> deleteSplitBill(int id) async {
    await transaction(() async {
      await (delete(
        householdSplitShares,
      )..where((s) => s.splitBillId.equals(id))).go();
      await (delete(
        householdSplitBills,
      )..where((b) => b.id.equals(id))).go();
    });
  }

  Future<void> setSplitShareSettled(int shareId, bool settled) =>
      (update(householdSplitShares)..where((s) => s.id.equals(shareId))).write(
        HouseholdSplitSharesCompanion(settled: Value(settled)),
      );

  Stream<List<TransactionTemplate>> watchTemplates() {
    final query = select(transactionTemplates)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch();
  }

  Future<int> createTemplate(TransactionTemplatesCompanion entry) =>
      into(transactionTemplates).insert(entry);

  Future<void> deleteTemplate(int id) =>
      (delete(transactionTemplates)..where((t) => t.id.equals(id))).go();

  Future<int> countCategories() async {
    final count = categories.id.count();
    final query = selectOnly(categories)..addColumns([count]);
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Inserts the default category set when the database is still empty.
  Future<void> seedDefaultCategories() async {
    if (await countCategories() > 0) return;

    const defaults = [
      ('Gaji', TransactionKind.income, 'salary', 0xFF35C995),
      ('Uang Saku', TransactionKind.income, 'allowance', 0xFF478BFA),
      ('Hadiah', TransactionKind.income, 'gift', 0xFFF5B85C),
      ('Investasi', TransactionKind.income, 'investment', 0xFF9B8AFB),
      ('Pemasukan Lain', TransactionKind.income, 'other-income', 0xFF4FC3F7),
      ('Makanan', TransactionKind.expense, 'food', 0xFFFF987F),
      ('Transportasi', TransactionKind.expense, 'transport', 0xFF478BFA),
      ('Pendidikan', TransactionKind.expense, 'education', 0xFF9B8AFB),
      ('Belanja', TransactionKind.expense, 'shopping', 0xFFF5B85C),
      ('Hiburan', TransactionKind.expense, 'entertainment', 0xFFE57373),
      ('Kesehatan', TransactionKind.expense, 'health', 0xFF35C995),
      ('Tagihan', TransactionKind.expense, 'bills', 0xFF4FC3F7),
      (
        'Pengeluaran Lain',
        TransactionKind.expense,
        'other-expense',
        0xFFAAB8CC,
      ),
    ];

    await batch((batch) {
      for (final item in defaults) {
        batch.insert(
          categories,
          CategoriesCompanion.insert(
            name: item.$1,
            kind: item.$2,
            iconKey: Value(item.$3),
            colorValue: Value(item.$4),
          ),
        );
      }
    });
  }
}
