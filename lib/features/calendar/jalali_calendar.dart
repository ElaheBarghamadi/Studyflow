import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';

/// Minutes studied per Gregorian calendar day ("y-m-d" keys).
Map<String, int> minutesPerDay(Iterable<StudySession> sessions) {
  final out = <String, int>{};
  for (final x in sessions) {
    final k = dateKey(x.startedAt);
    out[k] = (out[k] ?? 0) + x.durationSeconds;
  }
  out.updateAll((_, seconds) => seconds ~/ 60);
  return out;
}

/// Minutes of every Jalali day key ("y-m-d" of the Jalali calendar).
Map<String, int> minutesPerJalaliDay(Iterable<StudySession> sessions) {
  final out = <String, int>{};
  for (final e in minutesPerDay(sessions).entries) {
    final p = e.key.split('-').map(int.parse).toList();
    final k = JDate.fromGregorian(DateTime(p[0], p[1], p[2])).key;
    out[k] = (out[k] ?? 0) + e.value;
  }
  return out;
}

/// Everything the calendar needs about one day, besides study minutes.
class DayMarkers {
  const DayMarkers({this.task = false, this.exam = false});
  final bool task;
  final bool exam;

  DayMarkers merge(DayMarkers o) =>
      DayMarkers(task: task || o.task, exam: exam || o.exam);
}

/// A full Jalali calendar month, drawn by hand with the app's tokens: ink
/// outlines, a lime "today" pill, a heat tint on study days, an accent-fill
/// exam day (the whole cell, not a dot) and dots for tasks.
///
/// [compact] draws the small, non-interactive version used on the dashboard.
class JalaliMonthView extends ConsumerWidget {
  const JalaliMonthView({
    super.key,
    required this.month,
    this.selected,
    this.onSelectDay,
    this.onChangeMonth,
    this.compact = false,
  });

  /// The month to draw. Not nullable on purpose: `StateProvider<T>` exposes a
  /// nullable `T` on watched reads, so a nullable field here would push null
  /// checks into every use below.
  final JDate month;

  /// Only used in interactive mode.
  final DateTime? selected;
  final void Function(DateTime day)? onSelectDay;
  final void Function(JDate month)? onChangeMonth;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final shown = month;
    final today = JDate.fromGregorian(DateTime.now());
    final sessions = ref.watch(allSessionsProvider).valueOrNull ?? const [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];

    final minutes = minutesPerJalaliDay(sessions);

    final markers = <String, DayMarkers>{};
    for (final t in tasks) {
      if (t.done || t.dueDate == null) continue;
      final k = JDate.fromGregorian(t.dueDate!).key;
      markers[k] = (markers[k] ?? const DayMarkers()).merge(
        const DayMarkers(task: true),
      );
    }
    for (final e in exams) {
      final k = JDate.fromGregorian(e.examDate).key;
      markers[k] = (markers[k] ?? const DayMarkers()).merge(
        const DayMarkers(exam: true),
      );
    }

    final maxMinutes = minutes.values.fold<int>(0, (a, b) => b > a ? b : a);
    final goal = ref.watch(monthlyGoalProvider);
    var monthTotal = 0;
    minutes.forEach((key, value) {
      final p = key.split('-').map(int.parse).toList();
      if (p[0] == shown.year && p[1] == shown.month) monthTotal += value;
    });

