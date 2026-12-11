import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/jalali.dart';

void main() {
  group('JDate.fromGregorian', () {
    test('Nowruz maps to 1 Farvardin', () {
      final j = JDate.fromGregorian(DateTime(2026, 3, 21));
      expect(j, const JDate(1405, 1, 1));
    });

    test('the day before Nowruz is the last day of Esfand', () {
      expect(
        JDate.fromGregorian(DateTime(2026, 3, 20)),
        const JDate(1404, 12, 29),
      );
    });

    test('handles 31-day and 30-day months', () {
      // 1404-07-01 is 2025-09-23 (Mehr 1st).
      expect(
        JDate.fromGregorian(DateTime(2025, 9, 23)),
        const JDate(1404, 7, 1),
      );
      // 1404-12-29 (end of the year) is 2026-03-20.
      expect(const JDate(1404, 12, 29).toGregorian(), DateTime(2026, 3, 20));
    });

    test('round-trips every day of a leap and a common year', () {
      for (final year in [1403, 1404, 1405]) {
        final days = jalaliYearLength(year);
        final start = JDate(year, 1, 1).toGregorian();
        for (var i = 0; i < days; i++) {
          final g = start.add(Duration(days: i));
          expect(
            JDate.fromGregorian(g).toGregorian(),
            DateTime(g.year, g.month, g.day),
            reason: '$year day $i ($g)',
          );
        }
      }
    });
  });

  group('lengths and leap years', () {
    test('first six months are 31 days, next five 30', () {
      for (var m = 1; m <= 6; m++) {
        expect(lengthOfMonth(1404, m), 31);
      }
      for (var m = 7; m <= 11; m++) {
        expect(lengthOfMonth(1404, m), 30);
      }
    });

    test('Esfand has 30 days in a leap year only', () {
      expect(isJalaliLeap(1403), isTrue);
      expect(lengthOfMonth(1403, 12), 30);
      expect(isJalaliLeap(1404), isFalse);
      expect(lengthOfMonth(1404, 12), 29);
    });

    test('year lengths match the month lengths', () {
      expect(jalaliYearLength(1403), 366);
      expect(jalaliYearLength(1404), 365);
    });
  });

  group('weekday', () {
    test('starts on Saturday', () {
      // 2026-03-21 is a Saturday, i.e. weekday 0.
      expect(JDate.fromGregorian(DateTime(2026, 3, 21)).weekday, 0);
      expect(JDate.fromGregorian(DateTime(2026, 3, 22)).weekday, 1);
      // Friday = 6.
      expect(JDate.fromGregorian(DateTime(2026, 3, 27)).weekday, 6);
    });
  });

  group('arithmetic', () {
    test('addDays walks across month and year boundaries', () {
      expect(const JDate(1404, 12, 29).addDays(1), const JDate(1405, 1, 1));
      expect(const JDate(1404, 6, 31).addDays(1), const JDate(1404, 7, 1));
      expect(const JDate(1404, 1, 1).addDays(-1), const JDate(1403, 12, 30));
    });

    test('addMonths clamps the day to the shorter month', () {
      expect(const JDate(1404, 6, 31).addMonths(1), const JDate(1404, 7, 30));
      expect(const JDate(1404, 12, 29).addMonths(1), const JDate(1405, 1, 29));
      expect(const JDate(1404, 1, 15).addMonths(12), const JDate(1405, 1, 15));
      expect(const JDate(1404, 1, 15).addMonths(-1), const JDate(1403, 12, 15));
    });

    test('monthStart and dayOfYear', () {
      expect(const JDate(1404, 7, 12).monthStart, const JDate(1404, 7, 1));
      expect(const JDate(1404, 1, 1).dayOfYear, 1);
      expect(const JDate(1404, 7, 1).dayOfYear, 187);
    });
  });
}
