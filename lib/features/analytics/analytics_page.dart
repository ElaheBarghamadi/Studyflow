import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';

enum _Range { week, month, thisMonth, all }

/// A "nice" axis: steps of 15m / 30m / 1h / 3h / … chosen so the chart always
/// has 3 or 4 gridlines and round labels. Previously the axis was decided from
/// the max value alone, so a 25-minute day and a 6-hour day looked identical
/// and the gridlines landed on 7.33 and 14.66 minutes.
class _Axis {
  const _Axis({
    required this.max,
    required this.step,
    required this.ticks,
    required this.unit,
  });

  /// Top of the chart (already rounded up to a whole [step]).
  final double max;

  /// Distance between gridlines, in chart units.
  final double step;

  /// Gridline values, bottom to top, in chart units (minutes or hours).
  final List<double> ticks;

  /// `s.t(unit)` names what the numbers mean: minutes or hours.
  final String unit;

  bool get inHours => unit == 'hoursShort';

  /// Formats a chart value for a gridline, with the right digits.
  String label(double v, S s) {
    final text = v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
    return digitsOf(text, fa: s.isFa);
  }

  /// A duration in minutes, expressed in this axis' unit.
  double fromMinutes(int minutes) =>
      inHours ? minutes / 60 : minutes.toDouble();

  static _Axis forMinutes(int maxMinutes) {
    final top = maxMinutes <= 0 ? 30 : maxMinutes;
    // Pick the unit first: hours once a session day passes an hour.
    final inHours = top > 90;
    final value = inHours ? top / 60 : top.toDouble();
    const steps = [
      5.0,
      10.0,
      15.0,
      20.0,
      30.0,
      45.0,
      60.0,
      90.0,
      120.0,
      180.0,
      240.0,
      300.0,
      360.0,
      480.0,
      720.0
    ];
    var step = steps.last;
    for (final c in steps) {
      if (value / c <= 4) {
        step = c;
        break;
      }
    }
    final max = (value / step).ceil() * step;
    final ticks = <double>[];
    for (var v = 0.0; v <= max + 0.001; v += step) {
      ticks.add(v);
    }
    return _Axis(
      max: max,
      step: step,
      ticks: ticks,
      unit: inHours ? 'hoursShort' : 'min',
    );
  }
}

