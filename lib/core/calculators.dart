import 'dart:math' as math;

/// Reads a decimal from user text. Accepts a comma or a dot as separator.
/// Returns 0 for empty or invalid input.
double parseDecimal(String text) {
  final cleaned = text.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
  return double.tryParse(cleaned) ?? 0;
}

/// Final balance of a saving that grows every month.
///
/// [principal] is the starting amount, [monthlyDeposit] is added at the end of
/// each month, and [annualRatePercent] is the yearly interest in percent.
int compoundFinalValue({
  required int principal,
  required int monthlyDeposit,
  required double annualRatePercent,
  required int years,
}) {
  final months = years < 1 ? 1 : years * 12;
  final rate = annualRatePercent / 100 / 12;
  final growth = math.pow(1 + rate, months).toDouble();
  final deposits = rate == 0
      ? monthlyDeposit * months
      : monthlyDeposit * (growth - 1) / rate;
  return (principal * growth + deposits).round();
}

/// Future value of putting [monthly] aside every month for [years].
int futureValueOfMonthly({
  required int monthly,
  required double annualRatePercent,
  required int years,
}) {
  final months = years < 1 ? 1 : years * 12;
  final rate = annualRatePercent / 100 / 12;
  if (rate == 0) return monthly * months;
  final growth = math.pow(1 + rate, months).toDouble();
  return (monthly * (growth - 1) / rate).round();
}

/// Share of one person from a bill, after tax and service in percent.
int splitPerPerson({
  required int total,
  required int people,
  required double taxPercent,
}) {
  final count = people < 1 ? 1 : people;
  final withTax = total * (1 + taxPercent / 100);
  return (withTax / count).round();
}
