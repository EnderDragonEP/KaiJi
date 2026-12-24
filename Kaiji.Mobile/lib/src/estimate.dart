/// Looking further ahead than the calendar, for the Estimator page: when the balance reaches an
/// amount, and what a purchase paid in installments does to it. A port of the desktop's
/// estimate.py, so it's plain Dart over [Ledger] and the same tests apply.
///
/// The calendar projects what's planned: repeating entries and entries dated ahead. Everyday
/// spending isn't planned, so the forecast also takes off what went out beyond the repeating
/// entries per month lately, spread evenly over the days ahead.
library;

import 'dart:math' as math;

import 'dates.dart';
import 'lang.dart';
import 'ledger.dart';
import 'models.dart';

const estimateYears = 40; // how far ahead a target is looked for
const _monthDays = 1461, _monthParts = 48; // days in a month, as a fraction: 365.25 / 12

const _small = 1 << 30; // two numbers under it multiply, and double, inside 64 bits

/// a * b / c to the nearest whole number, halves away from zero (c > 0). The desktop's numbers
/// have no size limit; here the product is worked out in a [BigInt] when it could pass 64 bits.
int _mulDiv(int a, int b, int c) {
  if (a.abs() < _small && b.abs() < _small && c < _small) {
    final q = (2 * (a * b).abs() + c) ~/ (2 * c);
    return (a < 0) != (b < 0) ? -q : q;
  }
  final product = BigInt.from(a) * BigInt.from(b), divisor = BigInt.from(c);
  final q = ((product.abs() * BigInt.two + divisor) ~/ (divisor * BigInt.two)).toInt();
  return product.isNegative ? -q : q;
}

/// (cents per month, days it's based on): what went out beyond the repeating entries in the
/// [months] months up to today. That is the expenses minus the income of the entries dated
/// then, less what the repeating entries would have come to on the dates of theirs that were
/// skipped then: a date changed on its own is a skipped date with an entry in its place, and
/// only the difference is beyond what repeats. Less history than that: from the first entry on.
/// Negative when more came in than went out.
(int, int) usualSpending(Ledger ledger, DateTime today, [int months = 3]) {
  if (ledger.entries.isEmpty || ledger.entries.first.day.isAfter(today)) return (0, 0);
  final first = ledger.entries.first.day;
  final back = addDays(addMonths(today, -months), 1);
  final start = back.isAfter(first) ? back : first;
  final days = daysBetween(start, today) + 1;
  var total = 0;
  for (final e in ledger.entriesIn(start, today)) {
    total -= e.signed;
  }
  for (final r in ledger.rules) {
    if (r.skips.isEmpty) continue;
    final every = Rule(r.id, r.kind, r.amount, r.categoryId, r.note, r.freq, r.every, r.start,
        until: r.until, times: r.times);
    final missed = occurrences(every, start, today).where(r.skips.contains).length;
    total += missed * r.signed;
  }
  return (_mulDiv(total, _monthDays, _monthParts * days), days);
}

/// What [monthly] cents a month come to over a number of days.
int drift(int monthly, int days) => _mulDiv(monthly, days * _monthParts, _monthDays);

