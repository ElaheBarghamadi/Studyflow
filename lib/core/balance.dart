import 'dart:math' as math;

/// Subject-balance maths: how study time is spread over the subjects, measured
/// against how important each subject is.
///
/// Kept pure (no Flutter, no database) so every rule below is unit tested and
/// the screen stays a thin layer of paint.

/// Importance runs 0..5. 3 is the neutral middle: "normal subject".
const kImportanceMax = 5;

/// The weights used to turn importance into a share. Keyed by importance.
///
/// A straight `1..6` scale made the top subject dominate everything (a 5
/// subject needed 5x the minutes of a 0 subject to look balanced), which is
/// never how a timetable works. These numbers grow, but gently: 0 -> 0.25,
/// 3 -> 1, 5 -> 2.25.
double importanceWeight(int importance) {
  final i = importance.clamp(0, kImportanceMax);
  return switch (i) {
    0 => 0.25,
    1 => 0.5,
    2 => 0.75,
    3 => 1.0,
    4 => 1.5,
    _ => 2.25,
  };
}

/// One raw row from the database: a subject and what it has behind it.
typedef BalanceRow = ({
  int id,
  String name,
  int color,
  int importance,
  int seconds,
  int sessions,
  DateTime? lastStudied,
});

/// One subject on the balance screen.
class SubjectBalance {
  const SubjectBalance({
    required this.id,
    required this.name,
    required this.color,
    required this.importance,
    required this.seconds,
    required this.sessions,
    required this.lastStudied,
    required this.expectedShare,
    required this.actualShare,
    required this.totalSeconds,
  });

  final int id;
  final String name;
  final int color;
  final int importance;

  /// This subject's study time, in seconds.
  final int seconds;
  final int sessions;
  final DateTime? lastStudied;

  /// What part of the total this subject *should* get, from its weight.
  final double expectedShare;

  /// What part of the total it actually got.
  final double actualShare;

  /// Everything studied (with or without a subject) that the shares are
  /// measured against.
  final int totalSeconds;

  int get minutes => seconds ~/ 60;

  double get weight => importanceWeight(importance);

  /// Minutes per unit of importance: the number that lets a 3-weight subject
  /// and a 5-weight subject be compared fairly.
  double get intensity => seconds / 3600 / weight;

  /// How far behind (negative) or ahead (positive) of plan, in percentage
  /// points of the whole.
  double get gap => actualShare - expectedShare;

  /// The gap expressed as a multiple of the target, e.g. -0.6 = 60% under.
  double get ratio =>
      expectedShare <= 0 ? 0 : (actualShare - expectedShare) / expectedShare;

  bool get neverStudied => seconds == 0;

  /// Seconds this subject should have, given its weight and the total so far.
  int get targetSeconds => (expectedShare * totalSeconds).round();

  /// Seconds still missing to reach the target (0 when already at/over it).
  int get wantedSeconds => math.max(0, targetSeconds - seconds);

  /// Needs more time: under target by a real margin, or untouched entirely.
  bool get needsAttention => neverStudied || gap < -0.04;

  /// Ahead of target by a real margin.
  bool get isOver => gap > 0.05;

  SubjectBalance copyWith({int? importance, double? expectedShare}) =>
      SubjectBalance(
        id: id,
        name: name,
        color: color,
        importance: importance ?? this.importance,
        seconds: seconds,
        sessions: sessions,
        lastStudied: lastStudied,
        expectedShare: expectedShare ?? this.expectedShare,
        actualShare: actualShare,
        totalSeconds: totalSeconds,
      );
}

/// The whole picture: every subject plus the derived verdicts.
class BalanceReport {
  const BalanceReport({
    required this.subjects,
    required this.totalSeconds,
    required this.totalWeight,
    required this.untaggedSeconds,
  });

  /// Sorted by minutes, descending (what the screen draws first).
  final List<SubjectBalance> subjects;
  final int totalSeconds;
  final double totalWeight;

  /// Time recorded without a subject. Shown, not judged: a session with no
  /// subject cannot be "behind" a weight.
  final int untaggedSeconds;

  bool get isEmpty => subjects.isEmpty;

