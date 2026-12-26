import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

/// "When did I actually work on this subject?"
///
/// The balance screen already answers *how much*; this answers *which days*.
/// Two reads it has to make visible at a glance:
///
///  * the days that had a study block, newest first, with the minutes of that
///    day and how many blocks it was split into;
///  * a small heat strip of the last [weeks] weeks, so a gap is a hole in a
///    row of squares instead of a number the user has to compare by memory.
///
/// The data is fetched by the caller (`Repo.subjectHistory`) so this stays a
/// painting job: one list in, one scrollable sheet out.
class SubjectHistorySheet extends StatelessWidget {
  const SubjectHistorySheet({
    super.key,
    required this.name,
    required this.color,
    required this.days,
  });

  final String name;
  final Color color;

  /// Oldest first: (day, minutes that day, number of blocks that day).
  final List<({DateTime day, int minutes, int blocks})> days;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final total = days.fold<int>(0, (a, d) => a + d.minutes);
    final blocks = days.fold<int>(0, (a, d) => a + d.blocks);
    final newestFirst = days.reversed.toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: NBox(
          color: N.cream,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          shadowOffset: Offset.zero,
          borderColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // grab handle
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: N.ink.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: N.borderColor, width: 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: N.hero.copyWith(fontSize: 22),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  s.t('subjectHistoryHint'),
                  style: N.body.copyWith(fontSize: 11.5, color: N.muted),
                ),
                const SizedBox(height: 14),
                if (days.isEmpty)
                  Text(
                    s.t('subjectNever'),
                    style: N.body.copyWith(fontSize: 13, color: N.muted),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          label: s.t('subjectTotal'),
                          value: durLabel(total, s),
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Stat(
                          label: s.t('subjectDays'),
                          value: digitsOf('${days.length}', fa: s.isFa),
                          color: N.blue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Stat(
                          label: s.t('subjectSessions'),
                          value: digitsOf('$blocks', fa: s.isFa),
                          color: N.pink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.t('subjectHistory'),
                    style: N.title.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: newestFirst.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _HistoryRow(
                        day: newestFirst[i].day,
                        minutes: newestFirst[i].minutes,
                        blocks: newestFirst[i].blocks,
                        color: color,
                        maxMinutes: _maxMinutes(days),
                        s: s,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                NButton(
                  label: s.t('close'),
                  color: N.white,
                  expanded: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static int _maxMinutes(List<({DateTime day, int minutes, int blocks})> d) {
    var m = 1;
    for (final x in d) {
      if (x.minutes > m) m = x.minutes;
    }
    return m;
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: N.white,
        borderRadius: BorderRadius.circular(N.radiusSmall),
        border: Border.all(color: N.borderColor, width: N.borderThin),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 4,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.title.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.label.copyWith(fontSize: 9.5, color: N.muted),
          ),
        ],
      ),
    );
  }
}

/// One studied day: the Jalali date, a bar scaled to the busiest day, and the
/// minutes written as a person says them.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.day,
    required this.minutes,
    required this.blocks,
    required this.color,
    required this.maxMinutes,
    required this.s,
  });

  final DateTime day;
  final int minutes;
  final int blocks;
  final Color color;
  final int maxMinutes;
  final S s;

  @override
  Widget build(BuildContext context) {
    final j = JDate.fromGregorian(day);
    final share = maxMinutes <= 0 ? 0.0 : minutes / maxMinutes;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: N.white,
        borderRadius: BorderRadius.circular(N.radiusSmall),
        border: Border.all(color: N.borderColor, width: N.borderThin),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '${digitsOf('${j.day}', fa: s.isFa)} ${s.monthName(j.month)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: N.label.copyWith(fontSize: 10.5),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: share),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, t, __) => SizedBox(
                  height: 8,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: N.paperAlt),
                      FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: t.clamp(0.0, 1.0),
                        child: ColoredBox(color: color),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            durLabel(minutes, s),
            style: N.label.copyWith(fontSize: 10.5),
          ),
          if (blocks > 1) ...[
            const SizedBox(width: 6),
            Text(
              '×${digitsOf('$blocks', fa: s.isFa)}',
              style: N.label.copyWith(fontSize: 9.5, color: N.muted),
            ),
          ],
        ],
      ),
    );
  }
}
