"""The money logic behind every page: the dates repeating entries fall on, the balance day by
day, the month plan ("left to spend") and the totals for Statistics. Plain Python over Store.

Balances: the balance at the end of a day is the starting balance plus everything dated from
the starting date up to that day (minus everything between the day and the starting date for
days before it). Days after today are projected from what's planned.

Left to spend (planning by income): this month's income - its expenses (recorded and planned)
- the savings goal, but never more than would push the balance below the minimum on any day
from today to the month's end. Planning by balance: only the second part counts."""
import dataclasses
import datetime as dt
import math
from collections import defaultdict

from .lang import code, mark, tr, trn

DAY = dt.timedelta(days=1)
WEEKDAY = [mark("Monday"), mark("Tuesday"), mark("Wednesday"), mark("Thursday"), mark("Friday"),
           mark("Saturday"), mark("Sunday")]
WEEKDAY_SHORT = [mark("Mon##short"), mark("Tue##short"), mark("Wed##short"), mark("Thu##short"),
                 mark("Fri##short"), mark("Sat##short"), mark("Sun##short")]
MONTHS = [mark("January"), mark("February"), mark("March"), mark("April"), mark("May"), mark("June"),
          mark("July"), mark("August"), mark("September"), mark("October"), mark("November"),
          mark("December")]
MONTHS_SHORT = [mark("Jan##short"), mark("Feb##short"), mark("Mar##short"), mark("Apr##short"),
                mark("May##short"), mark("Jun##short"), mark("Jul##short"), mark("Aug##short"),
                mark("Sep##short"), mark("Oct##short"), mark("Nov##short"), mark("Dec##short")]
PER_MONTH = {"day": 365.25 / 12, "week": 365.25 / 12 / 7, "month": 1, "year": 1 / 12}


def month_bounds(year, month):
    start = dt.date(year, month, 1)
    end = (start + dt.timedelta(days=32)).replace(day=1) - DAY
    return start, end


def add_months(day, months):
    """Same day `months` later; the 29th-31st become the last day of shorter months."""
    index = day.year * 12 + day.month - 1 + months
    year, month = divmod(index, 12)
    return dt.date(year, month + 1, min(day.day, month_bounds(year, month + 1)[1].day))


def day_range(start, end):
    d = start
    while d <= end:
        yield d
        d += DAY


# ---- dates as the app's language writes them
def month_name(month):
    """October, as it stands inside a sentence."""
    return tr(MONTHS[month - 1])


def month_short(month):
    return tr(MONTHS_SHORT[month - 1])


def weekday_name(day):
    return tr(WEEKDAY[day.weekday()])


def weekday_short(day):
    return tr(WEEKDAY_SHORT[day.weekday()])


def _heading(text):
    """With a capital first, for the languages that write months and weekdays without one."""
    return text[:1].upper() + text[1:]


def fmt_month(year, month):
    """October 2026, as a heading."""
    return _heading(tr("{month} {year}", month=month_name(month), year=year))


def fmt_date(day):
    """2026/10/12"""
    return tr("{y}/{m}/{d}##date", y=day.year, m=f"{day.month:02}", d=f"{day.day:02}")


def picker_format():
    """The same for a date picker: yyyy/MM/dd."""
    return tr("{y}/{m}/{d}##date", y="yyyy", m="MM", d="dd")


def fmt_short(day):
    """Oct 12"""
    first = day.day == 1 and code() == "fr"          # le 1er oct., le 2 oct.
    return tr("{month} {day}##date", month=month_short(day.month), day=ordinal(1) if first else day.day)


def fmt_day(day):
    """Mon, Oct 12"""
    return tr("{weekday}, {day}##short date", weekday=weekday_short(day), day=fmt_short(day))


def fmt_today(day, short=False):
    """Monday · 2026/10/12, at the top of Today."""
    return _heading(tr("{weekday} · {date}##at the top of the page Today", date=fmt_date(day),
                       weekday=weekday_short(day) if short else weekday_name(day)))


