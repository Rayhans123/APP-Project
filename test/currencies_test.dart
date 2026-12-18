import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/currencies.dart';

void main() {
  test('formats amounts with the currency symbol', () {
    expect(formatMoney(1250000, 'IDR'), 'Rp 1.250.000');
    expect(formatMoney(12, 'USD'), r'$ 12');
    expect(formatMoney(500, 'JPY'), '¥ 500');
  });

  test('converts a foreign amount into the primary currency', () {
    final rates = {'USD': 16000.0, 'SGD': 12000.0};
    expect(
      toPrimaryAmount(
        amount: 10,
        code: 'USD',
        primary: 'IDR',
        rates: rates,
      ),
      160000,
    );
    expect(
      toPrimaryAmount(
        amount: 50000,
        code: 'IDR',
        primary: 'IDR',
        rates: rates,
      ),
      50000,
    );
    // A currency without a rate is left unchanged.
    expect(
      toPrimaryAmount(
        amount: 10,
        code: 'EUR',
        primary: 'IDR',
        rates: rates,
      ),
      10,
    );
  });

  test('unknown currency codes fall back to IDR', () {
    expect(currencyInfo('XXX').code, 'IDR');
    expect(currencyInfo('usd').code, 'USD');
  });
}
