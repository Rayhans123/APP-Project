import 'package:intl/intl.dart';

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
  final formatter = _formatters.putIfAbsent(
    info.code,
    () => NumberFormat.currency(
      locale: 'id_ID',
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
/// unit of that currency is worth. A missing rate is treated as 1 so old data
/// keeps working. Rounded to whole primary units.
int toPrimaryAmount({
  required int amount,
  required String code,
  required String primary,
  required Map<String, double> rates,
}) {
  final from = code.trim().toUpperCase();
  final to = primary.trim().toUpperCase();
  if (from == to) return amount;
  final rate = rates[from];
  if (rate == null || rate <= 0) return amount;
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
    final rateFrom = rates[f];
    if (rateFrom == null || rateFrom <= 0) return amount;
    inPrimary = (amount * rateFrom).round();
  }

  // Convert from the primary currency into the target currency.
  if (t == p) return inPrimary;
  final rateTo = rates[t];
  if (rateTo == null || rateTo <= 0) return amount;
  return (inPrimary / rateTo).round();
}

/// Alias of [convertAmount] for callers that use a different name.
int convertCurrency({
  required int amount,
  required String from,
  required String to,
  required String primary,
  required Map<String, double> rates,
}) =>
    convertAmount(
      amount: amount,
      from: from,
      to: to,
      primary: primary,
      rates: rates,
    );

/// Alias of [convertAmount].
int exchangeAmount({
  required int amount,
  required String from,
  required String to,
  required String primary,
  required Map<String, double> rates,
}) =>
    convertAmount(
      amount: amount,
      from: from,
      to: to,
      primary: primary,
      rates: rates,
    );

/// Alias of [convertAmount].
int toCurrencyAmount({
  required int amount,
  required String from,
  required String to,
  required String primary,
  required Map<String, double> rates,
}) =>
    convertAmount(
      amount: amount,
      from: from,
      to: to,
      primary: primary,
      rates: rates,
    );

/// Alias of [convertAmount].
int convertMoney({
  required int amount,
  required String from,
  required String to,
  required String primary,
  required Map<String, double> rates,
}) =>
    convertAmount(
      amount: amount,
      from: from,
      to: to,
      primary: primary,
      rates: rates,
    );
