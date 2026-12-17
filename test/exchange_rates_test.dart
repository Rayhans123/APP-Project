import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/currencies.dart';
import 'package:keuangan/core/exchange_rates.dart';

void main() {
  test('converts USD-based rates into rates relative to the primary', () {
    final usdRates = {'USD': 1.0, 'IDR': 16000.0, 'SGD': 0.8};
    final idr = primaryRatesFromUsd(usdRates, 'IDR');
    expect(idr['USD'], 16000);
    expect(idr['SGD'], 20000);
    expect(idr.containsKey('IDR'), isFalse);
    expect(idr.containsKey('EUR'), isFalse);

    final sgd = primaryRatesFromUsd(usdRates, 'SGD');
    expect(sgd['USD'], closeTo(0.8, 0.0001));
    expect(sgd['IDR'], closeTo(0.00005, 0.0000001));

    expect(primaryRatesFromUsd(usdRates, 'EUR'), isEmpty);
  });

  test('converted rate turns an amount into the new primary value', () {
    final usdRates = {'USD': 1.0, 'IDR': 16000.0};
    final rates = primaryRatesFromUsd(usdRates, 'USD');
    final amount = toPrimaryAmount(
      amount: 160000,
      code: 'IDR',
      primary: 'USD',
      rates: rates,
    );
    expect(amount, 10);
  });

  test('re-bases stored rates when switching the primary currency', () {
    final oldRates = {'USD': 16000.0, 'SGD': 12000.0};
    final rebased = rebaseRates(
      oldPrimary: 'IDR',
      newPrimary: 'USD',
      oldRates: oldRates,
    );
    expect(rebased['IDR'], closeTo(1 / 16000, 1e-12));
    expect(rebased['SGD'], closeTo(12000 / 16000, 1e-12));
    expect(rebased.containsKey('USD'), isFalse);

    // A missing rate for the new primary cannot be re-based.
    expect(
      rebaseRates(
        oldPrimary: 'IDR',
        newPrimary: 'EUR',
        oldRates: oldRates,
      ),
      isEmpty,
    );
  });
}
