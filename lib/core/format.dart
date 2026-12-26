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

const _faZero = 0x06F0; // ۰  (Persian)
const _arZero = 0x0660; // ٠  (Arabic-Indic, common on Arabic keyboards)

/// Turns any digit a keyboard may produce into an ASCII one, and normalises the
/// separators people actually type. Persian and Arabic-Indic digits look right
/// on screen but `int.parse` rejects them, so every number that comes from a
/// text field goes through here first.
String toLatinDigits(String input) {
  final b = StringBuffer();
  for (final r in input.runes) {
    if (r >= _faZero && r <= _faZero + 9) {
      b.writeCharCode(0x30 + (r - _faZero));
    } else if (r >= _arZero && r <= _arZero + 9) {
      b.writeCharCode(0x30 + (r - _arZero));
    } else if (r == 0x066B || r == 0x066C) {
      // Arabic decimal / thousands separators.
      b.writeCharCode(r == 0x066B ? 0x2E : 0x2C);
    } else if (r == 0x06F0 - 1) {
      // Arabic thousands separator.
      b.write(',');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// Parses a number typed on any keyboard (Persian, Arabic-Indic or Latin
/// digits, `:` or `.` as a decimal mark). Returns null when there is nothing
/// numeric in the text.
num? parseLooseNumber(String input) {
  var text = toLatinDigits(input).trim();
  if (text.isEmpty) return null;
  // Persian keyboard layout puts the decimal key where Latin has `/`.
  text = text.replaceAll('٫', '.').replaceAll(',', '.').replaceAll('/', '.');
  // Keep only the first decimal point and the digits/sign around it.
  final match = RegExp(r'^-?\d*(\.\d*)?').firstMatch(text);
  if (match == null || match.group(0)!.isEmpty) return null;
  final cleaned = match.group(0)!;
  if (cleaned == '-' || cleaned == '.' || cleaned == '-.') return null;
  return cleaned.contains('.')
      ? double.tryParse(cleaned)
      : int.tryParse(cleaned);
}

/// Whole-number version of [parseLooseNumber] (minutes, reps, percentages).
int? parseIntLoose(String input) {
  final n = parseLooseNumber(input);
  if (n == null) return null;
  return n is int ? n : n.round();
}

/// Parses `h:mm`, `h:mm:ss` or a bare number of minutes from a time field.
/// Accepts Persian/Arabic digits and Persian separators, so `۱:۳۰` and `1:30`
/// both mean ninety minutes (hours:minutes is what people write for a study
/// block; a bare number is read as minutes).
Duration? parseDurationLoose(String input) {
  final text = toLatinDigits(input)
      .replaceAll('٫', '.')
      .replaceAll('٬', '')
      .replaceAll(RegExp(r'\s'), '');
  if (text.isEmpty) return null;
  if (text.contains(':')) {
    final parts = text.split(':');
    if (parts.length < 2 || parts.length > 3) return null;
    final nums = <int>[];
    for (final p in parts) {
      if (p.isEmpty) return null;
      final v = int.tryParse(p);
      if (v == null || v < 0) return null;
      nums.add(v);
    }
    final h = nums[0];
    final m = nums[1];
    final sec = parts.length == 3 ? nums[2] : 0;
    if (m > 59 || sec > 59) return null;
    return Duration(hours: h, minutes: m, seconds: sec);
  }
  final mins = parseIntLoose(text);
  if (mins == null || mins < 0) return null;
  return Duration(minutes: mins);
}

/// Reads a wall-clock time typed by the user as `H`, `H:M` or `H:M:S` on the
/// calendar day of [day]. Persian, Arabic-Indic and Latin digits all work, and a
/// bare number is a whole hour ("18" -> 18:00). Returns null for anything that
/// is not a time on that day.
DateTime? parseClockOn(DateTime day, String text) {
  final latin =
      toLatinDigits(text).trim().replaceAll('٫', ':').replaceAll('\u200c', '');
  if (latin.isEmpty) return null;
  if (!latin.contains(':')) {
    final h = int.tryParse(latin);
    if (h == null || h > 23) return null;
    return DateTime(day.year, day.month, day.day, h);
  }
  final parts = latin.split(':');
  if (parts.length < 2 || parts.length > 3) return null;
  // "abc:30" and ":30" are mistakes, not midnight: the hour part must be a
  // number. A missing minute ("9:") is fine while the user is still typing.
  final h = parts[0].isEmpty ? 0 : int.tryParse(parts[0]);
  final m = parts[1].isEmpty ? 0 : int.tryParse(parts[1]);
  final s =
      parts.length == 3 ? (parts[2].isEmpty ? 0 : int.tryParse(parts[2])) : 0;
  if (h == null || m == null || s == null) return null;
  if (h > 23 || m > 59 || s > 59) return null;
  return DateTime(day.year, day.month, day.day, h, m, s);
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

/// A duration written the way a person says it: "۴۵ دقیقه", "۱ ساعت و ۲۰ دقیقه",
/// "۳۵ ثانیه". One helper so the timer, the log and the charts never disagree.
///
/// [minutes] is the whole-minute part of the duration (the unit the app
/// stores); [seconds] is the extra sub-minute part. The two are combined, so
/// [durLabel] never mixes the two units. Any whole minute is spoken in
/// minutes and hours; a sub-minute total is spoken in seconds (only ever
/// asked for once the caller passes [seconds]); a zero total is "۰ دقیقه",
/// never "۰ ثانیه".
String durLabel(int minutes, S s, {int seconds = 0}) {
  String n(int v) => digitsOf('$v', fa: s.isFa);
  final (totalSeconds, h, m, sec) = durationParts(minutes, seconds: seconds);
  // A sub-minute remainder (only ever asked for via [seconds]) is spoken in
  // seconds; a zero total is "۰ دقیقه", never "۰ ثانیه".
  if (seconds > 0 && totalSeconds < 60) {
    return '${n(totalSeconds)} ${s.t('secondsShort')}';
  }
  if (h == 0) return '${n(m)} ${s.t('min')}';
  final hours = '${n(h)} ${s.t('hoursShort')}';
  if (m == 0) return hours;
  return '${hours} ${s.t('and')} ${n(m)} ${s.t('min')}';
}

/// [durLabel] split into (totalSeconds, hours, minutes, seconds). Shared with
/// tests so the rounding rules are stated once.
(int, int, int, int) durationParts(int minutes, {int seconds = 0}) {
  final total = minutes * 60 + seconds;
  return (total, total ~/ 3600, (total % 3600) ~/ 60, total % 60);
}
