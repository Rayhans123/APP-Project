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
    // A missing rate uses the built-in market table, never 1:1.
    final eurRate = fallbackUsdRates['IDR']! / fallbackUsdRates['EUR']!;
    expect(
      toPrimaryAmount(
        amount: 10,
        code: 'EUR',
        primary: 'IDR',
        rates: rates,
      ),
      (10 * eurRate).round(),
    );
  });

  test('rupiah amounts are not shown as the same number of dollars', () {
    final usdRates = fallbackRatesFor('USD');
    expect(
      toPrimaryAmount(
        amount: 18000,
        code: 'IDR',
        primary: 'USD',
        rates: usdRates,
      ),
      1,
    );
    expect(
      convertAmount(
        amount: 18000,
        from: 'IDR',
        to: 'USD',
        primary: 'IDR',
        rates: fallbackRatesFor('IDR'),
      ),
      1,
    );
  });

  test('compact money is short enough for narrow widgets', () {
    expect(formatCompactMoney(1250000, 'IDR'), 'Rp1,3jt');
    expect(formatCompactMoney(750000, 'IDR'), 'Rp750rb');
    expect(formatCompactMoney(25000, 'IDR'), 'Rp25rb');
  });

  test('unknown currency codes fall back to IDR', () {
    expect(currencyInfo('XXX').code, 'IDR');
    expect(currencyInfo('usd').code, 'USD');
  });
}
