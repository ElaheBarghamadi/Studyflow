import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../calendar/jalali_calendar.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? const [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);
    final dailyGoal = ref.watch(dailyGoalProvider);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];

    String num(int n) => digitsOf('$n', fa: s.isFa);
    int minutes(Iterable<int> secs) => secs.fold<int>(0, (a, b) => a + b) ~/ 60;

    final todaySeconds = sessions
        .where((x) => !x.startedAt.isBefore(today))
        .map((x) => x.durationSeconds);
    final todayMin = minutes(todaySeconds);
    final weekMin = minutes(sessions.map((x) => x.durationSeconds));
    final goalProgress =
        dailyGoal > 0 ? (todayMin / dailyGoal).clamp(0.0, 1.0) : 0.0;

    final pending = tasks.where((t) => !t.done).toList();
    final doneCount = tasks.length - pending.length;
    final upcoming = exams.where((e) => !e.examDate.isBefore(today)).toList()
      ..sort((a, b) => a.examDate.compareTo(b.examDate));

    // Consecutive days with at least one session (today counts if it has one).
    final daysWithStudy = <String>{
      for (final x in sessions) dateKey(x.startedAt)
    };
    var streak = 0;
    for (var i = 0; i < 7; i++) {
      if (daysWithStudy.contains(dateKey(today.subtract(Duration(days: i))))) {
        streak++;
      } else {
        break;
      }
    }

    final nextExam = upcoming.isEmpty ? null : upcoming.first;
    final nextExamDays =
        nextExam == null ? 0 : daysBetween(now, nextExam.examDate);

    return Column(children: [
      NPageHeader(
        title: 'StudyFlow',
        subtitle: s.t('thisWeek'),
        trailing: _Sticker(
          icon: Icons.local_fire_department,
          value: num(streak),
          label: s.isFa ? 'روز پشت‌سرهم' : 'day streak',
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, N.listBottom),
          children: [
            // ---- jump into a focus session ----
            NBox(
              color: N.ink,
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              shadowOffset: const Offset(6, 6),
              shadowColor: N.blue,
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.t('todayFocus'),
                            style: N.label
                                .copyWith(color: N.cream, fontSize: 11.5)),
                        const SizedBox(height: 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              num(todayMin),
                              style: N.display
                                  .copyWith(color: N.lime, fontSize: 32),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: 6, left: 6),
                              child: Text(s.t('min'),
                                  style: N.label
                                      .copyWith(color: N.cream, fontSize: 11)),
                            ),
                            if (dailyGoal > 0) ...[
                              const SizedBox(width: 10),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 7),
                                child: Text(
                                  '${num((goalProgress * 100).round())}٪ ${s.t('goal')}',
                                  style: N.label
                                      .copyWith(color: N.pink, fontSize: 10.5),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ]),
                ),
                NButton(
                  label: s.t('start'),
                  icon: Icons.play_arrow,
                  small: true,
                  onPressed: () => context.go('/timer'),
                ),
              ]),
            ),
            const SizedBox(height: 18),

            // ---- stat stickers ----
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _StatCard(
                  label: s.t('today'),
                  value: num(todayMin),
                  unit: s.t('min'),
                  color: N.lime,
                  icon: Icons.access_time,
                  footer: dailyGoal > 0
                      ? '${num((goalProgress * 100).round())}٪ ${s.t('goal')}'
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: s.t('thisWeek'),
                  value: num(weekMin),
                  unit: s.t('min'),
                  color: N.pink,
                  icon: Icons.insights,
                  footer: sessions.isEmpty
                      ? null
                      : '${num(sessions.length)} × ${s.t('timer')}',
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _StatCard(
                  label: s.t('pending'),
                  value: num(pending.length),
                  color: N.blue,
                  icon: Icons.checklist_rtl,
                  textColor: N.white,
                  footer: tasks.isEmpty ? null : '${num(doneCount)} ✓',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: s.t('daysLeft'),
                  value: nextExam == null ? '—' : num(nextExamDays),
                  color: N.white,
                  icon: Icons.event,
                  footer: nextExam?.title,
                ),
              ),
            ]),
            const SizedBox(height: 18),

            // ---- the current Jalali month at a glance ----
            const SizedBox(height: 18),
            Row(children: [
              NSectionTitle(s.t('calendar')),
              const Spacer(),
              GestureDetector(
                onTap: () => context.go('/calendar'),
                child: Text(s.t('jumpToCalendar'),
                    style:
                        N.label.copyWith(decoration: TextDecoration.underline)),
              ),
            ]),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => context.go('/calendar'),
              child: JalaliMonthView(
                compact: true,
                month: ref.watch(calendarMonthProvider) ??
                    JDate.fromGregorian(DateTime.now()).monthStart,
              ),
            ),

            // ---- today's goal ----
            if (dailyGoal > 0)
              NBox(
                color: N.cream,
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        NSectionTitle(s.t('goal')),
                        const Spacer(),
                        Text(
                          '${num(todayMin)} / ${num(dailyGoal)} ${s.t('min')}',
                          style: N.label.copyWith(fontSize: 12.5),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          height: 16,
                          decoration: BoxDecoration(
                            color: N.paperAlt,
                            border: Border.all(color: N.ink, width: 2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: goalProgress,
                            child: Container(color: N.lime),
                          ),
                        ),
                      ),
                    ]),
              ),
            if (dailyGoal > 0) const SizedBox(height: 18),

            // ---- next up ----
            Row(children: [
              NSectionTitle(
                  nextExam == null ? s.t('pending') : s.t('nextExam')),
              const Spacer(),
              if (nextExam != null)
                GestureDetector(
                  onTap: () => context.go('/exams'),
                  child: Text(s.t('exams'),
                      style: N.label
                          .copyWith(decoration: TextDecoration.underline)),
                ),
            ]),
            const SizedBox(height: 12),
            if (nextExam != null)
              NBox(
                color: N.pink,
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nextExam.title,
                              style: N.hero.copyWith(fontSize: 22)),
                          const SizedBox(height: 6),
                          Text(
                            '${fmtDate(nextExam.examDate, jalali: s.isFa)} · '
                            '${num(nextExamDays)} ${s.t('daysLeft')}',
                            style: N.body.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ]),
                  ),
                  const Icon(Icons.arrow_back_ios_new, color: N.ink, size: 18),
                ]),
              )
            else
              NBox(
                color: N.white,
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  const Icon(Icons.done_all, color: N.ink),
                  const SizedBox(width: 10),
                  Text(s.t('empty'), style: N.title),
                ]),
              ),

            if (pending.isNotEmpty) ...[
              const SizedBox(height: 18),
              NSectionTitle(s.t('pending')),
              const SizedBox(height: 12),
              for (final t in pending.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: NBox(
                    color: N.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    shadowOffset: const Offset(4, 4),
                    child: Row(children: [
                      GestureDetector(
                        onTap: () => ref.read(repoProvider).toggleTask(t),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: N.white,
                            border: Border.all(color: N.ink, width: 3),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                style: N.title.copyWith(fontSize: 15)),
                            if (t.dueDate != null)
                              Text(fmtDate(t.dueDate!, jalali: s.isFa),
                                  style: N.body.copyWith(fontSize: 12)),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/planner'),
                        child: const Icon(Icons.arrow_back_ios_new,
                            size: 15, color: N.ink),
                      ),
                    ]),
                  ),
                ),
            ],

            if (subjects.isNotEmpty) ...[
              const SizedBox(height: 8),
              NSectionTitle(s.t('perSubject')),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final x in subjects.take(6))
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: N.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: N.ink, width: 2),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Color(x.colorValue),
                          shape: BoxShape.circle,
                          border: Border.all(color: N.ink, width: 1.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(x.name, style: N.label.copyWith(fontSize: 12)),
                    ]),
                  ),
              ]),
            ],
          ],
        ),
      ),
    ]);
  }
}

/// A slightly rotated "sticker" showing a number, poster style.
class _Sticker extends StatelessWidget {
  const _Sticker(
      {required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.05,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: N.pink,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: N.ink, width: N.border),
          boxShadow: N.shadow(const Offset(4, 4)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 22, color: N.ink),
          Text(value, style: N.hero.copyWith(fontSize: 20)),
          Text(label, style: N.label.copyWith(fontSize: 9.5)),
        ]),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.unit,
    this.footer,
    this.textColor = N.ink,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final String? unit;
  final String? footer;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return NBox(
      color: color,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: N.label.copyWith(fontSize: 11, color: textColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(value, style: N.hero.copyWith(fontSize: 30, color: textColor)),
          if (unit != null) ...[
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(unit!,
                  style: N.label.copyWith(fontSize: 10.5, color: textColor)),
            ),
          ],
        ]),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              footer!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: N.label.copyWith(
                fontSize: 10,
                color: textColor.withValues(alpha: 0.75),
              ),
            ),
          ),
      ]),
    );
  }
}
