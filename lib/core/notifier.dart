import 'dart:io' show Platform;
import 'dart:typed_data' show Int32List;

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'design.dart';
import '../data/database.dart';
import '../features/timer/timer_engine.dart';

/// Everything StudyFlow is allowed to remind the user about.
enum NotifKind {
  /// A pomodoro phase ended (focus -> break, or break -> focus).
  phaseDone,

  /// "Your exam is in N days" at 9 in the morning, 7/3/1 days out.
  examCountdown,

  /// "This task is due today" at 9 in the morning.
  taskDue,
}

/// Lets widget tests prove the reminder pipeline without an OS plugin host.
bool notifierAvailable() => NotifierService.instance.isAvailable;

/// Local reminders: scheduled, cancelling and the Android channel setup.
///
/// Deliberately one small service with a synchronous façade. Widget tests run
/// on a host without a notification plugin host, so every call swallows plugin
/// errors and the whole thing stays a no-op when `inited` is false.
class NotifierService {
  NotifierService._();
  static final instance = NotifierService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false;
  bool _enabled = true;
  bool _permissionAsked = false;

  /// Ids are namespaced so one kind can be cancelled without touching another.
  static const _phaseId = 1000;
  static const _examBase = 2000;
  static const _taskBase = 3000;
  /// Persistent ("lock screen") active-timer notification.
  static const _activeTimerId = 4000;

  static const _phaseChannel = 'studyflow_timer';
  static const _planChannel = 'studyflow_plans';
  static const _taskChannel = 'studyflow_tasks';
  /// Low-importance channel: the running timer needs to sit on the lock screen
  /// without interrupting the user, so no sound, vibration or heads-up.
  static const _activeTimerChannel = 'studyflow_active_timer';

  /// Android and Windows (toasts). iOS is not built, but the plugin supports
  /// it if it ever is.
  bool get isSupported =>
      Platform.isAndroid || Platform.isIOS || Platform.isWindows;

  /// Whether the OS currently lets us post notifications. `null` = unknown
  /// (e.g. the plugin could not be started at all).
  bool? _granted;
  bool? get granted => _granted;

