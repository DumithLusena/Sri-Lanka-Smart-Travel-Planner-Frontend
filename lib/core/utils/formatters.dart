class Formatters {
  Formatters._();

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String groupDigits(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write(',');
    }
    return negative ? '-$buffer' : buffer.toString();
  }

  static String money(double amount, {String currency = 'LKR', bool showCents = false}) {
    final negative = amount < 0;
    final abs = amount.abs();
    final whole = abs.floor();
    final cents = ((abs - whole) * 100).round();
    final wholeAdj = cents == 100 ? whole + 1 : whole;
    final centsAdj = cents == 100 ? 0 : cents;
    var text = '$currency ${groupDigits(wholeAdj)}';
    if (showCents && centsAdj > 0) text += '.${centsAdj.toString().padLeft(2, '0')}';
    return negative ? '-$text' : text;
  }

  static String compactMoney(double amount, {String currency = 'LKR'}) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    String trim(double v) {
      final s = v.toStringAsFixed(v >= 100 ? 0 : (v >= 10 ? 1 : 2));
      return s.contains('.') ? s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '') : s;
    }
    if (abs >= 1000000) return '$sign$currency ${trim(abs / 1000000)}M';
    if (abs >= 10000) return '$sign$currency ${trim(abs / 1000)}K';
    return '$sign${money(abs, currency: currency)}';
  }

  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseIsoDate(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
    if (match == null) return null;
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final date = DateTime(y, m, d);
    if (date.year != y || date.month != m || date.day != d) return null;
    return date;
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  static String shortDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

  static String dateRange(DateTime start, DateTime end) {
    if (start.year == end.year && start.month == end.month) {
      return start.day == end.day ? date(start) : '${start.day} – ${end.day} ${_months[end.month - 1]} ${end.year}';
    }
    if (start.year == end.year) {
      return '${start.day} ${_months[start.month - 1]} – ${end.day} ${_months[end.month - 1]} ${end.year}';
    }
    return '${date(start)} – ${date(end)}';
  }

  static int daysInclusive(DateTime start, DateTime end) {
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    return e.difference(s).inDays + 1;
  }

  static String time12h(String? hhmm) {
    if (hhmm == null || !RegExp(r'^\d{1,2}:\d{2}').hasMatch(hhmm)) return '';
    final parts = hhmm.split(':');
    final h = int.parse(parts[0]);
    final m = parts[1].substring(0, 2);
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m $suffix';
  }

  static String relative(DateTime moment, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(moment);
    if (diff.inSeconds < 45) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    return date(moment.toLocal());
  }
}
