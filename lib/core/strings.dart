import 'package:flutter/widgets.dart';

/// Lightweight localization. Add every key to both maps.
class S {
  S(this.locale);
  final Locale locale;
  static const delegate = _SDelegate();
  static S of(BuildContext c) => Localizations.of<S>(c, S)!;
  bool get isFa => locale.languageCode == 'fa';

  /// Text direction for the current language.
  TextDirection get textDirection =>
      isFa ? TextDirection.rtl : TextDirection.ltr;

  static const supportedLocales = [Locale('fa'), Locale('en')];

  static const _fa = {
    'dashboard': 'داشبورد',
    'subjects': 'دروس',
    'timer': 'تایمر',
    'planner': 'برنامه‌ریز',
    'exams': 'آزمون‌ها',
    'analytics': 'آمار',
    'notes': 'یادداشت‌ها',
    'settings': 'تنظیمات',
    'language': 'زبان',
    'theme': 'پوسته تیره',
    'today': 'امروز',
    'thisWeek': 'این هفته',
    'min': 'دقیقه',
    'add': 'افزودن',
    'cancel': 'انصراف',
    'delete': 'حذف',
    'name': 'نام',
    'weeklyGoal': 'هدف هفتگی (دقیقه)',
    'empty': 'موردی وجود ندارد',
    'start': 'شروع',
    'pause': 'توقف موقت',
    'resume': 'ادامه',
    'stop': 'پایان و ذخیره',
    'stopwatch': 'کرنومتر',
    'countdown': 'شمارش معکوس',
    'pomodoro': 'پومودورو',
    'subject': 'درس',
    'none': 'بدون درس',
    'focus': 'تمرکز',
    'shortBreak': 'استراحت کوتاه',
    'longBreak': 'استراحت بلند',
    'cycle': 'دوره',
    'title': 'عنوان',
    'score': 'نمره',
    'maxScore': 'از',
    'daysLeft': 'روز مانده',
    'addTask': 'کار جدید',
    'addExam': 'آزمون جدید',
    'last7': '۷ روز اخیر (دقیقه)',
    'perSubject': 'مجموع به تفکیک درس',
    'nextExam': 'آزمون بعدی',
    'pending': 'کارهای باقی‌مانده',
    'goal': 'هدف',
    'save': 'ذخیره',
    'addNote': 'یادداشت جدید',
    'body': 'متن',
    'dailyGoal': 'هدف روزانه (دقیقه)',
    'backup': 'پشتیبان‌گیری',
    'export': 'کپی پشتیبان در کلیپ‌بورد',
    'import': 'بازیابی از کلیپ‌بورد',
    'copied': 'پشتیبان کپی شد؛ آن را در جای امنی ذخیره کنید',
    'imported': 'بازیابی انجام شد',
    'importError': 'داده‌ی کلیپ‌بورد معتبر نیست',
    'invalidNumber': 'عدد معتبر وارد کنید',
    'required': 'این فیلد لازم است',
    'confirmDelete': 'حذف شود؟',
    'minutes': 'دقیقه',
    'streak': 'روز پشت‌سرهم',
    'todayFocus': 'تمرکز امروز',
    'recent': 'اخیر',
    'manage': 'مدیریت',
    'cancelTimer': 'لغو تایمر',
    'discardTimer': 'تایمر فعال است؛ زمان سپری‌شده ذخیره نشده است.',
  };
  static const _en = {
    'dashboard': 'Dashboard',
    'subjects': 'Subjects',
    'timer': 'Timer',
    'planner': 'Planner',
    'exams': 'Exams',
    'analytics': 'Analytics',
    'notes': 'Notes',
    'settings': 'Settings',
    'language': 'Language',
    'theme': 'Dark theme',
    'today': 'Today',
    'thisWeek': 'This week',
    'min': 'min',
    'add': 'Add',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'name': 'Name',
    'weeklyGoal': 'Weekly goal (min)',
    'empty': 'Nothing here yet',
    'start': 'Start',
    'pause': 'Pause',
    'resume': 'Resume',
    'stop': 'Finish & save',
    'stopwatch': 'Stopwatch',
    'countdown': 'Countdown',
    'pomodoro': 'Pomodoro',
    'subject': 'Subject',
    'none': 'No subject',
    'focus': 'Focus',
    'shortBreak': 'Short break',
    'longBreak': 'Long break',
    'cycle': 'Cycle',
    'title': 'Title',
    'score': 'Score',
    'maxScore': 'Out of',
    'daysLeft': 'days left',
    'addTask': 'New task',
    'addExam': 'New exam',
    'last7': 'Last 7 days (min)',
    'perSubject': 'Total per subject',
    'nextExam': 'Next exam',
    'pending': 'Pending tasks',
    'goal': 'Goal',
    'save': 'Save',
    'addNote': 'New note',
    'body': 'Text',
    'dailyGoal': 'Daily goal (min)',
    'backup': 'Backup',
    'export': 'Copy backup to clipboard',
    'import': 'Restore from clipboard',
    'copied': 'Backup copied; store it somewhere safe',
    'imported': 'Restore complete',
    'importError': 'Clipboard data is not a valid backup',
    'invalidNumber': 'Enter a valid number',
    'required': 'This field is required',
    'confirmDelete': 'Delete this item?',
    'minutes': 'minutes',
    'streak': 'day streak',
    'todayFocus': 'Focus today',
    'recent': 'Recent',
    'manage': 'Manage',
    'cancelTimer': 'Cancel timer',
    'discardTimer': 'A timer is active; elapsed time will not be saved.',
  };

  String t(String key) => (isFa ? _fa : _en)[key] ?? key;
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();
  @override
  bool isSupported(Locale l) =>
      S.supportedLocales.any((s) => s.languageCode == l.languageCode);
  @override
  Future<S> load(Locale l) async => S(l);

  /// `S` is a thin wrapper, so always reload it when the locale changes —
  /// returning false can leave the previous language strings cached.
  @override
  bool shouldReload(_SDelegate old) => true;
}
