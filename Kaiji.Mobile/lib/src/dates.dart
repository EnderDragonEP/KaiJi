/// Days are UTC-midnight DateTimes, so adding days never trips over daylight saving; and dates as
/// the app's language writes them.
library;

import 'lang.dart';

DateTime ymd(int y, int m, int d) => DateTime.utc(y, m, d);

DateTime dateOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);

/// The day it is taken to be instead of the real one, while set: the README's pictures are all
/// of one day (tools/screenshots.dart). The app never sets it.
DateTime? todayIs;

DateTime today() => todayIs ?? dateOf(DateTime.now());

DateTime addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

int daysBetween(DateTime a, DateTime b) => b.difference(a).inDays;

/// (first, last) day of a month.
(DateTime, DateTime) monthBounds(int year, int month) => (ymd(year, month, 1), ymd(year, month + 1, 0));

/// Same day [months] later; the 29th-31st become the last day of shorter months.
DateTime addMonths(DateTime day, int months) {
  final index = day.year * 12 + day.month - 1 + months;
  final year = index ~/ 12, month = index % 12 + 1;
  final last = monthBounds(year, month).$2.day;
  return ymd(year, month, day.day < last ? day.day : last);
}

Iterable<DateTime> dayRange(DateTime start, DateTime end) sync* {
  for (var d = start; !d.isAfter(end); d = addDays(d, 1)) {
    yield d;
  }
}

String iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime? parseIso(String? text) {
  if (text == null || text.length < 10) return null;
  return ymd(int.parse(text.substring(0, 4)), int.parse(text.substring(5, 7)),
      int.parse(text.substring(8, 10)));
}

// ---- dates as the app's language writes them (the names here are texts for tr)
const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December',
];

/// October, as it stands inside a sentence.
String monthName(int month) => tr(months[month - 1]);

/// Oct
String monthShort(int month) => tr('${months[month - 1].substring(0, 3)}##short');

String weekdayName(DateTime d) => tr(weekdays[d.weekday - 1]);

/// Mon; [weekday] is 1 for Monday to 7 for Sunday.
String weekdayShort(int weekday) => tr('${weekdays[weekday - 1].substring(0, 3)}##short');

/// With a capital first, for the languages that write months and weekdays without one.
String _heading(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// October 2026, as a heading.
String fmtMonth(int year, int month) =>
    _heading(tr('{month} {year}', {'month': monthName(month), 'year': year}));

/// 2026/10/12
String fmtDate(DateTime d) => tr('{y}/{m}/{d}##date',
    {'y': d.year, 'm': d.month.toString().padLeft(2, '0'), 'd': d.day.toString().padLeft(2, '0')});

/// Oct 12
String fmtShort(DateTime d) => tr('{month} {day}##date', {
      'month': monthShort(d.month),
      'day': d.day == 1 && code == 'fr' ? ordinal(1) : d.day, // le 1er oct., le 2 oct.
    });

/// Mon, Oct 12
String fmtDay(DateTime d) =>
    tr('{weekday}, {day}##short date', {'weekday': weekdayShort(d.weekday), 'day': fmtShort(d)});

/// Mon · 2026/10/12, at the top of Today
String fmtToday(DateTime d) => _heading(
    tr('{weekday} · {date}##at the top of the page Today', {'weekday': weekdayShort(d.weekday), 'date': fmtDate(d)}));

/// Monday, 2026/10/12
String fmtLong(DateTime d) =>
    _heading(tr('{weekday}, {date}##long date', {'weekday': weekdayName(d), 'date': fmtDate(d)}));

/// 5th, for a day of the month.
String ordinal(int n) {
  if (n == 1) return tr('1st##day of the month');
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final suffix = teen ? 'th' : const {1: 'st', 2: 'nd', 3: 'rd'}[n % 10] ?? 'th';
  return tr('{n}{th}##day of the month', {'n': n, 'th': suffix});
}
