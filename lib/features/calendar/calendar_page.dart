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
import 'jalali_calendar.dart';

/// Full-screen Jalali calendar: a hand-drawn month grid plus the details of the
/// selected day (study time, tasks, exams) and a shortcut to plan something on
/// that very day.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late DateTime _selected = startOfDay(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final shown = ref.watch(calendarMonthProvider);
    final sessions = ref.watch(allSessionsProvider).valueOrNull ?? const [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final repo = ref.read(repoProvider);

    final dayKey = dateKey(_selected);
    final daySessions =
        sessions.where((x) => dateKey(x.startedAt) == dayKey).toList();
    final dayTasks = tasks.where(
      (t) => t.dueDate != null && dateKey(t.dueDate!) == dayKey,
    );
    final dayExams = exams.where((e) => dateKey(e.examDate) == dayKey).toList();
    final dayMinutes =
        daySessions.fold<int>(0, (a, x) => a + x.durationSeconds) ~/ 60;
    final monthlyGoal = ref.watch(monthlyGoalProvider);

    String num(int n) => digitsOf('$n', fa: s.isFa);
    final jd = JDate.fromGregorian(_selected);
    final dateTitle =
        '${s.weekdayLong(jd.weekday)} ${num(jd.day)} ${s.monthName(jd.month)}';

    Future<void> addTaskOnDay() async {
      final r = await formDialog(context, s.t('addTask'), [
        (key: 'title', label: s.t('title'), number: false),
      ]);
      if (r == null || r['title']!.trim().isEmpty) return;
      await repo.addTask(r['title']!.trim(), _selected);
    }

    return Scaffold(
      body: Column(
        children: [
          NPageHeader(
            title: s.t('calendar'),
            subtitle: '${s.monthName(shown.month)} ${num(shown.year)}',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                N.pagePad,
                10,
                N.pagePad,
                N.listBottom,
              ),
              children: [
                JalaliMonthView(
                  month: shown,
                  selected: _selected,
                  onChangeMonth: (m) =>
                      ref.read(calendarMonthProvider.notifier).state = m,
                  onSelectDay: (d) => setState(() => _selected = startOfDay(d)),
                ),
                const SizedBox(height: 20),

                // ---- the selected day ----
                Row(
                  children: [
                    NSectionTitle(dateTitle),
                    const Spacer(),
                    NButton(
                      label: s.t('viewLog'),
                      icon: Icons.edit_note,
                      small: true,
                      color: N.cream,
                      onPressed: () {
                        ref.read(logDayProvider.notifier).state =
                            startOfDay(_selected);
                        context.go('/log');
                      },
                    ),
                    const SizedBox(width: 8),
                    NBadge(
                      durLabel(dayMinutes, s),
                      color: dayMinutes > 0 ? N.lime : N.paperAlt,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (daySessions.isEmpty &&
                    dayTasks.isEmpty &&
                    dayExams.isEmpty &&
                    monthlyGoal == 0)
                  NBox(
                    color: N.white,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          size: 32,
                          color: N.ink.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.t('nothingThisDay'),
                          style: N.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 14),
                        NButton(
                          label: s.t('addTaskHere'),
                          icon: Icons.add,
                          small: true,
                          color: N.pink,
                          onPressed: addTaskOnDay,
                        ),
                      ],
                    ),
                  ),

                for (final t in dayTasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: NBox(
                      color: t.done ? N.paperAlt : N.white,
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                      shadowOffset: const Offset(4, 4),
                      child: Row(
                        children: [
                          Icon(
                            t.done
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: N.ink,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              t.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: N.body.copyWith(
                                fontWeight: FontWeight.w700,
                                decoration:
                                    t.done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => repo.toggleTask(t),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Icon(
                                t.done ? Icons.undo : Icons.done,
                                size: 20,
                                color: N.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                for (final e in dayExams)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: NBox(
                      color: N.pink,
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                      shadowOffset: const Offset(4, 4),
                      child: Row(
                        children: [
                          const Icon(Icons.quiz_outlined, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.title,
                              style: N.title.copyWith(fontSize: 15),
                            ),
                          ),
                          Text(
                            s.t('exams'),
                            style: N.label.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (daySessions.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  for (final x in daySessions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: N.ink,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _subjectName(subjects, x.subjectId, s.t('none')),
                              style: N.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            durLabel(x.durationSeconds ~/ 60, s,
                                seconds: x.durationSeconds % 60),
                            style: N.label.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                ],

                if (daySessions.isNotEmpty ||
                    dayTasks.isNotEmpty ||
                    dayExams.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  NButton(
                    label: s.t('addTaskHere'),
                    icon: Icons.add,
                    small: true,
                    color: N.pink,
                    onPressed: addTaskOnDay,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _subjectName(List<Subject> subjects, int? id, String fallback) {
    for (final x in subjects) {
      if (x.id == id) return x.name;
    }
    return fallback;
  }
}
