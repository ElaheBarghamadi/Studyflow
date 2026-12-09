import 'package:flutter/widgets.dart';

/// Lightweight localization. Add every key to both maps.
class S {
  S(this.locale);
  final Locale locale;
  static const delegate = _SDelegate();
  static S of(BuildContext c) => Localizations.of<S>(c, S)!;
  bool get isFa => locale.languageCode == 'fa';

  static const _fa = {
    'dashboard': 'داشبورد', 'subjects': 'دروس', 'timer': 'تایمر',
    'planner': 'برنامه‌ریز', 'exams': 'آزمون‌ها', 'analytics': 'آمار',
    'settings': 'تنظیمات', 'language': 'زبان', 'theme': 'پوسته تیره',
    'today': 'امروز', 'thisWeek': 'این هفته', 'min': 'دقیقه', 'add': 'افزودن',
    'cancel': 'انصراف', 'delete': 'حذف', 'name': 'نام', 'weeklyGoal': 'هدف هفتگی (دقیقه)',
    'empty': 'موردی وجود ندارد', 'start': 'شروع', 'pause': 'توقف موقت',
    'resume': 'ادامه', 'stop': 'پایان و ذخیره', 'stopwatch': 'کرنومتر',
    'countdown': 'شمارش معکوس', 'pomodoro': 'پومودورو', 'subject': 'درس',
    'none': 'بدون درس', 'focus': 'تمرکز', 'shortBreak': 'استراحت کوتاه',
    'longBreak': 'استراحت بلند', 'cycle': 'دوره', 'title': 'عنوان',
    'score': 'نمره', 'maxScore': 'از', 'daysLeft': 'روز مانده',
    'addTask': 'کار جدید', 'addExam': 'آزمون جدید', 'last7': '۷ روز اخیر (دقیقه)',
    'perSubject': 'مجموع به تفکیک درس', 'nextExam': 'آزمون بعدی',
    'pending': 'کارهای باقی‌مانده', 'goal': 'هدف', 'save': 'ذخیره',
    'notes': 'یادداشت‌ها', 'addNote': 'یادداشت جدید', 'body': 'متن',
    'dailyGoal': 'هدف روزانه (دقیقه)', 'backup': 'پشتیبان‌گیری',
    'export': 'کپی پشتیبان در کلیپ‌بورد', 'import': 'بازیابی از کلیپ‌بورد',
    'copied': 'پشتیبان کپی شد؛ آن را در جای امنی ذخیره کنید',
    'imported': 'بازیابی انجام شد', 'importError': 'داده‌ی کلیپ‌بورد معتبر نیست',
  };
  static const _en = {
    'dashboard': 'Dashboard', 'subjects': 'Subjects', 'timer': 'Timer',
    'planner': 'Planner', 'exams': 'Exams', 'analytics': 'Analytics',
    'settings': 'Settings', 'language': 'Language', 'theme': 'Dark theme',
    'today': 'Today', 'thisWeek': 'This week', 'min': 'min', 'add': 'Add',
    'cancel': 'Cancel', 'delete': 'Delete', 'name': 'Name', 'weeklyGoal': 'Weekly goal (min)',
    'empty': 'Nothing here yet', 'start': 'Start', 'pause': 'Pause',
    'resume': 'Resume', 'stop': 'Finish & save', 'stopwatch': 'Stopwatch',
    'countdown': 'Countdown', 'pomodoro': 'Pomodoro', 'subject': 'Subject',
    'none': 'No subject', 'focus': 'Focus', 'shortBreak': 'Short break',
    'longBreak': 'Long break', 'cycle': 'Cycle', 'title': 'Title',
    'score': 'Score', 'maxScore': 'Out of', 'daysLeft': 'days left',
    'addTask': 'New task', 'addExam': 'New exam', 'last7': 'Last 7 days (min)',
    'perSubject': 'Total per subject', 'nextExam': 'Next exam',
    'pending': 'Pending tasks', 'goal': 'Goal', 'save': 'Save',
    'notes': 'Notes', 'addNote': 'New note', 'body': 'Text',
    'dailyGoal': 'Daily goal (min)', 'backup': 'Backup',
    'export': 'Copy backup to clipboard', 'import': 'Restore from clipboard',
    'copied': 'Backup copied; store it somewhere safe',
    'imported': 'Restore complete', 'importError': 'Clipboard data is not a valid backup',
  };

  String t(String key) => (isFa ? _fa : _en)[key] ?? key;
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();
  @override
  bool isSupported(Locale l) => ['fa', 'en'].contains(l.languageCode);
  @override
  Future<S> load(Locale l) async => S(l);
  @override
  bool shouldReload(_) => false;
}
