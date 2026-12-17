import 'package:drift/drift.dart';

import 'db/database.dart';

extension RecurrenceFrequencyLabel on RecurrenceFrequency {
  String get label => switch (this) {
    RecurrenceFrequency.daily => 'Harian',
    RecurrenceFrequency.weekly => 'Mingguan',
    RecurrenceFrequency.monthly => 'Bulanan',
    RecurrenceFrequency.yearly => 'Tahunan',
  };
}

/// Adds [months] while keeping the day of month when possible. Monthly
/// schedules on the 31st therefore land on the last day of shorter months.
DateTime addMonthsClamped(DateTime date, int months) {
  final totalMonths = date.month - 1 + months;
  final year = date.year + (totalMonths ~/ 12);
  final month = totalMonths % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = date.day > lastDay ? lastDay : date.day;
  return DateTime(year, month, day);
}

/// The occurrence that follows [date] for [frequency].
DateTime nextRecurringDate(RecurrenceFrequency frequency, DateTime date) {
  return switch (frequency) {
    RecurrenceFrequency.daily => DateTime(date.year, date.month, date.day + 1),
    RecurrenceFrequency.weekly => DateTime(date.year, date.month, date.day + 7),
    RecurrenceFrequency.monthly => addMonthsClamped(date, 1),
    RecurrenceFrequency.yearly => addMonthsClamped(date, 12),
  };
}

/// Every occurrence from [nextDueDate] up to and including [through].
/// Occurrences after [endDate] are ignored. Missed occurrences are returned so
/// a schedule that was not opened for a while can catch up.
List<DateTime> recurringDueDates({
  required DateTime nextDueDate,
  required RecurrenceFrequency frequency,
  required DateTime through,
  DateTime? endDate,
}) {
  final limit = DateTime(through.year, through.month, through.day);
  final last = endDate == null
      ? null
      : DateTime(endDate.year, endDate.month, endDate.day);

  final dates = <DateTime>[];
  var cursor = DateTime(nextDueDate.year, nextDueDate.month, nextDueDate.day);
  // Bounded so a corrupt schedule can never loop forever.
  for (var guard = 0; guard < 400; guard++) {
    if (cursor.isAfter(limit)) break;
    if (last != null && cursor.isAfter(last)) break;
    dates.add(cursor);
    cursor = nextRecurringDate(frequency, cursor);
  }
  return dates;
}

/// Posts every due occurrence of every active schedule. Used when the user
/// turns on automatic posting, so missed schedules catch up on app open.
/// Each rule is posted in its own transaction, so a failure on one rule does
/// not roll back the others.
Future<int> autoPostDueRecurring(
  AppDatabase db, {
  DateTime? through,
}) async {
  final limit = through ?? DateTime.now();
  final rules = await db.watchRecurringTransactions().first;
  var total = 0;
  for (final rule in rules) {
    if (!rule.active) continue;
    total += await db.postRecurringDue(rule, through: limit);
  }
  return total;
}

extension RecurringDatabase on AppDatabase {
  /// Creates one transaction per due occurrence of [rule] and advances the
  /// schedule in the same database transaction, so a schedule can never be
  /// posted twice for the same date.
  Future<int> postRecurringDue(
    RecurringTransaction rule, {
    required DateTime through,
  }) async {
    if (!rule.active) return 0;
    final dates = recurringDueDates(
      nextDueDate: rule.nextDueDate,
      frequency: rule.frequency,
      through: through,
      endDate: rule.endDate,
    );
    if (dates.isEmpty) return 0;

    final nextDue = nextRecurringDate(rule.frequency, dates.last);
    await transaction(() async {
      for (final date in dates) {
        await into(transactionEntries).insert(
          TransactionEntriesCompanion.insert(
            kind: rule.kind,
            amount: rule.amount,
            walletId: rule.walletId,
            categoryId: Value(rule.categoryId),
            date: date,
            note: Value(rule.note),
          ),
        );
      }
      await (update(recurringTransactions)..where((r) => r.id.equals(rule.id)))
          .write(RecurringTransactionsCompanion(nextDueDate: Value(nextDue)));
    });
    return dates.length;
  }

  /// Posts only the next occurrence of [rule], even when it is not due yet.
  /// Used by the "catat sekarang" action so a user can record a routine entry
  /// early, then the schedule moves to the following date.
  Future<bool> postRecurringNext(RecurringTransaction rule) async {
    if (!rule.active) return false;
    final date = rule.nextDueDate;
    if (rule.endDate != null &&
        DateTime(date.year, date.month, date.day).isAfter(
          DateTime(rule.endDate!.year, rule.endDate!.month, rule.endDate!.day),
        )) {
      return false;
    }

    final nextDue = nextRecurringDate(rule.frequency, date);
    await transaction(() async {
      await into(transactionEntries).insert(
        TransactionEntriesCompanion.insert(
          kind: rule.kind,
          amount: rule.amount,
          walletId: rule.walletId,
          categoryId: Value(rule.categoryId),
          date: date,
          note: Value(rule.note),
        ),
      );
      await (update(recurringTransactions)..where((r) => r.id.equals(rule.id)))
          .write(RecurringTransactionsCompanion(nextDueDate: Value(nextDue)));
    });
    return true;
  }
}
