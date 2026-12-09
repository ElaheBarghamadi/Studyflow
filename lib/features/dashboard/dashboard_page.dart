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
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? [];
    final exams = ref.watch(examsProvider).valueOrNull ?? [];
    final today = startOfDay(DateTime.now());
    final dailyGoal = ref.watch(dailyGoalProvider);

    int minutes(Iterable<int> secs) => secs.fold<int>(0, (a, b) => a + b) ~/ 60;
    final todayMin = minutes(sessions
        .where((x) => !x.startedAt.isBefore(today))
        .map((x) => x.durationSeconds));
    final weekMin = minutes(sessions.map((x) => x.durationSeconds));
    final pending = tasks.where((t) => !t.done).length;
    final upcoming = exams.where((e) => !e.examDate.isBefore(today)).toList();

    Widget card(String title, String value) => Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Text(value, style: Theme.of(context).textTheme.headlineMedium),
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('StudyFlow')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        card(s.t('today'),
            '$todayMin ${s.t('min')}${dailyGoal > 0 ? ' / $dailyGoal' : ''}'),
        if (dailyGoal > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(
                value: (todayMin / dailyGoal).clamp(0.0, 1.0).toDouble(), minHeight: 8),
          ),
        card(s.t('thisWeek'), '$weekMin ${s.t('min')}'),
        card(s.t('pending'), '$pending'),
        if (upcoming.isNotEmpty)
          card(
            s.t('nextExam'),
            '${upcoming.first.title} · ${startOfDay(upcoming.first.examDate).difference(today).inDays} ${s.t('daysLeft')}',
          ),
      ]),
    );
  }
}
