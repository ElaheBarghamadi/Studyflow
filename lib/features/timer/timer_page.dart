import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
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
    // Re-render immediately when the app returns from the background: the
    // elapsed time is timestamp based, the label just needs a rebuild.
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final st = ref.watch(timerProvider);
    final c = ref.read(timerProvider.notifier);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final theme = Theme.of(context);

    // Only offer subjects that still exist, otherwise the dropdown asserts.
    final selected =
        subjects.any((x) => x.id == st.subjectId) ? st.subjectId : null;

    String label() {
      if (st.mode != TimerMode.pomodoro) return '';
      final p = switch (st.phase) {
        PomodoroPhase.focus => s.t('focus'),
        PomodoroPhase.shortBreak => s.t('shortBreak'),
        PomodoroPhase.longBreak => s.t('longBreak'),
      };
      final cycle = digitsOf('${st.cycle + 1}', fa: s.isFa);
      return '$p · ${s.t('cycle')} $cycle';
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.t('timer'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              SegmentedButton<TimerMode>(
                segments: [
                  ButtonSegment(
                      value: TimerMode.stopwatch,
                      label: Text(s.t('stopwatch'))),
                  ButtonSegment(
                      value: TimerMode.countdown,
                      label: Text(s.t('countdown'))),
                  ButtonSegment(
                      value: TimerMode.pomodoro, label: Text(s.t('pomodoro'))),
                ],
                selected: {st.mode},
                onSelectionChanged:
                    st.isIdle ? (v) => c.setMode(v.first) : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                initialValue: selected,
                decoration: InputDecoration(labelText: s.t('subject')),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(s.t('none'))),
                  for (final x in subjects)
                    DropdownMenuItem<int?>(value: x.id, child: Text(x.name)),
                ],
                onChanged: st.isIdle ? c.setSubject : null,
              ),
              if (st.mode == TimerMode.countdown && st.isIdle) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                  for (final m in [15, 25, 45, 60, 90])
                    ChoiceChip(
                      label: Text(digitsOf('$m', fa: s.isFa)),
                      selected: st.targetMs == m * 60000,
                      onSelected: (_) => c.setCountdownMinutes(m),
                    ),
                ]),
              ],
              const SizedBox(height: 32),
              if (label().isNotEmpty)
                Center(
                    child: Text(label(), style: theme.textTheme.titleMedium)),
              _TickingText(
                running: st.isRunning,
                build: (now) {
                  final ms = st.remainingMs(now) ?? st.elapsedMs(now);
                  return Center(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        fmtHms(ms, fa: s.isFa),
                        style: theme.textTheme.displayLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),
              Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (st.isRunning)
                      FilledButton.tonalIcon(
                          onPressed: c.pause,
                          icon: const Icon(Icons.pause),
                          label: Text(s.t('pause')))
                    else
                      FilledButton.icon(
                          onPressed: c.start,
                          icon: const Icon(Icons.play_arrow),
                          label:
                              Text(st.isPaused ? s.t('resume') : s.t('start'))),
                    if (!st.isIdle)
                      OutlinedButton.icon(
                          onPressed: c.stop,
                          icon: const Icon(Icons.stop),
                          label: Text(s.t('stop'))),
                    if (!st.isIdle)
                      TextButton.icon(
                          onPressed: () async {
                            final ok = await confirm(context,
                                title: s.t('cancelTimer'),
                                message: s.t('discardTimer'),
                                okLabel: s.t('cancelTimer'));
                            if (ok) await c.discard();
                          },
                          icon: const Icon(Icons.close),
                          label: Text(s.t('cancelTimer'))),
                  ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Repaints the clock ~4x/second while the timer runs and stays completely idle
/// otherwise (no pending timers, no wasted rebuilds while paused).
class _TickingText extends StatefulWidget {
  const _TickingText({required this.running, required this.build});

  final bool running;
  final Widget Function(int nowMs) build;

  @override
  State<_TickingText> createState() => _TickingTextState();
}

class _TickingTextState extends State<_TickingText> {
  Timer? _repaint;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_TickingText oldWidget) {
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
      widget.build(DateTime.now().millisecondsSinceEpoch);
}
