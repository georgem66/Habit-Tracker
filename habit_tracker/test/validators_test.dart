import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/utils/validators.dart';

void main() {
  group('validateEmail', () {
    test('accepts common valid email addresses and trims whitespace', () {
      expect(validateEmail('ada@example.com'), isNull);
      expect(validateEmail('  grace.hopper@sub.example.co  '), isNull);
      expect(validateEmail('user+tag@example.io'), isNull);
    });

    test('requires a non-empty email', () {
      expect(validateEmail(null), 'Please enter your email');
      expect(validateEmail(''), 'Please enter your email');
      expect(validateEmail('   '), 'Please enter your email');
    });

    test('rejects malformed email addresses', () {
      const invalid = [
        'ada',
        'ada@',
        '@example.com',
        'ada@example',
        'ada@example.',
        'ada@@example.com',
        'ada lovelace@example.com',
        'ada@exa mple.com',
      ];
      for (final email in invalid) {
        expect(
          validateEmail(email),
          'Please enter a valid email',
          reason: email,
        );
      }
    });
  });

  group('validatePassword', () {
    test('requires at least six characters without trimming', () {
      expect(validatePassword(null), 'Please enter your password');
      expect(validatePassword(''), 'Please enter your password');
      expect(
        validatePassword('12345'),
        'Password must be at least 6 characters',
      );
      expect(
        validatePassword('     '),
        'Password must be at least 6 characters',
      );
      expect(validatePassword('123456'), isNull);
      expect(validatePassword('  abc  '), isNull);
    });
  });

  group('validateConfirmPassword', () {
    test('requires a matching confirmation', () {
      expect(
        validateConfirmPassword(null, 'secret1'),
        'Please confirm your password',
      );
      expect(
        validateConfirmPassword('', 'secret1'),
        'Please confirm your password',
      );
      expect(
        validateConfirmPassword('secret2', 'secret1'),
        'Passwords do not match',
      );
      expect(validateConfirmPassword('secret1', 'secret1'), isNull);
    });
  });

  group('validateDisplayName', () {
    test('requires a trimmed name of at most 50 characters', () {
      expect(validateDisplayName(null), 'Please enter your name');
      expect(validateDisplayName('   '), 'Please enter your name');
      expect(
        validateDisplayName('a' * 51),
        'Name must be 50 characters or fewer',
      );
      expect(validateDisplayName('a' * 50), isNull);
      expect(validateDisplayName('  Ada Lovelace  '), isNull);
    });
  });

  group('validateHabitTitle', () {
    test('requires a trimmed title of at most 80 characters', () {
      expect(validateHabitTitle(null), 'Please enter a title for your habit');
      expect(validateHabitTitle('   '), 'Please enter a title for your habit');
      expect(
        validateHabitTitle('a' * 81),
        'Title must be 80 characters or fewer',
      );
      expect(validateHabitTitle('a' * 80), isNull);
      expect(validateHabitTitle('  Read 20 pages  '), isNull);
    });
  });
}
