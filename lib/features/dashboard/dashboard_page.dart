import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? const [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);
    final dailyGoal = ref.watch(dailyGoalProvider);

    int minutes(Iterable<int> secs) => secs.fold<int>(0, (a, b) => a + b) ~/ 60;
    String num(int n) => digitsOf('$n', fa: s.isFa);

    final todayMin = minutes(sessions
        .where((x) => !x.startedAt.isBefore(today))
        .map((x) => x.durationSeconds));
    final weekMin = minutes(sessions.map((x) => x.durationSeconds));
    final pending = tasks.where((t) => !t.done).length;
    final upcoming = exams.where((e) => !e.examDate.isBefore(today)).toList()
      ..sort((a, b) => a.examDate.compareTo(b.examDate));

    Widget card(String title, String value, {Widget? extra}) => Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Text(value, style: Theme.of(context).textTheme.headlineMedium),
              if (extra != null) ...[const SizedBox(height: 12), extra],
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('StudyFlow')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        card(
          s.t('today'),
          dailyGoal > 0
              ? '${num(todayMin)} / ${num(dailyGoal)} ${s.t('min')}'
              : '${num(todayMin)} ${s.t('min')}',
          extra: dailyGoal > 0
              ? LinearProgressIndicator(
                  value: (todayMin / dailyGoal).clamp(0.0, 1.0).toDouble(),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                )
              : null,
        ),
        const SizedBox(height: 12),
        card(s.t('thisWeek'), '${num(weekMin)} ${s.t('min')}'),
        const SizedBox(height: 12),
        card(s.t('pending'), num(pending)),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 12),
          card(
            s.t('nextExam'),
            '${upcoming.first.title} · '
            '${num(daysBetween(now, upcoming.first.examDate))} ${s.t('daysLeft')}',
          ),
        ],
      ]),
    );
  }
}
