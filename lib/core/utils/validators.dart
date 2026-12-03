/// Form validators shared across the app.
/// Each returns null if valid, or an error message.
class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[\w.+-]+@[a-zA-Z\d-]+(\.[a-zA-Z\d-]+)*\.[a-zA-Z]{2,}$',
  );

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (!_emailRegex.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  /// Strong password rules (used on registration).
  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Password must be at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Password must contain letters and numbers';
    }
    return null;
  }

  /// Login only checks that a password was entered.
  static String? loginPassword(String? value) {
    if ((value ?? '').isEmpty) return 'Password is required';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Please confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name';
    }
    final name = value.trim();
    if (!RegExp(r"^[a-zA-Z\u0600-\u06FF\s]+$").hasMatch(name)) {
      return 'Name must contain letters only';
    }
    if (name.length < 3) {
      return 'Name must be at least 3 characters';
    }

    return null;
  }

  /// Egyptian mobile numbers:
  /// 01012345678 / +201012345678 / 00201012345678
  static String? phone(String? value) {
    final v = (value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
    if (v.isEmpty) return 'Phone number is required';
    if (!RegExp(r'^(\+20|0020|0)1[0125]\d{8}$').hasMatch(v)) {
      return 'Enter a valid Egyptian mobile number (e.g. 01012345678)';
    }
    return null;
  }
}
