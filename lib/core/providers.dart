import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'balance.dart';
import 'cloud_sync.dart';
import 'currencies.dart';
import 'db/database.dart';
import 'debts.dart';
import 'exchange_rates.dart';
import 'forecast.dart';
import 'format.dart';
import 'household.dart';
import 'planning.dart';
import 'recurring.dart';
import 'splits.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden in main()');
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  );
});

class PrimaryCurrencyController extends Notifier<String> {
  static const _key = 'primary_currency';

  @override
  String build() {
    final saved =
        ref.watch(sharedPreferencesProvider).getString(_key) ??
        defaultCurrencyCode;
    activeCurrencyCode = currencyInfo(saved).code;
    return activeCurrencyCode;
  }

  void setCode(String code) {
    final normalized = currencyInfo(code).code;
    state = normalized;
    activeCurrencyCode = normalized;
    ref.read(sharedPreferencesProvider).setString(_key, normalized);
  }
}

final primaryCurrencyProvider =
    NotifierProvider<PrimaryCurrencyController, String>(
      PrimaryCurrencyController.new,
    );

/// Manual exchange rates relative to the primary currency. Values map a
/// currency code to how many primary units one unit of it is worth.
const String ratesUpdatedKey = 'currency_rates_updated_at';

class RatesUpdatedAtController extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final ms = ref.watch(sharedPreferencesProvider).getInt(ratesUpdatedKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  void set(DateTime? value) {
    state = value;
    final prefs = ref.read(sharedPreferencesProvider);
    if (value == null) {
      prefs.remove(ratesUpdatedKey);
    } else {
      prefs.setInt(ratesUpdatedKey, value.millisecondsSinceEpoch);
    }
  }
}

final ratesUpdatedAtProvider =
    NotifierProvider<RatesUpdatedAtController, DateTime?>(
      RatesUpdatedAtController.new,
    );

class ExchangeRatesController extends Notifier<Map<String, double>> {
  static const _key = 'currency_rates';
  static const _primaryKey = 'currency_rates_primary';

  @override
  Map<String, double> build() {
    final primary = ref.watch(primaryCurrencyProvider);
    final fallback = fallbackRatesFor(primary);
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded.isNotEmpty) {
        final stored = <String, double>{
          for (final entry in decoded.entries)
            if (entry.value is num && (entry.value as num).toDouble() > 0)
              entry.key.toString(): (entry.value as num).toDouble(),
        };
        // Saved rates belong to the primary currency they were fetched for.
        // Re-base them when the primary changed so values never use a stale
        // base. Without a saved base, keep old installs working as before.
        final savedBase = prefs.getString(_primaryKey)?.toUpperCase();
        final Map<String, double> normalized;
        if (savedBase != null && savedBase.isNotEmpty && savedBase != primary) {
          final rebased = rebaseRates(
            oldPrimary: savedBase,
            newPrimary: primary,
            oldRates: stored,
          );
          normalized = rebased.isEmpty ? fallback : rebased;
        } else {
          normalized = stored;
        }
        // Keep every supported currency convertible: stored/live rates win,
        // and any currency that is still missing falls back to the market
        // table so an amount is never treated as 1:1 across currencies.
        return {...fallback, ...normalized};
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _saveBasePrimary(String primary) async {
    await ref.read(sharedPreferencesProvider).setString(_primaryKey, primary);
  }

  Future<void> setRate(String code, double rate) async {
    final next = Map<String, double>.from(state);
    if (rate <= 0) {
      next.remove(code);
    } else {
      next[code] = rate;
    }
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_key, jsonEncode(next));
    await _saveBasePrimary(ref.read(primaryCurrencyProvider));
  }

  /// Replaces every stored rate at once, e.g. after fetching the latest rates
  /// or after the primary currency changes.
  Future<void> setRates(
    Map<String, double> rates, {
    DateTime? updatedAt,
    bool markUpdated = true,
  }) async {
    final next = <String, double>{
      for (final entry in rates.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    if (next.isEmpty) {
      await prefs.remove(_key);
      ref.read(ratesUpdatedAtProvider.notifier).set(null);
    } else {
      await prefs.setString(_key, jsonEncode(next));
      await _saveBasePrimary(ref.read(primaryCurrencyProvider));
      if (markUpdated) {
        ref
            .read(ratesUpdatedAtProvider.notifier)
            .set(updatedAt ?? DateTime.now());
      }
    }
  }

  /// Fetches the latest rates when the stored ones are older than [maxAge].
  /// Returns true when new rates were saved. Does nothing when live rates are
  /// not available on this platform.
  Future<bool> refreshIfStale({
    Duration maxAge = const Duration(minutes: 30),
    bool force = false,
  }) async {
    if (!force && !liveRatesAvailable) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    final updatedMs = prefs.getInt(ratesUpdatedKey);
    if (!force && updatedMs != null) {
      final age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(updatedMs),
      );
      if (age < maxAge) return false;
    }
    try {
      final primary = ref.read(primaryCurrencyProvider);
      final rates = await ExchangeRateService().fetchRatesFor(primary);
      if (rates.isEmpty) return false;
      await setRates(rates, updatedAt: DateTime.now());
      return true;
    } catch (_) {
      // Keep saved rates (or the built-in market fallback) when offline.
      return false;
    }
  }

  Future<void> clear() async {
    state = fallbackRatesFor(ref.read(primaryCurrencyProvider));
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_key);
    await prefs.remove(_primaryKey);
    ref.read(ratesUpdatedAtProvider.notifier).set(null);
  }
}

