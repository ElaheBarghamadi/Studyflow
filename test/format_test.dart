import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/format.dart';
import 'package:studyflow/core/strings.dart';

void main() {
  group('fmtHms', () {
    test('drops the hour part below one hour', () {
      expect(fmtHms(0), '00:00');
      expect(fmtHms(65 * 1000), '01:05');
    });

    test('shows hours with two digits each', () {
      expect(fmtHms((2 * 3600 + 3 * 60 + 4) * 1000), '02:03:04');
    });

    test('floors partial seconds', () {
      expect(fmtHms(1999), '00:01');
    });

    test('persian digits when asked', () {
      expect(fmtHms(65 * 1000, fa: true), '۰۱:۰۵');
    });
  });

  group('fmtDate', () {
    test('gregorian', () {
      expect(fmtDate(DateTime(2026, 3, 9), jalali: false), '2026-03-09');
    });

    test('jalali with persian digits', () {
      // 2026-03-21 is Nowruz 1405.
      expect(fmtDate(DateTime(2026, 3, 21), jalali: true), '۱۴۰۵/۰۱/۰۱');
    });
  });

  group('daysBetween', () {
    test('counts calendar days, not 24h spans', () {
      expect(daysBetween(DateTime(2026, 5, 1, 23), DateTime(2026, 5, 2, 1)), 1);
    });

    test('negative when the target is in the past', () {
      expect(daysBetween(DateTime(2026, 5, 10), DateTime(2026, 5, 1)), -9);
    });

    test('same day is zero regardless of the time', () {
      expect(
        daysBetween(DateTime(2026, 5, 10, 8), DateTime(2026, 5, 10, 22)),
        0,
      );
    });

    test('survives a DST change (23-hour day)', () {
      // Europe/Berlin switches to summer time on 2026-03-29.
      expect(
        daysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 29, 1)),
        1,
      );
    });
  });

  test('toFaDigits only touches ASCII digits', () {
    expect(toFaDigits('a1b2/34'), 'a۱b۲/۳۴');
  });

  test('trimNum drops trailing zeros', () {
    expect(trimNum(12), '12');
    expect(trimNum(12.5), '12.5');
  });

  group('localization', () {
    test('every key exists in both languages', () {
      final fa = S(const Locale('fa'));
      final en = S(const Locale('en'));
      // Any key that exists only in one map surfaces as the raw key.
      for (final key in [
        'dashboard',
        'subjects',
        'timer',
        'planner',
        'exams',
        'analytics',
        'settings',
        'notes',
        'add',
        'cancel',
        'delete',
        'save',
        'start',
        'pause',
        'resume',
        'stop',
        'focus',
        'shortBreak',
        'longBreak',
        'importError',
        'invalidNumber',
        'required',
        'confirmDelete',
      ]) {
        expect(fa.t(key), isNot(key), reason: 'missing fa: $key');
        expect(en.t(key), isNot(key), reason: 'missing en: $key');
      }
    });

    test('direction follows the language', () {
      expect(S(const Locale('fa')).textDirection, TextDirection.rtl);
      expect(S(const Locale('en')).textDirection, TextDirection.ltr);
    });

    test('unknown keys fall back to the key itself', () {
      expect(S(const Locale('en')).t('nope'), 'nope');
    });
  });

  group('number entry from any keyboard', () {
    test('converts Persian and Arabic-Indic digits', () {
      expect(toLatinDigits('۱۲۳'), '123');
      expect(toLatinDigits('٤٥٦'), '456');
      expect(toLatinDigits('۱a۲'), '1a2');
    });

    test('parses what people actually type', () {
      expect(parseIntLoose('۴۵'), 45);
      expect(parseIntLoose('45'), 45);
      expect(parseIntLoose(' ٣٠ '), 30);
      expect(parseIntLoose(''), isNull);
      expect(parseIntLoose('abc'), isNull);
      expect(parseLooseNumber('۱۲٫۵'), 12.5);
      expect(parseLooseNumber('12.5'), 12.5);
      expect(parseLooseNumber('۱۲/۵'), 12.5);
      expect(parseIntLoose('۹۰'), 90);
    });

    test('reads a duration as h:mm, mm or h:mm:ss', () {
      expect(parseDurationLoose('۱:۳۰'), const Duration(minutes: 90));
      expect(parseDurationLoose('1:30'), const Duration(minutes: 90));
      expect(parseDurationLoose('45'), const Duration(minutes: 45));
      expect(parseDurationLoose('۰۲:۰۰:۳۰'),
          const Duration(hours: 2, seconds: 30));
      // Nonsense is rejected instead of silently becoming zero.
      expect(parseDurationLoose('1:99'), isNull);
      expect(parseDurationLoose(''), isNull);
      expect(parseDurationLoose('::'), isNull);
    });
  });

  group('wall-clock entry', () {
    final day = DateTime(2026, 6, 2);
    test('accepts Persian, Arabic-Indic and Latin digits', () {
      expect(parseClockOn(day, '۹:۳۰'), DateTime(2026, 6, 2, 9, 30));
      expect(parseClockOn(day, '٩:٣٠'), DateTime(2026, 6, 2, 9, 30));
      expect(parseClockOn(day, '9:30'), DateTime(2026, 6, 2, 9, 30));
      expect(parseClockOn(day, ' 9:30 '), DateTime(2026, 6, 2, 9, 30));
    });

    test('a bare number is a whole hour', () {
      expect(parseClockOn(day, '۱۸'), DateTime(2026, 6, 2, 18));
      expect(parseClockOn(day, '18'), DateTime(2026, 6, 2, 18));
      expect(parseClockOn(day, '24'), isNull);
      expect(parseClockOn(day, '99'), isNull);
    });

    test('seconds and half-written values behave predictably', () {
      expect(parseClockOn(day, '۰۹:۳۰:۱۵'), DateTime(2026, 6, 2, 9, 30, 15));
      expect(parseClockOn(day, '9:'), DateTime(2026, 6, 2, 9));
      expect(parseClockOn(day, '9:75'), isNull);
      expect(parseClockOn(day, ''), isNull);
      expect(parseClockOn(day, 'abc'), isNull);
      expect(parseClockOn(day, '1:2:3:4'), isNull);
      // Words are rejected instead of quietly becoming midnight.
      expect(parseClockOn(day, 'abc:30'), isNull);
      // Only the hour is required: "9:", "9:5" and ":30" are still being typed.
      expect(parseClockOn(day, ':30'), DateTime(2026, 6, 2, 0, 30));
      expect(parseClockOn(day, '9:30:xx'), isNull);
    });
  });

  group('durations are spoken, not dumped', () {
    final s = S(const Locale('fa'));
    test('over an hour it says hours and minutes', () {
      expect(durLabel(60, s), '۱ ساعت');
      expect(durLabel(80, s), '۱ ساعت و ۲۰ دقیقه');
      expect(durLabel(125, s), '۲ ساعت و ۵ دقیقه');
    });

    test('under an hour it stays in minutes', () {
      expect(durLabel(1, s), '۱ دقیقه');
      expect(durLabel(59, s), '۵۹ دقیقه');
    });

    test('zero stays zero, in minutes', () {
      expect(durLabel(0, s), '۰ دقیقه');
      expect(durLabel(0, S(const Locale('en'))), '0 min');
    });

    test('under a minute it switches to seconds instead of saying zero', () {
      expect(durLabel(0, s, seconds: 35), '۳۵ ثانیه');
      expect(durLabel(0, s, seconds: 5), '۵ ثانیه');
      // Minutes and seconds are combined, never one replacing the other.
      expect(durLabel(1, s, seconds: 45), '۱ دقیقه');
      expect(durLabel(2, s, seconds: 45), '۲ دقیقه');
      expect(durLabel(0, s, seconds: 45), '۴۵ ثانیه');
    });

    test('minutes and seconds passed together add up, not win over each other', () {
      // A 75-second session reads as one whole minute, not 75 seconds.
      expect(durationParts(1, seconds: 15), (75, 0, 1, 15));
      expect(durLabel(90, s), '۱ ساعت و ۳۰ دقیقه');
      expect(durLabel(90, s, seconds: 30), '۱ ساعت و ۳۰ دقیقه');
    });

    test('English says the same thing without the digits swap', () {
      final en = S(const Locale('en'));
      expect(durLabel(80, en), '1 h and 20 min');
      expect(durLabel(0, en, seconds: 40), '40 s');
    });
  });
}
