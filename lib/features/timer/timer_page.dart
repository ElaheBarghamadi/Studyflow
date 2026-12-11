import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/toast.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../calendar/jalali_date_picker.dart';
import 'timer_controller.dart';
import 'timer_engine.dart';

class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({super.key});

  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The clock is timestamp based; coming back from the background only needs
    // a rebuild.
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final st = ref.watch(timerProvider);
    final c = ref.read(timerProvider.notifier);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];

    // Only offer subjects that still exist, otherwise the dropdown asserts.
    final selected =
        subjects.any((x) => x.id == st.subjectId) ? st.subjectId : null;

    final phaseLabel = switch (st.phase) {
      PomodoroPhase.focus => s.t('focus'),
      PomodoroPhase.shortBreak => s.t('shortBreak'),
      PomodoroPhase.longBreak => s.t('longBreak'),
    };

    return Column(
      children: [
        NPageHeader(title: s.t('timer'), subtitle: s.t('pomodoro')),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              N.pagePad,
              8,
              N.pagePad,
              N.listBottom,
            ),
            children: [
              // ---- mode picker: chunky segmented stickers ----
              Row(
                children: [
                  for (final m in TimerMode.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _ModeSticker(
                          label: switch (m) {
                            TimerMode.stopwatch => s.t('stopwatch'),
                            TimerMode.countdown => s.t('countdown'),
                            TimerMode.pomodoro => s.t('pomodoro'),
                          },
                          active: st.mode == m,
                          onTap: st.isIdle ? () => c.setMode(m) : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: N.gapL),

              // ---- hero timer card ----
              NBox(
                color: N.lime,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                shadowOffset: const Offset(8, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        NBadge(
                          st.mode == TimerMode.pomodoro
                              ? '$phaseLabel · ${s.t('cycle')} ${digitsOf('${st.cycle + 1}', fa: s.isFa)}'
                              : switch (st.mode) {
                                  TimerMode.stopwatch => s.t('stopwatch'),
                                  TimerMode.countdown => s.t('countdown'),
                                  TimerMode.pomodoro => s.t('pomodoro'),
                                },
                          color: N.white,
                          icon: Icons.circle,
                        ),
                        const Spacer(),
                        if (st.mode != TimerMode.stopwatch)
                          NBadge(
                            st.isIdle ? s.t('start') : s.t('focus'),
                            color: N.pink,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _RingTimer(state: st, fa: s.isFa),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (st.isRunning)
                          Expanded(
                            child: NButton(
                              label: s.t('pause'),
                              icon: Icons.pause,
                              expanded: true,
                              color: N.white,
                              onPressed: c.pause,
                            ),
                          )
                        else
                          Expanded(
                            child: NButton(
                              label: st.isPaused ? s.t('resume') : s.t('start'),
                              icon: Icons.play_arrow,
                              expanded: true,
                              color: N.blue,
                              foreground: N.white,
                              onPressed: c.start,
                            ),
                          ),
                        if (!st.isIdle) ...[
                          const SizedBox(width: 10),
                          NButton(
                            label: s.t('stop'),
                            icon: Icons.stop,
                            color: N.pink,
                            onPressed: c.stop,
                          ),
                        ],
                      ],
                    ),
                    if (!st.isIdle) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () async {
                          final ok = await confirm(
                            context,
                            title: s.t('cancelTimer'),
                            message: s.t('discardTimer'),
                            okLabel: s.t('cancelTimer'),
                          );
                          if (ok) await c.discard();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            s.t('cancelTimer'),
                            style: N.label.copyWith(
                              decoration: TextDecoration.underline,
                              decorationThickness: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: N.gap),

              // ---- subject ----
              NBox(
                color: N.white,
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                child: Row(
                  children: [
                    Text(s.t('subject'), style: N.label.copyWith(fontSize: 13)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int?>(
                          value: selected,
                          isExpanded: true,
                          borderRadius: BorderRadius.circular(N.radiusSmall),
                          style: N.title.copyWith(fontSize: 15),
                          icon: Icon(Icons.expand_more, color: N.ink),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(
                                s.t('none'),
                                style: N.title.copyWith(fontSize: 15),
                              ),
                            ),
                            for (final x in subjects)
                              DropdownMenuItem<int?>(
                                value: x.id,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: Color(x.colorValue),
                                        border: Border.all(
                                          color: N.ink,
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      x.name,
                                      style: N.title.copyWith(fontSize: 15),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          onChanged: st.isIdle ? c.setSubject : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: N.gap),
              _ManualEntry(s: s),
              const SizedBox(height: N.gap),
              _SessionNote(note: st.note, onChanged: c.setNote, s: s),
              const SizedBox(height: N.gap),
              _TodaySessions(s: s),

              if (st.mode == TimerMode.countdown && st.isIdle) ...[
                const SizedBox(height: N.gapL),
                NSectionTitle(s.t('countdown')),
                const SizedBox(height: N.gapS),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in [15, 25, 45, 60, 90])
                      GestureDetector(
                        onTap: () => c.setCountdownMinutes(m),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: st.targetMs == m * 60000 ? N.lime : N.white,
                            borderRadius: BorderRadius.circular(N.radiusSmall),
                            border: Border.all(
                                color: N.borderColor, width: N.border),
                            boxShadow: st.targetMs == m * 60000
                                ? N.shadow(const Offset(3, 3))
                                : null,
                          ),
                          child: Text(
                            '${digitsOf('$m', fa: s.isFa)} ${s.t('min')}',
                            style: N.label.copyWith(fontSize: 13),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ModeSticker extends StatelessWidget {
  const _ModeSticker({required this.label, required this.active, this.onTap});
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null && !active ? 0.45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? N.ink : N.white,
            borderRadius: BorderRadius.circular(N.radiusSmall),
            border: Border.all(color: N.borderColor, width: N.border),
            boxShadow: active ? N.shadow(const Offset(3, 3)) : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.label.copyWith(
              fontSize: 12.5,
              color: active ? N.lime : N.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Big timer: a thick ring around chunky numerals.
class _RingTimer extends StatelessWidget {
  const _RingTimer({required this.state, required this.fa});
  final TimerState state;
  final bool fa;

  @override
  Widget build(BuildContext context) {
    return _TickingClock(
      running: state.isRunning,
      builder: (now) {
        final remaining = state.remainingMs(now);
        final ms = remaining ?? state.elapsedMs(now);
        final progress = state.targetMs == null
            ? 0.0
            : (1 - (remaining! / state.targetMs!)).clamp(0.0, 1.0);

        // The ring breathes while the clock runs, so a glance tells you it is
        // alive even before you read the numbers.
        return PulseGlow(
          active: state.isRunning,
          color: N.glow,
          child: SizedBox(
            height: 256,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: const Size(256, 256),
                    painter: _RingPainter(
                      progress: progress,
                      // The leading dot pulses with the seconds, not with the
                      // frames: it reads as a heartbeat, not as a spinner.
                      beat: (now % 1000) / 1000,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fmtHms(ms, fa: fa),
                      style: N.display.copyWith(fontSize: 62),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: NBadge(
                        switch (state.mode) {
                          TimerMode.stopwatch => S.of(context).t('stopwatch'),
                          TimerMode.countdown => S.of(context).t('countdown'),
                          TimerMode.pomodoro => S.of(context).t('pomodoro'),
                        },
                        key: ValueKey(state.mode),
                        color: N.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The dial: a cream track, a hairline edge and a gradient progress arc with a
/// bright leading dot. In the classic theme it stays ink; in the glass themes
/// the arc takes the palette's accent and glows.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.beat});
  final double progress;
  final double beat;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 12;
    final glass = N.isGlass;
    final width = glass ? 14.0 : 20.0;

    // Track.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = N.white,
    );

    // Edge: thick ink in classic, a hairline of light in glass.
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = N.border
      ..color = N.borderColor.withValues(alpha: glass ? 0.55 : 1);
    canvas.drawCircle(center, radius + width / 2 + 1, edge);
    canvas.drawCircle(center, radius - width / 2 - 1, edge);

    if (progress <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final start = -math.pi / 2;
    final sweep = 2 * math.pi * progress;

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = glass ? N.glow : N.ink;
    if (glass) {
      // A gradient along the arc so it looks lit from one end, plus a soft
      // outer glow. Both are cheap: one shader, one extra stroke.
      arc.shader = SweepGradient(
        startAngle: start,
        endAngle: start + 2 * math.pi,
        colors: [
          N.glow.withValues(alpha: 0.25),
          N.glow,
          N.pink.withValues(alpha: 0.9),
        ],
        stops: const [0, 0.6, 1],
        transform: GradientRotation(start),
      ).createShader(rect);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 8
          ..strokeCap = StrokeCap.round
          ..color = N.glow.withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawArc(rect, start, sweep, false, arc);

    // Leading dot: the end of the arc, gently pulsing.
    final angle = start + sweep;
    final dot =
        center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    final dotRadius = (glass ? 7.0 : 5.0) + (glass ? beat * 2.2 : 0);
    canvas.drawCircle(
      dot,
      dotRadius + 3,
      Paint()..color = (glass ? N.glow : N.ink).withValues(alpha: 0.22),
    );
    canvas.drawCircle(dot, dotRadius, Paint()..color = glass ? N.glow : N.ink);
    canvas.drawCircle(
      dot,
      dotRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = N.borderColor.withValues(alpha: glass ? 0.7 : 1),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.beat != beat;
}

/// Repaints the clock ~4x/second while running and stays idle otherwise.
class _TickingClock extends StatefulWidget {
  const _TickingClock({required this.running, required this.builder});
  final bool running;
  final Widget Function(int nowMs) builder;

  @override
  State<_TickingClock> createState() => _TickingClockState();
}

class _TickingClockState extends State<_TickingClock> {
  Timer? _repaint;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_TickingClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running) _sync();
  }

  void _sync() {
    _repaint?.cancel();
    _repaint = null;
    if (!widget.running) return;
    _repaint = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _repaint?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(DateTime.now().millisecondsSinceEpoch);
}

/// The note attached to the current session. Always available: type before
/// starting, during a run, or after pausing - it is saved with the session.
class _SessionNote extends StatefulWidget {
  const _SessionNote({
    required this.note,
    required this.onChanged,
    required this.s,
  });

  final String note;
  final ValueChanged<String> onChanged;
  final S s;

  @override
  State<_SessionNote> createState() => _SessionNoteState();
}

class _SessionNoteState extends State<_SessionNote> {
  late final _controller = TextEditingController(text: widget.note);

  @override
  void didUpdateWidget(covariant _SessionNote old) {
    super.didUpdateWidget(old);
    // Clearing the note after a session must clear the field too, but a
    // keystroke must never fight the controller.
    if (widget.note.isEmpty && _controller.text.isNotEmpty) {
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
              Icon(Icons.edit_note, size: 20, color: N.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.s.t('sessionNote'),
                  style: N.title.copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 5,
            textInputAction: TextInputAction.newline,
            style: N.body.copyWith(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: widget.s.t('noteSavedWithSession'),
            ),
            onChanged: widget.onChanged,
          ),
        ],
      ),
    );
  }
}

/// Today's finished sessions, with the note that was written for each one.
/// This is what makes a note useful afterwards: it is visible next to the
/// minutes it belongs to, without leaving the timer page.
class _TodaySessions extends ConsumerWidget {
  const _TodaySessions({required this.s});
  final S s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(todaySessionsProvider).valueOrNull ?? const <StudySession>[];
    if (sessions.isEmpty) return const SizedBox.shrink();
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    String nameOf(int? id) {
      for (final x in subjects) {
        if (x.id == id) return x.name;
      }
      return s.t('none');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NSectionTitle(s.t('sessionsToday')),
        const SizedBox(height: N.gapS),
        for (final x in sessions.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: NBox(
              color: N.cream,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              shadowOffset: const Offset(3, 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nameOf(x.subjectId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: N.title.copyWith(fontSize: 14),
                        ),
                      ),
                      NBadge(
                        '${digitsOf('${x.durationSeconds ~/ 60}', fa: s.isFa)} '
                        '${s.t('min')}',
                        color: N.lime,
                      ),
                    ],
                  ),
                  if (x.note != null && x.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.sticky_note_2_outlined,
                            size: 14, color: N.muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            x.note!.trim(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: N.body.copyWith(
                              fontSize: 12.5,
                              color: N.ink.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// "I forgot to start the timer."
///
/// A compact card that writes an ordinary session row for any day and time
/// window, so a forgotten block still counts in the calendar, the charts and
/// the study log. Kept inline on the timer page (not behind a menu) because
/// the moment you realise it is exactly when you are looking at the timer.
class _ManualEntry extends ConsumerStatefulWidget {
  const _ManualEntry({required this.s});
  final S s;

  @override
  ConsumerState<_ManualEntry> createState() => _ManualEntryState();
}

class _ManualEntryState extends ConsumerState<_ManualEntry> {
  late DateTime _day = startOfDay(DateTime.now());
  TimeOfDay _from = const TimeOfDay(hour: 17, minute: 0);
  TimeOfDay _to = const TimeOfDay(hour: 18, minute: 0);
  int? _subjectId;
  bool _open = false;
  bool _busy = false;

  static const _presets = [(30, '30'), (60, '60'), (90, '90'), (120, '120')];

  DateTime _at(TimeOfDay t) =>
      DateTime(_day.year, _day.month, _day.day, t.hour, t.minute);

  void _setLength(int minutes) {
    final start = _at(_from);
    final end = start.add(Duration(minutes: minutes));
    setState(() => _to = TimeOfDay(hour: end.hour, minute: end.minute));
  }

  Future<void> _pick(
      TimeOfDay current, ValueChanged<TimeOfDay> onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      // 24-hour dial with Persian digits, matching the rest of the app.
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: Theme(
          data: Theme.of(ctx).copyWith(
            timePickerTheme: TimePickerThemeData(
              backgroundColor: N.cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(N.radius),
                side: BorderSide(color: N.borderColor, width: N.border),
              ),
            ),
          ),
          child: child!,
        ),
      ),
    );
    if (picked != null) onPicked(picked);
  }

  Future<void> _save() async {
    final start = _at(_from);
    final end = _at(_to);
    if (!end.isAfter(start)) {
      showToast(context, widget.s.t('manualInvalidRange'));
      return;
    }
    setState(() => _busy = true);
    await ref.read(timerProvider.notifier).addManual(
          subjectId: _subjectId,
          start: start,
          end: end,
          note: null,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _open = false;
    });
    showToast(context, widget.s.t('manualSaved'));
  }

  String _label(TimeOfDay t) => digitsOf(
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
        fa: widget.s.isFa,
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final j = JDate.fromGregorian(_day);
    final dayText = '${s.weekdayLong(j.weekday)} '
        '${digitsOf('${j.day}', fa: s.isFa)} ${s.monthName(j.month)}';
    final minutes = _at(_to).difference(_at(_from)).inMinutes;

    return NBox(
      color: N.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_toggle_off, size: 20, color: N.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('manualEntry'),
                      style: N.title.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.t('manualHint'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: N.body.copyWith(fontSize: 11, color: N.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // A compact square toggle: the full label ("afzudan-e
              // motale'e-ye faramush-shode") does not fit next to the two-line
              // description on a 390 px phone.
              GestureDetector(
                onTap: () => setState(() => _open = !_open),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _open ? N.cream : N.lime,
                    borderRadius: BorderRadius.circular(N.radiusSmall),
                    border: Border.all(color: N.borderColor, width: N.border),
                  ),
                  child: Icon(
                    _open ? Icons.expand_less : Icons.add,
                    size: 20,
                    color: N.onAccent,
                  ),
                ),
              ),
            ],
          ),
          if (_open) ...[
            const SizedBox(height: 14),
            // day
            GestureDetector(
              onTap: () async {
                final picked = await pickJalaliDate(
                  context,
                  initial: _day,
                  title: s.t('pickDay'),
                  allowClear: false,
                );
                if (picked != null) {
                  setState(() => _day = startOfDay(picked));
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: N.cream,
                  borderRadius: BorderRadius.circular(N.radiusSmall),
                  border: Border.all(color: N.borderColor, width: N.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 16, color: N.ink),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        dayText,
                        style: N.title.copyWith(fontSize: 14),
                      ),
                    ),
                    Icon(Icons.expand_more, size: 18, color: N.ink),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TimeField(
                    label: s.t('fromTime'),
                    value: _label(_from),
                    onTap: () => _pick(_from, (v) => setState(() => _from = v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TimeField(
                    label: s.t('toTime'),
                    value: _label(_to),
                    onTap: () => _pick(_to, (v) => setState(() => _to = v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (mins, label) in _presets)
                  GestureDetector(
                    onTap: () => _setLength(mins),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: minutes == mins ? N.lime : N.cream,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: N.borderColor,
                          width: N.border,
                        ),
                      ),
                      child: Text(
                        '${digitsOf(label, fa: s.isFa)} ${s.t('min')}',
                        style: N.label.copyWith(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              initialValue: _subjectId,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.t('subject')),
              style: N.title.copyWith(fontSize: 14),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(s.t('none'))),
                for (final x in subjects)
                  DropdownMenuItem<int?>(
                    value: x.id,
                    child: Text(x.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _subjectId = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    minutes > 0
                        ? '${s.t('presetMinutes')}: ${durLabel(minutes, s)}'
                        : s.t('manualInvalidRange'),
                    style: N.label.copyWith(
                      fontSize: 11,
                      color: minutes > 0 ? N.ink : N.danger,
                    ),
                  ),
                ),
                NButton(
                  label: s.t('save'),
                  icon: Icons.check,
                  small: true,
                  onPressed: _busy || minutes <= 0 ? null : _save,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          color: N.cream,
          borderRadius: BorderRadius.circular(N.radiusSmall),
          border: Border.all(color: N.borderColor, width: N.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: N.label.copyWith(fontSize: 9.5, color: N.muted)),
            const SizedBox(height: 2),
            Text(value, style: N.mono.copyWith(fontSize: 18)),
          ],
        ),
      ),
    );
  }
}
