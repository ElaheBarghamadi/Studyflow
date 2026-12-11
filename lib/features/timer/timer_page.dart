import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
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
                            border: Border.all(color: N.ink, width: N.border),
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
            border: Border.all(color: N.ink, width: N.border),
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
        return SizedBox(
          height: 250,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(250, 250),
                painter: _RingPainter(progress: progress),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fmtHms(ms, fa: fa),
                    style: N.display.copyWith(fontSize: 62),
                  ),
                  const SizedBox(height: 6),
                  // Mode badge: Pomodoro / Countdown / Stopwatch.
                  NBadge(
                      switch (state.mode) {
                        TimerMode.stopwatch => S.of(context).t('stopwatch'),
                        TimerMode.countdown => S.of(context).t('countdown'),
                        TimerMode.pomodoro => S.of(context).t('pomodoro'),
                      },
                      color: N.white),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 10;

    // Track: white with an ink outline drawn as two strokes.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..color = N.white;
    canvas.drawCircle(center, radius, track);

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = N.border
      ..color = N.ink;
    canvas.drawCircle(center, radius + 10, outline);
    canvas.drawCircle(center, radius - 10, outline);

    if (progress <= 0) return;

    // Progress: thick ink arc with a hard square cap.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.butt
      ..color = N.ink;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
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
