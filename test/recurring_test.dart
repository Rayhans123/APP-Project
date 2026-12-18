import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/balance.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/recurring.dart';

void main() {
  test('next occurrence follows the frequency and clamps short months', () {
    expect(
      nextRecurringDate(RecurrenceFrequency.daily, DateTime(2026, 11, 25)),
      DateTime(2026, 11, 26),
    );
    expect(
      nextRecurringDate(RecurrenceFrequency.weekly, DateTime(2026, 11, 25)),
      DateTime(2026, 12, 2),
    );
    // 31 January has no 31 February, so the schedule lands on the last day.
    expect(
      nextRecurringDate(RecurrenceFrequency.monthly, DateTime(2026, 1, 31)),
      DateTime(2026, 2, 28),
    );
    expect(
      nextRecurringDate(RecurrenceFrequency.monthly, DateTime(2026, 11, 5)),
      DateTime(2026, 12, 5),
    );
    expect(
      nextRecurringDate(RecurrenceFrequency.yearly, DateTime(2028, 2, 29)),
      DateTime(2029, 2, 28),
    );
  });

  test('due dates catch up missed occurrences up to the limit', () {
    final dates = recurringDueDates(
      nextDueDate: DateTime(2026, 1, 5),
      frequency: RecurrenceFrequency.monthly,
      through: DateTime(2026, 4, 10),
    );
    expect(dates, [
      DateTime(2026, 1, 5),
      DateTime(2026, 2, 5),
      DateTime(2026, 3, 5),
      DateTime(2026, 4, 5),
    ]);

    // Nothing is due before the next date.
    expect(
      recurringDueDates(
        nextDueDate: DateTime(2026, 4, 11),
        frequency: RecurrenceFrequency.monthly,
        through: DateTime(2026, 4, 10),
      ),
      isEmpty,
    );

    // An end date stops the schedule.
    expect(
      recurringDueDates(
        nextDueDate: DateTime(2026, 1, 5),
        frequency: RecurrenceFrequency.monthly,
        through: DateTime(2026, 6, 10),
        endDate: DateTime(2026, 2, 20),
      ),
      [DateTime(2026, 1, 5), DateTime(2026, 2, 5)],
    );
  });

  group('posting recurring transactions', () {
    late AppDatabase db;
    late int walletId;
    late Category food;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultCategories();
      walletId = await db.createWallet(
        WalletsCompanion.insert(
          name: 'Dompet Utama',
          type: WalletType.cash,
          initialBalance: const Value(500000),
        ),
      );
      food = (await db.watchCategories().first).firstWhere(
        (c) => c.name == 'Makanan',
      );
      await db.createRecurring(
        RecurringTransactionsCompanion.insert(
          kind: TransactionKind.expense,
          amount: 50000,
          walletId: walletId,
          categoryId: Value(food.id),
          note: const Value('langganan'),
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2026, 1, 5),
          nextDueDate: DateTime(2026, 1, 5),
        ),
      );
    });

    tearDown(() async => db.close());

    test('creates every due entry once and advances the schedule', () async {
      final rule = (await db.watchRecurringTransactions().first).single;

      final created = await db.postRecurringDue(
        rule,
        through: DateTime(2026, 4, 10),
      );
      expect(created, 4);

      final transactions = await db
          .watchTransactions(const TransactionFilter())
          .first;
      expect(transactions.length, 4);
      expect(
        transactions.every(
          (item) => item.entry.kind == TransactionKind.expense,
        ),
        isTrue,
      );
      expect(
        transactions.every((item) => item.entry.note == 'langganan'),
        isTrue,
      );

      final balances = computeWalletBalances(
        await db.getWallets(),
        transactions.map((item) => item.entry),
      );
      expect(balances.single.balance, 300000);

      final updated = (await db.watchRecurringTransactions().first).single;
      expect(updated.nextDueDate, DateTime(2026, 5, 5));

      // Posting again on the same day must not duplicate anything.
      final again = await db.postRecurringDue(
        updated,
        through: DateTime(2026, 4, 10),
      );
      expect(again, 0);
      expect(
        (await db.watchTransactions(const TransactionFilter()).first).length,
        4,
      );
    });

    test('paused schedules post nothing', () async {
      final rule = (await db.watchRecurringTransactions().first).single;
      await db.setRecurringActive(rule.id, false);
      final paused = (await db.watchRecurringTransactions().first).single;

      final created = await db.postRecurringDue(
        paused,
        through: DateTime(2026, 4, 10),
      );
      expect(created, 0);
      expect(
        await db.watchTransactions(const TransactionFilter()).first,
        isEmpty,
      );
    });
  });
}
