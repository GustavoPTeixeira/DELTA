import 'package:delta_app/logic/grading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatNota (BL-08, TC09)', () {
    test('a grade from 0 to 10 with a decimal comma', () {
      expect(formatNota(0, 5), '0,0');
      expect(formatNota(3, 5), '6,0');
      expect(formatNota(4, 5), '8,0');
      expect(formatNota(5, 5), '10,0');
    });

    test('rounds to one decimal place', () {
      expect(formatNota(2, 3), '6,7');
    });

    test('a quiz without questions is 0,0, not an error', () {
      expect(formatNota(0, 0), '0,0');
    });
  });

  group('resultHeadline (BL-08)', () {
    test('80% or more: "Mandou bem"', () {
      expect(resultHeadline(5, 5), 'Mandou bem');
      expect(resultHeadline(4, 5), 'Mandou bem');
    });

    test('60% to 79%: "Bom trabalho"', () {
      expect(resultHeadline(3, 5), 'Bom trabalho');
    });

    test('below 60%: "Vale revisar o texto"', () {
      expect(resultHeadline(2, 5), 'Vale revisar o texto');
      expect(resultHeadline(0, 5), 'Vale revisar o texto');
    });
  });
}
