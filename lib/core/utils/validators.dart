class Validators {
  Validators._();

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final RegExp _phone = RegExp(r'^(?=(?:\D*\d){7})\+?[0-9 ()-]{7,20}$');

  static String? required(String? value, [String label = 'This field']) {
    if (value == null || value.trim().isEmpty) return '$label is required';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (v.length > 255 || !_email.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Password must be at least 8 characters';
    if (v.length > 72) return 'Password must be at most 72 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v)) return 'Password must contain at least one letter';
    if (!RegExp(r'\d').hasMatch(v)) return 'Password must contain at least one number';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? fullName(String? value) => length(value, 2, 100, 'Full name');

  static String? length(String? value, int min, int max, String label) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return '$label is required';
    if (v.length < min) return '$label must be at least $min characters';
    if (v.length > max) return '$label must be at most $max characters';
    return null;
  }

  static String? optionalMax(String? value, int max, [String label = 'This field']) {
    if (value != null && value.trim().length > max) return '$label must be at most $max characters';
    return null;
  }

  static String? requiredPhone(String? value) =>
      required(value, 'Mobile number') ?? phone(value);

  static String? phone(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    if (!_phone.hasMatch(v)) return 'Enter a valid phone number';
    return null;
  }

  static String? amount(String? value, {bool allowZero = false, String label = 'Amount'}) {
    final v = (value ?? '').replaceAll(',', '').trim();
    if (v.isEmpty) return '$label is required';
    final parsed = double.tryParse(v);
    if (parsed == null) return 'Enter a valid number';
    if (parsed < 0) return '$label cannot be negative';
    if (!allowZero && parsed == 0) return '$label must be greater than zero';
    if (parsed > 9999999999.99) return '$label is too large';
    return null;
  }

  static double parseAmount(String value) => double.parse(value.replaceAll(',', '').trim());

  static String? travellers(String? value) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null) return 'Enter the number of travellers';
    if (n < 1) return 'At least 1 traveller';
    if (n > 50) return 'At most 50 travellers';
    return null;
  }

  static String? dateRange(DateTime? start, DateTime? end, {int maxDays = 60}) {
    if (start == null || end == null) return 'Select start and end dates';
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    if (e.isBefore(s)) return 'End date must be on or after the start date';
    if (e.difference(s).inDays + 1 > maxDays) return 'Trips can be at most $maxDays days long';
    return null;
  }

  static String? timeRange(String? start, String? end) {
    if (start != null && end != null && start.isNotEmpty && end.isNotEmpty && end.compareTo(start) < 0) {
      return 'End time must be after the start time';
    }
    return null;
  }

  static String? url(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    final uri = Uri.tryParse(v);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) {
      return 'Enter a valid http(s) URL';
    }
    return null;
  }
}
