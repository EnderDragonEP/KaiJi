"""Looking further ahead than the calendar, for the Estimator page: when the balance reaches an
amount, and what a purchase paid in installments does to it. Plain Python over Ledger.

The calendar projects what's planned: repeating entries and entries dated ahead. Everyday
spending isn't planned, so the forecast also takes off what the entries that don't repeat came to
per month lately, spread evenly over the days ahead."""
import dataclasses
import math

from .ledger import DAY, add_months, occurrences
from .store import Rule

YEARS = 40                        # how far ahead a target is looked for
PER_MONTH = (1461, 48)            # days in a month, as a fraction: 365.25 / 12


def _div(a, b):
    """a / b to the nearest whole number, halves away from zero (b > 0)."""
    q = (2 * abs(a) + b) // (2 * b)
    return q if a >= 0 else -q


def usual_spending(ledger, today, months=3):
    """(cents per month, days it's based on): expenses minus income of the entries - not the
    repeating ones - dated in the `months` months up to today. Less history than that: from the
    first entry on. Negative when more came in than went out."""
    first = ledger.store.first_entry_day()
    if first is None or first > today:
        return 0, 0
    start = max(add_months(today, -months) + DAY, first)
    days = (today - start).days + 1
    total = sum(-e.amount if e.kind == "income" else e.amount
                for e in ledger.store.entries(start, today))
    return _div(total * PER_MONTH[0], PER_MONTH[1] * days), days


def drift(monthly, days):
    """What `monthly` cents a month come to over a number of days."""
    return _div(monthly * days * PER_MONTH[1], PER_MONTH[0])


def forecast(ledger, today, end, monthly=0, extra=(), start=None):
    """[ledger.Day] from `start` (today unless given) to `end`: the ledger's balances with
    `monthly` cents of everyday spending a month taken off from tomorrow on, and each
    (day, cents) of `extra` taken off from its day on (from today on if it's earlier)."""
    extra = sorted(extra)
    paid = taken = 0
    out = []
    for d in ledger.days(start or today, end).values():
        if d.day >= today:
            while taken < len(extra) and extra[taken][0] <= d.day:
                paid += extra[taken][1]
                taken += 1
        gone = drift(monthly, max(0, (d.day - today).days))
        out.append(dataclasses.replace(d, balance=d.balance - gone - paid))
    return out


def lowest(days):
    """(day, balance): the lowest balance of a forecast, the earliest if tied."""
    low = min(days, key=lambda d: (d.balance, d.day))
    return low.day, low.balance


def reach(ledger, today, target, monthly=0, extra=(), years=YEARS):
    """(first, steady): the first day the forecast is at or above target (today if it already
    is), and the day it stays there from - the day after the last one below it in the year that
    follows, or None if it's below again as that year ends. (None, None) when the target isn't
    reached within `years` years."""
    limit = add_months(today, 12 * years)
    start, first = today, None
    while first is None and start <= limit:
        end = min(add_months(start, 12) - DAY, limit)
        first = next((d.day for d in forecast(ledger, today, end, monthly, extra, start)
                      if d.balance >= target), None)
        start = end + DAY
    if first is None:
        return None, None
    after = forecast(ledger, today, add_months(first, 12), monthly, extra, first)
    below = [d.day for d in after if d.balance < target]
    if not below:
        return first, first
    return first, None if below[-1] == after[-1].day else below[-1] + DAY


def installment(principal, months, rate=0, unit=1):
    """(payment, total, interest) in cents for `months` equal monthly payments, at `rate`
    percent a year (0: the amount divided by the months). A payment is rounded up to `unit`
    cents - 100 for a currency without decimals - so the last one is never short."""
    if principal <= 0 or months < 1:
        return 0, 0, 0
    if rate > 0:
        i = rate / 1200
        exact = principal * i / (1 - (1 + i) ** -months)
        payment = math.ceil(exact / unit - 1e-9) * unit
    else:
        payment = -(-principal // (months * unit)) * unit
    total = payment * months
    return payment, total, total - principal


def payment_days(first, months):
    """The days of `months` monthly payments from `first`: the dates a repeating entry made from
    them falls on (the 31st becomes the last day of shorter months)."""
    if months < 1:
        return []
    rule = Rule(0, "expense", 0, None, "", "month", 1, first, None, months)
    return occurrences(rule, first, add_months(first, months))


def purchase(first, down, payment, months):
    """[(day, cents)] for forecast's `extra`: the down payment on the first payment's day, then
    the payments."""
    return ([(first, down)] if down else []) + [(d, payment) for d in payment_days(first, months)]


def months_between(a, b):
    """(months, days) from a to b."""
    months = (b.year - a.year) * 12 + b.month - a.month
    if add_months(a, months) > b:
        months -= 1
    return months, (b - add_months(a, months)).days


def span_text(a, b):
    """How long it is from a to b: "12 days", "9 months and 4 days", "2 years and 3 months"
    (from a year on, the days are left out)."""
    def count(n, unit):
        return f"{n} {unit}{'' if n == 1 else 's'}"

    months, days = months_between(a, b)
    if months >= 12:
        parts = [count(months // 12, "year")] + ([count(months % 12, "month")] if months % 12 else [])
    elif months:
        parts = [count(months, "month")] + ([count(days, "day")] if days else [])
    else:
        parts = [count(days, "day")]
    return " and ".join(parts)
