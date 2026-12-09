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
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? const [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))
    ];

    // Bucket by calendar day once, instead of scanning all sessions 7 times.
    final secondsPerDay = <String, int>{};
    for (final x in sessions) {
      final k = dateKey(x.startedAt);
      secondsPerDay[k] = (secondsPerDay[k] ?? 0) + x.durationSeconds;
    }
    final perDay = [
      for (final d in days) (secondsPerDay[dateKey(d)] ?? 0) / 60.0
    ];

    final perSubject = <int?, int>{};
    for (final x in sessions) {
      perSubject[x.subjectId] =
          (perSubject[x.subjectId] ?? 0) + x.durationSeconds;
    }
    String nameOf(int? id) {
      for (final x in subjects) {
        if (x.id == id) {
          return x.name;
        }
      }
      return s.t('none');
    }

    final color = Theme.of(context).colorScheme.primary;
    final maxY = perDay.fold<double>(0, (a, b) => b > a ? b : a);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('analytics'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(s.t('last7'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: BarChart(BarChartData(
            maxY: maxY <= 0 ? 1 : maxY * 1.15,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                    BarTooltipItem(
                  '${digitsOf(rod.toY.round().toString(), fa: s.isFa)} ${s.t('min')}',
                  TextStyle(
                      color: Theme.of(context).colorScheme.onInverseSurface),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i < 0 || i >= days.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(digitsOf('${days[i].day}', fa: s.isFa)),
                    );
                  },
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
        if (perSubject.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('—')),
        for (final e in perSubject.entries)
          ListTile(
            title: Text(nameOf(e.key)),
            trailing: Text(
                '${digitsOf('${e.value ~/ 60}', fa: s.isFa)} ${s.t('min')}'),
          ),
      ]),
    );
  }
}