final exchangeRatesProvider =
    NotifierProvider<ExchangeRatesController, Map<String, double>>(
      ExchangeRatesController.new,
    );

/// App language: `id` (default) or `en`.
class LanguageController extends Notifier<String> {
  static const _key = 'app_language';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    final code = saved == 'en' ? 'en' : 'id';
    setFormatLocale(code == 'en' ? 'en_US' : 'id_ID');
    return code;
  }

  void setLanguage(String code) {
    final normalized = code == 'en' ? 'en' : 'id';
    state = normalized;
    setFormatLocale(normalized == 'en' ? 'en_US' : 'id_ID');
    ref.read(sharedPreferencesProvider).setString(_key, normalized);
  }
}

final languageProvider = NotifierProvider<LanguageController, String>(
  LanguageController.new,
);

/// Notification preferences stored per category.
class NotificationPrefs {
  const NotificationPrefs({required this.budget, required this.recurring});

  final bool budget;
  final bool recurring;
}

class NotificationPrefsController extends Notifier<NotificationPrefs> {
  static const budgetKey = 'notif_budget';
  static const recurringKey = 'notif_recurring';

  @override
  NotificationPrefs build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return NotificationPrefs(
      budget: prefs.getBool(budgetKey) ?? true,
      recurring: prefs.getBool(recurringKey) ?? true,
    );
  }

  void toggleBudget() {
    state = NotificationPrefs(budget: !state.budget, recurring: state.recurring);
    ref.read(sharedPreferencesProvider).setBool(budgetKey, state.budget);
  }

  void toggleRecurring() {
    state = NotificationPrefs(budget: state.budget, recurring: !state.recurring);
    ref.read(sharedPreferencesProvider).setBool(recurringKey, state.recurring);
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsController, NotificationPrefs>(
      NotificationPrefsController.new,
    );

/// Text size preference for accessibility: 1.0 (normal) or 1.3 (large).
class TextScaleController extends Notifier<double> {
  static const _key = 'text_scale';

  @override
  double build() =>
      ref.watch(sharedPreferencesProvider).getDouble(_key) ?? 1.0;

  void setEnabled(bool large) {
    state = large ? 1.3 : 1.0;
    ref.read(sharedPreferencesProvider).setDouble(_key, state);
  }

  void toggle() => setEnabled(state <= 1.0);
}

final textScaleProvider = NotifierProvider<TextScaleController, double>(
  TextScaleController.new,
);

/// Converts transaction/wallet amounts into the primary currency.
final amountConverterProvider = Provider<AmountConverter>((ref) {
  final primary = ref.watch(primaryCurrencyProvider);
  final rates = ref.watch(exchangeRatesProvider);
  return (amount, code) => toPrimaryAmount(
    amount: amount,
    code: code,
    primary: primary,
    rates: rates,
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

final templatesProvider = StreamProvider<List<TransactionTemplate>>(
  (ref) => ref.watch(databaseProvider).watchTemplates(),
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
      converter: ref.watch(amountConverterProvider),
    ),
  );
});

final tagRulesProvider = StreamProvider<List<TagRule>>(
  (ref) => ref.watch(databaseProvider).watchTagRules(),
);

final categoryRulesProvider = StreamProvider<List<CategoryRule>>(
  (ref) => ref.watch(databaseProvider).watchCategoryRules(),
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

final debtsProvider = StreamProvider<List<Debt>>(
  (ref) => ref.watch(databaseProvider).watchDebts(),
);

final allDebtsProvider = StreamProvider<List<Debt>>(
  (ref) => ref.watch(databaseProvider).watchDebts(includeArchived: true),
);

final debtPaymentsProvider = StreamProvider<List<DebtPayment>>(
  (ref) => ref.watch(databaseProvider).watchDebtPayments(),
);

final debtProgressProvider = Provider<AsyncValue<List<DebtProgress>>>((ref) {
  final debts = ref.watch(debtsProvider);
  final payments = ref.watch(debtPaymentsProvider);
  final error = debts.error ?? payments.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      debts.stackTrace ?? payments.stackTrace ?? StackTrace.current,
    );
  }
  final debtList = debts.value;
  final paymentList = payments.value;
  if (debtList == null || paymentList == null) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(
    computeDebtProgress(debts: debtList, payments: paymentList),
  );
});

