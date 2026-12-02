/// Central input validation for Module 1 (authentication + profiles).
///
/// Every method returns `null` when the value is valid, otherwise a short,
/// user-friendly error message. They are pure functions so they can be unit
/// tested without Flutter or Firebase.
class Validators {
  Validators._();

  // ---- Limits (kept in sync with firestore.rules) -------------------------
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;
  static const int maxNameLength = 100;
  static const int maxLongTextLength = 2000;
  static const int maxRelationshipLength = 50;
  static const int maxAge = 120;

  // Local part: letters, digits and . _ % + - ; domain: labels + TLD >= 2.
  static final RegExp _emailRegex = RegExp(
    r"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?"
    r"(?:\.[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?)*\.[A-Za-z]{2,24}$",
  );

  // Letters (any script), spaces, apostrophes, dots and hyphens.
  static final RegExp _nameRegex = RegExp(
    r"^[\p{L}\p{M}][\p{L}\p{M}\s'.\-]*$",
    unicode: true,
  );

  // Optional leading +, then digits; spaces, dashes and brackets are allowed
  // as separators and ignored when counting digits.
  static final RegExp _phoneAllowedRegex = RegExp(r'^\+?[0-9\s\-()]+$');

  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    final email = value.trim();
    if (email.length > 254 || email.contains('..') ||
        !_emailRegex.hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// At least 8 characters with an upper-case letter, a lower-case letter and
  /// a digit. (Health data deserves more than Firebase's 6-character minimum.)
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters long';
    }
    if (value.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters long';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain an uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Password must contain a lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain a number';
    }
    return null;
  }

  /// Login only checks presence: the server decides whether it is correct, and
  /// accounts created under the old (weaker) policy must still be able to sign
  /// in.
  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String? password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    final name = value.trim();
    if (name.length < 2) {
      return 'Name must be at least 2 characters';
    }
    if (name.length > maxNameLength) {
      return 'Name must be at most $maxNameLength characters';
    }
    if (!_nameRegex.hasMatch(name)) {
      return 'Name can only contain letters, spaces, . \' and -';
    }
    return null;
  }

  /// Relationship such as "Daughter" or "Primary Physician".
  static String? validateRelationship(String? value) {
    final required = validateRequired(value, 'Relationship');
    if (required != null) return required;
    if (value!.trim().length > maxRelationshipLength) {
      return 'Relationship must be at most $maxRelationshipLength characters';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final phone = value.trim();
    if (!_phoneAllowedRegex.hasMatch(phone)) {
      return 'Phone number can only contain digits, spaces, + - ( )';
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  /// Date of birth in `YYYY-MM-DD` form, not in the future and not older than
  /// [maxAge] years.
  static String? validateDateOfBirth(String? value, {DateTime? now}) {
    if (value == null || value.trim().isEmpty) {
      return 'Date of birth is required';
    }
    final text = value.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return 'Use the format YYYY-MM-DD';
    }
    final parts = text.split('-').map(int.parse).toList();
    final parsed = DateTime(parts[0], parts[1], parts[2]);
    // DateTime silently rolls over invalid dates (e.g. 2024-02-31).
    if (parsed.year != parts[0] ||
        parsed.month != parts[1] ||
        parsed.day != parts[2]) {
      return 'Enter a valid date';
    }
    final today = now ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (parsed.isAfter(todayDate)) {
      return 'Date of birth cannot be in the future';
    }
    if (parsed.isBefore(DateTime(todayDate.year - maxAge, todayDate.month,
        todayDate.day))) {
      return 'Enter a valid date of birth';
    }
    return null;
  }

  /// Optional free text (medical history, care notes) with a length cap.
  static String? validateOptionalText(String? value, String fieldName,
      {int maxLength = maxLongTextLength}) {
    if (value != null && value.trim().length > maxLength) {
      return '$fieldName must be at most $maxLength characters';
    }
    return null;
  }
}
