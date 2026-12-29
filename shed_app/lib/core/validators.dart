abstract final class Validators {
  static final RegExp _indianPhone = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _sixDigitOtp = RegExp(r'^\d{6}$');
  static final RegExp _fourDigitCode = RegExp(r'^\d{4}$');

  /// Strips spaces, dashes, and leading +91/91/0 to obtain a 10-digit Indian mobile number.
  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return digits;
  }

  static String? validatePhone(String? raw) {
    final normalized = normalizePhone(raw ?? '');
    if (!_indianPhone.hasMatch(normalized)) {
      return 'Enter a valid 10-digit Indian mobile number';
    }
    return null;
  }

  static String? validateOtp(String? raw) {
    final code = (raw ?? '').trim();
    if (!_sixDigitOtp.hasMatch(code)) {
      return 'Enter the 6-digit OTP';
    }
    return null;
  }

  static String? validateDeliveryOtp(String? raw) {
    final code = (raw ?? '').trim();
    if (!_fourDigitCode.hasMatch(code)) {
      return 'Enter the 4-digit delivery OTP';
    }
    return null;
  }

  static String? validateLandmark(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.length < 5) {
      return 'Enter a nearby landmark (at least 5 characters)';
    }
    if (trimmed.length > 120) {
      return 'Landmark must be 120 characters or fewer';
    }
    return null;
  }

  static String? validateAddressLabel(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'Enter a label (e.g. Home, Work)';
    if (trimmed.length > 40) return 'Keep label under 40 characters';
    return null;
  }

  static String? validateAadhaarLast4(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (!_fourDigitCode.hasMatch(trimmed)) {
      return 'Enter only the last 4 digits of Aadhaar';
    }
    return null;
  }
}

