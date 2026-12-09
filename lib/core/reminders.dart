import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import 'notifier.dart';
import 'providers.dart';
import 'strings.dart';

/// Keeps the OS notification schedule in sync with the plan.
///
/// Watched once from the app shell: every write to tasks or exams (add, edit,
/// tick off, delete, restore from backup) re-runs this, which cancels and
/// re-plans every reminder. Sync is cheap and idempotent, so "cancel all and
/// plan again" is simpler and safer than diffing individual ids.
final remindersSyncProvider = Provider<void>((ref) {
  void sync() {
    final exams = ref.read(examsProvider).valueOrNull;
    final tasks = ref.read(tasksProvider).valueOrNull;
    if (exams == null || tasks == null) return;
    if (!ref.read(notificationsEnabledProvider)) {
      NotifierService.instance.cancelAll();
      return;
    }
    final s = S(ref.read(localeProvider));
    NotifierService.instance.syncPlans(
      exams: exams,
      tasks: tasks,
      fa: s.isFa,
      examTitle: s.t('nextExam'),
      taskTitle: s.t('pending'),
      examBody: (days) => days == 1
          ? s.t('examTomorrow')
          : '${s.t('examInDays')}: ${_num(days, s)}',
      taskBody: (title) => '${s.t('taskDueToday')} · $title',
    );
  }

  ref.listen(examsProvider, (_, __) => sync());
  ref.listen(tasksProvider, (_, __) => sync());
  ref.listen(notificationsEnabledProvider, (_, __) => sync());
});

String _num(int n, S s) {
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  final text = '$n';
  return s.isFa ? text.split('').map((c) => fa[int.parse(c)]).join() : text;
}
