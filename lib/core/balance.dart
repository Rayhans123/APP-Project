import 'db/database.dart';

/// Computes the running balance of every wallet from its initial balance and
/// all transactions:
/// - income adds to the destination wallet
/// - expense subtracts from the source wallet
/// - transfer moves money between two wallets (never counted as income/expense)
///
/// Money is always handled as integer rupiah, never floating point.
List<WalletBalance> computeWalletBalances(
  List<Wallet> wallets,
  Iterable<TransactionEntry> entries,
) {
  final delta = <int, int>{};

  void addTo(int walletId, int amount) {
    delta[walletId] = (delta[walletId] ?? 0) + amount;
  }

  for (final entry in entries) {
    switch (entry.kind) {
      case TransactionKind.income:
        addTo(entry.walletId, entry.amount);
      case TransactionKind.expense:
        addTo(entry.walletId, -entry.amount);
      case TransactionKind.transfer:
        addTo(entry.walletId, -entry.amount);
        final destination = entry.toWalletId;
        if (destination != null) addTo(destination, entry.amount);
    }
  }

  return [
    for (final wallet in wallets)
      WalletBalance(
        wallet: wallet,
        balance: wallet.initialBalance + (delta[wallet.id] ?? 0),
      ),
  ];
}
