// The desktop app's tests/test_estimate.py, case for case: the phone must work out the same.
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/estimate.dart';
import 'package:kaiji/src/ledger.dart';
import 'package:kaiji/src/models.dart';

DateTime d(int y, int m, int day) => ymd(y, m, day);

void main() {
  const food = 1, rent = 4, salary = 12;
  final today = d(2026, 10, 12);
  var nextId = 1;
  Entry entry(DateTime day, String kind, int amount, [int category = food, String note = '']) =>
      Entry(nextId++, day, kind, amount, category, note);

  // 30,000 on Oct 1, rent 15,000 on the 1st and salary 50,000 on the 5th: 65,000 on the 12th,
  // 50,000 from Nov 1 and 100,000 from Nov 5.
  Ledger household(
          [List<Entry> entries = const [],
          Set<DateTime> rentSkips = const {},
          Set<DateTime> salarySkips = const {}]) =>
      Ledger(entries, [
        Rule(1, 'expense', 1500000, rent, 'Rent', 'month', 1, d(2026, 1, 1), skips: rentSkips),
        Rule(2, 'income', 5000000, salary, 'Salary', 'month', 1, d(2026, 1, 5), skips: salarySkips),
      ], Plan(startBalance: 3000000, startDate: d(2026, 10, 1)));

  test('usual spending without entries', () {
    expect(usualSpending(household(), today), (0, 0));
  });

  test('usual spending', () {
    final entries = [
      entry(d(2026, 9, 13), 'expense', 200000),
      entry(d(2026, 10, 1), 'expense', 310000),
      entry(d(2026, 10, 5), 'income', 30000, salary, 'Refund'),
      entry(d(2026, 10, 20), 'expense', 999999), // still to come
    ];
    // repeating entries don't count; 4,800 over the 30 days since the first entry: 4,870 a month
    expect(usualSpending(household(entries), today), (487000, 30));
    expect(drift(487000, 30), 480000);
    final more = household([...entries, entry(d(2026, 8, 1), 'expense', 100000)]);
    expect(usualSpending(more, today, 1), (487000, 30));
    expect(usualSpending(more, today), (241832, 73)); // from Aug 1
    expect(usualSpending(more, d(2026, 7, 1)), (0, 0));
  });

  test('a changed or skipped date counts for the difference', () {
    final lunch = entry(d(2026, 9, 13), 'expense', 200000);
    expect(usualSpending(household([lunch]), today), (202917, 30));
    // "Edit this date only" on the Oct 1 rent, 15,000 -> 15,500: the date is skipped and an
    // entry takes its place. Only the 500 is beyond what repeats
    final edited = [lunch, entry(d(2026, 10, 1), 'expense', 1550000, rent, 'Rent')];
    expect(usualSpending(household(edited, {d(2026, 10, 1)}), today), (253646, 30));
    // a salary that didn't come is 50,000 that was planned and is missing
    expect(usualSpending(household(edited, {d(2026, 10, 1)}, {d(2026, 10, 5)}), today), (5326563, 30));
    // a date skipped before the days looked at changes nothing
    expect(usualSpending(household(edited, {d(2026, 10, 1), d(2026, 9, 1)}, {d(2026, 10, 5)}), today),
        (5326563, 30));
  });

  test('more coming in than going out', () {
    final ledger = Ledger([entry(d(2026, 9, 13), 'income', 480000, salary)], const [], const Plan());
    expect(usualSpending(ledger, today), (-487000, 30));
    expect(drift(-487000, 30), -480000);
  });

  test('halves round away from zero, either way', () {
    // 8 over one day is 243.5 a month
    final out = Ledger([entry(today, 'expense', 8)], const [], const Plan());
    final back = Ledger([entry(today, 'income', 8, salary)], const [], const Plan());
    expect(usualSpending(out, today), (244, 1));
    expect(usualSpending(back, today), (-244, 1));
    expect([drift(1, 15), drift(-1, 15), drift(100, 7), drift(-100, 7), drift(-146100, 1)],
        [0, 0, 23, -23, -4800]);
    // amounts whose product is past 64 bits come out as on the desktop
    expect([drift(7000000000000, 14600), drift(-7000000000000, 14600)],
        [3357700205338809, -3357700205338809]);
  });

  test('forecast', () {
    final ledger = household();
    expect(forecast(ledger, today, d(2026, 10, 15)).map((x) => x.balance), List.filled(4, 6500000));
    // 1,461 a month is 48 a day, from tomorrow on
    var days = forecast(ledger, today, d(2026, 10, 15), monthly: 146100);
    expect(days.map((x) => x.day), [for (final n in [12, 13, 14, 15]) d(2026, 10, n)]);
    expect(days.map((x) => x.balance), [6500000, 6495200, 6490400, 6485600]);
    // a payment counts from its day on; one dated before today, from today
    // ... and one from before the starting balance not at all, like an entry dated then
    final extra = [(d(2026, 10, 14), 100000), (d(2026, 10, 1), 50000), (d(2026, 9, 30), 999)];
    days = forecast(ledger, today, d(2026, 10, 15), monthly: 146100, extra: extra);
    expect(days.map((x) => x.balance), [6450000, 6445200, 6340400, 6335600]);
    // days before today stay as they were
    days = forecast(ledger, today, d(2026, 10, 13), monthly: 146100, extra: extra, start: d(2026, 10, 10));
    expect(days.map((x) => x.balance), [6500000, 6500000, 6450000, 6445200]);
    expect(lowest(days), (d(2026, 10, 13), 6445200));
  });

  test('reach', () {
    final ledger = household();
    // there already, and the rent on Nov 1 doesn't take it below
    expect(reach(ledger, today, 5000000), (today, today));
    // there already, below from the rent until the salary
    expect(reach(ledger, today, 6000000), (today, d(2026, 11, 5)));
    // reached on a pay day, below again after the next rent
    expect(reach(ledger, today, 9000000), (d(2026, 11, 5), d(2026, 12, 5)));
    // 35,000 a month comes in: with 34,000 of everyday spending it takes much longer
    final slow = reach(ledger, today, 9000000, monthly: 3400000);
    expect(slow.$1!.isAfter(d(2027, 6, 1)), isTrue);
    // and with 40,000 it never gets there
    expect(reach(ledger, today, 9000000, monthly: 4000000, years: 3), (null, null));
  });

  test('reach with a purchase', () {
    final ledger = household();
    expect(reach(ledger, today, 9500000), (d(2026, 11, 5), d(2026, 12, 5)));
    final extra = purchase(d(2026, 10, 20), 0, 1000000, 3); // Oct 20, Nov 20, Dec 20
    expect(reach(ledger, today, 9500000, extra: extra), (d(2026, 12, 5), d(2027, 1, 5)));
    final days = forecast(ledger, today, d(2026, 12, 20), extra: extra);
    expect(lowest(days), (d(2026, 11, 1), 4000000));
  });

  test('reach looks on until a year without a dip', () {
    // 200,000 on Dec 23, 48,000 in on the 5th, 16,000 out on the 1st and 31,000 a month of
    // everyday spending: about 1,000 a month is left, and the balance swings by 48,000
    final ledger = Ledger(const [], [
      Rule(1, 'expense', 1600000, rent, 'Rent', 'month', 1, d(2026, 1, 1)),
      Rule(2, 'income', 4800000, salary, 'Salary', 'month', 1, d(2026, 1, 5)),
    ], Plan(startBalance: 20000000, startDate: d(2026, 12, 23)));
    final now = d(2026, 12, 23);
    final (first, steady) = reach(ledger, now, 21500000, monthly: 3100000);
    expect((first, steady), (d(2027, 1, 5), d(2030, 6, 5)));
    final after = forecast(ledger, now, d(2031, 6, 5), monthly: 3100000, start: steady);
    expect(after.every((x) => x.balance >= 21500000), isTrue);
    final before = forecast(ledger, now, steady!, monthly: 3100000, start: d(2030, 6, 4));
    expect(before.first.balance, lessThan(21500000));
  });

  test('reached but not kept', () {
    final ledger = Ledger([entry(d(2026, 10, 20), 'income', 1000000, salary, 'Bonus')], const [],
        Plan(startBalance: 0, startDate: d(2026, 10, 1)));
    // 961,600 on the 20th, then 4,800 less every day
    expect(reach(ledger, today, 900000, monthly: 146100), (d(2026, 10, 20), null));
  });

  test('installment', () {
    expect(installment(1200000, 12, unit: 100), (100000, 1200000, 0));
    // NT$29,900 in 12: NT$2,491.67 becomes NT$2,492
    expect(installment(2990000, 12, unit: 100), (249200, 2990400, 400));
    expect(installment(2990000, 12), (249167, 2990004, 4));
    // 100,000.00 at 12% a year over 12 months: 8,884.88 a month
    expect(installment(10000000, 12, rate: 12), (888488, 10661856, 661856));
    expect(installment(10000000, 12, rate: 12, unit: 100), (888500, 10662000, 662000));
    expect(installment(0, 12), (0, 0, 0));
    // an interest too small to tell from none
    expect(installment(1200000, 12, rate: 1e-15, unit: 100), (100000, 1200000, 0));
    expect(installment(1000, 0), (0, 0, 0));
    // the same as the desktop on the small and the odd ones too
    expect(installment(-5, 12), (0, 0, 0));
    expect(installment(1, 12), (1, 12, 11));
    expect(installment(1, 12, unit: 100), (100, 1200, 1199));
    expect(installment(999, 1), (999, 999, 0));
    expect(installment(10000000, 12, rate: 0.5), (835593, 10027116, 27116));
  });

  test('payment days', () {
    expect(paymentDays(d(2026, 1, 31), 3), [d(2026, 1, 31), d(2026, 2, 28), d(2026, 3, 31)]);
    expect(purchase(d(2026, 1, 31), 50000, 10000, 2),
        [(d(2026, 1, 31), 50000), (d(2026, 1, 31), 10000), (d(2026, 2, 28), 10000)]);
    expect(purchase(d(2026, 1, 31), 0, 10000, 1), [(d(2026, 1, 31), 10000)]);
    expect(paymentDays(d(2026, 1, 31), 0), isEmpty);
  });

  test('months between', () {
    expect(monthsBetween(today, today), (0, 0));
    expect(monthsBetween(today, d(2027, 7, 16)), (9, 4));
    expect(monthsBetween(today, d(2027, 7, 11)), (8, 29));
    expect(monthsBetween(d(2026, 1, 31), d(2026, 2, 28)), (1, 0));
    expect(spanText(today, d(2026, 10, 13)), '1 day');
    expect(spanText(today, d(2026, 11, 12)), '1 month');
    expect(spanText(today, d(2027, 7, 16)), '9 months and 4 days');
    expect(spanText(today, d(2027, 10, 20)), '1 year');
    expect(spanText(today, d(2028, 12, 20)), '2 years and 2 months');
  });
}
