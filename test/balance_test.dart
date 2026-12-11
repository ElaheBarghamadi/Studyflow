import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/balance.dart';

BalanceRow row(
  int id,
  String name, {
  int importance = 3,
  int minutes = 0,
  int sessions = 0,
  DateTime? last,
}) =>
    (
      id: id,
      name: name,
      color: 0xFFD9F94A,
      importance: importance,
      seconds: minutes * 60,
      sessions: sessions,
      lastStudied: last,
    );

void main() {
  group('importance weights', () {
    test('grow from 0.25 to 2.25 and stay neutral at 3', () {
      expect(importanceWeight(0), 0.25);
      expect(importanceWeight(3), 1.0);
      expect(importanceWeight(5), 2.25);
      // Monotonic: a more important subject always has a bigger weight.
      for (var i = 1; i <= kImportanceMax; i++) {
        expect(importanceWeight(i), greaterThan(importanceWeight(i - 1)));
      }
    });

    test('out-of-range values are clamped, not thrown', () {
      expect(importanceWeight(-2), importanceWeight(0));
      expect(importanceWeight(99), importanceWeight(5));
    });
  });

  group('buildBalance', () {
    test('shares add up to 100% and targets follow the weights', () {
      final r = buildBalance(rows: [
        row(1, 'Math', importance: 5, minutes: 120),
        row(2, 'History', importance: 3, minutes: 60),
        row(3, 'Art', importance: 1, minutes: 0),
      ]);
      expect(r.totalSeconds, 180 * 60);
      final shares = r.subjects.fold<double>(0, (a, s) => a + s.actualShare);
      expect(shares, closeTo(1.0, 1e-9));
      final expected =
          r.subjects.fold<double>(0, (a, s) => a + s.expectedShare);
      expect(expected, closeTo(1.0, 1e-9));
      // Math is the most important, so it expects the biggest share.
      final math = r.subjects.firstWhere((s) => s.name == 'Math');
      final art = r.subjects.firstWhere((s) => s.name == 'Art');
      expect(math.expectedShare, greaterThan(art.expectedShare));
      // Art has nothing: it is flagged, and it wants minutes.
      expect(art.neverStudied, isTrue);
      expect(art.needsAttention, isTrue);
      expect(art.wantedSeconds, greaterThan(0));
      expect(math.wantedSeconds, 0); // already above its share
    });

    test('sorts by minutes, untouched subjects last', () {
      final r = buildBalance(rows: [
        row(1, 'A', minutes: 10),
        row(2, 'B', minutes: 90),
        row(3, 'C', minutes: 0),
      ]);
      expect(r.subjects.map((s) => s.name).toList(), ['B', 'A', 'C']);
      expect(r.mostStudied!.name, 'B');
    });

    test('needsMost prefers a never-studied subject over one merely behind',
        () {
      final r = buildBalance(rows: [
        row(1, 'Heavy', importance: 5, minutes: 200),
        row(2, 'Behind', importance: 5, minutes: 10),
        row(3, 'Untouched', importance: 4, minutes: 0),
      ]);
      expect(r.needsMost!.name, 'Untouched');
    });

    test('untagged time dilutes the shares but is never judged', () {
      final r = buildBalance(
        rows: [row(1, 'Math', minutes: 60)],
        untaggedSeconds: 60 * 60,
      );
      expect(r.totalSeconds, 120 * 60);
      expect(r.untaggedSeconds, 60 * 60);
      expect(r.subjects.single.actualShare, closeTo(0.5, 1e-9));
    });

    test('a perfect split scores 100, one-sided scores low', () {
      final perfect = buildBalance(rows: [
        row(1, 'A', importance: 3, minutes: 60),
        row(2, 'B', importance: 3, minutes: 60),
      ]);
      expect(perfect.balanceScore, 100);
      final lopsided = buildBalance(rows: [
        row(1, 'A', importance: 3, minutes: 600),
        row(2, 'B', importance: 3, minutes: 0),
      ]);
      expect(lopsided.balanceScore, lessThan(50));
    });

    test('neglect is measured in days since the last session', () {
      final now = DateTime(2026, 6, 20);
      final r = buildBalance(rows: [
        row(1, 'Fresh',
            minutes: 30, last: now.subtract(const Duration(days: 2))),
        row(2, 'Stale',
            minutes: 30, last: now.subtract(const Duration(days: 30))),
        row(3, 'Never', minutes: 0),
      ]);
      final neglected = r.neglected(now).map((s) => s.name).toSet();
      expect(neglected, {'Stale', 'Never'});
    });

    test('the suggested hour adds up and only covers subjects behind', () {
      final r = buildBalance(rows: [
        row(1, 'Ahead', importance: 1, minutes: 300),
        row(2, 'BehindA', importance: 5, minutes: 0),
        row(3, 'BehindB', importance: 4, minutes: 0),
      ]);
      final plan = r.planNextHour(minutes: 60);
      expect(plan, isNotEmpty);
      expect(plan.fold<int>(0, (a, p) => a + p.minutes), 60);
      expect(plan.map((p) => p.subject.name), isNot(contains('Ahead')));
      // The heavier subject gets the larger slice.
      expect(plan.first.subject.name, 'BehindA');
      expect(plan.first.minutes, greaterThanOrEqualTo(plan.last.minutes));
    });

    test('no data at all is an empty, non-crashing report', () {
      final r = buildBalance(rows: []);
      expect(r.isEmpty, isTrue);
      expect(r.balanceScore, 100);
      expect(r.mostStudied, isNull);
      expect(r.needsMost, isNull);
      expect(r.planNextHour(), isEmpty);
    });

    test('changing a weight moves the target without touching the time', () {
      final rows = [
        row(1, 'A', importance: 1, minutes: 120),
        row(2, 'B', importance: 5, minutes: 30),
      ];
      final before = buildBalance(rows: rows);
      final after = buildBalance(rows: [
        row(1, 'A', importance: 5, minutes: 120),
        row(2, 'B', importance: 1, minutes: 30),
      ]);
      final a1 = before.subjects.firstWhere((s) => s.name == 'A');
      final a2 = after.subjects.firstWhere((s) => s.name == 'A');
      // The time is untouched: only the expectation moves.
      expect(a1.seconds, a2.seconds);
      expect(a1.totalSeconds, 150 * 60);
      expect(a1.expectedShare, lessThan(1 / 3)); // light subject, small share
      expect(a2.expectedShare, greaterThan(0.6)); // important now
      expect(a1.gap, greaterThan(0)); // over its (small) share before …
      expect(a2.gap, closeTo(0, 0.05)); // … exactly on it after (120/150)
    });
  });
}
