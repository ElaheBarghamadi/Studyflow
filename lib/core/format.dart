import 'package:shamsi_date/shamsi_date.dart';

String fmtHms(int ms) {
  final total = ms ~/ 1000;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

String fmtDate(DateTime d, {required bool jalali}) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (jalali) {
    final j = Jalali.fromDateTime(d);
    return '${j.year}/${two(j.month)}/${two(j.day)}';
  }
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
