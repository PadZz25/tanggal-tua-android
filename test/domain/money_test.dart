import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/money.dart';

void main() {
  group('money domain functions', () {
    test('formatShort and formatHeroShort match Indonesian shorthand', () {
      expect(formatShort(750), 'Rp 750');
      expect(formatShort(-750), '${minusSign}Rp 750');
      expect(formatShort(36000), '36rb');
      expect(formatShort(36500), '36,5rb');
      expect(formatShort(1500000), '1,5jt');
      expect(formatShort(1000000), '1jt');
      expect(formatShort(999950), '1jt');
      expect(formatHeroShort(36000), 'Rp 36rb');
      expect(formatHeroShort(65400), 'Rp 65,4rb');
      expect(formatHeroShort(-8000), '${minusSign}Rp 8rb');
      expect(formatHeroShort(1500000), 'Rp 1,5jt');
    });

    test('formatFull formats full Rupiah with U+2212 minus sign', () {
      expect(formatFull(0), 'Rp 0');
      expect(formatFull(36000), 'Rp 36.000');
      expect(formatFull(845000), 'Rp 845.000');
      expect(formatFull(1500000), 'Rp 1.500.000');
      expect(formatFull(-20000), '${minusSign}Rp 20.000');
    });

    test('formatSpokenRupiah produces readable screen-reader copy', () {
      expect(formatSpokenRupiah(845000), '845 ribu rupiah');
      expect(formatSpokenRupiah(2000000), '2 juta rupiah');
      expect(formatSpokenRupiah(-20000), 'minus 20 ribu rupiah');
      expect(formatSpokenRupiah(12500), '12.500 rupiah');
    });

    test('parseNominalInput handles shorthand, plain, grouped, and invalid', () {
      expect(parseNominalInput('18rb'), 18000);
      expect(parseNominalInput('2k'), 2000);
      expect(parseNominalInput('2,5ribu'), 2500);
      expect(parseNominalInput('1,5jt'), 1500000);
      expect(parseNominalInput('1.5 juta'), 1500000);
      expect(parseNominalInput('Rp 25.000'), 25000);
      expect(parseNominalInput('845000'), 845000);
      expect(parseNominalInput(''), isNull);
      expect(parseNominalInput('abc'), isNull);
      expect(parseNominalInput('12.34'), isNull);
    });

    test('isValidAmount enforces 1..1_000_000_000', () {
      expect(isValidAmount(0), isFalse);
      expect(isValidAmount(-100), isFalse);
      expect(isValidAmount(1), isTrue);
      expect(isValidAmount(maxAmount), isTrue);
      expect(isValidAmount(maxAmount + 1), isFalse);
    });
  });
}
