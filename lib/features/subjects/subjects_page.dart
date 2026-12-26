import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../balance/balance_page.dart' show showWeightSheet;
import 'subject_history.dart';

List<Color> get _palette => [
      N.lime,
      N.pink,
      N.blue,
      Color(0xFFFFD84D),
      Color(0xFF9B8CFF),
      Color(0xFF7EE0C1),
    ];

class SubjectsPage extends ConsumerWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final subjects = ref.watch(subjectsProvider);
    Future<void> add() async {
      final r = await formDialog(context, s.t('add'), [
        (key: 'name', label: s.t('name'), number: false),
        (key: 'goal', label: s.t('weeklyGoal'), number: true),
      ]);
      if (r == null) return;
      final name = r['name']!.trim();
      if (name.isEmpty) return;
      final count = subjects.valueOrNull?.length ?? 0;
      await ref.read(repoProvider).addSubject(
            name,
            _palette[count % _palette.length].toARGB32(),
            parseIntLoose(r['goal']!) ?? 0,
            importance: 3,
          );
    }

    Future<void> edit(Subject subject) async {
      final r = await formDialog(
        context,
        s.t('editSubject'),
        [
          (key: 'name', label: s.t('subjectName'), number: false),
          (key: 'goal', label: s.t('weeklyGoalMin'), number: true),
        ],
        initial: {
          'name': subject.name,
          'goal': subject.weeklyGoalMinutes > 0
              ? '${subject.weeklyGoalMinutes}'
              : '',
        },
      );
      if (r == null) return;
      final name = r['name']!.trim();
      if (name.isEmpty) return;
      await ref.read(repoProvider).updateSubject(
            subject.id,
            name: name,
            weeklyGoal: parseIntLoose(r['goal']!) ?? 0,
          );
    }

    Future<void> history(Subject subject) async {
      final days = await ref.read(repoProvider).subjectHistory(subject.id);
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: N.ink.withValues(alpha: 0.5),
        builder: (_) => SubjectHistorySheet(
          name: subject.name,
          color: Color(subject.colorValue),
          days: days,
        ),
      );
    }

    return Scaffold(
      floatingActionButton: NAddButton(tooltip: s.t('add'), onPressed: add),
      body: Column(
        children: [
          NPageHeader(title: s.t('subjects')),
          Expanded(
            child: subjects.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.menu_book_outlined,
                      action: NButton(
                        label: s.t('add'),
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
                        for (var i = 0; i < list.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: NBox(
                              color: N.white,
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                10,
                                14,
                              ),
                              onTap: () => edit(list[i]),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Color(list[i].colorValue),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: N.borderColor,
                                        width: N.border,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          list[i].name,
                                          style: N.title.copyWith(fontSize: 16),
                                        ),
                                        if (list[i].weeklyGoalMinutes > 0)
                                          Text(
                                            '${s.t('goal')}: '
                                            '${durLabel(list[i].weeklyGoalMinutes, s)}',
                                            style: N.body.copyWith(
                                              fontSize: 12,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  // The weight is a first-class value: tapping
                                  // the pill opens the same picker the balance
                                  // screen uses.
                                  PressScale(
                                    onTap: () => showWeightSheet(
                                      context,
                                      ref: ref,
                                      subjectId: list[i].id,
                                      name: list[i].name,
                                      color: Color(list[i].colorValue),
                                      importance: list[i].importance,
                                      s: s,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Color(list[i].colorValue)
                                            .withValues(alpha: 0.18),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: Color(list[i].colorValue)
                                              .withValues(alpha: 0.7),
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        '${s.t('importance')} '
                                        '${digitsOf('${list[i].importance}', fa: s.isFa)}'
                                        '/${digitsOf('$kImportanceMax', fa: s.isFa)}',
                                        style: N.label.copyWith(fontSize: 10),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.history,
                                      color: N.ink,
                                    ),
                                    tooltip: s.t('subjectHistory'),
                                    onPressed: () => history(list[i]),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: N.ink,
                                    ),
                                    tooltip: s.t('delete'),
                                    onPressed: () async {
                                      if (!await confirmDelete(context)) return;
                                      await ref
                                          .read(repoProvider)
                                          .deleteSubject(list[i].id);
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
