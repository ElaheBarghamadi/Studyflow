import 'jalali.dart';
import 'strings.dart';

const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Converts Western digits to Persian digits.
String toFaDigits(String input) {
  final b = StringBuffer();
  for (final r in input.runes) {
    if (r >= 0x30 && r <= 0x39) {
      b.write(_faDigits[r - 0x30]);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// Digits used for numeric UI text (clock, minutes, counters).
String digitsOf(String input, {required bool fa}) =>
    fa ? toFaDigits(input) : input;

String fmtHms(int ms, {bool fa = false}) {
  final total = ms ~/ 1000;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  final text = h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  return digitsOf(text, fa: fa);
}

String fmtDate(DateTime d, {required bool jalali}) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (jalali) {
    // Our own converter (lib/core/jalali.dart) instead of a package: one less
    // dependency for what is a 3-line formatting job.
    final j = JDate.fromGregorian(d);
    return digitsOf('${j.year}/${two(j.month)}/${two(j.day)}', fa: true);
  }
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// Date key (y-m-d of the Gregorian calendar) used to bucket sessions per day.
String dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// "12" for 12.0, "12.5" for 12.5 — never "12.0".
String trimNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

/// Number for a score, localized digits.
String fmtScore(double v, bool fa) => digitsOf(trimNum(v), fa: fa);

/// Whole days from [from] to [to], counted on calendar days (negative if past).
/// Uses UTC dates so DST transitions (23/25 hour days) never round wrongly.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// A duration written the way a person says it: "۴۵ دقیقه", "۲ ساعت",
/// "۲:۱۵ ساعت". One helper so the timer, the log and the charts never disagree.
String durLabel(int minutes, S s) {
  String n(int v) => digitsOf('$v', fa: s.isFa);
  if (minutes < 60) return '${n(minutes)} ${s.t('min')}';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0
      ? '${n(h)} ${s.t('hoursShort')}'
      : '${n(h)}:${digitsOf(m.toString().padLeft(2, '0'), fa: s.isFa)} '
          '${s.t('hoursShort')}';
}
