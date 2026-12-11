import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/balance.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

/// "Where did my study time actually go?" One screen, built around three
/// questions the user asked for in exactly these words:
///
///  * which subject gets the most time (a ranked, weighted bar race),
///  * which subject has never been studied (a loud, impossible-to-miss card),
///  * and is the split *fair* given how important each subject is (a target
///    marker on every bar, plus one balance score for the whole mix).
///
/// The screen is deliberately graphical: a donut that spins into place, bars
/// that grow against a dashed "should be here" tick, and a score ring. All of
/// it is painted from the numbers, so it stays honest when the data changes.
class BalancePage extends ConsumerWidget {
  const BalancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final report = ref.watch(balanceProvider);

    return Scaffold(
      body: Column(
        children: [
          NPageHeader(title: s.t('balance')),
          Expanded(
            child: report.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (r) => r.subjects.isEmpty
                  ? _EmptyBalance(s: s, onGo: () => context.go('/subjects'))
                  : _BalanceBody(report: r, s: s, ref: ref),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBalance extends StatelessWidget {
  const _EmptyBalance({required this.s, required this.onGo});
  final S s;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding:
          const EdgeInsets.fromLTRB(N.pagePad, 20, N.pagePad, N.listBottom),
      child: Column(
        children: [
          NBox(
            color: N.white,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            child: Column(
              children: [
                const _Donut(
                  slices: [],
                  size: 150,
                  stroke: 22,
                ),
                const SizedBox(height: 18),
                Text(
                  s.t('balanceEmpty'),
                  textAlign: TextAlign.center,
                  style: N.title.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 8),
                Text(
                  s.t('balanceEmptyHint'),
                  textAlign: TextAlign.center,
                  style: N.body.copyWith(fontSize: 12.5, color: N.muted),
                ),
                const SizedBox(height: 16),
                NButton(
                  label: s.t('addSubject'),
                  icon: Icons.add,
                  expanded: true,
                  onPressed: onGo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceBody extends StatelessWidget {
  const _BalanceBody({
    required this.report,
    required this.s,
    required this.ref,
  });

  final BalanceReport report;
  final S s;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final top = report.mostStudied;
    final needs = report.needsMost;
    final neglected = report.neglected(now);
    final plan = report.planNextHour();

    return ListView(
      padding: const EdgeInsets.fromLTRB(N.pagePad, 4, N.pagePad, N.listBottom),
      children: [
        // ---- 1. the score ----
        NReveal(
          delay: enterDelay(0),
          child: TextButton(
            key: const ValueKey('diag-weight'), // TEMP diagnostic
            onPressed: () => showWeightSheet(
              context,
              ref: ref,
              subjectId: report.subjects.first.id,
              name: report.subjects.first.name,
              color: Color(report.subjects.first.color),
              importance: report.subjects.first.importance,
              s: s,
            ),
            child: const Text('diag'),
          ),
        ),
        NReveal(
          delay: enterDelay(0),
          child: _ScoreCard(report: report, s: s),
        ),
        const SizedBox(height: N.gap),

        // ---- 2. the verdicts, in plain sentences ----
        NReveal(
          delay: enterDelay(1),
          child: _VerdictRow(top: top, needs: needs, s: s),
        ),

        // ---- 3. never studied ----
        if (neglected.isNotEmpty) ...[
          const SizedBox(height: N.gap),
          NReveal(
            delay: enterDelay(2),
            child: _NeverCard(
              subjects: neglected,
              s: s,
              onSetWeight: (id) => _editWeight(context, id),
            ),
          ),
        ],

        const SizedBox(height: N.gapL),

        // ---- 4. the weighted race ----
        NReveal(
          delay: enterDelay(3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NSectionTitle(s.t('balanceShare')),
              const SizedBox(height: 4),
              Text(
                s.t('balanceShareHint'),
                style: N.body.copyWith(fontSize: 11.5, color: N.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: N.gapS),
        for (var i = 0; i < report.subjects.length; i++)
          NReveal(
            delay: enterDelay(i + 3),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _BalanceBar(
                key: ValueKey('balance-bar-${report.subjects[i].id}'),
                row: report.subjects[i],
                rank: i + 1,
                total: report.totalSeconds,
                s: s,
                onWeight: () => _editWeight(context, report.subjects[i].id),
              ),
            ),
          ),

        if (report.untaggedSeconds > 0) ...[
          const SizedBox(height: 4),
          Text(
            '${s.t('untaggedTime')}: '
            '${durLabel(report.untaggedSeconds ~/ 60, s)}',
            style: N.label.copyWith(fontSize: 11, color: N.muted),
          ),
        ],

        const SizedBox(height: N.gapL),

        // ---- 5. the suggested hour ----
        if (plan.isNotEmpty) ...[
          NReveal(
            delay: enterDelay(6),
            child: _PlanCard(plan: plan, s: s),
          ),
          const SizedBox(height: N.gapL),
        ],

        // ---- 6. how the weights work ----
        NReveal(
          delay: enterDelay(7),
          child: _LegendCard(s: s),
        ),
      ],
    );
  }

  Future<void> _editWeight(BuildContext context, int id) async {
    final row = report.subjects.firstWhere((r) => r.id == id);
    await showWeightSheet(
      context,
      ref: ref,
      subjectId: id,
      name: row.name,
      color: Color(row.color),
      importance: row.importance,
      s: s,
    );
  }
}

/// The whole mix as one number, plus a donut of the real split.
class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.report, required this.s});
  final BalanceReport report;
  final S s;

  @override
  Widget build(BuildContext context) {
    final score = report.balanceScore;
    final good = score >= 70;
    final accent = good ? N.lime : (score >= 45 ? N.pink : N.danger);
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          _ScoreRing(
            score: score,
            color: accent,
            total: durLabel(report.totalSeconds ~/ 60, s),
            unit: s.t('balanceStudied'),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('balanceScore'),
                  style: N.label.copyWith(fontSize: 11, color: N.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  good
                      ? s.t('balanceGood')
                      : score >= 45
                          ? s.t('balanceOkay')
                          : s.t('balanceBad'),
                  style: N.title.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: N.isGlass ? 0.20 : 0.0),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: N.isGlass ? accent.withValues(alpha: 0.55) : N.ink,
                      width: N.borderThin,
                    ),
                  ),
                  child: Text(
                    '${digitsOf('${report.subjects.length}', fa: s.isFa)} '
                    '${s.t('subjectsCount')}',
                    style: N.label.copyWith(fontSize: 10.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _Donut(
            size: 116,
            stroke: 18,
            slices: [
              for (final r in report.subjects)
                if (r.seconds > 0)
                  (share: r.actualShare, color: Color(r.color)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The two sentences the screen exists for: "most of it goes to X" and "Y has
/// had none".
class _VerdictRow extends StatelessWidget {
  const _VerdictRow({required this.top, required this.needs, required this.s});
  final SubjectBalance? top;
  final SubjectBalance? needs;
  final S s;

  @override
  Widget build(BuildContext context) {
    if (top == null) return const SizedBox.shrink();
    // The two cards must be the same height, but a Row with `stretch` needs a
    // bounded height, which a ListView does not give. IntrinsicHeight measures
    // the taller card once and both match it, so the pair reads as one block.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Expanded(
          child: _VerdictCard(
            icon: Icons.local_fire_department_outlined,
            kicker: s.t('mostStudied'),
            name: top!.name,
            detail: '${durLabel(top!.minutes, s)} · '
                '${digitsOf('${(top!.actualShare * 100).round()}', fa: s.isFa)}%',
            color: Color(top!.color),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: needs == null
              ? _VerdictCard(
                  icon: Icons.balance,
                  kicker: s.t('wellBalanced'),
                  name: '—',
                  detail: s.t('noSubjectBehind'),
                  color: N.lime,
                )
              : _VerdictCard(
                  icon: Icons.priority_high,
                  kicker: s.t('needsTime'),
                  name: needs!.name,
                  detail: needs!.neverStudied
                      ? s.t('neverStudied')
                      : durLabel(needs!.wantedSeconds ~/ 60, s),
                  color: Color(needs!.color),
                  warn: true,
                ),
          ),
        ],
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({
    required this.icon,
    required this.kicker,
    required this.name,
    required this.detail,
    required this.color,
    this.warn = false,
  });

  final IconData icon;
  final String kicker;
  final String name;
  final String detail;
  final Color color;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: warn ? N.ink : N.borderColor,
                    width: N.borderThin,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: _onColor(color),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  kicker,
                  maxLines: 2,
                  style: N.label.copyWith(fontSize: 9.5, color: N.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.title.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.label.copyWith(
              fontSize: 10,
              color: warn ? N.danger : N.ink.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// The loud card: subjects with no time at all (or none for two weeks).
class _NeverCard extends StatelessWidget {
  const _NeverCard({
    required this.subjects,
    required this.s,
    required this.onSetWeight,
  });

  final List<SubjectBalance> subjects;
  final S s;
  final void Function(int id) onSetWeight;

  @override
  Widget build(BuildContext context) {
    final untouched = subjects.where((x) => x.neverStudied).length;
    return NBox(
      // A tinted card, not a black one: it has to feel urgent without shouting.
      color: N.isGlass ? N.paperAlt : N.pink,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                untouched > 0 ? Icons.report_gmailerrorred : Icons.snooze,
                size: 20,
                color: N.onAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  untouched > 0 ? s.t('neverStudiedTitle') : s.t('neglected'),
                  style: N.title.copyWith(fontSize: 15, color: N.onAccent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final x in subjects.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Color(x.color),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: N.onAccent.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      x.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: N.title.copyWith(fontSize: 13, color: N.onAccent),
                    ),
                  ),
                  Text(
                    x.neverStudied
                        ? s.t('neverStudied')
                        : '${digitsOf('${DateTime.now().difference(x.lastStudied!).inDays}', fa: s.isFa)} '
                            '${s.t('daysAgo')}',
                    style: N.label.copyWith(
                      fontSize: 10,
                      color: N.onAccent.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PressScale(
                    onTap: () => onSetWeight(x.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: N.onAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: N.onAccent.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${s.t('importance')} ${digitsOf('${x.importance}', fa: s.isFa)}',
                        style: N.label.copyWith(
                          fontSize: 9.5,
                          color: N.onAccent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A ranked bar: real time, with a dashed tick where the subject *should* be
/// given its importance. Green above the tick, warning red below it.
class _BalanceBar extends StatefulWidget {
  const _BalanceBar({
    super.key,
    required this.row,
    required this.rank,
    required this.total,
    required this.s,
    required this.onWeight,
  });

  final SubjectBalance row;
  final int rank;
  final int total;
  final S s;
  final VoidCallback onWeight;

  @override
  State<_BalanceBar> createState() => _BalanceBarState();
}

class _BalanceBarState extends State<_BalanceBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final s = widget.s;
    final color = Color(r.color);
    // Each bar is drawn as its share of the total, so the lengths are directly
    // comparable: the leader is visibly the longest.
    final fill = widget.total <= 0 ? 0.0 : r.actualShare;
    final behind = r.needsAttention && !r.neverStudied;

    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      onTap: widget.onWeight,
      child: Column(
        children: [
          Row(
            children: [
              Text(
                digitsOf('${widget.rank}', fa: s.isFa),
                style: N.mono.copyWith(
                  fontSize: 11,
                  color: N.muted,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: N.borderColor, width: 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: N.title.copyWith(fontSize: 14),
                ),
              ),
              _WeightPill(
                importance: r.importance,
                color: color,
                label: s.t('importance'),
                fa: s.isFa,
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              return AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final t = Curves.easeOutCubic.transform(_c.value);
                  final w = box.maxWidth;
                  return SizedBox(
                    height: 26,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // track
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: N.paperAlt,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: N.borderColor,
                                  width: N.borderThin,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // fill
                        Positioned(
                          left: 0,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              height: 12,
                              width: math.max(
                                4,
                                (fill * t * w).clamp(0.0, w),
                              ),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                    spreadRadius: -2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // target tick: "should be here"
                        Positioned(
                          left: (r.expectedShare * w).clamp(2.0, w - 3),
                          top: 0,
                          bottom: 0,
                          child: Container(
                            width: 2.5,
                            decoration: BoxDecoration(
                              color: N.ink.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  r.neverStudied
                      ? s.t('neverStudied')
                      : '${durLabel(r.minutes, s)} · '
                          '${digitsOf('${(r.actualShare * 100).round()}', fa: s.isFa)}٪',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: N.label.copyWith(
                    fontSize: 10,
                    color: r.neverStudied ? N.danger : N.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.t('shouldBe')}: '
                '${digitsOf('${(r.expectedShare * 100).round()}', fa: s.isFa)}٪',
                style: N.label.copyWith(fontSize: 10, color: N.muted),
              ),
              const SizedBox(width: 6),
              Icon(
                r.isOver
                    ? Icons.trending_up
                    : behind
                        ? Icons.trending_down
                        : Icons.check,
                size: 14,
                color: r.isOver
                    ? N.blue
                    : behind
                        ? N.danger
                        : N.lime,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A one-hour plan built from what is behind, so the screen ends with an
/// action instead of a diagnosis.
class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.s});
  final List<({SubjectBalance subject, int minutes})> plan;
  final S s;

  @override
  Widget build(BuildContext context) {
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 18, color: N.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('planNextHour'),
                  maxLines: 2,
                  style: N.title.copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // One stacked bar: the hour split by subject.
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 16,
              child: Row(
                children: [
                  for (final p in plan)
                    Expanded(
                      flex: math.max(1, p.minutes),
                      child: Container(
                        color: Color(p.subject.color),
                        margin: const EdgeInsets.only(right: 2),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final p in plan)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Color(p.subject.color),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${p.subject.name} · '
                      '${digitsOf('${p.minutes}', fa: s.isFa)} ${s.t('min')}',
                      style: N.label.copyWith(fontSize: 11),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendCard extends StatelessWidget {
  const _LegendCard({required this.s});
  final S s;

  @override
  Widget build(BuildContext context) {
    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('howWeightsWork'), style: N.title.copyWith(fontSize: 14)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i <= kImportanceMax; i++)
                _WeightPill(
                  importance: i,
                  color: _weightColor(i),
                  label: '',
                  fa: s.isFa,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.t('weightsExplained'),
            style: N.body.copyWith(fontSize: 11.5, color: N.muted, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _WeightPill extends StatelessWidget {
  const _WeightPill({
    required this.importance,
    required this.color,
    required this.label,
    required this.fa,
  });
  final int importance;
  final Color color;
  final String label;
  final bool fa;

  @override
  Widget build(BuildContext context) {
    final active = importance > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: N.isGlass ? 0.22 : 0.18) : null,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.7) : N.borderColor,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label.isNotEmpty) ...[
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: N.label.copyWith(fontSize: 9, color: N.muted),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            digitsOf('$importance', fa: fa),
            style: N.mono.copyWith(fontSize: 11, color: N.ink),
          ),
          const SizedBox(width: 3),
          Text(
            '/${digitsOf('$kImportanceMax', fa: fa)}',
            style: N.label.copyWith(fontSize: 8.5, color: N.muted),
          ),
        ],
      ),
    );
  }
}

/// Importance picker. Shared by this screen and the subjects list, so the
/// weight can be set wherever the subject is.
Future<void> showWeightSheet(
  BuildContext context, {
  required WidgetRef ref,
  required int subjectId,
  required String name,
  required Color color,
  required int importance,
  required S s,
}) async {
  var value = importance;
  final saved = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: N.ink.withValues(alpha: 0.45),
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 12,
        ),
        child: NBox(
          color: N.cream,
          radius: 24,
          shadowOffset: Offset.zero,
          borderColor: Colors.transparent,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(name, style: N.hero.copyWith(fontSize: 20)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                s.t('importanceHint'),
                style: N.body.copyWith(fontSize: 11.5, color: N.muted),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var i = 0; i <= kImportanceMax; i++) ...[
                    Expanded(
                      child: PressScale(
                        onTap: () => setSheet(() => value = i),
                        pressedScale: 0.94,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: value == i ? _weightColor(i) : N.paperAlt,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: value == i ? N.ink : N.borderColor,
                              width: value == i ? N.border : N.borderThin,
                            ),
                          ),
                          child: Text(
                            digitsOf('$i', fa: s.isFa),
                            style: N.mono.copyWith(fontSize: 16),
                          ),
                        ),
                      ),
                    ),
                    if (i < kImportanceMax) const SizedBox(width: 6),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _weightLabel(value, s),
                style: N.label.copyWith(fontSize: 11, color: N.ink),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: NButton(
                      label: s.t('cancel'),
                      color: N.white,
                      expanded: true,
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NButton(
                      label: s.t('save'),
                      icon: Icons.check,
                      expanded: true,
                      onPressed: () => Navigator.pop(ctx, value),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (saved == null) return;
  await ref.read(repoProvider).updateSubject(subjectId, importance: saved);
}

String _weightLabel(int i, S s) => switch (i) {
      0 => s.t('weight0'),
      1 => s.t('weight1'),
      2 => s.t('weight2'),
      3 => s.t('weight3'),
      4 => s.t('weight4'),
      _ => s.t('weight5'),
    };

Color _weightColor(int i) => switch (i) {
      0 => const Color(0xFF9E9E9E),
      1 => const Color(0xFF7EE0C1),
      2 => const Color(0xFF7FD3FF),
      3 => const Color(0xFFFFD84D),
      4 => const Color(0xFFFF9A6B),
      _ => const Color(0xFFFF6B6B),
    };

/// Text/marks drawn on top of a subject colour: dark on light colours, light on
/// dark ones, so a user-chosen colour never makes the label unreadable.
Color _onColor(Color c) {
  final l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
  return l > 0.55 ? const Color(0xFF111111) : const Color(0xFFFFFFFF);
}

/// Donut of the real split. Painted by hand (no chart package) so it can
/// animate and carry a soft glow in the glass themes.
class _Donut extends StatelessWidget {
  const _Donut({
    required this.slices,
    this.size = 120,
    this.stroke = 18,
  });

  final List<({double share, Color color})> slices;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DonutPainter(slices: slices, stroke: stroke, t: t),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.stroke, required this.t});
  final List<({double share, Color color})> slices;
  final double stroke;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = (size.shortestSide - stroke) / 2;

    // track
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = N.paperAlt,
    );
    if (slices.isEmpty) return;

    final total = slices.fold<double>(0, (a, s) => a + s.share);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = 2 * math.pi * (s.share / total) * t;
      if (sweep <= 0) continue;
      final rect = Rect.fromCircle(center: center, radius: r);
      // A faint outer glow makes the ring read as lit in the glass themes.
      if (N.isGlass) {
        canvas.drawArc(
          rect,
          start,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke + 6
            ..strokeCap = StrokeCap.round
            ..color = s.color.withValues(alpha: 0.18)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt
          ..color = s.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.t != t || old.slices != slices || old.stroke != stroke;
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({
    required this.score,
    required this.color,
    required this.total,
    required this.unit,
  });
  final int score;
  final Color color;
  final String total;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: 104,
        height: 104,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(104, 104),
              painter: _RingPainter(t: t, color: color),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedNumber(
                  (t * 100).round(),
                  duration: const Duration(milliseconds: 60),
                  builder: (_, v) => Text(
                    digitsOf('$v', fa: S.of(context).isFa),
                    style: N.hero.copyWith(fontSize: 28),
                  ),
                ),
                Text(
                  unit,
                  style: N.label.copyWith(fontSize: 8.5, color: N.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.t, required this.color});
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..color = N.paperAlt,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -math.pi / 2,
      2 * math.pi * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color;
}
