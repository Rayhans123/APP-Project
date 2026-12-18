import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/format.dart';

void main() {
  group('money formatting', () {
    test('formats rupiah with thousand separators', () {
      expect(formatRupiah(1250000), 'Rp 1.250.000');
      expect(formatRupiah(0), 'Rp 0');
    });

    test('parses formatted input back to integer', () {
      expect(parseAmount('1.250.000'), 1250000);
      expect(parseAmount(''), 0);
      expect(parseAmount('12abc3'), 123);
    });
  });

  group('transaction filter', () {
    test('compares by value so providers do not re-subscribe', () {
      final date = DateTime(2026, 11, 25);
      expect(
        TransactionFilter(kind: TransactionKind.income, from: date),
        TransactionFilter(kind: TransactionKind.income, from: date),
      );
      expect(
        TransactionFilter(kind: TransactionKind.income).hashCode,
        TransactionFilter(kind: TransactionKind.income).hashCode,
      );
    });
  });
}
