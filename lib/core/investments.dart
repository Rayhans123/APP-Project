import 'package:material_ui/material_ui.dart';

import 'currencies.dart';
import 'db/database.dart';

extension InvestmentTypeLabel on InvestmentType {
  String get label => switch (this) {
    InvestmentType.stock => 'Saham',
    InvestmentType.mutualFund => 'Reksa Dana',
    InvestmentType.crypto => 'Kripto',
    InvestmentType.gold => 'Emas',
    InvestmentType.deposit => 'Deposito',
    InvestmentType.other => 'Lainnya',
  };

  IconData get icon => switch (this) {
    InvestmentType.stock => Icons.show_chart,
    InvestmentType.mutualFund => Icons.pie_chart_outline,
    InvestmentType.crypto => Icons.currency_bitcoin,
    InvestmentType.gold => Icons.workspace_premium_outlined,
    InvestmentType.deposit => Icons.account_balance_outlined,
    InvestmentType.other => Icons.inventory_2_outlined,
  };
}

class InvestmentProgress {
  const InvestmentProgress(this.investment);

  final Investment investment;

  int get invested => investment.investedAmount;

  int get currentValue => investment.currentValue;

  /// Positive when the holding is worth more than its cost.
  int get gain => currentValue - invested;

  bool get isGain => gain >= 0;

  /// Gain as a share of the invested amount; zero when nothing was invested.
  double get returnRatio => invested <= 0 ? 0 : gain / invested;

  int get returnPercent => (returnRatio * 100).round();
}

class InvestmentSummary {
  const InvestmentSummary({
    required this.totalInvested,
    required this.totalValue,
  });

  final int totalInvested;
  final int totalValue;

  int get gain => totalValue - totalInvested;

  bool get isGain => gain >= 0;

  double get returnRatio =>
      totalInvested <= 0 ? 0 : gain / totalInvested;

  int get returnPercent => (returnRatio * 100).round();
}

InvestmentSummary summarizeInvestments(
  Iterable<Investment> items, {
  AmountConverter converter = noConversion,
}) {
  var invested = 0;
  var value = 0;
  for (final item in items) {
    if (item.archived) continue;
    invested += converter(item.investedAmount, item.currencyCode);
    value += converter(item.currentValue, item.currencyCode);
  }
  return InvestmentSummary(totalInvested: invested, totalValue: value);
}
