import 'dart:math' as math;

/// A date in the Solar Hijri (Jalali) calendar.
///
/// Deliberately dependency-free: the whole conversion is one lookup table of
/// Nowruz dates plus 33-day month arithmetic, so it can be unit tested against
/// known dates and it behaves identically on every platform.
class JDate implements Comparable<JDate> {
  const JDate(this.year, this.month, this.day);

  final int year; // e.g. 1404
  final int month; // 1..12
  final int day; // 1..31

  /// Builds a Jalali date from a Gregorian [DateTime] (local calendar day).
  factory JDate.fromGregorian(DateTime d) {
    final packed = d.year * 10000 + d.month * 100 + d.day;
    // First entry whose Nowruz is after this day -> the year is the previous.
    var lo = 0, hi = _nowruz.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_nowruz[mid].$1 <= packed) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final year = _nowruz[lo].$2;
    final start = DateTime.utc(
      _nowruz[lo].$1 ~/ 10000,
      (_nowruz[lo].$1 ~/ 100) % 100,
      _nowruz[lo].$1 % 100,
    );
    final days = DateTime.utc(d.year, d.month, d.day).difference(start).inDays;
    return JDate._fromDayOfYear(year, days + 1);
  }

  factory JDate._fromDayOfYear(int year, int dayOfYear) {
    var remaining = dayOfYear;
    for (var m = 1; m <= 12; m++) {
      final len = lengthOfMonth(year, m);
      if (remaining <= len) return JDate(year, m, remaining);
      remaining -= len;
    }
    return JDate(year, 12, 29);
  }

  /// 1 = Farvardin ... 12 = Esfand.
  JDate get firstOfMonth => JDate(year, month, 1);

  bool get isLeapYear => lengthOfMonth(year, 12) == 30;

  /// Gregorian local midnight of this Jalali day.
  DateTime toGregorian() {
    final start = _nowruzOf(year);
    final days = dayOfYear - 1;
    return DateTime(start.year, start.month, start.day + days);
  }

  int get dayOfYear {
    var n = day;
    for (var m = 1; m < month; m++) {
      n += lengthOfMonth(year, m);
    }
    return n;
  }

  /// 0 = Saturday ... 6 = Friday (the week starts on Saturday in Iran).
  int get weekday => (toGregorian().weekday + 1) % 7;

  JDate addDays(int n) {
    final g = toGregorian().add(Duration(days: n));
    return JDate.fromGregorian(g);
  }

  JDate addMonths(int n) {
    final total = (year * 12 + (month - 1)) + n;
    final y = total ~/ 12, m = total % 12 + 1;
    final d = math.min(day, lengthOfMonth(y, m));
    return JDate(y, m, d);
  }

  /// First day of the Jalali month this date belongs to.
  JDate get monthStart => JDate(year, month, 1);

  String get key => '$year-$month-$day';

  @override
  int compareTo(JDate other) => (year * 10000 + month * 100 + day).compareTo(
        other.year * 10000 + other.month * 100 + other.day,
      );

  bool operator <(JDate o) => compareTo(o) < 0;
  bool operator <=(JDate o) => compareTo(o) <= 0;
  bool operator >(JDate o) => compareTo(o) > 0;
  bool operator >=(JDate o) => compareTo(o) >= 0;

  bool isSameDay(JDate o) => year == o.year && month == o.month && day == o.day;

  @override
  bool operator ==(Object other) =>
      other is JDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year/$month/$day';
}

/// Whether [year] is a Jalali leap year (Esfand has 30 days).
bool isJalaliLeap(int year) => _esfandLength(year) == 30;

/// Days in Jalali [month] (1..12) of [year].
int lengthOfMonth(int year, int month) {
  if (month <= 6) return 31;
  if (month <= 11) return 30;
  return _esfandLength(year);
}

int jalaliYearLength(int year) => isJalaliLeap(year) ? 366 : 365;

int _esfandLength(int year) {
  final start = _nowruzOf(year);
  final next = _nowruzOf(year + 1);
  return next.difference(start).inDays - 336;
}

DateTime _nowruzOf(int year) {
  final packed = _nowruzFor(year);
  return DateTime.utc(packed ~/ 10000, (packed ~/ 100) % 100, packed % 100);
}

int _nowruzFor(int year) {
  for (final row in _nowruz) {
    if (row.$2 == year) return row.$1;
  }
  // Outside the table: approximate with the 33-year arithmetic cycle.
  final base = _nowruz[0];
  final delta = year - base.$2;
  final g = DateTime.utc(
    base.$1 ~/ 10000 + delta,
    (base.$1 ~/ 100) % 100,
    base.$1 % 100,
  );
  // 8 leap years every 33 years keeps this within a day of the truth.
  final leapDays = (delta * 8 / 33).round();
  final d = g.add(Duration(days: leapDays));
  return d.year * 10000 + d.month * 100 + d.day;
}

