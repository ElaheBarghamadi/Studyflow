import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/strings.dart';
import 'timer_controller.dart';
import 'timer_engine.dart';

/// Compact, always-visible badge for the running timer that lives in the app
/// shell on every page except the timer's own (where the hero card says it).
///
/// Counts every second from the state's timestamps — never a local counter —
/// and, reusing the tick, never notifies the platform.
class ActiveTimerPill extends ConsumerStatefulWidget {
  const ActiveTimerPill({super.key});

  @override
  ConsumerState<ActiveTimerPill> createState() => _ActiveTimerPillState();
}

class _ActiveTimerPillState extends ConsumerState<ActiveTimerPill> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(timerProvider);
    final s = S.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    final isStopwatch = state.mode == TimerMode.stopwatch;
    final time = isStopwatch
        ? fmtHms(state.elapsedMs(now), fa: s.isFa)
        : fmtHms(state.remainingMs(now) ?? 0, fa: s.isFa);
    final icon = switch (state.mode) {
      TimerMode.stopwatch => Icons.timer_outlined,
      TimerMode.countdown => Icons.hourglass_empty,
      TimerMode.pomodoro => Icons.autorenew,
    };
    final label = switch (state.mode) {
      TimerMode.stopwatch => s.t('stopwatch'),
      TimerMode.countdown => s.t('countdown'),
      TimerMode.pomodoro => s.t('pomodoro'),
    };
    final paused = state.isPaused;
    final compact = MediaQuery.sizeOf(context).width < 420;

    return Container(
      decoration: BoxDecoration(
        color: N.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: N.borderColor, width: N.border),
        boxShadow: N.shadow(const Offset(3, 3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => context.go('/timer'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: paused ? N.muted : N.ink),
              const SizedBox(width: 8),
              Opacity(
                opacity: paused ? 0.65 : 1,
                child: Text(
                  time,
                  style: N.mono.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: N.ink,
                  ),
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                Opacity(
                  opacity: 0.6,
                  child: Text(
                    label,
                    style: N.label.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              if (paused) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.pause_circle_outline,
                  size: 15,
                  color: N.muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
