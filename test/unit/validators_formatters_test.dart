import 'package:flutter_test/flutter_test.dart';
import 'package:sri_lanka_travel_planner/core/utils/formatters.dart';
import 'package:sri_lanka_travel_planner/core/utils/uuid.dart';
import 'package:sri_lanka_travel_planner/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), 'Email is required');
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email(' traveller@example.lk '), isNull);
    });

    test('password policy mirrors the backend', () {
      expect(Validators.password('short1'), contains('at least 8'));
      expect(Validators.password('abcdefgh'), contains('number'));
      expect(Validators.password('12345678'), contains('letter'));
      expect(Validators.password('a1${'x' * 80}'), contains('at most 72'));
      expect(Validators.password('Ceylon2026'), isNull);
    });

    test('confirm password', () {
      expect(Validators.confirmPassword('a', 'b'), 'Passwords do not match');
      expect(Validators.confirmPassword('same', 'same'), isNull);
    });

    test('amount parsing and limits', () {
      expect(Validators.amount(''), contains('required'));
      expect(Validators.amount('abc'), 'Enter a valid number');
      expect(Validators.amount('-1'), contains('negative'));
      expect(Validators.amount('0'), contains('greater than zero'));
      expect(Validators.amount('0', allowZero: true), isNull);
      expect(Validators.amount('12,500.50'), isNull);
      expect(Validators.parseAmount('12,500.50'), 12500.5);
    });

    test('date range: order and maximum length', () {
      final start = DateTime(2027, 1, 10);
      expect(Validators.dateRange(null, start), isNotNull);
      expect(Validators.dateRange(start, DateTime(2027, 1, 9)), contains('on or after'));
      expect(Validators.dateRange(start, DateTime(2027, 1, 23), maxDays: 14), isNull); // 14 days inclusive
      expect(Validators.dateRange(start, DateTime(2027, 1, 24), maxDays: 14), contains('at most 14'));
    });

    test('time range, phone, url, travellers', () {
      expect(Validators.timeRange('10:00', '09:00'), isNotNull);
      expect(Validators.timeRange('09:00', '10:00'), isNull);
      expect(Validators.phone(''), isNull);
      expect(Validators.phone('+94 77 123 4567'), isNull);
      expect(Validators.phone('call me'), isNotNull);
      expect(Validators.phone('-------'), isNotNull);
      expect(Validators.requiredPhone(' '), 'Mobile number is required');
      expect(Validators.requiredPhone('0771234567'), isNull);
      expect(Validators.url('http://10.0.2.2:3000/api'), isNull);
      expect(Validators.url('ftp://x'), isNotNull);
      expect(Validators.travellers('0'), isNotNull);
      expect(Validators.travellers('4'), isNull);
    });
  });

  group('Formatters', () {
    test('money with thousands separators', () {
      expect(Formatters.money(0), 'LKR 0');
      expect(Formatters.money(1234567), 'LKR 1,234,567');
      expect(Formatters.money(1500.5, showCents: true), 'LKR 1,500.50');
      expect(Formatters.money(-2500), '-LKR 2,500');
      expect(Formatters.money(99.999, showCents: true), 'LKR 100');
    });

    test('compact money', () {
      expect(Formatters.compactMoney(1250000), 'LKR 1.25M');
      expect(Formatters.compactMoney(45000), 'LKR 45K');
      expect(Formatters.compactMoney(100000), 'LKR 100K');
      expect(Formatters.compactMoney(9500), 'LKR 9,500');
    });

    test('ISO dates round-trip and reject invalid dates', () {
      final d = DateTime(2027, 3, 9);
      expect(Formatters.isoDate(d), '2027-03-09');
      expect(Formatters.parseIsoDate('2027-03-09'), d);
      expect(Formatters.parseIsoDate('2027-02-30'), isNull);
      expect(Formatters.parseIsoDate('nope'), isNull);
    });

    test('date ranges and durations', () {
      expect(Formatters.dateRange(DateTime(2026, 12, 12), DateTime(2026, 12, 16)), '12 – 16 Dec 2026');
      expect(Formatters.dateRange(DateTime(2026, 12, 28), DateTime(2027, 1, 2)), '28 Dec 2026 – 2 Jan 2027');
      expect(Formatters.daysInclusive(DateTime(2028, 2, 27), DateTime(2028, 3, 1)), 4);
    });

    test('12-hour times and relative time', () {
      expect(Formatters.time12h('07:30'), '7:30 AM');
      expect(Formatters.time12h('12:05'), '12:05 PM');
      expect(Formatters.time12h('00:00'), '12:00 AM');
      expect(Formatters.time12h(null), '');
      final now = DateTime(2027, 1, 1, 12);
      expect(Formatters.relative(now.subtract(const Duration(seconds: 10)), now: now), 'just now');
      expect(Formatters.relative(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
    });
  });

  test('UUID v4 generator produces valid, unique ids', () {
    final ids = List.generate(500, (_) => Uuid.v4());
    expect(ids.every(Uuid.isValidV4), isTrue);
    expect(ids.toSet().length, ids.length);
  });
}
