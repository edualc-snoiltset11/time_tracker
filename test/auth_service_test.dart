// test/auth_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:time_tracker/services/auth_service.dart';

void main() {
  group('pbkdf2', () {
    test('same password and salt yield identical hash', () {
      final salt = List<int>.generate(16, (i) => i);
      expect(pbkdf2('hunter2', salt), equals(pbkdf2('hunter2', salt)));
    });

    test('different password yields different hash', () {
      final salt = List<int>.generate(16, (i) => i);
      expect(pbkdf2('hunter2', salt), isNot(equals(pbkdf2('wrong', salt))));
    });

    test('different salt yields different hash', () {
      expect(
        pbkdf2('hunter2', [1, 2, 3]),
        isNot(equals(pbkdf2('hunter2', [9, 9, 9]))),
      );
    });

    test('derived key has the requested length', () {
      final salt = List<int>.generate(16, (i) => i);
      expect(pbkdf2('hunter2', salt).length, 32);
    });
  });

  group('constantTimeEquals', () {
    test('returns true for identical lists', () {
      expect(constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
    });

    test('returns false for differing lists', () {
      expect(constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
    });

    test('returns false for different lengths', () {
      expect(constantTimeEquals([1, 2], [1, 2, 3]), isFalse);
    });
  });
}
