/// Input validation.
///
/// Returns `null` when valid, or a message written for a human. Every message
/// says what to do, not merely what went wrong: "Use at least 8 characters",
/// not "Invalid password".
abstract final class Validate {
  /// Deliberately permissive. RFC 5322 allows far stranger addresses than most
  /// regexes accept, and rejecting a valid address is worse than accepting an
  /// invalid one — the confirmation email is the real validator.
  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v)) {
      return 'That does not look like a valid email address';
    }
    return null;
  }

  static String? fullName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your full name';
    if (v.length < 3) return 'Enter your full name';
    if (!v.contains(' ')) return 'Enter both your first and last name';
    return null;
  }

  /// Nigerian mobile numbers: 11 digits beginning `070`, `080`, `081`, `090`,
  /// `091`, or the newer `070x`/`0916` ranges. Accepts a leading `+234` too.
  static String? nigerianPhone(String? value) {
    var v = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return 'Enter your phone number';

    if (v.startsWith('+234')) v = '0${v.substring(4)}';
    if (v.startsWith('234')) v = '0${v.substring(3)}';

    if (!RegExp(r'^0[789][01]\d{8}$').hasMatch(v)) {
      return 'Enter a valid Nigerian phone number';
    }
    return null;
  }

  /// Password strength.
  ///
  /// Length is the dominant factor — it beats a mandatory punctuation mark by
  /// a wide margin, and composition rules mostly teach people to write
  /// `Password1!`. We require length, then a mix, then screen the worst
  /// offenders outright.
  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Choose a password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v)) {
      return 'Include at least one letter';
    }
    if (!RegExp(r'\d').hasMatch(v)) return 'Include at least one number';
    if (_commonPasswords.contains(v.toLowerCase())) {
      return 'That password is too common. Choose another';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Re-enter your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? notEmpty(String? value, String field) {
    if ((value ?? '').trim().isEmpty) return 'Enter $field';
    return null;
  }

  /// A tiny, indicative denylist. The real system must check against a proper
  /// breached-password corpus (Have I Been Pwned's k-anonymity range API) on
  /// the server. Shipping the full list in the client is neither feasible nor
  /// useful — an attacker never runs your validator.
  static const _commonPasswords = {
    'password',
    'password1',
    'password123',
    '12345678',
    '123456789',
    'qwerty123',
    'letmein1',
    'iloveyou',
    'admin123',
    'welcome1',
    'abc12345',
  };
}

/// A 0–4 strength estimate for the meter under the password field.
enum PasswordStrength {
  none('', 0),
  weak('Weak', 1),
  fair('Fair', 2),
  good('Good', 3),
  strong('Strong', 4);

  const PasswordStrength(this.label, this.level);
  final String label;
  final int level;

  static PasswordStrength of(String password) {
    if (password.isEmpty) return none;

    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[A-Z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;

    // A long password beats a short cryptic one; cap short ones regardless of
    // how many character classes they cram in.
    if (password.length < 8) return weak;

    return switch (score) {
      <= 2 => weak,
      3 => fair,
      4 => good,
      _ => strong,
    };
  }
}