/// Gregorian date (packed yyyymmdd) of Nowruz 1 Farvardin for each Jalali year.
const List<(int, int)> _nowruz = [
  (19910321, 1370),
  (19920321, 1371),
  (19930321, 1372),
  (19940321, 1373),
  (19950321, 1374),
  (19960320, 1375),
  (19970321, 1376),
  (19980321, 1377),
  (19990321, 1378),
  (20000320, 1379),
  (20010321, 1380),
  (20020321, 1381),
  (20030321, 1382),
  (20040320, 1383),
  (20050321, 1384),
  (20060321, 1385),
  (20070321, 1386),
  (20080320, 1387),
  (20090321, 1388),
  (20100321, 1389),
  (20110321, 1390),
  (20120320, 1391),
  (20130321, 1392),
  (20140321, 1393),
  (20150321, 1394),
  (20160320, 1395),
  (20170321, 1396),
  (20180321, 1397),
  (20190321, 1398),
  (20200320, 1399),
  (20210321, 1400),
  (20220321, 1401),
  (20230321, 1402),
  (20240320, 1403),
  (20250321, 1404),
  (20260321, 1405),
  (20270321, 1406),
  (20280320, 1407),
  (20290320, 1408),
  (20300321, 1409),
  (20310321, 1410),
  (20320320, 1411),
  (20330320, 1412),
  (20340321, 1413),
  (20350321, 1414),
  (20360320, 1415),
  (20370320, 1416),
  (20380321, 1417),
  (20390321, 1418),
  (20400320, 1419),
  (20410320, 1420),
  (20420321, 1421),
  (20430321, 1422),
  (20440320, 1423),
  (20450320, 1424),
  (20460321, 1425),
  (20470321, 1426),
  (20480320, 1427),
  (20490320, 1428),
  (20500321, 1429),
  (20510321, 1430),
  (20520320, 1431),
  (20530320, 1432),
  (20540321, 1433),
  (20550321, 1434),
  (20560320, 1435),
  (20570320, 1436),
  (20580321, 1437),
  (20590321, 1438),
  (20600320, 1439),
  (20610320, 1440),
  (20620320, 1441),
  (20630321, 1442),
  (20640320, 1443),
  (20650320, 1444),
  (20660320, 1445),
  (20670321, 1446),
  (20680320, 1447),
  (20690320, 1448),
  (20700320, 1449),
  (20710321, 1450),
  (20720320, 1451),
  (20730320, 1452),
  (20740320, 1453),
  (20750321, 1454),
  (20760320, 1455),
  (20770320, 1456),
  (20780320, 1457),
  (20790321, 1458),
  (20800320, 1459),
  (20810320, 1460),
  (20820320, 1461),
  (20830321, 1462),
  (20840320, 1463),
  (20850320, 1464),
  (20860320, 1465),
  (20870321, 1466),
  (20880320, 1467),
  (20890320, 1468),
  (20900320, 1469),
  (20910321, 1470),
  (20920320, 1471),
  (20930320, 1472),
  (20940320, 1473),
  (20950320, 1474),
  (20960320, 1475),
  (20970320, 1476),
  (20980320, 1477),
  (20990320, 1478),
  (21000321, 1479),
  (21010321, 1480),
  (21020321, 1481),
  (21030321, 1482),
  (21040321, 1483),
  (21050321, 1484),
  (21060321, 1485),
  (21070321, 1486),
  (21080321, 1487),
  (21090321, 1488),
  (21100321, 1489),
  (21110321, 1490),
  (21120321, 1491),
  (21130321, 1492),
  (21140321, 1493),
  (21150321, 1494),
  (21160321, 1495),
  (21170321, 1496),
  (21180321, 1497),
  (21190321, 1498),
  (21200321, 1499),
  (21210321, 1500),
  (21220321, 1501),
  (21230321, 1502),
  (21240321, 1503),
  (21250321, 1504),
  (21260321, 1505),
  (21270321, 1506),
  (21280320, 1507),
  (21290321, 1508),
  (21300321, 1509),
  (21310321, 1510),
  (21320320, 1511),
  (21330321, 1512),
  (21340321, 1513),
  (21350321, 1514),
  (21360320, 1515),
  (21370321, 1516),
  (21380321, 1517),
  (21390321, 1518),
  (21400320, 1519),
  (21410321, 1520),
];
