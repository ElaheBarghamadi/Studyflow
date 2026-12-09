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
    final today = startOfDay(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(s.t('exams'))),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await formDialog(
              context, s.t('addExam'), [(key: 'title', label: s.t('title'), number: false)]);
          if (r == null || r['title']!.isEmpty || !context.mounted) return;
          final date = await pickDate(context);
          if (date == null) return;
          await repo.addExam(r['title']!, date);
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
                        '${startOfDay(e.examDate).difference(today).inDays} ${s.t('daysLeft')}',
                      if (e.score != null)
                        '${s.t('score')}: ${e.score}${e.maxScore != null ? ' / ${e.maxScore}' : ''}',
                    ].join(' · ')),
                    onTap: () async {
                      final r = await formDialog(context, s.t('score'), [
                        (key: 'score', label: s.t('score'), number: true),
                        (key: 'max', label: s.t('maxScore'), number: true),
                      ]);
                      if (r == null) return;
                      await repo.setExamScore(
                          e.id, double.tryParse(r['score']!), double.tryParse(r['max']!));
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => repo.deleteExam(e.id),
                    ),
                  ),
              ]),
      ),
    );
  }
}
