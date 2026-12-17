import 'currencies.dart';
import 'db/database.dart';

class MemberSpend {
  const MemberSpend({
    required this.member,
    required this.spent,
    required this.income,
    required this.count,
  });

  /// Null for expenses that are not assigned to any member.
  final HouseholdMember? member;
  final int spent;
  final int income;
  final int count;
}

/// Expense and income totals of each household member for the month of
/// [anchor]. Transfers are never counted. Amounts are converted to the
/// primary currency with [converter].
class HouseholdSummary {
  const HouseholdSummary({required this.perMember, required this.totalSpent});

  final List<MemberSpend> perMember;
  final int totalSpent;
}

HouseholdSummary summarizeHousehold({
  required List<HouseholdMember> members,
  required List<TransactionDetails> transactions,
  required DateTime anchor,
  AmountConverter converter = noConversion,
}) {
  final spent = <int?, int>{};
  final income = <int?, int>{};
  final count = <int?, int>{};

  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind == TransactionKind.transfer) continue;
    if (entry.date.year != anchor.year || entry.date.month != anchor.month) {
      continue;
    }
    final amount = converter(entry.amount, item.wallet.currencyCode);
    final id = entry.memberId;
    count[id] = (count[id] ?? 0) + 1;
    if (entry.kind == TransactionKind.expense) {
      spent[id] = (spent[id] ?? 0) + amount;
    } else if (entry.kind == TransactionKind.income) {
      income[id] = (income[id] ?? 0) + amount;
    }
  }

  final activeMembers = members.where((m) => !m.archived).toList();
  final result = <MemberSpend>[
    for (final member in activeMembers)
      MemberSpend(
        member: member,
        spent: spent[member.id] ?? 0,
        income: income[member.id] ?? 0,
        count: count[member.id] ?? 0,
      ),
    if ((spent[null] ?? 0) != 0 ||
        (income[null] ?? 0) != 0 ||
        (count[null] ?? 0) != 0)
      MemberSpend(
        member: null,
        spent: spent[null] ?? 0,
        income: income[null] ?? 0,
        count: count[null] ?? 0,
      ),
  ]..sort((a, b) => b.spent.compareTo(a.spent));

  final totalSpent = spent.values.fold<int>(0, (sum, value) => sum + value);
  return HouseholdSummary(perMember: result, totalSpent: totalSpent);
}
