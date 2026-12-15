import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final NumberFormat _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

final NumberFormat _thousands = NumberFormat.decimalPattern('id_ID');

final DateFormat _date = DateFormat('dd MMM yyyy', 'id_ID');
final DateFormat _monthYear = DateFormat('MMMM yyyy', 'id_ID');
final DateFormat _dayMonth = DateFormat('dd MMM', 'id_ID');
final DateFormat _shortMonth = DateFormat('MMM', 'id_ID');
final DateFormat _time = DateFormat('HH:mm', 'id_ID');

/// Formats an integer rupiah amount, e.g. `1250000` -> `Rp 1.250.000`.
String formatRupiah(int amount) => _rupiah.format(amount);

String formatDate(DateTime date) => _date.format(date);

String formatMonthYear(DateTime date) => _monthYear.format(date);

String formatDayMonth(DateTime date) => _dayMonth.format(date);

/// Short label for charts, e.g. `Des`.
String formatShortMonth(DateTime date) => _shortMonth.format(date);

/// Short label for charts, e.g. `25 Nov`.
String formatShortDate(DateTime date) => _dayMonth.format(date);

String formatTime(DateTime date) => _time.format(date);

String formatSignedAmount(int amount, {required bool isIncome}) {
  final sign = isIncome ? '+' : '-';
  return '$sign${formatRupiah(amount.abs())}';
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