    return NBox(
      color: N.white,
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 14,
        compact ? 12 : 16,
        compact ? 12 : 14,
        14,
      ),
      radius: compact ? N.radiusSmall : N.radius,
      shadowOffset: compact ? const Offset(4, 4) : const Offset(6, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MonthBar(
            shown: shown,
            isCurrentMonth:
                shown.year == today.year && shown.month == today.month,
            onPrev:
                compact ? null : () => onChangeMonth?.call(shown.addMonths(-1)),
            onNext:
                compact ? null : () => onChangeMonth?.call(shown.addMonths(1)),
            onToday: compact
                ? null
                : () {
                    onChangeMonth?.call(today.monthStart);
                    onSelectDay?.call(today.toGregorian());
                  },
          ),
          SizedBox(height: compact ? 10 : 16),
          _WeekdayRow(s: s, compact: compact),
          SizedBox(height: compact ? 6 : 10),
          _Grid(
            shown: shown,
            today: today,
            selected: selected,
            minutes: minutes,
            markers: markers,
            maxMinutes: maxMinutes,
            compact: compact,
            onTap: onSelectDay,
          ),
          if (goal > 0) ...[
            SizedBox(height: compact ? 12 : 18),
            _MonthProgress(total: monthTotal, goal: goal, s: s),
          ],
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.shown,
    required this.isCurrentMonth,
    this.onPrev,
    this.onNext,
    this.onToday,
  });

  final JDate shown;
  final bool isCurrentMonth;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final title =
        '${s.monthName(shown.month)} ${digitsOf('${shown.year}', fa: s.isFa)}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          if (onPrev != null)
            _RoundButton(icon: Icons.chevron_right, onTap: onPrev!)
          else
            const SizedBox(width: 0),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: N.title.copyWith(fontSize: 17),
            ),
          ),
          if (onNext != null)
            _RoundButton(icon: Icons.chevron_left, onTap: onNext!)
          else
            const SizedBox(width: 0),
          if (onToday != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onToday,
              child: NBadge(
                s.t('today'),
                color: isCurrentMonth ? N.lime : N.paperAlt,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: N.cream,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: N.borderColor, width: N.border),
        ),
        child: Icon(icon, size: 20, color: N.ink),
      ),
    );
  }
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow({required this.s, required this.compact});
  final S s;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Center(
              child: Text(
                s.weekdayShort(i),
                style: N.label.copyWith(
                  fontSize: compact ? 9 : 10.5,
                  color: i == 6 ? N.weekend : N.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.shown,
    required this.today,
    required this.minutes,
    required this.markers,
    required this.maxMinutes,
    required this.compact,
    this.selected,
    this.onTap,
  });

  final JDate shown;
  final JDate today;
  final Map<String, int> minutes;
  final Map<String, DayMarkers> markers;
  final int maxMinutes;
  final bool compact;
  final DateTime? selected;
  final void Function(DateTime)? onTap;

  @override
  Widget build(BuildContext context) {
    final first = shown.monthStart;
    final lead = first.weekday; // 0 = Saturday
    final days = lengthOfMonth(shown.year, shown.month);
    final cells = ((lead + days) / 7).ceil() * 7;

    return Column(
      children: [
        for (var row = 0; row < cells ~/ 7; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: _cell(context, row * 7 + col - lead + 1)),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, int dayNumber) {
    if (dayNumber < 1 || dayNumber > lengthOfMonth(shown.year, shown.month)) {
      return SizedBox(height: compact ? 30 : 46);
    }
    final date = JDate(shown.year, shown.month, dayNumber);
    final key = date.key;
    final m = markers[key];
    final studied = minutes[key] ?? 0;
    final isToday = date == today;
    final isSelected =
        selected != null && JDate.fromGregorian(selected!) == date;
    final hasExam = m?.exam ?? false;
    final intensity = maxMinutes <= 0 || studied == 0
        ? 0
        : ((studied / maxMinutes) * 4).ceil().clamp(1, 4);

    final size = compact ? 30.0 : 46.0;
    // Exam days are the loud signal on the grid: a full danger fill, not a
    // dot. Today keeps its lime fill (today always wins), everything else
    // with an exam takes the danger fill; the selected-day accent only
    // shows when the day has no exam.
    final base = isToday
        ? N.lime
        : (hasExam
            ? N.danger
            : (isSelected
                ? N.pink
                : (intensity == 0
                    ? Colors.transparent
                    : N.lime.withValues(alpha: 0.18 * intensity))));
    final examText = hasExam && !isToday;

    final cell = Container(
      height: size,
      margin: EdgeInsets.all(compact ? 1 : 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        border: isToday || isSelected || hasExam
            ? Border.all(
                color: N.borderColor,
                width: isSelected
                    ? (compact ? 2.5 : 3.5)
                    : (N.isGlass ? 1 : (compact ? 2 : 2.5)),
              )
            : null,
        boxShadow: isToday ? N.shadow(const Offset(2, 2)) : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            digitsOf('$dayNumber', fa: S.of(context).isFa),
            style: (compact ? N.label : N.body).copyWith(
              fontSize: compact ? 11 : 14,
              fontWeight: (isToday || hasExam)
                  ? FontWeight.w900
                  : FontWeight.w600,
              color: examText ? N.onAccent : null,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 2),
            SizedBox(
              height: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (studied > 0) _dot(N.ink),
                  if (m?.task ?? false) _dot(N.blue),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    if (compact || onTap == null) return cell;
    // Larger hit area than the drawn pill, without changing the layout.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap!(date.toGregorian()),
      child: cell,
    );
  }

  Widget _dot(Color c) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}

class _MonthProgress extends StatelessWidget {
  const _MonthProgress({
    required this.total,
    required this.goal,
    required this.s,
  });

  final int total;
  final int goal;
  final S s;

  @override
  Widget build(BuildContext context) {
    final pct = goal <= 0 ? 0.0 : (total / goal).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${durLabel(total, s)} / ${durLabel(goal, s)}',
              style: N.label.copyWith(fontSize: 11),
            ),
            const Spacer(),
            Text(
              '${digitsOf('${(pct * 100).round()}', fa: s.isFa)}٪',
              style: N.label.copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 6),
        NProgressBar(value: pct, color: N.pink, height: 12),
      ],
    );
  }
}
