"""Looking further ahead than the calendar, for the Estimator page: when the balance reaches an
amount, and what a purchase paid in installments does to it. Plain Python over Ledger.

The calendar projects what's planned: repeating entries and entries dated ahead. Everyday
spending isn't planned, so the forecast also takes off what went out beyond the repeating
entries per month lately, spread evenly over the days ahead."""
import dataclasses
import math

from .lang import tr, trn
from .ledger import DAY, add_months, occurrences
from .store import Rule

YEARS = 40                        # how far ahead a target is looked for
PER_MONTH = (1461, 48)            # days in a month, as a fraction: 365.25 / 12


def _div(a, b):
    """a / b to the nearest whole number, halves away from zero (b > 0)."""
    q = (2 * abs(a) + b) // (2 * b)
    return q if a >= 0 else -q


def usual_spending(ledger, today, months=3):
    """(cents per month, days it's based on): what went out beyond the repeating entries in the
    `months` months up to today. That is the expenses minus the income of the entries dated
    then, less what the repeating entries would have come to on the dates of theirs that were
    skipped then: a date changed on its own is a skipped date with an entry in its place, and
    only the difference is beyond what repeats. Less history than that: from the first entry on.
    Negative when more came in than went out."""
    first = ledger.store.first_entry_day()
    if first is None or first > today:
        return 0, 0
    start = max(add_months(today, -months) + DAY, first)
    days = (today - start).days + 1
    total = sum(-e.amount if e.kind == "income" else e.amount
                for e in ledger.store.entries(start, today))
    for rule in ledger.rules:
        if rule.skips:
            dates = occurrences(dataclasses.replace(rule, skips=set()), start, today)
            missed = sum(1 for d in dates if d in rule.skips)
            total -= missed * (-rule.amount if rule.kind == "income" else rule.amount)
    return _div(total * PER_MONTH[0], PER_MONTH[1] * days), days


def drift(monthly, days):
    """What `monthly` cents a month come to over a number of days."""
    return _div(monthly * days * PER_MONTH[1], PER_MONTH[0])


def _ahead(ledger, days, today, monthly, extra):
    """The ledger's days with the forecast's balances: see forecast()."""
    began = ledger.plan.start_date
    extra = sorted((day, cents) for day, cents in extra if began is None or day >= began)
    paid = taken = 0
    out = []
    for d in days:
        if d.day >= today:
            while taken < len(extra) and extra[taken][0] <= d.day:
                paid += extra[taken][1]
                taken += 1
        gone = drift(monthly, max(0, (d.day - today).days))
        out.append(dataclasses.replace(d, balance=d.balance - gone - paid))
    return out


def forecast(ledger, today, end, monthly=0, extra=(), start=None):
    """[ledger.Day] from `start` (today unless given) to `end`: the ledger's balances with
    `monthly` cents of everyday spending a month taken off from tomorrow on, and each
    (day, cents) of `extra` taken off from its day on (from today on if it's earlier). An extra
    dated before the plan's starting balance doesn't count, as an entry dated then doesn't."""
    return _ahead(ledger, ledger.days(start or today, end).values(), today, monthly, extra)


def lowest(days):
    """(day, balance): the lowest balance of a forecast, the earliest if tied."""
    low = min(days, key=lambda d: (d.balance, d.day))
    return low.day, low.balance


def reach(ledger, today, target, monthly=0, extra=(), years=YEARS):
    """(first, steady): the first day the forecast is at or above target (today if it already
    is), and the day it stays there from: the day after the last one below it, once a whole year
    has gone by without another. (first, None) when it's still dropping below as the `years`
    years end, (None, None) when the target isn't reached in them."""
    limit = add_months(today, 12 * years)
    first = below = opening = None
    start = today
    while start <= limit:
        end = min(add_months(start, 12) - DAY, limit)
        year = list(ledger.days(start, end, opening).values())
        opening = year[-1].balance                    # the next year carries on from here
        for d in _ahead(ledger, year, today, monthly, extra):
            if d.balance >= target:
                first = first or d.day
            elif first is not None:
                below = d.day
        if first is not None and (end - (below or first)).days >= 365:
            return first, below + DAY if below else first
        start = end + DAY
    return first, None


def installment(principal, months, rate=0, unit=1):
    """(payment, total, interest) in cents for `months` equal monthly payments, at `rate`
    percent a year (0, or too little to tell from 0: the amount divided by the months). A
    payment is rounded up to `unit` cents - 100 for a currency without decimals - so the last
    one is never short."""
    if principal <= 0 or months < 1:
        return 0, 0, 0
    i = rate / 1200
    shrink = 1 - (1 + i) ** -months if rate > 0 else 0
    if shrink > 0:
        payment = math.ceil(principal * i / shrink / unit - 1e-9) * unit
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


def span_text(a, b, after_in=False):
    """How long it is from a to b: "12 days", "9 months and 4 days", "2 years and 3 months"
    (from a year on, the days are left out). after_in: as it is said after "in" ("in 9 months and
    4 days"), which changes the words in German."""
    if after_in:
        def years(n): return trn(n, "{n} year##after in", "{n} years##after in")
        def months(n): return trn(n, "{n} month##after in", "{n} months##after in")
        def days(n): return trn(n, "{n} day##after in", "{n} days##after in")
    else:
        def years(n): return trn(n, "{n} year", "{n} years")
        def months(n): return trn(n, "{n} month", "{n} months")
        def days(n): return trn(n, "{n} day", "{n} days")

    m, d = months_between(a, b)
    if m >= 12:
        parts = [years(m // 12)] + ([months(m % 12)] if m % 12 else [])
    elif m:
        parts = [months(m)] + ([days(d)] if d else [])
    else:
        parts = [days(d)]
    return tr("{a} and {b}##a length of time", a=parts[0], b=parts[1]) if len(parts) > 1 else parts[0]
