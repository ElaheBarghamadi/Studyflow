import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

class ExamsPage extends ConsumerWidget {
  const ExamsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final exams = ref.watch(examsProvider);
    final repo = ref.read(repoProvider);
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('exams'))),
      floatingActionButton: FloatingActionButton(
        tooltip: s.t('addExam'),
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await formDialog(context, s.t('addExam'),
              [(key: 'title', label: s.t('title'), number: false)]);
          if (r == null || r['title']!.trim().isEmpty || !context.mounted) {
            return;
          }
          final date = await pickDate(context);
          if (date == null) {
            return;
          }
          await repo.addExam(r['title']!.trim(), date);
        },
      ),
      body: exams.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState()
            : ListView(children: [
                for (final e in list)
                  ListTile(
                    title: Text(e.title),
                    subtitle: Text([
                      fmtDate(e.examDate, jalali: s.isFa),
                      if (!e.examDate.isBefore(today))
                        '${digitsOf('${daysBetween(now, e.examDate)}', fa: s.isFa)} '
                            '${s.t('daysLeft')}',
                      if (e.score != null)
                        '${s.t('score')}: '
                            '${fmtScore(e.score!, s.isFa)}'
                            '${e.maxScore != null ? ' / ${fmtScore(e.maxScore!, s.isFa)}' : ''}',
                    ].join(' · ')),
                    onTap: () async {
                      final r = await formDialog(context, s.t('score'), [
                        (key: 'score', label: s.t('score'), number: true),
                        (key: 'max', label: s.t('maxScore'), number: true),
                      ], initial: {
                        if (e.score != null) 'score': trimNum(e.score!),
                        if (e.maxScore != null) 'max': trimNum(e.maxScore!),
                      });
                      if (r == null) {
                        return;
                      }
                      await repo.setExamScore(
                          e.id,
                          double.tryParse(r['score']!.trim()),
                          double.tryParse(r['max']!.trim()));
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: s.t('delete'),
                      onPressed: () async {
                        if (!await confirmDelete(context)) {
                          return;
                        }
                        await repo.deleteExam(e.id);
                      },
                    ),
                  ),
              ]),
      ),
    );
  }
}