/// The unit a single value should be written in ("45 دقیقه", "۲ ساعت").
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
        // The Iranian week runs Saturday → Friday; count from Saturday.
        final weekday = JDate.fromGregorian(today).weekday;
        days = [
          for (var i = weekday; i >= 0; i--) today.subtract(Duration(days: i)),
        ];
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
                NReveal(
                    delay: enterDelay(0), child: _Headline(stats: stats, s: s)),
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
                  NReveal(
                    delay: enterDelay(1),
                    child: _DailyBars(
                      stats: stats,
                      s: s,
                      onTapDay: (day) {
                        ref.read(logDayProvider.notifier).state =
                            startOfDay(day);
                        context.go('/log');
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  _Records(stats: stats, s: s),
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
        _Range.week => 'thisWeek',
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

  static const _keys = ['thisWeek', 'range30', 'rangeMonth', 'rangeAll'];

  /// Four labels in one row get truncated on a phone in Persian ("۳۰ روز
  /// گذش…"). They wrap onto a second line instead, each pill as wide as its
  /// own text needs.
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < _keys.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == value ? N.spotlight : N.cream,
                borderRadius: BorderRadius.circular(N.radiusSmall),
                border: Border.all(color: N.borderColor, width: N.borderThin),
                boxShadow: i == value ? N.shadow(const Offset(3, 3)) : null,
              ),
              child: Text(
                s.t(_keys[i]),
                maxLines: 1,
                style: N.label.copyWith(
                  fontSize: 12,
                  color: i == value ? N.onSpotlight : N.ink,
                ),
              ),
            ),
          ),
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
    // "5h 40" read like a typo. Hours and minutes are separated and labelled,
    // and the number itself never runs past the card width.
    final hours = stats.totalSeconds ~/ 3600;
    final mins = (stats.totalSeconds % 3600) ~/ 60;
    final big = hours > 0
        ? digitsOf('$hours', fa: s.isFa)
        : digitsOf('$mins', fa: s.isFa);
    final unit = hours > 0 ? s.t('hoursShort') : s.t('min');
    final rest = hours > 0 && mins > 0
        ? '${digitsOf('$mins', fa: s.isFa)} ${s.t('min')}'
        : null;
    final perDay = stats.activeDays == 0
        ? 0
        : (stats.totalMinutes / stats.activeDays).round();

    return NBox(
      color: N.spotlight,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      shadowOffset: const Offset(7, 7),
      shadowColor: N.pink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('totalFocus'),
            style: N.label.copyWith(color: N.onSpotlight, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedNumber(
                    int.tryParse(big.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
                    builder: (_, v) => Text(
                      digitsOf('$v', fa: s.isFa),
                      style: N.display.copyWith(
                        color: N.onSpotlight,
                        fontSize: 46,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  unit,
                  style: N.label.copyWith(color: N.onSpotlight, fontSize: 13),
                ),
              ),
              if (rest != null) ...[
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    rest,
                    style: N.label.copyWith(
                      color: N.onSpotlight,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              NBadge(
                '${digitsOf('${stats.sessionCount}', fa: s.isFa)} × ${s.t('session')}',
                color: N.pink,
              ),
              NBadge(
                '${digitsOf('${stats.activeDays}', fa: s.isFa)} ${s.t('days')}',
                color: N.blue,
              ),
              NBadge(durLabel(perDay, s), color: N.lime),
              Text(
                s.t('perActiveDay'),
                style: N.label.copyWith(
                  fontSize: 10,
                  color: N.onSpotlight.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({required this.stats, required this.s, this.onTapDay});
  final _Stats stats;
  final S s;
  final void Function(DateTime day)? onTapDay;

  @override
  Widget build(BuildContext context) {
    final minutes = [
      for (final d in stats.days) (stats.perDay[dateKey(d)] ?? 0) ~/ 60,
    ];
    final maxMinutes = minutes.fold<int>(0, (a, b) => b > a ? b : a);
    final axis = _Axis.forMinutes(maxMinutes);
    final values = [for (final m in minutes) axis.fromMinutes(m)];
    // Fewer bars = wider bars; long ranges get a label every few days.
    final count = values.length;
    final todayKey = dateKey(DateTime.now());
    final labelStep = count <= 10 ? 1 : (count ~/ 6).clamp(1, 60);
    // A 400-day range with one 6 px bar per day is a smear; keep the bars from
    // becoming hairlines by letting the chart scroll instead.
    final barWidth = count <= 10 ? 24.0 : (count <= 31 ? 11.0 : 7.0);
    final needsScroll = count * (barWidth + 6) > 560;

    Widget chart = SizedBox(
      height: 210,
      child: BarChart(
        BarChartData(
          maxY: axis.max,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: axis.step,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: N.paperAlt, strokeWidth: 2),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border(
              left: BorderSide(color: N.borderColor, width: N.border),
              bottom: BorderSide(color: N.borderColor, width: N.border),
            ),
          ),
          barTouchData: BarTouchData(
            touchCallback: onTapDay == null
                ? null
                : (event, response) {
                    if (event is! FlTapUpEvent) return;
                    final i = response?.spot?.touchedBarGroupIndex;
                    if (i == null || i < 0 || i >= stats.days.length) return;
                    onTapDay!(stats.days[i]);
                  },
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => N.ink,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final d = stats.days[group.x];
                final j = JDate.fromGregorian(d);
                return BarTooltipItem(
                  '${digitsOf('${j.day}', fa: s.isFa)} ${s.monthName(j.month)}\n'
                  '${durLabel(minutes[group.x], s)}',
                  N.label.copyWith(color: N.paper, fontSize: 11),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            // A real value axis on the left: every gridline is labelled with
            // the unit it is measured in, so a bar's height means something.
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 38,
                interval: axis.step,
                getTitlesWidget: (v, meta) {
                  if (v > axis.max + 0.001) return const SizedBox.shrink();
                  final isTop = (v - axis.max).abs() < 0.001;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      '${axis.label(v, s)}${isTop ? ' ${s.t(axis.unit)}' : ''}',
                      textAlign: TextAlign.end,
                      style: N.label.copyWith(
                        fontSize: 9,
                        color: N.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if (i < 0 || i >= count) return const SizedBox.shrink();
                  if (i % labelStep != 0 && i != count - 1) {
                    return const SizedBox.shrink();
                  }
                  final d = stats.days[i];
                  final text = count <= 10
                      ? s.weekdayShort(JDate.fromGregorian(d).weekday)
                      : digitsOf('${d.day}', fa: s.isFa);
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      text,
                      style: N.label.copyWith(
                        fontSize: count <= 10 ? 10.5 : 9,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < count; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    width: barWidth,
                    color: dateKey(stats.days[i]) == todayKey ? N.pink : N.lime,
                    borderSide:
                        BorderSide(color: N.borderColor, width: N.border),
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
    );

    if (needsScroll) {
      final width = count * (barWidth + 6) + 46;
      chart = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true, // the newest day is already in view (RTL flow)
        child: SizedBox(width: width, child: chart),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NBox(
          color: N.white,
          padding: const EdgeInsets.fromLTRB(6, 16, 10, 8),
          child: chart,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                s.t('axisHint'),
                style: N.label.copyWith(fontSize: 9.5, color: N.muted),
              ),
            ),
            if (onTapDay != null)
              Text(
                s.t('tapDayHint'),
                style: N.label.copyWith(fontSize: 9.5, color: N.muted),
              ),
          ],
        ),
      ],
    );
  }
}

/// Two plain answers the charts only imply: which day was the best one, and
/// which weekday the study habit actually sits on.
class _Records extends StatelessWidget {
  const _Records({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final best = stats.bestDay;
    final bestMinutes =
        best == null ? 0 : (stats.perDay[dateKey(best)] ?? 0) ~/ 60;
    final weekdayMinutes = [for (final v in stats.perWeekday) v ~/ 60];
    final maxWeekday = weekdayMinutes.fold<int>(0, (a, b) => b > a ? b : a);
    final bestWeekday =
        maxWeekday == 0 ? -1 : weekdayMinutes.indexOf(maxWeekday);

    Widget card(String label, String value, String hint, Color color) => NBox(
          color: color,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          shadowOffset: const Offset(4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: N.label.copyWith(fontSize: 10.5, color: N.onAccent),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: N.title.copyWith(fontSize: 15, color: N.onAccent),
              ),
              const SizedBox(height: 3),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: N.label.copyWith(fontSize: 9.5, color: N.onAccent),
              ),
            ],
          ),
        );

    return Row(
      children: [
        Expanded(
          child: card(
            s.t('bestDay'),
            best == null
                ? '—'
                : '${digitsOf('${JDate.fromGregorian(best).day}', fa: s.isFa)} '
                    '${s.monthName(JDate.fromGregorian(best).month)}',
            best == null ? s.t('noData') : durLabel(bestMinutes, s),
            N.lime,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: card(
            s.t('bestWeekday'),
            bestWeekday < 0 ? '—' : s.weekdayLong(bestWeekday),
            bestWeekday < 0 ? s.t('noData') : durLabel(maxWeekday, s),
            N.pink,
          ),
        ),
      ],
    );
  }
}

class _WeekdayBreakdown extends StatelessWidget {
  const _WeekdayBreakdown({required this.stats, required this.s});
  final _Stats stats;
  final S s;

  @override
  Widget build(BuildContext context) {
    final minutes = [for (final v in stats.perWeekday) v ~/ 60];
    final maxV = minutes.fold<int>(0, (a, b) => b > a ? b : a);
    // Best and worst day of the week, so the bars have a reading and not just
    // a length: the longest one is highlighted and every row carries its own
    // number in the same unit as the rest of the page.
    final best = maxV == 0 ? -1 : minutes.indexOf(maxV);
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          for (var i = 0; i < 7; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == 6 ? 0 : 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 62,
                    child: Text(
                      s.weekdayLong(i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: N.label.copyWith(
                        fontSize: 10.5,
                        color: i == best ? N.ink : N.muted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: N.paperAlt,
                          border: Border.all(
                              color: N.borderColor, width: N.isGlass ? 1 : 1.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: maxV == 0 ? 0 : minutes[i] / maxV,
                          child: Container(
                            decoration: BoxDecoration(
                              color: i == best ? N.pink : N.lime,
                              border: Border(
                                left: BorderSide(
                                    color: N.borderColor,
                                    width: N.isGlass ? 1 : 1.5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 58,
                    child: Text(
                      minutes[i] == 0 ? '—' : durLabel(minutes[i], s),
                      textAlign: TextAlign.end,
                      style: N.label.copyWith(fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(
            s.t('weekdayHint'),
            style: N.label.copyWith(fontSize: 9.5, color: N.muted),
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
    final minutes = [for (final v in stats.perHour) v ~/ 60];
    final maxV = minutes.fold<int>(0, (a, b) => b > a ? b : a);
    Color cell(int v) {
      if (v == 0 || maxV == 0) return N.paperAlt;
      final t = (v / maxV).clamp(0.12, 1.0);
      return Color.lerp(
        N.paperAlt,
        stats.totalSeconds == 0 ? N.paperAlt : N.lime,
        t,
      )!;
    }

    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      child: Column(
        children: [
          for (var row = 0; row < 2; row++)
            Row(
              children: [
                for (var col = 0; col < 12; col++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Container(
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cell(minutes[row * 12 + col]),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: N.ink,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              digitsOf('${row * 12 + col}', fa: s.isFa),
                              style: N.label.copyWith(fontSize: 9.5),
                            ),
                            if (minutes[row * 12 + col] > 0)
                              Text(
                                durLabel(minutes[row * 12 + col], s),
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: N.label.copyWith(
                                  fontSize: 6.5,
                                  color: N.ink.withValues(alpha: 0.75),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          // The legend used to print the maximum twice without saying what it
          // was. Now it names the peak hour.
          Text(
            maxV == 0
                ? s.t('hourlyHintEmpty')
                : '${s.t('busiestHour')}: '
                    '${digitsOf('${minutes.indexOf(maxV)}', fa: s.isFa)}:۰۰ '
                    '· ${durLabel(maxV, s)}',
            style: N.label.copyWith(fontSize: 9.5, color: N.muted),
          ),
        ],
      ),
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

  static List<Color> get _palette => [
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
      return NBox(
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
                      borderSide:
                          BorderSide(color: N.borderColor, width: N.border),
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
                            border: Border.all(
                                color: N.borderColor,
                                width: N.isGlass ? 1 : 1.5),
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
                        Flexible(
                          child: Text(
                            '${durLabel(entries[i].value ~/ 60, s)} · '
                            '${digitsOf('${(entries[i].value * 100 / total).round()}', fa: s.isFa)}٪',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: N.label.copyWith(fontSize: 9.5),
                          ),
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
