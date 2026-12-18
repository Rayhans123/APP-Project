import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/recurring.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test('autoPostDueRecurring posts due entries once and advances schedule',
      () async {
    final walletId = await db.createWallet(
      WalletsCompanion.insert(name: 'Dompet', type: WalletType.cash),
    );
    await db.createRecurring(
      RecurringTransactionsCompanion.insert(
        kind: TransactionKind.expense,
        amount: 50000,
        walletId: walletId,
        note: const Value('langganan'),
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 10, 1),
        nextDueDate: DateTime(2026, 10, 1),
      ),
    );

    final first = await autoPostDueRecurring(db, through: DateTime(2026, 12, 5));
    expect(first, 3);

    final transactions = await db.watchTransactions(const TransactionFilter()).first;
    expect(transactions.length, 3);
    expect(transactions.every((t) => t.entry.amount == 50000), isTrue);

    final rule = (await db.watchRecurringTransactions().first).single;
    expect(rule.nextDueDate, DateTime(2027, 1, 1));

    // Opening the app again on the same day must not duplicate anything.
    final second = await autoPostDueRecurring(db, through: DateTime(2026, 12, 5));
    expect(second, 0);
    final after = await db.watchTransactions(const TransactionFilter()).first;
    expect(after.length, 3);
  });

  test('autoPostDueRecurring ignores paused schedules', () async {
    final walletId = await db.createWallet(
      WalletsCompanion.insert(name: 'Dompet', type: WalletType.cash),
    );
    final id = await db.createRecurring(
      RecurringTransactionsCompanion.insert(
        kind: TransactionKind.expense,
        amount: 10000,
        walletId: walletId,
        frequency: RecurrenceFrequency.weekly,
        startDate: DateTime(2026, 12, 1),
        nextDueDate: DateTime(2026, 12, 1),
        active: const Value(false),
      ),
    );
    expect(id, greaterThan(0));
    expect(
      await autoPostDueRecurring(db, through: DateTime(2026, 12, 20)),
      0,
    );
    expect(
      await db.watchTransactions(const TransactionFilter()).first,
      isEmpty,
    );
  });
}
