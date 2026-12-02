import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/core/utils/validators.dart';

void main() {
  group('validateEmail', () {
    test('rejects empty, malformed and oversized emails', () {
      expect(Validators.validateEmail(null), 'Email is required');
      expect(Validators.validateEmail('  '), 'Email is required');
      for (final bad in [
        'invalid-email',
        'test@domain',
        'a@b',
        '@example.com',
        'user@@example.com',
        'user@exa..mple.com',
        'us er@example.com',
        'user@example.c',
      ]) {
        expect(Validators.validateEmail(bad), 'Enter a valid email address',
            reason: bad);
      }
      expect(
        Validators.validateEmail('${'a' * 250}@example.com'),
        'Enter a valid email address',
      );
    });

    test('accepts valid emails including + tags and long TLDs', () {
      for (final good in [
        'user@cognicare.ai',
        'patient123@gmail.com',
        'first.last+care@sub.example.org',
        'a_b-c@example.photography',
        '  padded@example.com  ',
      ]) {
        expect(Validators.validateEmail(good), isNull, reason: good);
      }
    });
  });

  group('validatePassword', () {
    test('enforces length and character classes', () {
      expect(Validators.validatePassword(null), 'Password is required');
      expect(Validators.validatePassword(''), 'Password is required');
      expect(Validators.validatePassword('Ab1'),
          'Password must be at least 8 characters long');
      expect(Validators.validatePassword('abcdefg1'),
          'Password must contain an uppercase letter');
      expect(Validators.validatePassword('ABCDEFG1'),
          'Password must contain a lowercase letter');
      expect(Validators.validatePassword('Abcdefgh'),
          'Password must contain a number');
      expect(Validators.validatePassword('Aa1' * 50),
          'Password must be at most 128 characters long');
    });

    test('accepts a strong password', () {
      expect(Validators.validatePassword('Secure123'), isNull);
      expect(Validators.validatePassword('Password123!'), isNull);
    });

    test('login only requires a non-empty password', () {
      expect(Validators.validateLoginPassword(''), 'Password is required');
      expect(Validators.validateLoginPassword('old6ch'), isNull);
    });
  });

  group('validateConfirmPassword', () {
    test('checks presence and match', () {
      expect(Validators.validateConfirmPassword('', 'x'),
          'Please confirm your password');
      expect(Validators.validateConfirmPassword('Pass1234', 'Pass12345'),
          'Passwords do not match');
      expect(Validators.validateConfirmPassword('Pass1234', 'Pass1234'), isNull);
    });
  });

  group('validateName', () {
    test('rejects empty, short, long and non-letter names', () {
      expect(Validators.validateName(null), 'Name is required');
      expect(Validators.validateName('A'), 'Name must be at least 2 characters');
      expect(Validators.validateName('A' * 101),
          'Name must be at most 100 characters');
      expect(Validators.validateName('John123'), isNotNull);
      expect(Validators.validateName('<script>'), isNotNull);
    });

    test('accepts real-world names', () {
      for (final n in ["Ayesha Khan", "Mary-Jane O'Neil", 'Dr. Ali', 'José Ñúñez', 'عائشہ']) {
        expect(Validators.validateName(n), isNull, reason: n);
      }
    });
  });

  group('validatePhone', () {
    test('rejects letters, too short and too long numbers', () {
      expect(Validators.validatePhone(null), 'Phone number is required');
      expect(Validators.validatePhone('123'), 'Enter a valid phone number');
      expect(Validators.validatePhone('abcdefghij'), isNotNull);
      expect(Validators.validatePhone('0300-abc4567'), isNotNull);
      expect(Validators.validatePhone('1' * 16), 'Enter a valid phone number');
    });

    test('accepts common formats', () {
      for (final p in ['03001234567', '+92 300 1234567', '(042) 111-222-333', '0300-1234567']) {
        expect(Validators.validatePhone(p), isNull, reason: p);
      }
    });
  });

  group('validateDateOfBirth', () {
    final now = DateTime(2026, 12, 1);

    test('rejects missing, badly formatted and impossible dates', () {
      expect(Validators.validateDateOfBirth('', now: now),
          'Date of birth is required');
      expect(Validators.validateDateOfBirth('01/02/1950', now: now),
          'Use the format YYYY-MM-DD');
      expect(Validators.validateDateOfBirth('1950-02-31', now: now),
          'Enter a valid date');
      expect(Validators.validateDateOfBirth('1950-13-01', now: now),
          'Enter a valid date');
    });

    test('rejects future and implausibly old dates', () {
      expect(Validators.validateDateOfBirth('2027-01-01', now: now),
          'Date of birth cannot be in the future');
      expect(Validators.validateDateOfBirth('1850-01-01', now: now),
          'Enter a valid date of birth');
    });

    test('accepts valid dates, including today and leap days', () {
      expect(Validators.validateDateOfBirth('1950-05-15', now: now), isNull);
      expect(Validators.validateDateOfBirth('2026-12-01', now: now), isNull);
      expect(Validators.validateDateOfBirth('1952-02-29', now: now), isNull);
    });
  });

  group('text length validators', () {
    test('validateOptionalText allows empty and enforces the cap', () {
      expect(Validators.validateOptionalText(null, 'Notes'), isNull);
      expect(Validators.validateOptionalText('', 'Notes'), isNull);
      expect(Validators.validateOptionalText('x' * 2000, 'Notes'), isNull);
      expect(Validators.validateOptionalText('x' * 2001, 'Notes'),
          'Notes must be at most 2000 characters');
    });

    test('validateRelationship requires a short value', () {
      expect(Validators.validateRelationship(''), 'Relationship is required');
      expect(Validators.validateRelationship('Daughter'), isNull);
      expect(Validators.validateRelationship('x' * 51),
          'Relationship must be at most 50 characters');
    });
  });
}