def fmt_long(day):
    """Monday, 2026/10/12"""
    return _heading(tr("{weekday}, {date}##long date", weekday=weekday_name(day), date=fmt_date(day)))


def ordinal(n):
    """5th, for a day of the month."""
    suffix = "th" if 11 <= n % 100 <= 13 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
    if n == 1:
        return tr("1st##day of the month")
    return tr("{n}{th}##day of the month", n=n, th=suffix)


def _step(rule):
    """(True, days) between the dates of daily and weekly rules, (False, months) for the rest."""
    every = max(1, rule.every)
    if rule.freq in ("day", "week"):
        return True, every * (7 if rule.freq == "week" else 1)
    return False, every * (12 if rule.freq == "year" else 1)


def nth_date(rule, n):
    """The rule's date number n, from 0 at its start; skipped dates count too."""
    in_days, step = _step(rule)
    if in_days:
        return rule.start + dt.timedelta(days=n * step)
    return add_months(rule.start, n * step)


def date_number(rule, day):
    """Which of the rule's dates day is, from 1 at its start; skipped dates count too."""
    in_days, step = _step(rule)
    if in_days:
        return (day - rule.start).days // step + 1
    return ((day.year - rule.start.year) * 12 + day.month - rule.start.month) // step + 1


def times_before(rule, day):
    """How many of the rule's dates come before day; skipped dates count too."""
    if day <= rule.start:
        return 0
    n = date_number(rule, day)
    return n if nth_date(rule, n - 1) < day else n - 1


def last_date(rule):
    """The last date the rule can fall on - its end date or its last time, whichever comes
    first - or None when it doesn't end. Skipping a date doesn't add one at the end."""
    ends = [d for d in (rule.until, nth_date(rule, rule.times - 1) if rule.times else None) if d]
    return min(ends) if ends else None