/// The ledger's days with the forecast's balances: see [forecast].
List<DayInfo> _ahead(Ledger ledger, List<DayInfo> days, DateTime today, int monthly,
    List<(DateTime, int)> extra) {
  final began = ledger.plan.startDate;
  final due = [
    for (final e in extra)
      if (began == null || !e.$1.isBefore(began)) e,
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  var paid = 0, taken = 0;
  final out = <DayInfo>[];
  for (final d in days) {
    if (!d.day.isBefore(today)) {
      while (taken < due.length && !due[taken].$1.isAfter(d.day)) {
        paid += due[taken].$2;
        taken++;
      }
    }
    final gone = drift(monthly, math.max(0, daysBetween(today, d.day)));
    out.add(DayInfo(d.day, d.items, d.income, d.expense, d.balance - gone - paid));
  }
  return out;
}

/// The days from [start] (today unless given) to [end]: the ledger's balances with [monthly]
/// cents of everyday spending a month taken off from tomorrow on, and each (day, cents) of
/// [extra] taken off from its day on (from today on if it's earlier). An extra dated before the
/// plan's starting balance doesn't count, as an entry dated then doesn't.
List<DayInfo> forecast(Ledger ledger, DateTime today, DateTime end,
        {int monthly = 0, List<(DateTime, int)> extra = const [], DateTime? start}) =>
    _ahead(ledger, ledger.days(start ?? today, end), today, monthly, extra);

/// (day, balance): the lowest balance of a forecast, the earliest if tied.
(DateTime, int) lowest(List<DayInfo> days) {
  var low = days.first;
  for (final d in days) {
    if (d.balance < low.balance) low = d;
  }
  return (low.day, low.balance);
}

/// (first, steady): the first day the forecast is at or above [target] (today if it already
/// is), and the day it stays there from: the day after the last one below it, once a whole year
/// has gone by without another. (first, null) when it's still dropping below as the [years]
/// years end, (null, null) when the target isn't reached in them.
(DateTime?, DateTime?) reach(Ledger ledger, DateTime today, int target,
    {int monthly = 0, List<(DateTime, int)> extra = const [], int years = estimateYears}) {
  final limit = addMonths(today, 12 * years);
  DateTime? first, below;
  int? opening;
  var start = today;
  while (!start.isAfter(limit)) {
    var end = addDays(addMonths(start, 12), -1);
    if (end.isAfter(limit)) end = limit;
    final year = ledger.days(start, end, opening: opening);
    opening = year.last.balance; // the next year carries on from here
    for (final d in _ahead(ledger, year, today, monthly, extra)) {
      if (d.balance >= target) {
        first ??= d.day;
      } else if (first != null) {
        below = d.day;
      }
    }
    if (first != null && daysBetween(below ?? first, end) >= 365) {
      return (first, below != null ? addDays(below, 1) : first);
    }
    start = addDays(end, 1);
  }
  return (first, null);
}

/// (payment, total, interest) in cents for [months] equal monthly payments, at [rate] percent a
/// year (0, or too little to tell from 0: the amount divided by the months). A payment is
/// rounded up to [unit] cents - 100 for a currency without decimals - so the last one is never
/// short.
(int, int, int) installment(int principal, int months, {double rate = 0, int unit = 1}) {
  if (principal <= 0 || months < 1) return (0, 0, 0);
  final i = rate / 1200;
  final shrink = rate > 0 ? 1 - math.pow(1 + i, -months) : 0.0;
  final int payment;
  if (shrink > 0) {
    payment = (principal * i / shrink / unit - 1e-9).ceil() * unit;
  } else {
    final step = months * unit;
    payment = (principal + step - 1) ~/ step * unit;
  }
  final total = payment * months;
  return (payment, total, total - principal);
}

/// The days of [months] monthly payments from [first]: the dates a repeating entry made from
/// them falls on (the 31st becomes the last day of shorter months).
List<DateTime> paymentDays(DateTime first, int months) {
  if (months < 1) return const [];
  final rule = Rule(0, 'expense', 0, null, '', 'month', 1, first, times: months);
  return occurrences(rule, first, addMonths(first, months));
}

/// (day, cents) pairs for forecast's `extra`: the down payment on the first payment's day, then
/// the payments.
List<(DateTime, int)> purchase(DateTime first, int down, int payment, int months) => [
      if (down != 0) (first, down),
      for (final d in paymentDays(first, months)) (d, payment),
    ];

/// (months, days) from a to b.
(int, int) monthsBetween(DateTime a, DateTime b) {
  var months = (b.year - a.year) * 12 + b.month - a.month;
  if (addMonths(a, months).isAfter(b)) months--;
  return (months, daysBetween(addMonths(a, months), b));
}

/// How long it is from a to b: "12 days", "9 months and 4 days", "2 years and 3 months" (from a
/// year on, the days are left out).
/// [afterIn]: as it is said after "in" ("in 9 months and 4 days"), which changes the words in
/// German.
String spanText(DateTime a, DateTime b, {bool afterIn = false}) {
  String years(int n) =>
      afterIn ? trn(n, '{n} year##after in', '{n} years##after in') : trn(n, '{n} year', '{n} years');
  String months(int n) =>
      afterIn ? trn(n, '{n} month##after in', '{n} months##after in') : trn(n, '{n} month', '{n} months');
  String days(int n) =>
      afterIn ? trn(n, '{n} day##after in', '{n} days##after in') : trn(n, '{n} day', '{n} days');
  final (m, d) = monthsBetween(a, b);
  final parts = m >= 12
      ? [years(m ~/ 12), if (m % 12 != 0) months(m % 12)]
      : m != 0
          ? [months(m), if (d != 0) days(d)]
          : [days(d)];
  return parts.length > 1 ? tr('{a} and {b}##a length of time', {'a': parts[0], 'b': parts[1]}) : parts[0];
}
