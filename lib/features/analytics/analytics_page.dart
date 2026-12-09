import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final today = startOfDay(DateTime.now());
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];

    final perDay = [
      for (final d in days)
        sessions
                .where((x) => startOfDay(x.startedAt) == d)
                .fold<int>(0, (a, x) => a + x.durationSeconds) /
            60.0,
    ];
    final perSubject = <int?, int>{};
    for (final x in sessions) {
      perSubject[x.subjectId] = (perSubject[x.subjectId] ?? 0) + x.durationSeconds;
    }
    String nameOf(int? id) {
      for (final x in subjects) {
        if (x.id == id) return x.name;
      }
      return s.t('none');
    }

    final color = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('analytics'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(s.t('last7'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: BarChart(BarChartData(
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, meta) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${days[v.toInt() % 7].day}'),
                  ),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < 7; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: perDay[i],
                    width: 16,
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ]),
            ],
          )),
        ),
        const SizedBox(height: 24),
        Text(s.t('perSubject'), style: Theme.of(context).textTheme.titleMedium),
        if (perSubject.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('—')),
        for (final e in perSubject.entries)
          ListTile(
            title: Text(nameOf(e.key)),
            trailing: Text('${e.value ~/ 60} ${s.t('min')}'),
          ),
      ]),
    );
  }
}