def occurrences(rule, start, end):
    """Dates in [start, end] the rule falls on, skipped dates left out. Monthly rules from the
    29th-31st fall on the last day of shorter months, yearly ones from Feb 29 on Feb 28."""
    lo = max(start, rule.start)
    last = last_date(rule)
    hi = min(end, last) if last else end
    if lo > hi:
        return []
    in_days, step = _step(rule)
    out = []
    if in_days:
        offset = (lo - rule.start).days
        d = rule.start + dt.timedelta(days=-(-offset // step) * step)
        while d <= hi:
            out.append(d)
            d += dt.timedelta(days=step)
    else:
        n = ((lo.year - rule.start.year) * 12 + lo.month - rule.start.month) // step
        while True:
            # always from the start date, so Jan 31 -> Feb 28 -> Mar 31 doesn't drift
            d = add_months(rule.start, n * step)
            if d > hi:
                break
            if d >= lo:
                out.append(d)
            n += 1
    return [d for d in out if d not in rule.skips] if rule.skips else out


def next_date(rule, today):
    """The first date on or after today the rule falls on; None once it has ended."""
    gap = {"day": 1, "week": 7, "month": 31, "year": 366}[rule.freq] * max(1, rule.every)
    begin = max(today, rule.start)
    # skipped dates can hide at most that many occurrences
    found = occurrences(rule, begin, begin + dt.timedelta(days=gap * (len(rule.skips) + 2)))
    return found[0] if found else None


def describe_rule(rule):
    """'Every month on the 5th', 'Every 2 weeks on Friday', 'Every year on Oct 12'."""
    n, s = max(1, rule.every), rule.start
    if rule.freq == "week":
        return trn(n, "Every week on {weekday}", "Every {n} weeks on {weekday}", weekday=weekday_name(s))
    if rule.freq == "month":
        return trn(n, "Every month on the {day}", "Every {n} months on the {day}", day=ordinal(s.day))
    if rule.freq == "year":
        return trn(n, "Every year on {date}", "Every {n} years on {date}", date=fmt_short(s))
    return trn(n, "Every day", "Every {n} days")


def describe_end(rule):
    """'No end date', '2027/09/05', or 'After 12 times · 2027/09/05'."""
    last = last_date(rule)
    if last is None:
        return tr("No end date")
    if rule.times and last == nth_date(rule, rule.times - 1):
        return trn(rule.times, "After {n} time", "After {n} times") + f" · {fmt_date(last)}"
    return fmt_date(last)


def per_month(rule):
    """The rule's amount averaged per month (a weekly NT$100 is about NT$435 a month); a half
    cent goes up, as on the phone."""
    return math.floor(rule.amount * PER_MONTH[rule.freq] / max(1, rule.every) + 0.5)


@dataclasses.dataclass
class Item:
    """One amount on the calendar: an entry, or a date a repeating entry falls on."""
    day: dt.date
    kind: str
    amount: int
    category_id: int
    note: str
    entry_id: int = None
    rule_id: int = None

    @property
    def signed(self):
        return self.amount if self.kind == "income" else -self.amount

    @property
    def repeating(self):
        return self.rule_id is not None


@dataclasses.dataclass
class Day:
    day: dt.date
    items: list
    income: int = 0
    expense: int = 0
    balance: int = 0              # at the end of the day


@dataclasses.dataclass
class MonthPlan:
    start: dt.date
    end: dt.date
    status: str                   # "past", "current" or "future"
    income: int                   # everything dated in the month, recorded and planned
    expense: int
    planned_income: int           # the part dated after today
    planned_expense: int
    opening: int                  # balance at the start of the month
    closing: int                  # balance at its end (projected unless it's over)
    lowest: int                   # lowest end-of-day balance from today (or the 1st) on
    lowest_day: dt.date
    goal: int                     # savings goal
    floor: int                    # minimum balance
    basis: str                    # "income" or "balance"
    budget_room: int              # income - expenses - savings goal
    cash_room: int                # lowest balance - minimum balance
    days_left: int                # today included; 0 for past months

    @property
    def left(self):
        """Left to spend in the rest of the month; negative when the plan is overspent."""
        if self.basis == "balance":
            return self.cash_room
        return min(self.budget_room, self.cash_room)

    @property
    def limited_by_balance(self):
        return self.basis == "income" and self.cash_room < self.budget_room

    @property
    def per_day(self):
        return self.left // self.days_left if self.left > 0 and self.days_left else 0

    @property
    def spent(self):
        """Expenses recorded up to today."""
        return self.expense - self.planned_expense

    @property
    def net(self):
        return self.income - self.expense


class Ledger:
    def __init__(self, store):
        self.store = store
        self._rules = self._plan = None

    def invalidate(self):
        """Forget cached rules and plan after the data changed."""
        self._rules = self._plan = None

    @property
    def rules(self):
        if self._rules is None:
            self._rules = self.store.rules()
        return self._rules

    @property
    def plan(self):
        if self._plan is None:
            self._plan = self.store.plan()
        return self._plan

    def items(self, start, end):
        """Entries and repeating dates in [start, end]: by day, income first, larger first."""
        out = [Item(e.day, e.kind, e.amount, e.category_id, e.note, entry_id=e.id)
               for e in self.store.entries(start, end)]
        for r in self.rules:
            out += [Item(d, r.kind, r.amount, r.category_id, r.note, rule_id=r.id)
                    for d in occurrences(r, start, end)]
        out.sort(key=lambda i: (i.day, i.kind != "income", -i.amount))
        return out

    def _net_until(self, day):
        """Income minus expenses of everything dated on or before day."""
        total = self.store.entry_net(day)
        for r in self.rules:
            if r.start <= day:
                count = len(occurrences(r, r.start, day))
                total += count * (r.amount if r.kind == "income" else -r.amount)
        return total

    def balance_before(self, day):
        """The balance at the start of day."""
        plan = self.plan
        balance = plan.start_balance + self._net_until(day - DAY)
        if plan.start_date:
            balance -= self._net_until(plan.start_date - DAY)
        return balance

    def days(self, start, end, opening=None):
        """{date: Day} for every day in [start, end], with end-of-day balances. opening: the
        balance at the start of `start`, for a caller that has it (the day before's balance):
        working it out walks every repeating entry from its beginning."""
        balance = self.balance_before(start) if opening is None else opening
        by_day = defaultdict(list)
        for item in self.items(start, end):
            by_day[item.day].append(item)
        out = {}
        for d in day_range(start, end):
            items = by_day.get(d, [])
            income = sum(i.amount for i in items if i.kind == "income")
            expense = sum(i.amount for i in items if i.kind != "income")
            balance += income - expense
            out[d] = Day(d, items, income, expense, balance)
        return out

    def month_plan(self, year, month, today):
        start, end = month_bounds(year, month)
        days = list(self.days(start, end).values())
        plan = self.plan
        status = "past" if end < today else "future" if start > today else "current"
        first = today if status == "current" else start
        later = [d for d in days if d.day > today]
        low = min((d for d in days if d.day >= first), key=lambda d: (d.balance, d.day))
        income = sum(d.income for d in days)
        expense = sum(d.expense for d in days)
        return MonthPlan(
            start=start, end=end, status=status, income=income, expense=expense,
            planned_income=sum(d.income for d in later),
            planned_expense=sum(d.expense for d in later),
            opening=days[0].balance - days[0].income + days[0].expense,
            closing=days[-1].balance, lowest=low.balance, lowest_day=low.day,
            goal=plan.savings_goal, floor=plan.min_balance, basis=plan.basis,
            budget_room=income - expense - plan.savings_goal,
            cash_room=low.balance - plan.min_balance,
            days_left=0 if status == "past" else (end - first).days + 1)

    def upcoming(self, today, days=30):
        """[(item, balance after it)] for everything planned in the next `days` days."""
        start = today + DAY
        balance = self.balance_before(start)
        out = []
        for item in self.items(start, today + dt.timedelta(days=days)):
            balance += item.signed
            out.append((item, balance))
        return out

    def lowest(self, start, end):
        """(day, balance): the lowest end-of-day balance in [start, end], the earliest if tied."""
        low = min(self.days(start, end).values(), key=lambda d: (d.balance, d.day))
        return low.day, low.balance


def totals_by_category(items, kind):
    """[(category_id, total, count)] of the items of one kind, largest first; of two with the
    same total, the lower id first (no category last), so both apps list them alike."""
    totals = defaultdict(lambda: [0, 0])
    for i in items:
        if i.kind == kind:
            t = totals[i.category_id]
            t[0] += i.amount
            t[1] += 1
    return sorted(((c, t, n) for c, (t, n) in totals.items()),
                  key=lambda r: (-r[1], r[0] is None, r[0] or 0))


def money_flow(items, limit=8):
    """(sources, uses) for the money-flow diagram, each [(key, cents)], both adding up to the same
    total. Sources: income by category id, largest first, then ("balance", ...) for what the
    expenses took beyond the income. Uses: expenses by category id, largest first, then
    ("saved", ...) for the income that wasn't spent. A side with more than `limit` categories
    keeps the largest and sums the rest as ("other", ...)."""
    def side(kind):
        rows = [(c, t) for c, t, _ in totals_by_category(items, kind)]
        if len(rows) > limit:
            rows = rows[:limit - 1] + [("other", sum(t for _, t in rows[limit - 1:]))]
        return rows, sum(t for _, t in rows)

    (sources, income), (uses, expense) = side("income"), side("expense")
    if expense > income:
        sources.append(("balance", expense - income))
    elif income > expense:
        uses.append(("saved", income - expense))
    return sources, uses


def totals_by_month(items, start, end):
    """[(first day of the month, income, expense)] for every month touching [start, end]."""
    months = []
    d = start.replace(day=1)
    while d <= end:
        months.append(d)
        d = add_months(d, 1)
    sums = {m: [0, 0] for m in months}
    for i in items:
        sums[i.day.replace(day=1)][0 if i.kind == "income" else 1] += i.amount
    return [(m, *sums[m]) for m in months]
