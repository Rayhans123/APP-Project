import 'db/database.dart';

/// Net balance of one household member from split bills.
/// Positive means the member should receive money; negative means they owe.
class SplitBalance {
  const SplitBalance({required this.memberId, required this.net});

  final int memberId;
  final int net;

  bool get receives => net > 0;
  bool get owes => net < 0;
}

/// Computes every member's net position across [bills] and [shares].
/// A settled share no longer counts as owed. Archived bills are ignored.
List<SplitBalance> computeSplitBalances(
  List<HouseholdSplitBill> bills,
  List<HouseholdSplitShare> shares,
) {
  final net = <int, int>{};
  final activeIds = <int>{};
  for (final bill in bills) {
    if (bill.archived) continue;
    activeIds.add(bill.id);
    net[bill.payerMemberId] =
        (net[bill.payerMemberId] ?? 0) + bill.totalAmount;
  }
  for (final share in shares) {
    if (!activeIds.contains(share.splitBillId)) continue;
    if (share.settled) continue;
    net[share.memberId] = (net[share.memberId] ?? 0) - share.amount;
  }

  final result = [
    for (final entry in net.entries)
      if (entry.value != 0)
        SplitBalance(memberId: entry.key, net: entry.value),
  ];
  result.sort((a, b) => b.net.abs().compareTo(a.net.abs()));
  return result;
}

/// Splits [total] evenly into [count] whole-unit shares. The first shares
/// receive the remainder when the total cannot be divided evenly.
List<int> evenShares(int total, int count) {
  if (count <= 0) return const [];
  final base = total ~/ count;
  final remainder = total % count;
  return [for (var i = 0; i < count; i++) base + (i < remainder ? 1 : 0)];
}
