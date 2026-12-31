import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import 'timer_controller.dart';
import 'timer_engine.dart';

/// Keeps the lock-screen timer notification in step with the running timer.
///
/// Watched once from the app shell. Every timer transition re-posts the
/// ongoing Android notification (and the sticky Windows toast) under one
/// fixed id, so updates replace the notification in place instead of stacking,
/// and a slow ticker re-posts it so the body — "12:34 left" / "12:34 elapsed"
/// — stays honest.
final activeTimerNotificationProvider = Provider<void>((ref) {
  // Watched so the provider is re-evaluated on every timer/locale/enable
  // change; the body keeps the ticker and the plugin call separate.
  ref.watch(timerProvider);
  ref.watch(localeProvider);
  ref.watch(notificationsEnabledProvider);

  Timer? periodic;

  void sync() {
    final state = ref.read(timerProvider);
    final enabled = ref.read(notificationsEnabledProvider);
    final s = S(ref.read(localeProvider));
    if (state.isIdle || !enabled) {
      NotifierService.instance.cancelActiveTimerNotification();
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final time = state.mode == TimerMode.stopwatch
        ? fmtHms(state.elapsedMs(now), fa: s.isFa)
        : fmtHms(state.remainingMs(now) ?? 0, fa: s.isFa);
    final label = switch (state.mode) {
      TimerMode.stopwatch => s.t('stopwatch'),
      TimerMode.countdown => s.t('countdown'),
      TimerMode.pomodoro => s.t('pomodoro'),
    };
    final paused = state.isPaused ? ' · ${s.t('paused')}' : '';
    NotifierService.instance.showActiveTimerNotification(
      s.t('activeTimer'),
      '$label · $time$paused',
    );
  }

  final state = ref.read(timerProvider);
  final enabled = ref.read(notificationsEnabledProvider);
  if (state.isIdle || !enabled) {
    NotifierService.instance.cancelActiveTimerNotification();
  } else {
    sync();
    periodic = Timer.periodic(const Duration(seconds: 20), (_) => sync());
  }

  ref.onDispose(() => periodic?.cancel());
});
