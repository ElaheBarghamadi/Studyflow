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
    'calendar': 'تقویم',
    'monthlyGoal': 'هدف ماهانه (دقیقه)',
    'dayDetails': 'روز انتخاب‌شده',
    'nothingThisDay': 'برای این روز کاری ثبت نشده',
    'session': 'جلسه',
    'total': 'جمع',
    'avgDay': 'میانگین روزانه',
    'bestDay': 'بهترین روز',
    'range7': '۷ روز',
    'range30': '۳۰ روز',
    'rangeMonth': 'این ماه',
    'rangeAll': 'همه',
    'byWeekday': 'به تفکیک روز هفته',
    'bySubjectChart': 'سهم درس‌ها',
    'hourly': 'ساعت‌های پرتمرکز',
    'noData': 'داده‌ای برای نمایش نیست',
    'addTaskHere': 'کار برای این روز',
    'jumpToCalendar': 'تقویم کامل',
    'days': 'روز',
    'toGoal': 'تا هدف',
    'of': 'از',
    'detail': 'جزئیات',
    'totalFocus': 'مجموع تمرکز',
    'pickDate': 'انتخاب تاریخ',
    'tomorrow': 'فردا',
    'plus3': '۳ روز بعد',
    'plus7': 'یک هفته بعد',
    'plus30': 'یک ماه بعد',
    'noDate': 'بدون تاریخ',
    'choose': 'انتخاب',
    'dateRequired': 'این مورد بدون تاریخ ذخیره نمی‌شود',
    'dailyBars': 'روند روزانه (دقیقه)',
    'hoursShort': 'ساعت',
    'themeSystem': 'هم‌سیستم',
    'themeLight': 'روشن',
    'themeDark': 'تیره',
    'appearance': 'ظاهر برنامه',
    'notifications': 'یادآوری‌ها',
    'notificationsBody':
        'یادآوری آزمون (۷، ۳ و ۱ روز مانده)، کارهای سررسید امروز و پایان بلوک‌های پومودورو.',
    'notificationsOff': 'یادآوری‌ها خاموش است',
    'allowNotifications': 'اجازهٔ نمایش یادآوری',
    'notifOn': 'یادآوری‌ها روشن شد',
    'notifDenied': 'اجازهٔ نمایش یادآوری داده نشد',
    'examTomorrow': 'آزمون فردا!',
    'examInDays': 'روز تا آزمون',
    'taskDueToday': 'این کار امروز سررسید دارد',
    'taskDueTomorrow': 'این کار فردا سررسید دارد',
    'nextUp': 'قدم بعدی',
    'noExam': 'آزمونی در پیش نیست',
    'todayShort': 'امروز',
  };

  /// Jalali month names, Farvardin (1) first.
  static const _faMonths = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  static const _enMonths = [
    'Farvardin',
    'Ordibehesht',
    'Khordad',
    'Tir',
    'Mordad',
    'Shahrivar',
    'Mehr',
    'Aban',
    'Azar',
    'Dey',
    'Bahman',
    'Esfand',
  ];

  /// Short weekday names, Saturday (0) first — the Iranian week order.
  static const _faWeekdays = [
    'ش',
    'ی',
    'د',
    'س',
    'چ',
    'پ',
    'ج',
  ];
  static const _enWeekdays = ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];

  static const _faWeekdaysLong = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
  ];
  static const _enWeekdaysLong = [
    'Saturday',
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  /// Month name for a 1-based Jalali month.
  String monthName(int month) =>
      (isFa ? _faMonths : _enMonths)[(month - 1).clamp(0, 11)];

  /// Two-letter weekday for the calendar header, 0 = Saturday.
  String weekdayShort(int i) =>
      (isFa ? _faWeekdays : _enWeekdays)[i.clamp(0, 6)];

  /// Full weekday name, 0 = Saturday.
  String weekdayLong(int i) =>
      (isFa ? _faWeekdaysLong : _enWeekdaysLong)[i.clamp(0, 6)];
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
    'calendar': 'Calendar',
    'monthlyGoal': 'Monthly goal (min)',
    'dayDetails': 'Selected day',
    'nothingThisDay': 'Nothing planned for this day',
    'session': 'sessions',
    'total': 'Total',
    'avgDay': 'Daily average',
    'bestDay': 'Best day',
    'range7': '7 days',
    'range30': '30 days',
    'rangeMonth': 'This month',
    'rangeAll': 'All time',
    'byWeekday': 'By weekday',
    'bySubjectChart': 'Subject share',
    'hourly': 'Focus hours',
    'noData': 'Nothing to show yet',
    'addTaskHere': 'Task for this day',
    'jumpToCalendar': 'Full calendar',
    'days': 'days',
    'toGoal': 'to goal',
    'of': 'of',
    'detail': 'Details',
    'totalFocus': 'Total focus',
    'pickDate': 'Pick a date',
    'tomorrow': 'Tomorrow',
    'plus3': 'In 3 days',
    'plus7': 'In a week',
    'plus30': 'In a month',
    'noDate': 'No date',
    'choose': 'Choose',
    'dateRequired': 'This needs a date to be saved',
    'dailyBars': 'Daily trend (min)',
    'hoursShort': 'h',
    'themeSystem': 'System',
    'themeLight': 'Light',
    'themeDark': 'Dark',
    'appearance': 'Appearance',
    'notifications': 'Reminders',
    'notificationsBody':
        'Exam countdowns (7, 3 and 1 days out), tasks due today and the end of each pomodoro block.',
    'notificationsOff': 'Reminders are off',
    'allowNotifications': 'Allow reminders',
    'notifOn': 'Reminders are on',
    'notifDenied': 'Notification permission was not granted',
    'examTomorrow': 'Exam tomorrow!',
    'examInDays': 'days to the exam',
    'taskDueToday': 'This task is due today',
    'taskDueTomorrow': 'This task is due tomorrow',
    'nextUp': 'Next up',
    'noExam': 'No exam scheduled',
    'todayShort': 'Today',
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
