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
}
