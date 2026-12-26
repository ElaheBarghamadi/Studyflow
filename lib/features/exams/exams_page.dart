import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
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

    Future<void> add() async {
      final r = await formDialog(context, s.t('addExam'), [
        (key: 'title', label: s.t('title'), number: false),
      ]);
      if (r == null || r['title']!.trim().isEmpty || !context.mounted) {
        return;
      }
      final date = await pickDate(context, required: true);
      if (date == null) {
        return;
      }
      await repo.addExam(r['title']!.trim(), date);
    }

    return Scaffold(
      floatingActionButton: NAddButton(tooltip: s.t('addExam'), onPressed: add),
      body: Column(
        children: [
          NPageHeader(title: s.t('exams')),
          Expanded(
            child: exams.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.quiz_outlined,
                      action: NButton(
                        label: s.t('addExam'),
                        icon: Icons.add,
                        onPressed: add,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        N.pagePad,
                        10,
                        N.pagePad,
                        N.listBottom,
                      ),
                      children: [
                        for (final e in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: NBox(
                              color: e.score != null ? N.paperAlt : N.white,
                              padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                              onTap: () async {
                                final r = await formDialog(
                                  context,
                                  s.t('score'),
                                  [
                                    (
                                      key: 'score',
                                      label: s.t('score'),
                                      number: true,
                                    ),
                                    (
                                      key: 'max',
                                      label: s.t('maxScore'),
                                      number: true,
                                    ),
                                  ],
                                  initial: {
                                    if (e.score != null)
                                      'score': trimNum(e.score!),
                                    if (e.maxScore != null)
                                      'max': trimNum(e.maxScore!),
                                  },
                                );
                                if (r == null) {
                                  return;
                                }
                                await repo.setExamScore(
                                  e.id,
                                  parseLooseNumber(r['score']!.trim())
                                      ?.toDouble(),
                                  parseLooseNumber(r['max']!.trim())
                                      ?.toDouble(),
                                );
                              },
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: !e.examDate.isBefore(today)
                                          ? N.lime
                                          : N.paperAlt,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: N.borderColor,
                                        width: N.border,
                                      ),
                                    ),
                                    child: Icon(
                                      !e.examDate.isBefore(today)
                                          ? Icons.arrow_downward
                                          : Icons.check,
                                      color: N.ink,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          e.title,
                                          style: N.title.copyWith(fontSize: 16),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          [
                                            fmtDate(e.examDate, jalali: s.isFa),
                                            if (!e.examDate.isBefore(today))
                                              '${digitsOf('${daysBetween(now, e.examDate)}', fa: s.isFa)} ${s.t('daysLeft')}',
                                            if (e.score != null)
                                              '${s.t('score')}: ${fmtScore(e.score!, s.isFa)}'
                                                  '${e.maxScore != null ? ' / ${fmtScore(e.maxScore!, s.isFa)}' : ''}',
                                          ].join(' · '),
                                          style: N.body.copyWith(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: N.ink,
                                    ),
                                    tooltip: s.t('delete'),
                                    onPressed: () async {
                                      if (!await confirmDelete(context)) return;
                                      await repo.deleteExam(e.id);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
