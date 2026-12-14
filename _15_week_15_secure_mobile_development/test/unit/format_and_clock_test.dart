import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatDateTime', () {
    test('pads single-digit month, day, hour, and minute with zeros', () {
      final dt = DateTime(2026, 4, 5, 7, 9);

      expect(formatDateTime(dt), '2026-04-05 07:09');
    });
  });

  group('formatTimeAgo with FixedClock', () {
    final anchor = DateTime(2026, 5, 20, 12, 0);
    final clock = FixedClock(anchor);

    test('returns "Baru saja" for future timestamps and < 60 seconds', () {
      final future = anchor.add(const Duration(minutes: 2));
      final secondsAgo = anchor.subtract(const Duration(seconds: 59));

      expect(formatTimeAgo(future, clock: clock), 'Baru saja');
      expect(formatTimeAgo(secondsAgo, clock: clock), 'Baru saja');
    });

    test('formats minute, hour, day, and weekly boundaries accurately', () {
      final oneMinAgo = anchor.subtract(const Duration(minutes: 1));
      final fiveHoursAgo = anchor.subtract(const Duration(hours: 5));
      final sixDaysAgo = anchor.subtract(const Duration(days: 6));
      final sevenDaysAgo = anchor.subtract(const Duration(days: 7));

      expect(formatTimeAgo(oneMinAgo, clock: clock), '1 menit lalu');
      expect(formatTimeAgo(fiveHoursAgo, clock: clock), '5 jam lalu');
      expect(formatTimeAgo(sixDaysAgo, clock: clock), '6 hari lalu');
      expect(formatTimeAgo(sevenDaysAgo, clock: clock), '2026-05-13 12:00');
    });
  });

  group('normalizeRoute & parseIdFromPath', () {
    test('normalizes empty, missing-slash, and trailing-slash routes', () {
      expect(normalizeRoute('   '), '/');
      expect(normalizeRoute('notes'), '/notes');
      expect(normalizeRoute('/announcements/'), '/announcements');
      expect(normalizeRoute('/'), '/');
    });

    test(
      'parses valid trailing integer segment and returns null otherwise',
      () {
        expect(parseIdFromPath('/notes/42'), 42);
        expect(parseIdFromPath('/notes/42/'), 42);
        expect(parseIdFromPath('/notes/abc'), isNull);
        expect(parseIdFromPath('/'), isNull);
      },
    );
  });
}
