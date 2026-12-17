import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/notification_checks.dart';
import 'package:keuangan/core/planning.dart';

final _wallet = Wallet(
  id: 1,
  name: 'Dompet Utama',
  type: WalletType.cash,
  initialBalance: 0,
  currencyCode: 'IDR',
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

final _food = Category(
  id: 1,
  name: 'Makanan',
  kind: TransactionKind.expense,
  iconKey: 'food',
  colorValue: 0xFFFF987F,
  archived: false,
);

final _transport = Category(
  id: 2,
  name: 'Transportasi',
  kind: TransactionKind.expense,
  iconKey: 'transport',
  colorValue: 0xFF478BFA,
  archived: false,
);

final _salary = Category(
  id: 3,
  name: 'Gaji',
  kind: TransactionKind.income,
  iconKey: 'salary',
  colorValue: 0xFF35C995,
  archived: false,
);

TransactionDetails _entry(
  TransactionKind kind,
  int amount,
  DateTime date, {
  Category? category,
  int id = 1,
}) => TransactionDetails(
  entry: TransactionEntry(
    id: id,
    kind: kind,
    amount: amount,
    walletId: _wallet.id,
    categoryId: category?.id,
    date: date,
    note: '',
    tags: '',
    attachmentPath: '',
    createdAt: date,
  ),
  wallet: _wallet,
  category: category,
);

Budget _budget({
  int amount = 300000,
  BudgetPeriod period = BudgetPeriod.monthly,
  DateTime? startDate,
  DateTime? endDate,
}) => Budget(
  id: 1,
  categoryId: _food.id,
  amount: amount,
  currencyCode: 'IDR',
  rollover: false,
  period: period,
  tag: '',
  startDate: startDate ?? DateTime(2026, 1, 1),
  endDate: endDate,
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  test('budget windows follow the period and start on Monday', () {
    final monthly = budgetPeriodRange(
      BudgetPeriod.monthly,
      DateTime(2026, 11, 15),
    );
    expect(monthly.start, DateTime(2026, 11, 1));
    expect(monthly.end, DateTime(2026, 12, 1));

    final weekly = budgetPeriodRange(
      BudgetPeriod.weekly,
      DateTime(2026, 11, 25),
    );
    expect(weekly.start, DateTime(2026, 11, 23));
    expect(weekly.end, DateTime(2026, 11, 30));

    final yearly = budgetPeriodRange(
      BudgetPeriod.yearly,
      DateTime(2026, 11, 25),
    );
    expect(yearly.start, DateTime(2026, 1, 1));
    expect(yearly.end, DateTime(2027, 1, 1));
  });

  test('budget window respects start and end dates', () {
    final budget = _budget(
      startDate: DateTime(2026, 11, 1),
      endDate: DateTime(2026, 11, 10),
    );

    final window = budgetWindow(budget, DateTime(2026, 11, 15))!;
    expect(window.start, DateTime(2026, 11, 1));
    expect(window.end, DateTime(2026, 11, 11));

    // December is outside the budget range.
    expect(budgetWindow(budget, DateTime(2026, 12, 5)), isNull);
  });

  test('only expenses of the matching category consume the budget', () {
    final transactions = [
      _entry(
        TransactionKind.expense,
        100000,
        DateTime(2026, 11, 5),
        category: _food,
      ),
      _entry(
        TransactionKind.expense,
        20000,
        DateTime(2026, 11, 6),
        category: _transport,
      ),
      _entry(
        TransactionKind.income,
        50000,
        DateTime(2026, 11, 7),
        category: _salary,
      ),
      _entry(TransactionKind.transfer, 40000, DateTime(2026, 11, 8)),
      _entry(
        TransactionKind.expense,
        150000,
        DateTime(2026, 12, 2),
        category: _food,
      ),
    ];

    final progress = computeBudgetProgress(
      budgets: [_budget()],
      categories: [_food, _transport, _salary],
      transactions: transactions,
      anchor: DateTime(2026, 11, 15),
    ).single;

    expect(progress.spent, 100000);
    expect(progress.limit, 300000);
    expect(progress.remaining, 200000);
    expect(progress.percent, 33);
    expect(progress.status, BudgetStatus.normal);
    expect(progress.isActive, isTrue);
    expect(progress.category?.name, 'Makanan');

    // December only contains the 150.000 expense.
    final december = computeBudgetProgress(
      budgets: [_budget()],
      categories: [_food],
      transactions: transactions,
      anchor: DateTime(2026, 12, 15),
    ).single;
    expect(december.spent, 150000);
  });

  test('budget status warns near the limit and reports overruns', () {
    final warning = computeBudgetProgress(
      budgets: [_budget(amount: 100000)],
      categories: [_food],
      transactions: [
        _entry(
          TransactionKind.expense,
          80000,
          DateTime(2026, 11, 5),
          category: _food,
        ),
      ],
      anchor: DateTime(2026, 11, 15),
    ).single;
    expect(warning.status, BudgetStatus.warning);
    expect(warning.remaining, 20000);

    final exceeded = computeBudgetProgress(
      budgets: [_budget(amount: 100000)],
      categories: [_food],
      transactions: [
        _entry(
          TransactionKind.expense,
          150000,
          DateTime(2026, 11, 5),
          category: _food,
        ),
      ],
      anchor: DateTime(2026, 11, 15),
    ).single;
    expect(exceeded.status, BudgetStatus.exceeded);
    expect(exceeded.remaining, -50000);
    expect(exceeded.ratio, 1.5);
  });

  test('savings progress adds initial amount and contributions', () {
    final goal = SavingsGoal(
      id: 1,
      name: 'Dana darurat',
      targetAmount: 1000000,
      initialAmount: 200000,
      currencyCode: 'IDR',
      note: '',
      archived: false,
      createdAt: DateTime(2026, 1, 1),
    );

    final progress = computeSavingsProgress(
      goals: [goal],
      contributions: [
        SavingsContribution(
          id: 1,
          goalId: 1,
          amount: 100000,
          date: DateTime(2026, 11, 10),
          note: '',
          createdAt: DateTime(2026, 11, 10),
        ),
        SavingsContribution(
          id: 2,
          goalId: 1,
          amount: 50000,
          date: DateTime(2026, 11, 20),
          note: '',
          createdAt: DateTime(2026, 11, 20),
        ),
        SavingsContribution(
          id: 3,
          goalId: 99,
          amount: 70000,
          date: DateTime(2026, 11, 20),
          note: '',
          createdAt: DateTime(2026, 11, 20),
        ),
      ],
    ).single;

    expect(progress.total, 350000);
    expect(progress.contributed, 150000);
    expect(progress.remaining, 650000);
    expect(progress.percent, 35);
    expect(progress.achieved, isFalse);
    expect(totalSaved([progress]), 350000);
  });

  test('savings progress caps at the target once reached', () {
    final goal = SavingsGoal(
      id: 1,
      name: 'Laptop',
      targetAmount: 100000,
      initialAmount: 0,
      currencyCode: 'IDR',
      note: '',
      archived: false,
      createdAt: DateTime(2026, 1, 1),
    );

    final progress = computeSavingsProgress(
      goals: [goal],
      contributions: [
        SavingsContribution(
          id: 1,
          goalId: 1,
          amount: 120000,
          date: DateTime(2026, 11, 10),
          note: '',
          createdAt: DateTime(2026, 11, 10),
        ),
      ],
    ).single;

    expect(progress.achieved, isTrue);
    expect(progress.remaining, 0);
    expect(progress.ratio, 1.0);
    expect(progress.percent, 100);
  });

  test('budget alerts fire near the limit and when exceeded', () {
    final now = DateTime(2026, 3, 10);
    final budget = _budget(amount: 100000, period: BudgetPeriod.monthly);
    BudgetProgress progressFor(int spent) => computeBudgetProgress(
      budgets: [budget],
      categories: [_food],
      transactions: [
        _entry(TransactionKind.expense, spent, now, category: _food),
      ],
      anchor: now,
    ).single;

    final warning = budgetAlertFor(progressFor(85000));
    expect(warning?.title, 'Anggaran mendekati batas');
    expect(warning?.body, contains('85%'));

    final over = budgetAlertFor(progressFor(120000));
    expect(over?.title, 'Anggaran terlampaui');
    expect(over?.body, contains('120%'));

    expect(budgetAlertFor(progressFor(1000)), isNull);
  });
}
