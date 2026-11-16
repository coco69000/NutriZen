import 'package:flutter_test/flutter_test.dart';
import 'package:podometre/utils/helpers.dart';

void main() {
  group('Localized number parsing helpers', () {
    test('parseLocalizedDouble handles dots, commas, and spaces', () {
      expect(parseLocalizedDouble('72.5'), 72.5);
      expect(parseLocalizedDouble('72,5'), 72.5);
      expect(parseLocalizedDouble(' 1250,75 '), 1250.75);
      expect(parseLocalizedDouble('invalid'), isNull);
    });

    test('safeParseDouble falls back to 0.0 on invalid input', () {
      expect(safeParseDouble('18,4'), 18.4);
      expect(safeParseDouble(42), 42.0);
      expect(safeParseDouble(null), 0.0);
      expect(safeParseDouble('abc'), 0.0);
    });

    test('safeParseInt handles num and localized strings', () {
      expect(safeParseInt(10), 10);
      expect(safeParseInt('12,8'), 13);
      expect(safeParseInt('abc'), 0);
    });
  });
}
