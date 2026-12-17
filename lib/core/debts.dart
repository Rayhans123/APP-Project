import 'currencies.dart';
import 'db/database.dart';

extension DebtKindLabel on DebtKind {
  /// What the user is owed (receivable) or owes (payable).
  String get label => switch (this) {
    DebtKind.receivable => 'Piutang',
    DebtKind.payable => 'Hutang',
  };

  String get explanation => switch (this) {
    DebtKind.receivable => 'Uang yang harus dibayar orang lain ke kamu',
    DebtKind.payable => 'Uang yang harus kamu bayar ke orang lain',
  };
}

class DebtProgress {
  const DebtProgress({required this.debt, required this.paid});

  final Debt debt;
  final int paid;

  int get total => debt.amount;

  /// Amount that still has to be paid, never below zero.
  int get remaining {
    final left = debt.amount - paid;
    return left > 0 ? left : 0;
  }

  bool get settled => remaining <= 0;

  double get ratio =>
      debt.amount <= 0 ? 1 : (paid / debt.amount).clamp(0, 1).toDouble();

  int get percent => (ratio * 100).round();

  /// True when the debt is not settled and its due date has passed.
  bool get overdue {
    if (settled || debt.dueDate == null) return false;
    return _dateOnly(debt.dueDate!).isBefore(_dateOnly(DateTime.now()));
  }

  /// Whole days past the due date, or zero when not overdue.
  int get daysOverdue {
    if (!overdue) return 0;
    return _dateOnly(DateTime.now()).difference(_dateOnly(debt.dueDate!)).inDays;
  }
}

DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Progress of every debt from its payments. A debt without payments has
/// progress zero and status open.
List<DebtProgress> computeDebtProgress({
  required List<Debt> debts,
  required List<DebtPayment> payments,
}) {
  final paidByDebt = <int, int>{};
  for (final payment in payments) {
    paidByDebt[payment.debtId] = (paidByDebt[payment.debtId] ?? 0) + payment.amount;
  }
  return [
    for (final debt in debts)
      DebtProgress(debt: debt, paid: paidByDebt[debt.id] ?? 0),
  ];
}

class DebtSummary {
  const DebtSummary({
    required this.receivable,
    required this.payable,
    required this.overdueCount,
  });

  /// Total remaining money owed to the user.
  final int receivable;

  /// Total remaining money the user owes.
  final int payable;
  final int overdueCount;

  int get net => receivable - payable;
}

DebtSummary summarizeDebts(
  List<DebtProgress> items, {
  AmountConverter converter = noConversion,
}) {
  var receivable = 0;
  var payable = 0;
  var overdue = 0;
  for (final item in items) {
    if (item.debt.archived) continue;
    if (item.overdue) overdue++;
    final remaining = converter(item.remaining, item.debt.currencyCode);
    if (item.debt.kind == DebtKind.receivable) {
      receivable += remaining;
    } else {
      payable += remaining;
    }
  }
  return DebtSummary(
    receivable: receivable,
    payable: payable,
    overdueCount: overdue,
  );
}
