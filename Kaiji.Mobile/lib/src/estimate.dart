/// Looking further ahead than the calendar, for the Estimator page: when the balance reaches an
/// amount, and what a purchase paid in installments does to it. A port of the desktop's
/// estimate.py, so it's plain Dart over [Ledger] and the same tests apply.
///
/// The calendar projects what's planned: repeating entries and entries dated ahead. Everyday
/// spending isn't planned, so the forecast also takes off what the entries that don't repeat came
/// to per month lately, spread evenly over the days ahead.
library;

import 'dart:math' as math;

import 'dates.dart';
import 'ledger.dart';
import 'models.dart';

const estimateYears = 40; // how far ahead a target is looked for
const _monthDays = 1461, _monthParts = 48; // days in a month, as a fraction: 365.25 / 12

/// a / b to the nearest whole number, halves away from zero (b > 0).
int _div(int a, int b) {
  final q = (2 * a.abs() + b) ~/ (2 * b);
  return a >= 0 ? q : -q;
}

/// (cents per month, days it's based on): expenses minus income of the entries - not the
/// repeating ones - dated in the [months] months up to today. Less history than that: from the
/// first entry on. Negative when more came in than went out.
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
  return (_div(total * _monthDays, _monthParts * days), days);
}

/// What [monthly] cents a month come to over a number of days.
int drift(int monthly, int days) => _div(monthly * days * _monthParts, _monthDays);

/// The days from [start] (today unless given) to [end]: the ledger's balances with [monthly]
/// cents of everyday spending a month taken off from tomorrow on, and each (day, cents) of
/// [extra] taken off from its day on (from today on if it's earlier).
List<DayInfo> forecast(Ledger ledger, DateTime today, DateTime end,
    {int monthly = 0, List<(DateTime, int)> extra = const [], DateTime? start}) {
  final due = [...extra]..sort((a, b) => a.$1.compareTo(b.$1));
  var paid = 0, taken = 0;
  final out = <DayInfo>[];
  for (final d in ledger.days(start ?? today, end)) {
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

/// (day, balance): the lowest balance of a forecast, the earliest if tied.
(DateTime, int) lowest(List<DayInfo> days) {
  var low = days.first;
  for (final d in days) {
    if (d.balance < low.balance) low = d;
  }
  return (low.day, low.balance);
}

/// (first, steady): the first day the forecast is at or above [target] (today if it already
/// is), and the day it stays there from - the day after the last one below it in the year that
/// follows, or null if it's below again as that year ends. (null, null) when the target isn't
/// reached within [years] years.
(DateTime?, DateTime?) reach(Ledger ledger, DateTime today, int target,
    {int monthly = 0, List<(DateTime, int)> extra = const [], int years = estimateYears}) {
  final limit = addMonths(today, 12 * years);
  var start = today;
  DateTime? first;
  while (first == null && !start.isAfter(limit)) {
    var end = addDays(addMonths(start, 12), -1);
    if (end.isAfter(limit)) end = limit;
    for (final d in forecast(ledger, today, end, monthly: monthly, extra: extra, start: start)) {
      if (d.balance >= target) {
        first = d.day;
        break;
      }
    }
    start = addDays(end, 1);
  }
  if (first == null) return (null, null);
  final after =
      forecast(ledger, today, addMonths(first, 12), monthly: monthly, extra: extra, start: first);
  DateTime? below;
  for (final d in after) {
    if (d.balance < target) below = d.day;
  }
  if (below == null) return (first, first);
  return (first, below == after.last.day ? null : addDays(below, 1));
}

/// (payment, total, interest) in cents for [months] equal monthly payments, at [rate] percent a
/// year (0: the amount divided by the months). A payment is rounded up to [unit] cents - 100
/// for a currency without decimals - so the last one is never short.
(int, int, int) installment(int principal, int months, {double rate = 0, int unit = 1}) {
  if (principal <= 0 || months < 1) return (0, 0, 0);
  final int payment;
  if (rate > 0) {
    final i = rate / 1200;
    final exact = principal * i / (1 - math.pow(1 + i, -months));
    payment = (exact / unit - 1e-9).ceil() * unit;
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
String spanText(DateTime a, DateTime b) {
  String count(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';
  final (months, days) = monthsBetween(a, b);
  final List<String> parts;
  if (months >= 12) {
    parts = [count(months ~/ 12, 'year'), if (months % 12 != 0) count(months % 12, 'month')];
  } else if (months != 0) {
    parts = [count(months, 'month'), if (days != 0) count(days, 'day')];
  } else {
    parts = [count(days, 'day')];
  }
  return parts.join(' and ');
}