  /// True when notifications can actually be delivered right now. Recomputed
  /// on demand, so returning from the system settings app is picked up.
  Future<bool> refreshStatus() async {
    if (!isSupported) {
      _granted = false;
      return false;
    }
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final allowed = await android?.areNotificationsEnabled();
        _granted = allowed ?? false;
      } else {
        // Windows and iOS deliver without a per-app prompt.
        _granted = _inited;
      }
    } catch (_) {
      _granted = false;
    }
    return _granted ?? false;
  }

  /// Opens the OS page where the user can allow notifications for StudyFlow.
  /// Needed because Android only shows the in-app prompt once; after a denial
  /// the system settings are the only way back.
  Future<bool> openSystemSettings() async {
    if (!isSupported) return false;
    var opened = false;
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        opened = await android?.openAppNotificationSettings() ?? false;
      }
    } catch (_) {
      opened = false;
    }
    return opened;
  }

  /// True when a real notification host is present (false in widget tests and
  /// when the platform has no plugin implementation).
  bool get isAvailable => _inited && isSupported;

  bool get enabled => _enabled;
  set enabled(bool v) => _enabled = v;

  /// Short tick sound + no vibration for the timer, so it fits a study room.
  AndroidNotificationChannel get _phaseChannelDetails =>
      const AndroidNotificationChannel(
        _phaseChannel,
        'StudyFlow · timer',
        description: 'Focus and break transitions',
        importance: Importance.high,
        playSound: true,
      );

  AndroidNotificationChannel get _taskChannelDetails =>
      const AndroidNotificationChannel(
        _taskChannel,
        'StudyFlow · tasks',
        description: 'Tasks that are due',
        importance: Importance.defaultImportance,
      );

  AndroidNotificationChannel get _planChannelDetails =>
      const AndroidNotificationChannel(
        _planChannel,
        'StudyFlow · plans',
        description: 'Exam countdowns and tasks due today',
        importance: Importance.defaultImportance,
      );

  /// Ongoing timer badge: quiet, but visible on the lock screen (visibility
  /// is set on the notification itself, not here).
  AndroidNotificationChannel get _activeTimerChannelDetails =>
      const AndroidNotificationChannel(
        _activeTimerChannel,
        'StudyFlow · active timer',
        description: 'The running timer, on the lock screen',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      );

  Future<void> init() async {
    if (_inited || !isSupported) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(_localZoneName()));

      const android = AndroidInitializationSettings(
        '@drawable/ic_notification',
      );
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      // The plugin throws an ArgumentError on Windows unless this is set, and
      // without it no notification shows at all on that platform. The guid and
      // app user model id are stable per-project identifiers, as the plugin's
      // docs require; groupName lets cancel() remove shown toasts in a non-MSIX
      // build (ours: a portable zip, not a packaged app).
      const windows = WindowsInitializationSettings(
        appName: 'StudyFlow',
        appUserModelId: 'com.studyflow.app',
        guid: '1d9c3f2a-0c2b-4e6b-9a5f-3c21d5be74e8',
        groupName: 'StudyFlow',
      );
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          windows: windows,
        ),
      );
      _inited = ok ?? false;
      if (!_inited) return;

      if (Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidImpl?.createNotificationChannel(_phaseChannelDetails);
        await androidImpl?.createNotificationChannel(_planChannelDetails);
        await androidImpl?.createNotificationChannel(_taskChannelDetails);
        await androidImpl?.createNotificationChannel(_activeTimerChannelDetails);
      }
      await refreshStatus();
    } catch (_) {
      // No plugin host (tests, desktop without support): stay disabled.
      _inited = false;
    }
  }

  /// Asks for POST_NOTIFICATIONS / the iOS alert permission.
  /// Called once at startup and again (with `force`) from Settings.
  /// Returns whether notifications may be shown right now.
  Future<bool> ensurePermission({bool force = false}) async {
    if (!isSupported) {
      _granted = false;
      return false;
    }
    if (!_inited) {
      // The very first run can race the plugin start; try once more.
      await init();
      if (!_inited) {
        _granted = false;
        return false;
      }
    }
    if (!force && _permissionAsked) return refreshStatus();
    _permissionAsked = true;
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final asked = await android?.requestNotificationsPermission();
        // `asked` is the user's answer for the dialog. When Android has
        // already decided (>1 denial) it returns false without showing
        // anything; either way the authoritative state is the system one.
        final allowed = await refreshStatus();
        return allowed || (asked ?? false);
      } else if (Platform.isIOS) {
        final mac = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        await mac?.requestPermissions(alert: true, badge: true, sound: true);
        await refreshStatus();
        return _granted ?? false;
      } else {
        // Windows delivers through the toast service with no per-app prompt.
        await refreshStatus();
        return _granted ?? false;
      }
    } catch (_) {
      _granted = false;
      return false;
    }
  }

  AndroidNotificationDetails _android(
    String channel,
    String channelName, {
    Importance importance = Importance.defaultImportance,
  }) =>
      AndroidNotificationDetails(
        channel,
        channelName,
        importance: importance,
        priority: importance == Importance.high
            ? Priority.high
            : Priority.defaultPriority,
        styleInformation: const BigTextStyleInformation(''),
      );

  NotificationDetails _details(NotifKind kind) => NotificationDetails(
        android: _android(
          kind == NotifKind.phaseDone ? _phaseChannel : _planChannel,
          kind == NotifKind.phaseDone
              ? 'StudyFlow · timer'
              : 'StudyFlow · plans',
          importance: kind == NotifKind.phaseDone
              ? Importance.high
              : Importance.defaultImportance,
        ),
        iOS: const DarwinNotificationDetails(),
        windows: const WindowsNotificationDetails(),
      );

  /// Shows a reminder right away.
  Future<void> show(
    NotifKind kind,
    String title,
    String body, {
    int? id,
  }) async {
    if (!_enabled || !_inited) return;
    try {
      await _plugin.show(
        id: id ?? kind.index,
        title: title,
        body: body,
        notificationDetails: _details(kind),
      );
    } catch (_) {}
  }

  /// Schedules a reminder for [when] (must be in the future).
  Future<void> schedule(
    NotifKind kind,
    int id,
    String title,
    String body,
    DateTime when,
  ) async {
    if (!_enabled || !_inited) return;
    if (!when.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: _details(kind),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // Exact alarms can be refused by the OS; a missed reminder must never
      // crash a timer or a page build.
    }
  }

  Future<void> cancel(int id) async {
    if (!_inited) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    if (!_inited) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Shows the active-timer toast: Android gets a quiet ongoing notification
  /// that stays on the lock screen, Windows gets a sticky "reminder" toast so
  /// the running timer is visible there too. Both are shown under one fixed
  /// id, so updates go in place and never stack.
  Future<void> showActiveTimerNotification(String title, String body) async {
    if (!_enabled || !_inited) return;
    try {
      if (Platform.isAndroid) {
        await _plugin.show(
          id: _activeTimerId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _activeTimerChannel,
              'StudyFlow',
              channelDescription: 'The running timer, on the lock screen',
              importance: Importance.low,
              priority: Priority.low,
              ongoing: true,
              autoCancel: false,
              visibility: NotificationVisibility.public,
              // A service-style category + FLAG_ONGOING_EVENT is what makes the
              // notification stick on Android 14 (plugin issue #2232).
              category: AndroidNotificationCategory.service,
              additionalFlags: Int32List.fromList([2]),
            ),
          ),
        );
      } else if (Platform.isWindows) {
        // A reminder-scenario toast stays until manually dismissed, but only
        // when it carries at least one action (it is otherwise silently
        // downgraded to a normal toast). The action just reopens the app.
        await _plugin.show(
          id: _activeTimerId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            windows: WindowsNotificationDetails(
              actions: [
                WindowsAction(content: 'StudyFlow', arguments: 'open'),
              ],
              scenario: WindowsNotificationScenario.reminder,
            ),
          ),
        );
      }
    } catch (_) {}
  }

  /// Removes the active-timer notification (timer stopped, or notifications
  /// turned off).
  Future<void> cancelActiveTimerNotification() async {
    if (!_inited) return;
    try {
      await _plugin.cancel(id: _activeTimerId);
    } catch (_) {}
  }

  /// Re-schedules the exam countdowns and today's due tasks.
  ///
  /// Called after any plan change and once at startup: the calendar is the
  /// source of truth, so simply cancelling and re-planning is cheap and keeps
  /// notifications in sync with edited or deleted rows.
  Future<void> syncPlans({
    required List<Exam> exams,
    required List<Task> tasks,
    required String Function(int days) examBody,
    required String Function(String title) taskBody,
    required String examTitle,
    required String taskTitle,
    required bool fa,
  }) async {
    if (!_enabled || !_inited) return;
    await cancelAll();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    var i = 0;
    for (final e in exams) {
      final examDay = DateTime(
        e.examDate.year,
        e.examDate.month,
        e.examDate.day,
      );
      if (examDay.isBefore(today)) continue;
      for (final days in const [1, 3, 7]) {
        final when = examDay.subtract(Duration(days: days));
        final reminder = DateTime(when.year, when.month, when.day, 9, 0);
        if (!reminder.isAfter(now)) continue;
        await schedule(
          NotifKind.examCountdown,
          _examBase + i * 10 + days,
          examTitle,
          examBody(days),
          reminder,
        );
      }
      i++;
      if (i > 20) break; // plenty; avoids flooding the OS scheduler
    }

    i = 0;
    for (final t in tasks) {
      if (t.done || t.dueDate == null) continue;
      final due = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
      if (due.isBefore(today)) continue;
      // Due date itself at 9:00, plus the evening before at 20:00.
      final morning = DateTime(due.year, due.month, due.day, 9, 0);
      if (morning.isAfter(now)) {
        await schedule(
          NotifKind.taskDue,
          _taskBase + i * 10,
          taskTitle,
          taskBody(t.title),
          morning,
        );
      }
      final evening = DateTime(due.year, due.month, due.day - 1, 20, 0);
      if (evening.isAfter(now)) {
        await schedule(
          NotifKind.taskDue,
          _taskBase + i * 10 + 1,
          taskTitle,
          taskBody(t.title),
          evening,
        );
      }
      i++;
      if (i > 20) break;
    }
  }

  /// A one-off confirmation ("saved", "reminder test") so the user can see
  /// that notifications really work on this device.
  Future<void> testReminder() => show(
        NotifKind.taskDue,
        'StudyFlow',
        'اعلان‌ها کار می‌کنند ✅',
        id: 999,
      );

  /// Timer transitions, called from the timer controller with the state that
  /// just finished. Copy and title depend on the mode and on which pomodoro
  /// phase ended, in the language the user is reading the app in.
  Future<void> phaseFinished(TimerState done, {bool fa = true}) {
    final focusEnded =
        done.mode == TimerMode.pomodoro && done.phase == PomodoroPhase.focus;
    final breakEnded = done.mode == TimerMode.pomodoro && !focusEnded;
    final title = switch (true) {
      _ when focusEnded => fa ? 'وقت استراحت' : 'Break time',
      _ when breakEnded => fa ? 'بریم برای تمرکز' : 'Back to focus',
      _ => fa ? 'زمان تمام شد' : 'Time is up',
    };
    final body = switch (true) {
      _ when focusEnded => fa
          ? 'بلوک تمرکز تمام شد؛ چند دقیقه استراحت کن.'
          : 'That focus block is done. Take a few minutes.',
      _ when breakEnded => fa
          ? 'استراحت تمام شد؛ آمادهٔ بلوک بعدی؟'
          : 'Break is over. Ready for the next block?',
      _ => fa ? 'جلسهٔ مطالعه ذخیره شد.' : 'Your study session was saved.',
    };
    return show(NotifKind.phaseDone, title, body, id: _phaseId);
  }

  /// A reasonable timezone guess. `timezone` ships a full tz database; Android
  /// supplies the real zone name but the plugin does not expose it, and Iran
  /// has had no DST since 2022, so a fixed offset fallback is safe.
  String _localZoneName() {
    try {
      final name = DateTime.now().timeZoneName;
      if (name.contains('Asia/Tehran')) return 'Asia/Tehran';
      if (name.contains('UTC') || name.isEmpty) return 'UTC';
      return 'Asia/Tehran';
    } catch (_) {
      return 'Asia/Tehran';
    }
  }
}

/// Themed reminder toggle row used by the settings page.
class NotifPermissionCard extends StatelessWidget {
  const NotifPermissionCard({
    super.key,
    required this.title,
    required this.body,
    required this.enabled,
    required this.onChanged,
    required this.buttonLabel,
    required this.onAsk,
  });

  final String title;
  final String body;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final String buttonLabel;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: N.lime,
        borderRadius: BorderRadius.circular(N.radius),
        border: Border.all(color: N.borderColor, width: N.border),
        boxShadow: N.shadow(const Offset(4, 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: N.title)),
              Switch(value: enabled, onChanged: onChanged),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: N.body.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: N.ink.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: onAsk,
              style: OutlinedButton.styleFrom(
                foregroundColor: N.ink,
                backgroundColor: N.cream,
                side: BorderSide(color: N.borderColor, width: N.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(N.radiusSmall),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              child: Text(
                buttonLabel,
                style: N.label.copyWith(fontSize: 12, color: N.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
