import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import 'timer_controller.dart';
import 'timer_engine.dart';

class TimerPage extends ConsumerWidget {
  const TimerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final st = ref.watch(timerProvider);
    final c = ref.read(timerProvider.notifier);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final theme = Theme.of(context);

    String label() {
      if (st.mode != TimerMode.pomodoro) return '';
      final p = switch (st.phase) {
        PomodoroPhase.focus => s.t('focus'),
        PomodoroPhase.shortBreak => s.t('shortBreak'),
        PomodoroPhase.longBreak => s.t('longBreak'),
      };
      return '$p · ${s.t('cycle')} ${st.cycle + 1}';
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
                  ButtonSegment(value: TimerMode.stopwatch, label: Text(s.t('stopwatch'))),
                  ButtonSegment(value: TimerMode.countdown, label: Text(s.t('countdown'))),
                  ButtonSegment(value: TimerMode.pomodoro, label: Text(s.t('pomodoro'))),
                ],
                selected: {st.mode},
                onSelectionChanged: st.isIdle ? (v) => c.setMode(v.first) : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                value: subjects.any((x) => x.id == st.subjectId) ? st.subjectId : null,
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
                      label: Text('$m'),
                      selected: st.targetMs == m * 60000,
                      onSelected: (_) => c.setCountdownMinutes(m),
                    ),
                ]),
              ],
              const SizedBox(height: 32),
              if (label().isNotEmpty)
                Center(child: Text(label(), style: theme.textTheme.titleMedium)),
              StreamBuilder<int>(
                stream: Stream.periodic(const Duration(milliseconds: 250),
                    (_) => DateTime.now().millisecondsSinceEpoch),
                initialData: DateTime.now().millisecondsSinceEpoch,
                builder: (context, snap) {
                  final now = snap.data!;
                  final ms = st.remainingMs(now) ?? st.elapsedMs(now);
                  return Center(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        fmtHms(ms),
                        style: theme.textTheme.displayLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),
              Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
                if (st.isRunning)
                  FilledButton.tonalIcon(
                      onPressed: c.pause,
                      icon: const Icon(Icons.pause),
                      label: Text(s.t('pause')))
                else
                  FilledButton.icon(
                      onPressed: c.start,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(st.isPaused ? s.t('resume') : s.t('start'))),
                if (!st.isIdle)
                  OutlinedButton.icon(
                      onPressed: c.stop,
                      icon: const Icon(Icons.stop),
                      label: Text(s.t('stop'))),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
