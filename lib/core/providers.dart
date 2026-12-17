import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'balance.dart';
import 'db/database.dart';
import 'forecast.dart';
import 'planning.dart';
import 'recurring.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden in main()');
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  );
});

final allWalletsProvider = StreamProvider<List<Wallet>>(
  (ref) => ref.watch(databaseProvider).watchWallets(),
);

final activeWalletsProvider = StreamProvider<List<Wallet>>(
  (ref) => ref.watch(databaseProvider).watchWallets(includeArchived: false),
);

/// Running balances for every wallet, including archived ones.
final walletBalancesProvider = Provider<AsyncValue<List<WalletBalance>>>((ref) {
  final wallets = ref.watch(allWalletsProvider);
  final transactions = ref.watch(transactionsProvider);

  final error = wallets.error ?? transactions.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      wallets.stackTrace ?? transactions.stackTrace ?? StackTrace.current,
    );
  }

  final walletList = wallets.value;
  final details = transactions.value;
  if (walletList == null || details == null) {
    return const AsyncValue.loading();
  }

  return AsyncValue.data(
    computeWalletBalances(walletList, details.map((item) => item.entry)),
  );
});

/// Balances of wallets that are not archived.
final activeWalletBalancesProvider = Provider<AsyncValue<List<WalletBalance>>>(
  (ref) => ref
      .watch(walletBalancesProvider)
      .whenData(
        (balances) => balances.where((b) => !b.wallet.archived).toList(),
      ),
);

final categoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(databaseProvider).watchCategories(),
);

final transactionsProvider = StreamProvider<List<TransactionDetails>>(
  (ref) =>
      ref.watch(databaseProvider).watchTransactions(const TransactionFilter()),
);

final recentTransactionsProvider = StreamProvider<List<TransactionDetails>>(
  (ref) => ref
      .watch(databaseProvider)
      .watchTransactions(const TransactionFilter(), limit: 5),
);

final filteredTransactionsProvider =
    StreamProvider.family<List<TransactionDetails>, TransactionFilter>(
      (ref, filter) => ref.watch(databaseProvider).watchTransactions(filter),
    );

final transactionDetailsProvider =
    FutureProvider.family<TransactionDetails?, int>(
      (ref, id) => ref.watch(databaseProvider).getTransactionDetails(id),
    );

final budgetsProvider = StreamProvider<List<Budget>>(
  (ref) => ref.watch(databaseProvider).watchBudgets(),
);

final budgetProgressProvider = Provider<AsyncValue<List<BudgetProgress>>>((
  ref,
) {
  final budgets = ref.watch(budgetsProvider);
  final categories = ref.watch(categoriesProvider);
  final transactions = ref.watch(transactionsProvider);

  final error = budgets.error ?? categories.error ?? transactions.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      budgets.stackTrace ??
          categories.stackTrace ??
          transactions.stackTrace ??
          StackTrace.current,
    );
  }

  final budgetList = budgets.value;
  final categoryList = categories.value;
  final transactionList = transactions.value;
  if (budgetList == null || categoryList == null || transactionList == null) {
    return const AsyncValue.loading();
  }

  return AsyncValue.data(
    computeBudgetProgress(
      budgets: budgetList,
      categories: categoryList,
      transactions: transactionList,
      anchor: DateTime.now(),
    ),
  );
});

final tagRulesProvider = StreamProvider<List<TagRule>>(
  (ref) => ref.watch(databaseProvider).watchTagRules(),
);

final allSavingsGoalsProvider = StreamProvider<List<SavingsGoal>>(
  (ref) => ref.watch(databaseProvider).watchSavingsGoals(includeArchived: true),
);

final contributionsProvider = StreamProvider<List<SavingsContribution>>(
  (ref) => ref.watch(databaseProvider).watchContributions(),
);

final savingsProgressProvider = Provider<AsyncValue<List<SavingsProgress>>>((
  ref,
) {
  final goals = ref.watch(allSavingsGoalsProvider);
  final contributions = ref.watch(contributionsProvider);

  final error = goals.error ?? contributions.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      goals.stackTrace ?? contributions.stackTrace ?? StackTrace.current,
    );
  }

  final goalList = goals.value;
  final contributionList = contributions.value;
  if (goalList == null || contributionList == null) {
    return const AsyncValue.loading();
  }

  return AsyncValue.data(
    computeSavingsProgress(goals: goalList, contributions: contributionList),
  );
});

final recurringRulesProvider = StreamProvider<List<RecurringTransaction>>(
  (ref) => ref.watch(databaseProvider).watchRecurringTransactions(),
);

/// A recurring schedule together with the occurrences waiting to be posted.
class RecurringDue {
  const RecurringDue({required this.rule, required this.dates});

  final RecurringTransaction rule;
  final List<DateTime> dates;

  int get count => dates.length;
}

final recurringDueProvider = Provider<AsyncValue<List<RecurringDue>>>((ref) {
  final rules = ref.watch(recurringRulesProvider);
  final error = rules.error;
  if (error != null) {
    return AsyncValue.error(error, rules.stackTrace ?? StackTrace.current);
  }

  final list = rules.value;
  if (list == null) return const AsyncValue.loading();

  final now = DateTime.now();
  final due = <RecurringDue>[];
  for (final rule in list) {
    if (!rule.active) continue;
    final dates = recurringDueDates(
      nextDueDate: rule.nextDueDate,
      frequency: rule.frequency,
      through: now,
      endDate: rule.endDate,
    );
    if (dates.isNotEmpty) due.add(RecurringDue(rule: rule, dates: dates));
  }
  return AsyncValue.data(due);
});

