"""Tests for the Estimator's logic: python -m unittest discover tests"""
import datetime as dt
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from kaiji_app.estimate import (  # noqa: E402
    drift, forecast, installment, lowest, months_between, payment_days, purchase, reach,
    span_text, usual_spending,
)
from kaiji_app.ledger import Ledger  # noqa: E402
from kaiji_app.store import Plan, Store  # noqa: E402

D = dt.date
TODAY = D(2026, 10, 12)


class Estimate(unittest.TestCase):
    def setUp(self):
        self.store = Store(":memory:", ("NT$", 0))
        self.ledger = Ledger(self.store)
        cats = {(c.kind, c.name): c.id for c in self.store.categories()}
        self.food, self.rent = cats["expense", "Food"], cats["expense", "Housing"]
        self.salary = cats["income", "Salary"]

    def household(self):
        """30,000 on Oct 1, rent 15,000 on the 1st and salary 50,000 on the 5th: 65,000 on the
        12th, 50,000 from Nov 1 and 100,000 from Nov 5."""
        self.store.set_plan(Plan(start_balance=3_000_000, start_date=D(2026, 10, 1)))
        self.store.add_rule("expense", 1_500_000, self.rent, "Rent", "month", 1, D(2026, 1, 1))
        self.store.add_rule("income", 5_000_000, self.salary, "Salary", "month", 1, D(2026, 1, 5))
        self.ledger.invalidate()

    def test_usual_spending_without_entries(self):
        self.household()
        self.assertEqual(usual_spending(self.ledger, TODAY), (0, 0))

    def test_usual_spending(self):
        self.household()                                  # repeating entries don't count
        self.store.add_entry(D(2026, 9, 13), "expense", 200_000, self.food)
        self.store.add_entry(D(2026, 10, 1), "expense", 310_000, self.food)
        self.store.add_entry(D(2026, 10, 5), "income", 30_000, self.salary, "Refund")
        self.store.add_entry(D(2026, 10, 20), "expense", 999_999, self.food)     # still to come
        # 4,800 over the 30 days since the first entry: 4,870 a month
        self.assertEqual(usual_spending(self.ledger, TODAY), (487_000, 30))
        self.assertEqual(drift(487_000, 30), 480_000)
        self.store.add_entry(D(2026, 8, 1), "expense", 100_000, self.food)
        self.assertEqual(usual_spending(self.ledger, TODAY, months=1), (487_000, 30))
        self.assertEqual(usual_spending(self.ledger, TODAY), (241_832, 73))      # from Aug 1
        self.assertEqual(usual_spending(self.ledger, D(2026, 7, 1)), (0, 0))

    def test_a_changed_or_skipped_date_counts_for_the_difference(self):
        self.household()
        rent, salary = self.store.rules()
        self.store.add_entry(D(2026, 9, 13), "expense", 200_000, self.food)
        self.assertEqual(usual_spending(self.ledger, TODAY), (202_917, 30))
        # "Edit this date only" on the Oct 1 rent, 15,000 -> 15,500: the date is skipped and an
        # entry takes its place. Only the 500 is beyond what repeats
        self.store.skip(rent.id, D(2026, 10, 1))
        self.store.add_entry(D(2026, 10, 1), "expense", 1_550_000, self.rent, "Rent")
        self.ledger.invalidate()
        self.assertEqual(usual_spending(self.ledger, TODAY), (253_646, 30))
        # a salary that didn't come is 50,000 that was planned and is missing
        self.store.skip(salary.id, D(2026, 10, 5))
        self.ledger.invalidate()
        self.assertEqual(usual_spending(self.ledger, TODAY), (5_326_563, 30))
        # a date skipped before the days looked at changes nothing
        self.store.skip(rent.id, D(2026, 9, 1))
        self.ledger.invalidate()
        self.assertEqual(usual_spending(self.ledger, TODAY), (5_326_563, 30))

    def test_more_coming_in_than_going_out(self):
        self.store.add_entry(D(2026, 9, 13), "income", 480_000, self.salary)
        self.assertEqual(usual_spending(self.ledger, TODAY), (-487_000, 30))
        self.assertEqual(drift(-487_000, 30), -480_000)

    def test_forecast(self):
        self.household()
        balances = [d.balance for d in forecast(self.ledger, TODAY, D(2026, 10, 15))]
        self.assertEqual(balances, [6_500_000] * 4)
        # 1,461 a month is 48 a day, from tomorrow on
        days = forecast(self.ledger, TODAY, D(2026, 10, 15), 146_100)
        self.assertEqual([d.day for d in days], [D(2026, 10, d) for d in (12, 13, 14, 15)])
        self.assertEqual([d.balance for d in days], [6_500_000, 6_495_200, 6_490_400, 6_485_600])
        # a payment counts from its day on; one dated before today, from today
        # ... and one from before the starting balance not at all, like an entry dated then
        extra = [(D(2026, 10, 14), 100_000), (D(2026, 10, 1), 50_000), (D(2026, 9, 30), 999)]
        days = forecast(self.ledger, TODAY, D(2026, 10, 15), 146_100, extra)
        self.assertEqual([d.balance for d in days], [6_450_000, 6_445_200, 6_340_400, 6_335_600])
        # days before today stay as they were
        days = forecast(self.ledger, TODAY, D(2026, 10, 13), 146_100, extra, start=D(2026, 10, 10))
        self.assertEqual([d.balance for d in days], [6_500_000, 6_500_000, 6_450_000, 6_445_200])
        self.assertEqual(lowest(days), (D(2026, 10, 13), 6_445_200))

    def test_reach(self):
        self.household()
        # there already, and the rent on Nov 1 doesn't take it below
        self.assertEqual(reach(self.ledger, TODAY, 5_000_000), (TODAY, TODAY))
        # there already, below from the rent until the salary
        self.assertEqual(reach(self.ledger, TODAY, 6_000_000), (TODAY, D(2026, 11, 5)))
        # reached on a pay day, below again after the next rent
        self.assertEqual(reach(self.ledger, TODAY, 9_000_000), (D(2026, 11, 5), D(2026, 12, 5)))
        # 35,000 a month comes in: with 34,000 of everyday spending it takes much longer
        slow = reach(self.ledger, TODAY, 9_000_000, 3_400_000)
        self.assertGreater(slow[0], D(2027, 6, 1))
        # and with 40,000 it never gets there
        self.assertEqual(reach(self.ledger, TODAY, 9_000_000, 4_000_000, years=3), (None, None))

    def test_reach_with_a_purchase(self):
        self.household()
        self.assertEqual(reach(self.ledger, TODAY, 9_500_000), (D(2026, 11, 5), D(2026, 12, 5)))
        extra = purchase(D(2026, 10, 20), 0, 1_000_000, 3)        # Oct 20, Nov 20, Dec 20
        self.assertEqual(reach(self.ledger, TODAY, 9_500_000, 0, extra),
                         (D(2026, 12, 5), D(2027, 1, 5)))
        days = forecast(self.ledger, TODAY, D(2026, 12, 20), 0, extra)
        self.assertEqual(lowest(days), (D(2026, 11, 1), 4_000_000))

    def test_reach_looks_on_until_a_year_without_a_dip(self):
        # 200,000 on Dec 23, 48,000 in on the 5th, 16,000 out on the 1st and 31,000 a month of
        # everyday spending: about 1,000 a month is left, and the balance swings by 48,000
        self.store.set_plan(Plan(start_balance=20_000_000, start_date=D(2026, 12, 23)))
        self.store.add_rule("expense", 1_600_000, self.rent, "Rent", "month", 1, D(2026, 1, 1))
        self.store.add_rule("income", 4_800_000, self.salary, "Salary", "month", 1, D(2026, 1, 5))
        self.ledger.invalidate()
        today = D(2026, 12, 23)
        first, steady = reach(self.ledger, today, 21_500_000, 3_100_000)
        self.assertEqual((first, steady), (D(2027, 1, 5), D(2030, 6, 5)))
        after = forecast(self.ledger, today, D(2031, 6, 5), 3_100_000, start=steady)
        self.assertGreaterEqual(min(d.balance for d in after), 21_500_000)
        before = forecast(self.ledger, today, steady, 3_100_000, start=D(2030, 6, 4))
        self.assertLess(before[0].balance, 21_500_000)

    def test_reached_but_not_kept(self):
        self.store.set_plan(Plan(start_balance=0, start_date=D(2026, 10, 1)))
        self.store.add_entry(D(2026, 10, 20), "income", 1_000_000, self.salary, "Bonus")
        self.ledger.invalidate()
        # 961,600 on the 20th, then 4,800 less every day
        self.assertEqual(reach(self.ledger, TODAY, 900_000, 146_100), (D(2026, 10, 20), None))

    def test_installment(self):
        self.assertEqual(installment(1_200_000, 12, 0, 100), (100_000, 1_200_000, 0))
        # NT$29,900 in 12: NT$2,491.67 becomes NT$2,492
        self.assertEqual(installment(2_990_000, 12, 0, 100), (249_200, 2_990_400, 400))
        self.assertEqual(installment(2_990_000, 12), (249_167, 2_990_004, 4))
        # 100,000.00 at 12% a year over 12 months: 8,884.88 a month
        self.assertEqual(installment(10_000_000, 12, 12), (888_488, 10_661_856, 661_856))
        self.assertEqual(installment(10_000_000, 12, 12, 100), (888_500, 10_662_000, 662_000))
        self.assertEqual(installment(0, 12), (0, 0, 0))
        # an interest too small to tell from none
        self.assertEqual(installment(1_200_000, 12, 1e-15, 100), (100_000, 1_200_000, 0))
        self.assertEqual(installment(1_000, 0), (0, 0, 0))

    def test_payment_days(self):
        self.assertEqual(payment_days(D(2026, 1, 31), 3),
                         [D(2026, 1, 31), D(2026, 2, 28), D(2026, 3, 31)])
        self.assertEqual(purchase(D(2026, 1, 31), 50_000, 10_000, 2),
                         [(D(2026, 1, 31), 50_000), (D(2026, 1, 31), 10_000),
                          (D(2026, 2, 28), 10_000)])
        self.assertEqual(purchase(D(2026, 1, 31), 0, 10_000, 1), [(D(2026, 1, 31), 10_000)])
        self.assertEqual(payment_days(D(2026, 1, 31), 0), [])

    def test_months_between(self):
        self.assertEqual(months_between(TODAY, TODAY), (0, 0))
        self.assertEqual(months_between(TODAY, D(2027, 7, 16)), (9, 4))
        self.assertEqual(months_between(TODAY, D(2027, 7, 11)), (8, 29))
        self.assertEqual(months_between(D(2026, 1, 31), D(2026, 2, 28)), (1, 0))
        self.assertEqual(span_text(TODAY, D(2026, 10, 13)), "1 day")
        self.assertEqual(span_text(TODAY, D(2026, 11, 12)), "1 month")
        self.assertEqual(span_text(TODAY, D(2027, 7, 16)), "9 months and 4 days")
        self.assertEqual(span_text(TODAY, D(2027, 10, 20)), "1 year")
        self.assertEqual(span_text(TODAY, D(2028, 12, 20)), "2 years and 2 months")


if __name__ == "__main__":
    unittest.main()