final investmentsProvider = StreamProvider<List<Investment>>(
  (ref) => ref.watch(databaseProvider).watchInvestments(),
);

final allInvestmentsProvider = StreamProvider<List<Investment>>(
  (ref) => ref
      .watch(databaseProvider)
      .watchInvestments(includeArchived: true),
);

final householdMembersProvider = StreamProvider<List<HouseholdMember>>(
  (ref) => ref.watch(databaseProvider).watchHouseholdMembers(),
);

final allHouseholdMembersProvider = StreamProvider<List<HouseholdMember>>(
  (ref) => ref
      .watch(databaseProvider)
      .watchHouseholdMembers(includeArchived: true),
);

final householdSummaryProvider = Provider<AsyncValue<HouseholdSummary>>((ref) {
  final members = ref.watch(allHouseholdMembersProvider);
  final transactions = ref.watch(transactionsProvider);
  final error = members.error ?? transactions.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      members.stackTrace ?? transactions.stackTrace ?? StackTrace.current,
    );
  }
  final memberList = members.value;
  final transactionList = transactions.value;
  if (memberList == null || transactionList == null) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(
    summarizeHousehold(
      members: memberList,
      transactions: transactionList,
      anchor: DateTime.now(),
      converter: ref.watch(amountConverterProvider),
    ),
  );
});

final splitBillsProvider = StreamProvider<List<HouseholdSplitBill>>(
  (ref) => ref.watch(databaseProvider).watchSplitBills(),
);

final splitSharesProvider = StreamProvider<List<HouseholdSplitShare>>(
  (ref) => ref.watch(databaseProvider).watchSplitShares(),
);

final splitBalancesProvider = Provider<AsyncValue<List<SplitBalance>>>((ref) {
  final bills = ref.watch(splitBillsProvider);
  final shares = ref.watch(splitSharesProvider);
  final error = bills.error ?? shares.error;
  if (error != null) {
    return AsyncValue.error(
      error,
      bills.stackTrace ?? shares.stackTrace ?? StackTrace.current,
    );
  }
  final billList = bills.value;
  final shareList = shares.value;
  if (billList == null || shareList == null) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(computeSplitBalances(billList, shareList));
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
      converter: ref.watch(amountConverterProvider),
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
  AmountConverter convert,
) {
  var income = 0;
  var expense = 0;
  for (final item in transactions) {
    final date = item.entry.date;
    if (date.year != anchor.year || date.month != anchor.month) continue;
    final amount = convert(item.entry.amount, item.wallet.currencyCode);
    if (item.entry.kind == TransactionKind.income) {
      income += amount;
    } else if (item.entry.kind == TransactionKind.expense) {
      expense += amount;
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
  return _monthSummary(
    transactions,
    DateTime.now(),
    ref.watch(amountConverterProvider),
  );
});

/// Income and expense totals for the previous calendar month, used to show
/// month-over-month changes on the dashboard.
final previousMonthSummaryProvider = Provider<PeriodSummary>((ref) {
  final transactions = ref.watch(transactionsProvider).value;
  if (transactions == null) {
    return const PeriodSummary(income: 0, expense: 0);
  }
  final now = DateTime.now();
  return _monthSummary(
    transactions,
    DateTime(now.year, now.month - 1, 1),
    ref.watch(amountConverterProvider),
  );
});

final totalBalanceProvider = Provider<int>((ref) {
  final balances = ref.watch(activeWalletBalancesProvider).value ?? const [];
  final convert = ref.watch(amountConverterProvider);
  return computeTotalBalance(balances, convert);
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

/// When true, local changes are uploaded to Supabase automatically.
class AutoCloudSyncController extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(CloudSyncService.autoSyncKey) ??
      false;

  void toggle() {
    state = !state;
    ref
        .read(sharedPreferencesProvider)
        .setBool(CloudSyncService.autoSyncKey, state);
  }
}

final autoCloudSyncProvider =
    NotifierProvider<AutoCloudSyncController, bool>(
      AutoCloudSyncController.new,
    );

/// When true, due recurring transactions are posted automatically on app
/// open instead of waiting for the user to confirm.
class AutoPostRecurringController extends Notifier<bool> {
  static const key = 'auto_post_recurring';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(key) ?? false;

  void toggle() {
    state = !state;
    ref.read(sharedPreferencesProvider).setBool(key, state);
  }
}

final autoPostRecurringProvider =
    NotifierProvider<AutoPostRecurringController, bool>(
      AutoPostRecurringController.new,
    );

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
  String attachmentPath = '',
  int? memberId,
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
    attachmentPath: Value(attachmentPath),
    memberId: Value(memberId),
  );
}
