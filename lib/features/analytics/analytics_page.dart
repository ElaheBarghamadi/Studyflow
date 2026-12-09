import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';

enum _Range { week, month, thisMonth, all }

_Range _rangeOf(int i) => switch (i) {
  1 => _Range.month,
  2 => _Range.thisMonth,
  3 => _Range.all,
  _ => _Range.week,
};

/// Everything the charts need, computed in a single pass over the sessions.
class _Stats {
  _Stats({
    required this.days,
    required this.perDay,
    required this.perSubject,
    required this.perWeekday,
    required this.perHour,
    required this.totalSeconds,
    required this.sessionCount,
    required this.bestSeconds,
    required this.bestDay,
  });

  /// The buckets of the range, oldest first.
  final List<DateTime> days;

  /// Gregorian "y-m-d" -> seconds.
  final Map<String, int> perDay;
  final Map<int?, int> perSubject;

  /// 0 = Saturday ... 6 = Friday.
  final List<int> perWeekday;
  final List<int> perHour;
  final int totalSeconds;
  final int sessionCount;
  final int bestSeconds;
  final DateTime? bestDay;

  int get activeDays => perDay.values.where((v) => v > 0).length;
  int get totalMinutes => totalSeconds ~/ 60;
  int get avgPerActiveDay =>
      activeDays == 0 ? 0 : (totalSeconds ~/ 60) ~/ activeDays;
}

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final range = _rangeOf(ref.watch(analyticsRangeProvider));
    final allSessions = ref.watch(allSessionsProvider).valueOrNull ?? const [];
    final weekSessions =
        ref.watch(weekSessionsProvider).valueOrNull ?? const [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);
    final todayJ = JDate.fromGregorian(now);

    final List<DateTime> days;
    final List<StudySession> sessions;
    switch (range) {
      case _Range.week:
        days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
        sessions = weekSessions;
      case _Range.month:
        days = [
          for (var i = 29; i >= 0; i--) today.subtract(Duration(days: i)),
        ];
        final since = days.first;
        sessions = allSessions
            .where((x) => !x.startedAt.isBefore(since))
            .toList(growable: false);
      case _Range.thisMonth:
        final start = todayJ.monthStart.toGregorian();
        final end = todayJ.addMonths(1).monthStart.toGregorian();
        sessions = allSessions
            .where(
              (x) => !x.startedAt.isBefore(start) && x.startedAt.isBefore(end),
            )
            .toList(growable: false);
        final span = daysBetween(start, today).clamp(0, 400);
        days = [for (var i = 0; i <= span; i++) start.add(Duration(days: i))];
      case _Range.all:
        sessions = allSessions;
        if (allSessions.isEmpty) {
          days = [today];
        } else {
          final first = allSessions
              .map((x) => startOfDay(x.startedAt))
              .reduce((a, b) => a.isBefore(b) ? a : b);
          final span = daysBetween(first, today).clamp(0, 400);
          days = [
            for (var i = span; i >= 0; i--) today.subtract(Duration(days: i)),
          ];
        }
    }

    final perDay = <String, int>{};
    final perSubject = <int?, int>{};
    final perWeekday = List<int>.filled(7, 0);
    final perHour = List<int>.filled(24, 0);
    var total = 0;
    for (final x in sessions) {
      final k = dateKey(x.startedAt);
      perDay[k] = (perDay[k] ?? 0) + x.durationSeconds;
      perSubject[x.subjectId] =
          (perSubject[x.subjectId] ?? 0) + x.durationSeconds;
      perWeekday[JDate.fromGregorian(x.startedAt).weekday] += x.durationSeconds;
      perHour[x.startedAt.hour] += x.durationSeconds;
      total += x.durationSeconds;
    }
    var best = 0;
    DateTime? bestDay;
    perDay.forEach((k, v) {
      if (v > best) {
        best = v;
        final p = k.split('-').map(int.parse).toList();
        bestDay = DateTime(p[0], p[1], p[2]);
      }
    });
    final stats = _Stats(
      days: days,
      perDay: perDay,
      perSubject: perSubject,
      perWeekday: perWeekday,
      perHour: perHour,
      totalSeconds: total,
      sessionCount: sessions.length,
      bestSeconds: best,
      bestDay: bestDay,
    );

    String nameOf(int? id) {
      for (final x in subjects) {
        if (x.id == id) return x.name;
      }
      return s.t('none');
    }

    final empty = stats.totalSeconds == 0;

    return Scaffold(
      body: Column(
        children: [
          NPageHeader(title: s.t('analytics'), subtitle: s.t(_rangeKey(range))),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                N.pagePad,
                10,
                N.pagePad,
                N.listBottom,
              ),
              children: [
                _RangeBar(
                  value: ref.watch(analyticsRangeProvider),
                  s: s,
                  onChanged: (i) =>
                      ref.read(analyticsRangeProvider.notifier).state = i,
                ),
                const SizedBox(height: 16),
                _Headline(stats: stats, s: s),
                if (empty) ...[
                  const SizedBox(height: 16),
                  NBox(
                    color: N.white,
                    padding: const EdgeInsets.symmetric(vertical: 26),
                    child: Column(
                      children: [
                        Icon(
                          Icons.insights_outlined,
                          size: 34,
                          color: N.ink.withValues(alpha: 0.55),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          s.t('noData'),
                          style: N.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 14),
                        NButton(
                          label: s.t('start'),
                          icon: Icons.play_arrow,
                          small: true,
                          onPressed: () => context.go('/timer'),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 20),
                  NSectionTitle(s.t('dailyBars')),
                  const SizedBox(height: 12),
                  _DailyBars(stats: stats, s: s),
                  const SizedBox(height: 20),
                  NSectionTitle(s.t('byWeekday')),
                  const SizedBox(height: 12),
                  _WeekdayBreakdown(stats: stats, s: s),
                  const SizedBox(height: 20),
                  NSectionTitle(s.t('hourly')),
                  const SizedBox(height: 12),
                  _HourHeatmap(stats: stats, s: s),
                  const SizedBox(height: 20),
                  NSectionTitle(s.t('bySubjectChart')),
                  const SizedBox(height: 12),
                  _SubjectShare(
                    stats: stats,
                    s: s,
                    nameOf: nameOf,
                    subjects: subjects,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _rangeKey(_Range r) => switch (r) {
    _Range.week => 'range7',
    _Range.month => 'range30',
    _Range.thisMonth => 'rangeMonth',
    _Range.all => 'rangeAll',
  };
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.value,
    required this.onChanged,
    required this.s,
  });
  final int value;
  final void Function(int) onChanged;
  final S s;

  static const _keys = ['range7', 'range30', 'rangeMonth', 'rangeAll'];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _keys.length; i++) ...[
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == value ? N.ink : N.cream,
                  borderRadius: BorderRadius.circular(N.radiusSmall),
                  border: Border.all(color: N.ink, width: 2.5),
                  boxShadow: i == value ? N.shadow(const Offset(3, 3)) : null,
                ),
                child: Text(
                  s.t(_keys[i]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: N.label.copyWith(
                    fontSize: 11.5,
                    color: i == value ? N.lime : N.ink,
                  ),
                ),
              ),
            ),
          ),
          if (i != _keys.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final hours = stats.totalSeconds ~/ 3600;
    final mins = (stats.totalSeconds % 3600) ~/ 60;
    final big = hours > 0 ? '${hours ~/ 1}h ${mins}' : '${stats.totalMinutes}';
    return NBox(
      color: N.ink,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      shadowOffset: const Offset(7, 7),
      shadowColor: N.pink,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('totalFocus'),
                style: N.label.copyWith(color: N.cream, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    digitsOf(hours > 0 ? big : big.toString(), fa: s.isFa),
                    style: N.display.copyWith(color: N.lime, fontSize: 44),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, left: 6),
                    child: Text(
                      hours > 0 ? s.t('hoursShort') : s.t('min'),
                      style: N.label.copyWith(color: N.cream, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              NBadge(
                '${digitsOf('${stats.sessionCount}', fa: s.isFa)} × ${s.t('session')}',
                color: N.pink,
              ),
              const SizedBox(height: 8),
              Text(
                '${digitsOf('${stats.activeDays}', fa: s.isFa)} ${s.t('days')}',
                style: N.label.copyWith(color: N.cream, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final values = [
      for (final d in stats.days) (stats.perDay[dateKey(d)] ?? 0) / 60.0,
    ];
    final maxY = values.fold<double>(0, (a, b) => b > a ? b : a);
    // Fewer bars = wider bars; long ranges get a label every few days.
    final per = values.length <= 10 ? 26.0 : (values.length <= 31 ? 9.0 : 5.0);
    final labelStep = values.length <= 10
        ? 1
        : (values.length ~/ 6).clamp(1, 30);
    final todayKey = dateKey(DateTime.now());

    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: SizedBox(
        height: 190,
        child: BarChart(
          BarChartData(
            maxY: maxY <= 0 ? 1 : maxY * 1.25,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY <= 0 ? 1 : (maxY * 1.25) / 3,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: N.paperAlt, strokeWidth: 2),
            ),
            borderData: FlBorderData(
              show: true,
              border: const Border(
                left: BorderSide(color: N.ink, width: 2),
                bottom: BorderSide(color: N.ink, width: 2),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => N.ink,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final d = stats.days[group.x];
                  final j = JDate.fromGregorian(d);
                  return BarTooltipItem(
                    '${digitsOf('${j.day}', fa: s.isFa)} ${s.monthName(j.month)}\n'
                    '${digitsOf(rod.toY.round().toString(), fa: s.isFa)} ${s.t('min')}',
                    N.label.copyWith(color: N.lime, fontSize: 11),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i < 0 || i >= stats.days.length) {
                      return const SizedBox.shrink();
                    }
                    if (i % labelStep != 0 && i != stats.days.length - 1) {
                      return const SizedBox.shrink();
                    }
                    final d = stats.days[i];
                    final text = stats.days.length <= 10
                        ? s.weekdayShort(JDate.fromGregorian(d).weekday)
                        : digitsOf('${d.day}', fa: s.isFa);
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        text,
                        style: N.label.copyWith(
                          fontSize: stats.days.length <= 10 ? 10.5 : 9,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: values[i],
                      width: per,
                      color: dateKey(stats.days[i]) == todayKey
                          ? N.pink
                          : N.lime,
                      borderSide: BorderSide(color: N.ink, width: 2),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(3),
                        topRight: Radius.circular(3),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekdayBreakdown extends StatelessWidget {
  const _WeekdayBreakdown({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final maxV = stats.perWeekday.fold<int>(0, (a, b) => b > a ? b : a);
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        children: [
          for (var i = 0; i < 7; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == 6 ? 0 : 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: Text(
                      s.weekdayLong(i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: N.label.copyWith(fontSize: 10.5),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: N.paperAlt,
                          border: Border.all(color: N.ink, width: 1.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: maxV == 0
                              ? 0
                              : stats.perWeekday[i] / maxV,
                          child: Container(color: i == 6 ? N.pink : N.lime),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      '${digitsOf('${stats.perWeekday[i] ~/ 60}', fa: s.isFa)} ${s.t('min')}',
                      textAlign: TextAlign.end,
                      style: N.label.copyWith(fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HourHeatmap extends StatelessWidget {
  const _HourHeatmap({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final maxV = stats.perHour.fold<int>(0, (a, b) => b > a ? b : a);
    Color cell(int v) {
      if (v == 0 || maxV == 0) return N.paperAlt;
      final t = (v / maxV).clamp(0.15, 1.0);
      return Color.lerp(const Color(0xFFF4F9C8), const Color(0xFF9EC400), t)!;
    }

    return Column(
      children: [
        for (var row = 0; row < 2; row++)
          Row(
            children: [
              for (var col = 0; col < 12; col++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Container(
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cell(stats.perHour[row * 12 + col]),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: N.ink, width: 1.5),
                      ),
                      child: Text(
                        digitsOf('${row * 12 + col}', fa: s.isFa),
                        style: N.label.copyWith(fontSize: 9),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 6),
        Text(
          '${s.t('hourly')} · ${s.t('min')}: ${digitsOf('${maxV ~/ 60}', fa: s.isFa)}',
          style: N.label.copyWith(fontSize: 9.5),
        ),
      ],
    );
  }
}

class _SubjectShare extends StatelessWidget {
  const _SubjectShare({
    required this.stats,
    required this.s,
    required this.nameOf,
    required this.subjects,
  });
  final _Stats stats;
  final S s;
  final String Function(int?) nameOf;
  final List<Subject> subjects;

  static const _palette = [
    N.lime,
    N.pink,
    N.blue,
    Color(0xFFFFD84D),
    Color(0xFF9B8CFF),
    Color(0xFF7EE0C1),
  ];

  @override
  Widget build(BuildContext context) {
    final entries = stats.perSubject.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) {
      return const NBox(
        color: N.white,
        child: Center(child: Text('—', style: N.hero)),
      );
    }
    final total = stats.totalSeconds == 0 ? 1 : stats.totalSeconds;
    Color colorOf(int? id) {
      for (final x in subjects) {
        if (x.id == id) return Color(x.colorValue);
      }
      return N.paperAlt;
    }

    return NBox(
      color: N.white,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: PieChart(
              PieChartData(
                sectionsSpace: 3,
                centerSpaceRadius: 30,
                startDegreeOffset: -90,
                sections: [
                  for (var i = 0; i < entries.length; i++)
                    PieChartSectionData(
                      value: entries[i].value.toDouble(),
                      color: entries.length == 1
                          ? N.lime
                          : (colorOf(entries[i].key) == N.paperAlt
                                ? _palette[i % _palette.length]
                                : colorOf(entries[i].key)),
                      radius: 28,
                      showTitle: false,
                      borderSide: BorderSide(color: N.ink, width: 2),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < entries.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: entries.length == 1
                                ? N.lime
                                : (colorOf(entries[i].key) == N.paperAlt
                                      ? _palette[i % _palette.length]
                                      : colorOf(entries[i].key)),
                            border: Border.all(color: N.ink, width: 1.5),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            nameOf(entries[i].key),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: N.label.copyWith(fontSize: 11),
                          ),
                        ),
                        Text(
                          '${digitsOf('${entries[i].value ~/ 60}', fa: s.isFa)} ${s.t('min')} · '
                          '${digitsOf('${(entries[i].value * 100 / total).round()}', fa: s.isFa)}٪',
                          style: N.label.copyWith(fontSize: 9.5),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
