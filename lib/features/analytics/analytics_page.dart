import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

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
    final maxY = perDay.fold<double>(0, (a, b) => b > a ? b : a);
    final total = sessions.fold<int>(0, (a, b) => a + b.durationSeconds);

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

    const bars = [
      N.lime,
      N.pink,
      N.blue,
      Color(0xFFFFD84D),
      N.lime,
      N.pink,
      N.blue
    ];

    return Scaffold(
      body: Column(children: [
        NPageHeader(title: s.t('analytics')),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, N.listBottom),
            children: [
              // ---- headline number ----
              NBox(
                color: N.ink,
                padding: const EdgeInsets.all(18),
                shadowOffset: const Offset(7, 7),
                shadowColor: N.pink,
                child: Row(children: [
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.t('thisWeek'),
                            style:
                                N.label.copyWith(color: N.cream, fontSize: 12)),
                        const SizedBox(height: 4),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                digitsOf('${total ~/ 60}', fa: s.isFa),
                                style: N.display
                                    .copyWith(color: N.lime, fontSize: 46),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: 8, left: 6),
                                child: Text(s.t('min'),
                                    style: N.label.copyWith(
                                        color: N.cream, fontSize: 12)),
                              ),
                            ]),
                      ]),
                  const Spacer(),
                  NBadge(
                    '${digitsOf('${sessions.length}', fa: s.isFa)} × ${s.t('timer')}',
                    color: N.pink,
                  ),
                ]),
              ),
              const SizedBox(height: 18),

              // ---- weekly bars ----
              NSectionTitle(s.t('last7')),
              const SizedBox(height: 12),
              NBox(
                color: N.white,
                padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
                child: SizedBox(
                  height: 210,
                  child: BarChart(BarChartData(
                    maxY: maxY <= 0 ? 1 : maxY * 1.2,
                    alignment: BarChartAlignment.spaceAround,
                    gridData: const FlGridData(show: false),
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
                        getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                            BarTooltipItem(
                          '${digitsOf(rod.toY.round().toString(), fa: s.isFa)} ${s.t('min')}',
                          N.label.copyWith(color: N.lime, fontSize: 12),
                        ),
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget: (v, meta) {
                            final i = v.round();
                            if (i < 0 || i >= days.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                digitsOf('${days[i].day}', fa: s.isFa),
                                style: N.label.copyWith(fontSize: 11),
                              ),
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
                            width: 22,
                            color: bars[i],
                            borderSide:
                                const BorderSide(color: N.ink, width: 2.5),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(3),
                              topRight: Radius.circular(3),
                            ),
                          ),
                        ]),
                    ],
                  )),
                ),
              ),
              const SizedBox(height: 20),

              // ---- per subject ----
              NSectionTitle(s.t('perSubject')),
              const SizedBox(height: 12),
              if (perSubject.isEmpty)
                const NBox(
                  color: N.white,
                  child: Center(child: Text('—', style: N.hero)),
                ),
              for (final e in perSubject.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NBox(
                    color: N.white,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    shadowOffset: const Offset(4, 4),
                    child: Row(children: [
                      Expanded(
                        child: Text(nameOf(e.key),
                            style: N.title.copyWith(fontSize: 15)),
                      ),
                      NBadge(
                        '${digitsOf('${e.value ~/ 60}', fa: s.isFa)} ${s.t('min')}',
                        color: N.lime,
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}
