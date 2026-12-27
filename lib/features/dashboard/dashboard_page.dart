import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../calendar/jalali_calendar.dart';
import '../../data/database.dart';

/// Home screen. Readings are laid out as three clear bands — a loud "today"
/// card, a grid of stat stickers, then the plan (calendar, next exam, tasks) —
/// with one consistent vertical rhythm between them so nothing is glued to the
/// edge of its box.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final sessions = ref.watch(weekSessionsProvider).valueOrNull ?? const [];
    final allSessions =
        ref.watch(allSessionsProvider).valueOrNull ?? const [];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);
    final dailyGoal = ref.watch(dailyGoalProvider);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final todayLogs = ref.watch(todayLogsProvider).valueOrNull ?? const [];

    String num(int n) => digitsOf('$n', fa: s.isFa);
    int minutes(Iterable<int> secs) => secs.fold<int>(0, (a, b) => a + b) ~/ 60;

    final todaySeconds = sessions.where((x) => !x.startedAt.isBefore(today));
    final todayMin = minutes(todaySeconds.map((x) => x.durationSeconds));
    // `sessions` is already scoped to the current Iranian week (Saturday →
    // Friday) by weekSessionsProvider. Hand-written log minutes that week
    // (entries the timer never created) are added on top of the sessions.
    final weekLogs =
        ref.watch(weekLogsProvider).valueOrNull ?? const [];
    final weekLogMin = weekLogs
        .where((l) => l.sessionId == null)
        .fold<int>(0, (a, b) => a + b.minutes);
    final weekMin = minutes(sessions.map((x) => x.durationSeconds)) + weekLogMin;
    final weeklyGoal =
        subjects.fold<int>(0, (a, x) => a + x.weeklyGoalMinutes);
    final weeklyProgress =
        weeklyGoal > 0 ? (weekMin / weeklyGoal).clamp(0.0, 1.0) : 0.0;
    final goalProgress =
        dailyGoal > 0 ? (todayMin / dailyGoal).clamp(0.0, 1.0) : 0.0;

    final pending = tasks.where((t) => !t.done).toList();
    final doneCount = tasks.length - pending.length;
    final upcoming = exams.where((e) => !e.examDate.isBefore(today)).toList()
      ..sort((a, b) => a.examDate.compareTo(b.examDate));

    // Consecutive days with at least one session (today counts if it has one).
    // Over the full history so the streak keeps crossing the week boundary.
    final daysWithStudy = <String>{
      for (final x in allSessions) dateKey(x.startedAt),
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
    final showGoalCard = dailyGoal > 0 && todayMin < dailyGoal;

    return Column(
      children: [
        NPageHeader(
          title: 'StudyFlow',
          subtitle: '${s.weekdayLong(JDate.fromGregorian(today).weekday)} '
              '${num(JDate.fromGregorian(today).day)} '
              '${s.monthName(JDate.fromGregorian(today).month)}',
          trailing: _StreakSticker(
            value: num(streak),
            label: s.isFa ? 'روز پشت‌سرهم' : 'day streak',
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              N.pagePad,
              6,
              N.pagePad,
              N.listBottom,
            ),
            children: [
              // ---- 1. today, loud ----
              // The blocks ease in one after another; a page that assembles
              // itself reads as light, a page that appears all at once does not.
              NReveal(
                delay: enterDelay(0),
                child: _FocusCard(
                  minutes: todayMin,
                  s: s,
                  label: s.t('todayFocus'),
                  goalLabel: dailyGoal > 0
                      ? '${num((goalProgress * 100).round())}٪ ${s.t('goal')}'
                      : null,
                  progress: goalProgress,
                  startLabel: s.t('start'),
                  onStart: () => context.go('/timer'),
                ),
              ),

              const SizedBox(height: N.gap),

              // ---- 1b. what today actually looked like ----
              NReveal(
                delay: enterDelay(1),
                child: _TodayLogCard(
                  entries: todayLogs,
                  minutes: todayLogs.fold<int>(0, (a, b) => a + b.minutes),
                  s: s,
                  onOpen: () {
                    final nowDay = DateTime(now.year, now.month, now.day);
                    ref.read(logDayProvider.notifier).state = nowDay;
                    context.go('/log');
                  },
                ),
              ),

              const SizedBox(height: N.gapL),

              // ---- 2. the numbers ----
              NReveal(
                delay: enterDelay(2),
                child: Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: s.t('thisWeek'),
                        value: weekMin < 60 ? num(weekMin) : durLabel(weekMin, s),
                        plainValue: weekMin >= 60,
                        unit: weekMin < 60 ? s.t('min') : null,
                        color: N.pink,
                        icon: Icons.insights,
                        footer: sessions.isEmpty
                            ? null
                            : '${num(sessions.length)} × ${s.t('session')}',
                      ),
                    ),
                    const SizedBox(width: 12),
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
                  ],
                ),
              ),

              if (weeklyGoal > 0) ...[
                const SizedBox(height: 12),
                NReveal(
                  delay: enterDelay(3),
                  child: NBox(
                    color: N.cream,
                    padding: N.cardPad,
                    shadowOffset: const Offset(4, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: NSectionTitle(s.t('weeklyGoalProgress'))),
                            const SizedBox(width: 10),
                            Text(
                              '${durLabel(weekMin, s)} / ${durLabel(weeklyGoal, s)}',
                              style: N.label.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        NProgressBar(
                          value: weeklyProgress,
                          color: weeklyProgress >= 1 ? N.lime : N.blue,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          weeklyProgress >= 1
                              ? s.isFa
                                  ? 'هدف هفته محقق شد!'
                                  : 'Week goal complete!'
                              : '${num((weeklyProgress * 100).round())}٪ ${s.t('ofWeekGoal')}',
                          style: N.body.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: weeklyProgress >= 1 ? N.ink : N.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              NReveal(
                delay: enterDelay(3),
                child: _NextExamCard(
                  exam: nextExam,
                  daysLeft: num(nextExamDays),
                  noExam: s.isFa ? 'آزمونی در پیش نیست' : 'No exam scheduled',
                  daysLabel: s.t('daysLeft'),
                  jalali: s.isFa,
                  onTap: () => context.go('/exams'),
                  addLabel: s.t('addExam'),
                ),
              ),

              // ---- 3. the month at a glance ----
              const SizedBox(height: N.gapL),
              NReveal(
                delay: enterDelay(4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionHeader(
                      title: s.t('calendar'),
                      actionLabel: s.t('jumpToCalendar'),
                      onAction: () => context.go('/calendar'),
                    ),
                    const SizedBox(height: N.gapS),
                    GestureDetector(
                      onTap: () => context.go('/calendar'),
                      child: JalaliMonthView(
                        compact: true,
                        month: ref.watch(calendarMonthProvider) ??
                            JDate.fromGregorian(DateTime.now()).monthStart,
                      ),
                    ),
                  ],
                ),
              ),

              // ---- 4. the goal of the day ----
              if (showGoalCard) ...[
                const SizedBox(height: N.gap),
                NReveal(
                  delay: enterDelay(5),
                  child: NBox(
                    color: N.cream,
                    padding: N.cardPad,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: NSectionTitle(s.t('goal'))),
                            const SizedBox(width: 10),
                            Text(
                              '${durLabel(todayMin, s)} / ${durLabel(dailyGoal, s)}',
                              style: N.label.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        NProgressBar(value: goalProgress, color: N.lime),
                      ],
                    ),
                  ),
                ),
              ],

              // ---- 5. tasks ----
              if (pending.isNotEmpty) ...[
                const SizedBox(height: N.gapL),
                _SectionHeader(
                  title: s.t('pending'),
                  actionLabel: s.t('planner'),
                  onAction: () => context.go('/planner'),
                ),
                const SizedBox(height: N.gapS),
                for (final t in pending.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: NBox(
                      color: N.white,
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      shadowOffset: const Offset(4, 4),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => ref.read(repoProvider).toggleTask(t),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: N.white,
                                border: Border.all(
                                    color: N.borderColor, width: N.border),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.title,
                                  style: N.title.copyWith(fontSize: 15),
                                ),
                                if (t.dueDate != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    fmtDate(t.dueDate!, jalali: s.isFa),
                                    style: N.body.copyWith(
                                      fontSize: 12,
                                      color: N.muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => context.go('/planner'),
                            icon: Icon(
                              Icons.chevron_left,
                              size: 22,
                              color: N.ink.withValues(alpha: 0.6),
                            ),
                            tooltip: s.t('detail'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],

              // ---- 6. subjects ----
              if (subjects.isNotEmpty) ...[
                const SizedBox(height: N.gap),
                NSectionTitle(s.t('perSubject')),
                const SizedBox(height: N.gapS),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final x in subjects.take(8))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: N.white,
                          borderRadius: BorderRadius.circular(999),
                          border:
                              Border.all(color: N.borderColor, width: N.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: Color(x.colorValue),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: N.borderColor,
                                    width: N.isGlass ? 1 : 1.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(x.name, style: N.label.copyWith(fontSize: 12)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

/// Section label with an optional underlined shortcut on the other side.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: NSectionTitle(title)),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onAction,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: N.label.copyWith(decoration: TextDecoration.underline),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_left, size: 15, color: N.ink),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The loud card at the top: today's minutes on the inverted surface.
/// The day's study log, condensed: the latest line the user wrote and how many
/// blocks today holds. Tapping it opens the log on today.
class _TodayLogCard extends StatelessWidget {
  const _TodayLogCard({
    required this.entries,
    required this.minutes,
    required this.s,
    required this.onOpen,
  });
  final List<StudyLog> entries;
  final int minutes;
  final S s;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final latest = entries.isEmpty ? null : entries.first;
    final title = latest?.title ?? s.t('logEmpty');
    final sub = latest == null
        ? s.t('addLog')
        : [
            latest.body.replaceAll('\n', ' '),
            '${digitsOf('${entries.length}', fa: s.isFa)} ${s.t('entries')}',
            durLabel(minutes, s),
          ].where((x) => x.trim().isNotEmpty).join('  ·  ');
    return NBox(
      color: N.white,
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      shadowOffset: const Offset(4, 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: entries.isEmpty ? N.paperAlt : N.pink,
              borderRadius: BorderRadius.circular(N.radiusSmall),
              border: Border.all(color: N.borderColor, width: N.borderThin),
            ),
            child: Icon(Icons.edit_note, size: 20, color: N.onAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: N.title.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: N.body.copyWith(fontSize: 11.5, color: N.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, size: 20, color: N.ink),
        ],
      ),
    );
  }
}

class _FocusCard extends StatelessWidget {
  const _FocusCard({
    required this.minutes,
    required this.s,
    required this.label,
    required this.startLabel,
    required this.onStart,
    required this.progress,
    this.goalLabel,
  });

  /// Minutes of study today, spoken: hours and minutes once an hour passes.
  final int minutes;
  final S s;
  final String label;
  final String startLabel;
  final VoidCallback onStart;
  final double progress;
  final String? goalLabel;

  @override
  Widget build(BuildContext context) {
    return NBox(
      color: N.spotlight,
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
      shadowOffset: const Offset(7, 7),
      shadowColor: N.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department, size: 18, color: N.onSpotlight),
              const SizedBox(width: 8),
              Text(
                label,
                style: N.label.copyWith(color: N.onSpotlight, fontSize: 12),
              ),
              const Spacer(),
              if (goalLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: N.pink,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    goalLabel!,
                    style: N.label.copyWith(fontSize: 10.5, color: N.onAccent),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (minutes < 60) ...[
                Text(
                  digitsOf('$minutes', fa: s.isFa),
                  style: N.display.copyWith(
                    fontSize: 46,
                    color: N.onSpotlight,
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    s.t('min'),
                    style: N.label.copyWith(
                      fontSize: 12,
                      color: N.onSpotlight,
                    ),
                  ),
                ),
              ] else
                // An hour or more is spoken the way a person says it
                // ("۱ ساعت و ۱۵ دقیقه"), not as a raw minute count.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      durLabel(minutes, s),
                      style: N.display.copyWith(
                        fontSize: 30,
                        color: N.onSpotlight,
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              NButton(
                label: startLabel,
                icon: Icons.play_arrow,
                small: true,
                onPressed: onStart,
              ),
            ],
          ),
          if (progress > 0) ...[
            const SizedBox(height: 16),
            NProgressBar(
              value: progress,
              color: N.lime,
              track: N.onSpotlight.withValues(alpha: 0.18),
            ),
          ],
        ],
      ),
    );
  }
}

/// One stat sticker: label, number, and an optional footnote.
/// A number that counts up to its text value (digits are localised, so the
/// animation runs on the numeric part and falls back to a plain fade when the
/// value is not a number).
class _AnimatedValueText extends StatelessWidget {
  const _AnimatedValueText({required this.value, required this.style});
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null) return Text(value, style: style);
    final fa = S.of(context).isFa;
    return AnimatedNumber(
      n,
      builder: (_, v) => Text(
        digitsOf('$v', fa: fa),
        style: style,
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
    this.plainValue = false,
    this.footer,
    this.textColor,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final String? unit;

  /// True when [value] is already a fully-formed phrase (e.g. a spoken
  /// duration) instead of a bare number worth counting up.
  final bool plainValue;
  final String? footer;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final fg = textColor ?? N.onAccent;
    return NBox(
      color: color,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: N.label.copyWith(fontSize: 11, color: fg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Counts up on arrival instead of snapping into place. Flexible
              // so a long number in English never pushes the card over.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: plainValue
                      ? Text(
                          value,
                          style: N.hero.copyWith(fontSize: 32, color: fg),
                        )
                      : _AnimatedValueText(
                          value: value,
                          style: N.hero.copyWith(fontSize: 32, color: fg),
                        ),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 5),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    unit!,
                    style: N.label.copyWith(fontSize: 10.5, color: fg),
                  ),
                ),
              ],
            ],
          ),
          if (footer != null) ...[
            const SizedBox(height: 6),
            Text(
              footer!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: N.label.copyWith(
                fontSize: 10,
                color: fg.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Next exam" band. The countdown is the headline; the rest is one line of
/// secondary text with real breathing room, never a caption squeezed against
/// a calendar grid.
class _NextExamCard extends StatelessWidget {
  const _NextExamCard({
    required this.exam,
    required this.daysLeft,
    required this.noExam,
    required this.daysLabel,
    required this.jalali,
    required this.onTap,
    required this.addLabel,
  });

  final Exam? exam;
  final String daysLeft;
  final String noExam;
  final String daysLabel;
  final bool jalali;
  final VoidCallback onTap;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    final e = exam;
    if (e == null) {
      return NBox(
        color: N.white,
        padding: N.cardPad,
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: N.lime,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: N.borderColor, width: N.border),
              ),
              child: Icon(Icons.event_available, size: 20, color: N.onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                noExam,
                style: N.body.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Icon(Icons.chevron_left, size: 20, color: N.muted),
          ],
        ),
      );
    }
    return NBox(
      color: N.pink,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      onTap: onTap,
      child: Row(
        children: [
          // countdown block
          Container(
            width: 62,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: N.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: N.borderColor, width: N.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  daysLeft,
                  style: N.hero.copyWith(fontSize: 24, color: N.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  daysLabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: N.label.copyWith(fontSize: 9, color: N.ink),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: N.title.copyWith(fontSize: 17, color: N.onAccent),
                ),
                const SizedBox(height: 6),
                Text(
                  fmtDate(e.examDate, jalali: jalali),
                  style: N.body.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: N.onAccent.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_left, size: 22, color: N.onAccent),
        ],
      ),
    );
  }
}

/// The rotated "streak" sticker in the header.
class _StreakSticker extends StatelessWidget {
  const _StreakSticker({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.045,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: N.lime,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: N.borderColor, width: N.border),
          boxShadow: N.shadow(const Offset(4, 4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department, size: 20, color: N.onAccent),
            const SizedBox(height: 2),
            Text(
              value,
              style: N.hero.copyWith(fontSize: 20, color: N.onAccent),
            ),
            Text(
              label,
              style: N.label.copyWith(fontSize: 9, color: N.onAccent),
            ),
          ],
        ),
      ),
    );
  }
}