final forecastProvider = Provider<AsyncValue<ForecastSummary>>((ref) {
  final transactions = ref.watch(transactionsProvider);
  final balances = ref.watch(activeWalletBalancesProvider);

  final error = transactions.error ?? balances.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      transactions.stackTrace ?? balances.stackTrace ?? StackTrace.current,
    );
  }

  final details = transactions.value;
  final balanceList = balances.value;
  if (details == null || balanceList == null) {
    return const AsyncValue.loading();
  }

  final total = balanceList.fold<int>(0, (sum, item) => sum + item.balance);
  return AsyncValue.data(
    buildForecast(
      transactions: details,
      currentBalance: total,
      anchor: DateTime.now(),
    ),
  );
});

class PeriodSummary {
  const PeriodSummary({required this.income, required this.expense});

  final int income;
  final int expense;

  int get net => income - expense;
}

PeriodSummary _monthSummary(
  List<TransactionDetails> transactions,
  DateTime anchor,
) {
  var income = 0;
  var expense = 0;
  for (final item in transactions) {
    final date = item.entry.date;
    if (date.year != anchor.year || date.month != anchor.month) continue;
    if (item.entry.kind == TransactionKind.income) {
      income += item.entry.amount;
    } else if (item.entry.kind == TransactionKind.expense) {
      expense += item.entry.amount;
    }
  }
  return PeriodSummary(income: income, expense: expense);
}

/// Income and expense totals for the current month.
final currentMonthSummaryProvider = Provider<PeriodSummary>((ref) {
  final transactions = ref.watch(transactionsProvider).value;
  if (transactions == null) {
    return const PeriodSummary(income: 0, expense: 0);
  }
  return _monthSummary(transactions, DateTime.now());
});

/// Income and expense totals for the previous calendar month, used to show
/// month-over-month changes on the dashboard.
final previousMonthSummaryProvider = Provider<PeriodSummary>((ref) {
  final transactions = ref.watch(transactionsProvider).value;
  if (transactions == null) {
    return const PeriodSummary(income: 0, expense: 0);
  }
  final now = DateTime.now();
  return _monthSummary(transactions, DateTime(now.year, now.month - 1, 1));
});

final totalBalanceProvider = Provider<int>((ref) {
  final balances = ref.watch(activeWalletBalancesProvider).value ?? const [];
  return balances.fold<int>(0, (sum, item) => sum + item.balance);
});

final activeCategoryProvider = Provider<List<Category>>((ref) {
  final categories = ref.watch(categoriesProvider).value ?? const [];
  return categories.where((c) => !c.archived).toList();
});

class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return switch (saved) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  void setMode(ThemeMode mode) {
    state = mode;
    ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class BalanceVisibilityController extends Notifier<bool> {
  static const _key = 'hide_balance';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  void toggle() {
    state = !state;
    ref.read(sharedPreferencesProvider).setBool(_key, state);
  }
}

final hideBalanceProvider = NotifierProvider<BalanceVisibilityController, bool>(
  BalanceVisibilityController.new,
);

/// Separate switch for the balance shown on each wallet card, so the total
/// balance and the per-wallet balance can be hidden independently.
class WalletBalanceVisibilityController extends Notifier<bool> {
  static const _key = 'hide_wallet_balance';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  void toggle() {
    state = !state;
    ref.read(sharedPreferencesProvider).setBool(_key, state);
  }
}

final hideWalletBalanceProvider =
    NotifierProvider<WalletBalanceVisibilityController, bool>(
      WalletBalanceVisibilityController.new,
    );

/// Convenience helpers shared by screens.
extension WalletTypeLabel on WalletType {
  String get label => switch (this) {
    WalletType.cash => 'Tunai',
    WalletType.bank => 'Rekening Bank',
    WalletType.ewallet => 'E-Wallet',
    WalletType.savings => 'Tabungan',
    WalletType.other => 'Lainnya',
  };

  IconData get icon => switch (this) {
    WalletType.cash => Icons.payments_outlined,
    WalletType.bank => Icons.account_balance_outlined,
    WalletType.ewallet => Icons.phone_android_outlined,
    WalletType.savings => Icons.savings_outlined,
    WalletType.other => Icons.account_balance_wallet_outlined,
  };
}

extension TransactionKindLabel on TransactionKind {
  String get label => switch (this) {
    TransactionKind.income => 'Pemasukan',
    TransactionKind.expense => 'Pengeluaran',
    TransactionKind.transfer => 'Transfer',
  };

  bool get isIncome => this == TransactionKind.income;
  bool get isTransfer => this == TransactionKind.transfer;
}

/// Exposed for forms; keeps the drift package import local to this file.
TransactionEntriesCompanion transactionCompanion({
  required TransactionKind kind,
  required int amount,
  required int walletId,
  int? toWalletId,
  int? categoryId,
  required DateTime date,
  required String note,
  String tags = '',
}) {
  return TransactionEntriesCompanion.insert(
    kind: kind,
    amount: amount,
    walletId: walletId,
    toWalletId: Value(toWalletId),
    categoryId: Value(categoryId),
    date: date,
    note: Value(note),
    tags: Value(tags),
  );
}
