import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

class PlannerPage extends ConsumerWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final tasks = ref.watch(tasksProvider);
    final repo = ref.read(repoProvider);
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);

    Future<void> add() async {
      final r = await formDialog(context, s.t('addTask'), [
        (key: 'title', label: s.t('title'), number: false),
      ]);
      if (r == null || r['title']!.trim().isEmpty || !context.mounted) {
        return;
      }
      final due = await pickDate(context); // optional: cancel = no due date
      await repo.addTask(r['title']!.trim(), due);
    }

    return Scaffold(
      floatingActionButton: NAddButton(tooltip: s.t('addTask'), onPressed: add),
      body: Column(
        children: [
          NPageHeader(title: s.t('planner')),
          Expanded(
            child: tasks.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.event_note_outlined,
                    action: NButton(
                      label: s.t('addTask'),
                      icon: Icons.add,
                      onPressed: add,
                    ),
                  );
                }
                final pending = list.where((t) => !t.done).toList();
                final done = list.where((t) => t.done).toList();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    N.pagePad,
                    10,
                    N.pagePad,
                    N.listBottom,
                  ),
                  children: [
                    for (final t in [...pending, ...done])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: NBox(
                          color: t.done ? N.paperAlt : N.white,
                          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                          shadowOffset: const Offset(4, 4),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => repo.toggleTask(t),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: t.done ? N.lime : N.white,
                                    border: Border.all(color: N.ink, width: 3),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: t.done
                                      ? const Icon(
                                          Icons.check,
                                          size: 18,
                                          color: N.ink,
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.title,
                                      style: N.title.copyWith(
                                        fontSize: 15,
                                        decoration: t.done
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    if (t.dueDate != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          fmtDate(t.dueDate!, jalali: s.isFa),
                                          style: N.body.copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                !t.done &&
                                                    startOfDay(t.dueDate!)
                                                        .isBefore(today)
                                                ? N.danger
                                                : N.ink.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.delete_outline, color: N.ink),
                                tooltip: s.t('delete'),
                                onPressed: () async {
                                  if (!await confirmDelete(context)) return;
                                  await repo.deleteTask(t.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
