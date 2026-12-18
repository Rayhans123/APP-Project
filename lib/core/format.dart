import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'currencies.dart';

/// Primary currency currently shown across the app. Updated by the currency
/// setting so existing formatters follow the chosen currency.
String activeCurrencyCode = defaultCurrencyCode;

/// Locale used by the date formatters, e.g. `id_ID` or `en_US`.
String activeLocale = 'id_ID';

final NumberFormat _thousands = NumberFormat.decimalPattern('id_ID');

DateFormat _date = DateFormat('dd MMM yyyy', 'id_ID');
DateFormat _monthYear = DateFormat('MMMM yyyy', 'id_ID');
DateFormat _dayMonth = DateFormat('dd MMM', 'id_ID');
DateFormat _shortMonth = DateFormat('MMM', 'id_ID');
DateFormat _time = DateFormat('HH:mm', 'id_ID');

/// Rebuilds the cached date formatters for [locale]. Safe to call repeatedly.
void setFormatLocale(String locale) {
  final normalized = locale.contains('_') ? locale : '${locale}_${locale.toUpperCase()}';
  if (normalized == activeLocale) return;
  activeLocale = normalized;
  _date = DateFormat('dd MMM yyyy', normalized);
  _monthYear = DateFormat('MMMM yyyy', normalized);
  _dayMonth = DateFormat('dd MMM', normalized);
  _shortMonth = DateFormat('MMM', normalized);
  _time = DateFormat('HH:mm', normalized);
}

/// Formats an integer amount in the active primary currency,
/// e.g. `1250000` -> `Rp 1.250.000`.
String formatRupiah(int amount) => formatMoney(amount, activeCurrencyCode);

/// Symbol of the active primary currency, e.g. `Rp `.
String get activeCurrencySymbol => currencyInfo(activeCurrencyCode).symbol;

String formatDate(DateTime date) => _date.format(date);

String formatMonthYear(DateTime date) => _monthYear.format(date);

String formatDayMonth(DateTime date) => _dayMonth.format(date);

/// Short label for charts, e.g. `Des`.
String formatShortMonth(DateTime date) => _shortMonth.format(date);

/// Short label for charts, e.g. `25 Nov`.
String formatShortDate(DateTime date) => _dayMonth.format(date);

String formatTime(DateTime date) => _time.format(date);

String formatSignedAmount(
  int amount, {
  required bool isIncome,
  String? currencyCode,
}) {
  final sign = isIncome ? '+' : '-';
  return '$sign${formatMoney(amount.abs(), currencyCode ?? activeCurrencyCode)}';
}

/// `Hari ini`, `Kemarin`, or `25 Nov 2026`.
String formatRelativeDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return formatDate(date);
}

/// Parses user input like `1.250.000` back to `1250000`.
int parseAmount(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

String formatAmountInput(int amount) => _thousands.format(amount);

/// Formats digits with thousand separators while typing.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue();
    }
    final limited = digits.length > 15 ? digits.substring(0, 15) : digits;
    final formatted = formatAmountInput(int.parse(limited));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
