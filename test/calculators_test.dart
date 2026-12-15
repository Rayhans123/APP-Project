import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/core/calculators.dart';

void main() {
  group('parseDecimal', () {
    test('reads comma and dot', () {
      expect(parseDecimal('6,5'), 6.5);
      expect(parseDecimal('6.5'), 6.5);
      expect(parseDecimal(''), 0);
    });
  });

  group('compoundFinalValue', () {
    test('no interest adds deposits only', () {
      expect(
        compoundFinalValue(
          principal: 1000000,
          monthlyDeposit: 100000,
          annualRatePercent: 0,
          years: 1,
        ),
        2200000,
      );
    });

    test('interest grows the balance', () {
      final result = compoundFinalValue(
        principal: 1000000,
        monthlyDeposit: 0,
        annualRatePercent: 12,
        years: 1,
      );
      expect(result, 1126825);
    });
  });

  group('futureValueOfMonthly', () {
    test('without interest it is a plain sum', () {
      expect(
        futureValueOfMonthly(monthly: 100000, annualRatePercent: 0, years: 2),
        2400000,
      );
    });

    test('with interest the result is larger', () {
      expect(
        futureValueOfMonthly(monthly: 100000, annualRatePercent: 12, years: 1),
        greaterThan(1200000),
      );
    });
  });

  group('splitPerPerson', () {
    test('splits evenly', () {
      expect(splitPerPerson(total: 300000, people: 3, taxPercent: 0), 100000);
    });

    test('adds tax and guards zero people', () {
      expect(splitPerPerson(total: 110000, people: 0, taxPercent: 10), 121000);
    });
  });
}
