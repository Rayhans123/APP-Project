import 'package:intl/intl.dart';

import 'format.dart' show activeLocale;

class CurrencyInfo {
  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.name,
  });

  final String code;
  final String symbol;
  final String name;
}

/// Currencies supported by the app. Amounts are stored as whole units of the
/// wallet currency (no cents), matching how the app stores Rupiah.
const List<CurrencyInfo> appCurrencies = [
  CurrencyInfo(code: 'IDR', symbol: 'Rp ', name: 'Rupiah'),
  CurrencyInfo(code: 'USD', symbol: r'$ ', name: 'Dolar AS'),
  CurrencyInfo(code: 'EUR', symbol: '€ ', name: 'Euro'),
  CurrencyInfo(code: 'SGD', symbol: r'S$ ', name: 'Dolar Singapura'),
  CurrencyInfo(code: 'MYR', symbol: 'RM ', name: 'Ringgit Malaysia'),
  CurrencyInfo(code: 'JPY', symbol: '¥ ', name: 'Yen Jepang'),
  CurrencyInfo(code: 'GBP', symbol: '£ ', name: 'Pound Inggris'),
  CurrencyInfo(code: 'AUD', symbol: r'A$ ', name: 'Dolar Australia'),
];

const String defaultCurrencyCode = 'IDR';

/// Reference USD-based rates (how many units of a currency one USD buys).
/// Used only when no live or saved rate is available yet, so a foreign wallet
/// is never treated as 1:1 with the primary currency.
const Map<String, double> fallbackUsdRates = {
  'USD': 1,
  'IDR': 16300,
  'EUR': 0.92,
  'SGD': 1.34,
  'MYR': 4.45,
  'JPY': 156,
  'GBP': 0.79,
  'AUD': 1.53,
};

/// Converts a USD-based rate table into rates relative to [primary].
Map<String, double> primaryRatesFromUsd(
  Map<String, double> usdRates,
  String primary,
) {
  final code = primary.trim().toUpperCase();
  final primaryPerUsd = usdRates[code];
  if (primaryPerUsd == null || primaryPerUsd <= 0) return {};
  final result = <String, double>{};
  for (final currency in appCurrencies) {
    if (currency.code == code) continue;
    final perUsd = usdRates[currency.code];
    if (perUsd == null || perUsd <= 0) continue;
    result[currency.code] = primaryPerUsd / perUsd;
  }
  return result;
}

/// Reference rates relative to [primary], ready for [toPrimaryAmount].
Map<String, double> fallbackRatesFor(String primary) =>
    primaryRatesFromUsd(fallbackUsdRates, primary);

/// Rate that converts one unit of [code] into [primary] using the built-in
/// market table. Returns null when either currency is unknown.
double? fallbackRate({
  required String code,
  required String primary,
}) {
  final from = code.trim().toUpperCase();
  final to = primary.trim().toUpperCase();
  if (from == to) return 1;
  final fromPerUsd = fallbackUsdRates[from];
  final toPerUsd = fallbackUsdRates[to];
  if (fromPerUsd == null || fromPerUsd <= 0) return null;
  if (toPerUsd == null || toPerUsd <= 0) return null;
  return toPerUsd / fromPerUsd;
}

String _compactNumber(double value) {
  if (value >= 100) return value.round().toString();
  final rounded = (value * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) return rounded.round().toString();
  return rounded.toStringAsFixed(1).replaceAll('.', ',');
}

/// Short form for narrow home screen widgets, e.g. `Rp1,3jt`.
String formatCompactMoney(int amount, String code) {
  final info = currencyInfo(code);
  final sign = amount < 0 ? '-' : '';
  final abs = amount.abs();
  final String text;
  if (abs >= 1000000000000) {
    text = '${_compactNumber(abs / 1000000000000)}T';
  } else if (abs >= 1000000000) {
    text = '${_compactNumber(abs / 1000000000)}M';
  } else if (abs >= 1000000) {
    text = '${_compactNumber(abs / 1000000)}jt';
  } else if (abs >= 1000) {
    text = '${_compactNumber(abs / 1000)}rb';
  } else {
    text = '$abs';
  }
  return '$sign${info.symbol.trim()}$text';
}

CurrencyInfo currencyInfo(String code) {
  final wanted = code.trim().toUpperCase();
  for (final item in appCurrencies) {
    if (item.code == wanted) return item;
  }
  return appCurrencies.first;
}

final Map<String, NumberFormat> _formatters = {};

/// Formats [amount] in whole units of the currency [code],
/// e.g. `formatMoney(1250000, 'IDR')` -> `Rp 1.250.000`.
String formatMoney(int amount, String code) {
  final info = currencyInfo(code);
  final locale = activeLocale.startsWith('en') ? 'en_US' : 'id_ID';
  final cacheKey = '${info.code}:$locale';
  final formatter = _formatters.putIfAbsent(
    cacheKey,
    () => NumberFormat.currency(
      locale: locale,
      symbol: info.symbol,
      decimalDigits: 0,
    ),
  );
  return formatter.format(amount);
}

String formatSignedMoney(
  int amount, {
  required bool isIncome,
  required String code,
}) {
  final sign = isIncome ? '+' : '-';
  return '$sign${formatMoney(amount.abs(), code)}';
}

/// Converts [amount] from [code] to [primary] using [rates].
///
/// [rates] maps a currency code to how many units of the primary currency one
/// unit of that currency is worth. When a rate is missing, the built-in
/// market table is used so amounts are never silently treated as 1:1 across
/// different currencies. Rounded to whole primary units.
double? _rateFor({
  required String code,
  required String primary,
  required Map<String, double> rates,
}) {
  final from = code.trim().toUpperCase();
  final to = primary.trim().toUpperCase();
  if (from == to) return 1;
  final rate = rates[from];
  if (rate != null && rate > 0) return rate;
  return fallbackRate(code: from, primary: to);
}

int toPrimaryAmount({
  required int amount,
  required String code,
  required String primary,
  required Map<String, double> rates,
}) {
  final from = code.trim().toUpperCase();
  final to = primary.trim().toUpperCase();
  if (from == to) return amount;
  final rate = _rateFor(code: from, primary: to, rates: rates);
  if (rate == null || rate <= 0) return 0;
  return (amount * rate).round();
}

/// Converts an amount from its own currency code into the primary currency.
typedef AmountConverter = int Function(int amount, String currencyCode);

/// Identity converter used when no conversion is requested.
int noConversion(int amount, String code) => amount;

/// Converts [amount] from currency [from] to currency [to].
///
/// [rates] maps a currency code to how many units of [primary] one unit of
/// that currency is worth (as used by [toPrimaryAmount]). A missing rate is
/// treated as 1 so old data keeps working. Rounded to whole units.
int convertAmount({
  required int amount,
  required String from,
  required String to,
  required String primary,
  required Map<String, double> rates,
}) {
  final f = from.trim().toUpperCase();
  final t = to.trim().toUpperCase();
  final p = primary.trim().toUpperCase();
  if (f == t) return amount;

  // Convert from the source currency into the primary currency.
  int inPrimary;
  if (f == p) {
    inPrimary = amount;
  } else {
    final rateFrom = _rateFor(code: f, primary: p, rates: rates);
    if (rateFrom == null || rateFrom <= 0) return 0;
    inPrimary = (amount * rateFrom).round();
  }

  // Convert from the primary currency into the target currency.
  if (t == p) return inPrimary;
  final rateTo = _rateFor(code: t, primary: p, rates: rates);
  if (rateTo == null || rateTo <= 0) return 0;
  return (inPrimary / rateTo).round();
}