  /// 0 = perfect, 1 = all of it in one subject. Weighted by importance, so
  /// over-studying a light subject counts as imbalance too.
  double get spreadIndex {
    if (totalWeight <= 0 || totalSeconds <= 0 || subjects.isEmpty) return 0;
    var sum = 0.0;
    var squares = 0.0;
    var worstSingle = 0.0;
    for (final s in subjects) {
      final w = s.weight / totalWeight;
      final share = s.seconds / totalSeconds;
      sum += w * (share - w).abs();
      squares += w * w;
      // The score of putting *all* the time into this one subject.
      worstSingle = math.max(worstSingle, w - w * w);
    }
    // Everything in one subject is the worst case; that is the 1.0 mark, so a
    // one-sided history scores 0 instead of a reassuring 50.
    final worst = squares + worstSingle;
    return worst <= 0 ? 0 : (sum / worst).clamp(0.0, 1.0);
  }

  /// 0..100, easy to show as a score.
  int get balanceScore =>
      subjects.length < 2 ? 100 : (100 * (1 - spreadIndex)).round();

  SubjectBalance? get mostStudied => subjects.isEmpty ? null : subjects.first;

  /// The subject that deserves the next hour: never studied first, then the
  /// one furthest under its target (importance included).
  SubjectBalance? get needsMost {
    final behind = subjects.where((s) => s.needsAttention).toList()
      ..sort((a, b) {
        if (a.neverStudied != b.neverStudied) return a.neverStudied ? -1 : 1;
        // Bigger want (target minus actual, in minutes) first.
        return b.wantedSeconds.compareTo(a.wantedSeconds);
      });
    return behind.isEmpty ? null : behind.first;
  }

  /// Subjects untouched for longer than [days], the ones to feel guilty about.
  List<SubjectBalance> neglected(DateTime now, {int days = 14}) => subjects
      .where((s) =>
          s.lastStudied == null ||
          now.difference(s.lastStudied!).inDays >= days)
      .toList();

  /// "Suggested next hour" as a simple split: the unfinished weight of the
  /// subjects that are behind, as minutes of a 60 minute block.
  List<({SubjectBalance subject, int minutes})> planNextHour(
      {int minutes = 60}) {
    final behind = subjects.where((s) => s.needsAttention).toList();
    if (behind.isEmpty) return const [];
    final want = behind.fold<double>(0, (a, s) => a + s.wantedSeconds);
    if (want <= 0) return const [];
    final out = <({SubjectBalance subject, int minutes})>[];
    var left = minutes;
    for (var i = 0; i < behind.length; i++) {
      final s = behind[i];
      final share = s.wantedSeconds / want;
      // The last one takes whatever is left, so the parts always add up.
      final m = i == behind.length - 1
          ? left
          : math.max(1, (share * minutes).round());
      out.add((subject: s, minutes: m.clamp(0, math.max(0, left))));
      left -= m;
      if (left <= 0) break;
    }
    return out;
  }
}

/// Folds the raw rows into the report the screen draws.
///
/// Pure and total: every number below is derived here, so the UI never does
/// arithmetic and a test can check the rules directly.
BalanceReport buildBalance({
  required List<BalanceRow> rows,
  int untaggedSeconds = 0,
}) {
  final weighted = [
    for (final r in rows)
      (row: r, weight: importanceWeight(r.importance)),
  ];
  final totalWeight = weighted.fold<double>(0, (a, x) => a + x.weight);
  final subjectSeconds =
      rows.fold<int>(0, (a, r) => a + (r.seconds > 0 ? r.seconds : 0));
  final extra = untaggedSeconds > 0 ? untaggedSeconds : 0;
  final total = subjectSeconds + extra;

  final subjects = <SubjectBalance>[
    for (final x in weighted)
      SubjectBalance(
        id: x.row.id,
        name: x.row.name,
        color: x.row.color,
        importance: x.row.importance,
        seconds: x.row.seconds > 0 ? x.row.seconds : 0,
        sessions: x.row.sessions,
        lastStudied: x.row.lastStudied,
        expectedShare: totalWeight <= 0 ? 0 : x.weight / totalWeight,
        actualShare:
            total <= 0 ? 0 : (x.row.seconds > 0 ? x.row.seconds : 0) / total,
        totalSeconds: total,
      ),
  ]..sort((a, b) {
      final byTime = b.seconds.compareTo(a.seconds);
      return byTime != 0 ? byTime : a.name.compareTo(b.name);
    });

  return BalanceReport(
    subjects: subjects,
    totalSeconds: total,
    totalWeight: totalWeight,
    untaggedSeconds: extra,
  );
}
