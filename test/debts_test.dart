import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/debts.dart';

void main() {
  group('computeDebtProgress', () {
    final now = DateTime.now();
    Debt debt(int id, DebtKind kind, int amount, {DateTime? dueDate}) => Debt(
      id: id,
      name: 'Catatan $id',
      kind: kind,
      amount: amount,
      currencyCode: 'IDR',
      dueDate: dueDate,
      note: '',
      archived: false,
      createdAt: now,
    );

    test('subtracts payments and marks a debt settled', () {
      final progress = computeDebtProgress(
        debts: [
          debt(1, DebtKind.payable, 100000),
          debt(2, DebtKind.receivable, 50000),
        ],
        payments: [
          DebtPayment(
            id: 1,
            debtId: 1,
            amount: 40000,
            date: now,
            note: '',
            createdAt: now,
          ),
          DebtPayment(
            id: 2,
            debtId: 1,
            amount: 60000,
            date: now,
            note: '',
            createdAt: now,
          ),
        ],
      );

      expect(progress[0].paid, 100000);
      expect(progress[0].remaining, 0);
      expect(progress[0].settled, isTrue);
      expect(progress[0].percent, 100);
      expect(progress[1].remaining, 50000);
      expect(progress[1].settled, isFalse);
      expect(progress[1].paid, 0);
    });

    test('never reports remaining below zero and detects overdue', () {
      final progress = computeDebtProgress(
        debts: [
          debt(
            1,
            DebtKind.receivable,
            10000,
            dueDate: now.subtract(const Duration(days: 3)),
          ),
        ],
        payments: [
          DebtPayment(
            id: 1,
            debtId: 1,
            amount: 15000,
            date: now,
            note: '',
            createdAt: now,
          ),
        ],
      );

      expect(progress.single.remaining, 0);
      expect(progress.single.settled, isTrue);
      expect(progress.single.overdue, isFalse);

      final open = computeDebtProgress(
        debts: [
          debt(
            1,
            DebtKind.payable,
            10000,
            dueDate: now.subtract(const Duration(days: 3)),
          ),
        ],
        payments: const [],
      );
      expect(open.single.overdue, isTrue);
      expect(open.single.daysOverdue, 3);
    });

    test('summarizes receivable and payable separately', () {
      final summary = summarizeDebts(
        computeDebtProgress(
          debts: [
            debt(1, DebtKind.receivable, 100000),
            debt(2, DebtKind.payable, 30000),
            debt(
              3,
              DebtKind.payable,
              20000,
              dueDate: now.subtract(const Duration(days: 1)),
            ),
          ],
          payments: [
            DebtPayment(
              id: 1,
              debtId: 1,
              amount: 25000,
              date: now,
              note: '',
              createdAt: now,
            ),
          ],
        ),
      );
      expect(summary.receivable, 75000);
      expect(summary.payable, 50000);
      expect(summary.net, 25000);
      expect(summary.overdueCount, 1);
    });
  });

  test('stores debts with payments and deletes them in cascade', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final debtId = await db.createDebt(
      DebtsCompanion.insert(
        name: 'Pinjaman Budi',
        kind: DebtKind.payable,
        amount: 200000,
      ),
    );
    await db.addDebtPayment(
      DebtPaymentsCompanion.insert(
        debtId: debtId,
        amount: 50000,
        date: DateTime(2026, 12, 1),
      ),
    );

    expect((await db.watchDebts().first).single.name, 'Pinjaman Budi');
    expect((await db.watchDebtPayments().first).single.amount, 50000);

    await db.setDebtArchived(debtId, true);
    expect(await db.watchDebts().first, isEmpty);
    expect((await db.watchDebts(includeArchived: true).first).length, 1);

    await db.deleteDebt(debtId);
    expect(await db.watchDebts(includeArchived: true).first, isEmpty);
    expect(await db.watchDebtPayments().first, isEmpty);
  });
}
