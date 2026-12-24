"""Estimator: when your balance reaches an amount, and what a purchase paid in installments
does to it. The numbers are estimate.py's; what's typed here is kept with the data."""
import datetime as dt

from PySide6.QtCore import Qt, QTimer
from PySide6.QtWidgets import QGridLayout, QHBoxLayout, QVBoxLayout
from qfluentwidgets import (
    BodyLabel, CaptionLabel, ComboBox, CompactDoubleSpinBox, CompactSpinBox, FluentIcon as FIF,
    LargeTitleLabel, LineEdit, PushButton, SimpleCardWidget, SubtitleLabel,
)

from . import lang, money
from .charts import BalanceChart
from .dialogs import label, picker
from .estimate import (
    YEARS, forecast, installment, lowest, purchase, reach, span_text, usual_spending,
)
from .fluent import AmountEdit, Page, StatCard, header_card, secondary, tertiary, tone
from .lang import mark, tr, trn
from .ledger import add_months, fmt_date, last_date, per_month, weekday_name

HISTORY = [(1, mark("Last month##the month up to today")), (3, mark("Last 3 months")),
           (6, mark("Last 6 months")), (12, mark("Last 12 months"))]
BACK = 30                          # days before today on the chart
AHEAD = (12, 60, 180)              # months on the chart: at least, unreached, at most


class _WheelWhenFocused:
    """For a spin box on a page that scrolls: the mouse wheel changes it only once it has been
    clicked. Over one that hasn't, the wheel goes on scrolling the page."""

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.setFocusPolicy(Qt.StrongFocus)          # not by the wheel

    def wheelEvent(self, e):
        if self.hasFocus():
            super().wheelEvent(e)
        else:
            e.ignore()


class _Count(_WheelWhenFocused, CompactSpinBox):
    pass


class _Percent(_WheelWhenFocused, CompactDoubleSpinBox):
    pass


class EstimatorPage(Page):
    def __init__(self, app, window):
        super().__init__("estimator", tr("Estimator##page"))
        self.app, self.window = app, window
        intro = secondary(BodyLabel(tr(
            "When will you have a certain amount? KaiJi carries your repeating entries forward "
            "and takes off what you usually spend from day to day.")))
        intro.setWordWrap(True)
        self.vbox.addWidget(intro)

        # what's asked, and the answer
        self.target = AmountEdit()
        self.spending = AmountEdit(allow_negative=True)
        self.history = ComboBox()
        for months, text in HISTORY:
            self.history.addItem(tr(text), userData=months)
        self.history.setMinimumWidth(170)
        self.average = tertiary(CaptionLabel(""))
        self.average.setWordWrap(True)
        self.symbols = []                # the currency beside the amount boxes
        form = QGridLayout()
        form.setHorizontalSpacing(16)
        form.setVerticalSpacing(10)
        form.setColumnMinimumWidth(1, 200)
        for r, (text, field) in enumerate(((tr("I want to have##before an amount box"), self.target),
                                           (tr("Everyday spending a month"), self.spending))):
            form.addWidget(label(text), r, 0)
            form.addLayout(self._amount(field), r, 1)
        form.addWidget(label(tr("Averaged over##before a choice, as Last 3 months")), 2, 0)
        form.addWidget(self.history, 2, 1, Qt.AlignLeft)
        form.addWidget(self.average, 3, 0, 1, 2)

        self.eyebrow = secondary(BodyLabel(""))
        self.big = LargeTitleLabel("")
        font = self.big.font()
        font.setPixelSize(44)
        self.big.setFont(font)
        self.sub = secondary(BodyLabel(""))
        self.detail = tertiary(CaptionLabel(""))
        self.detail.setWordWrap(True)
        for text in (self.eyebrow, self.big, self.sub):
            text.setWordWrap(lang.code() != "en")      # a longer translation may take two lines
        answer = QVBoxLayout()
        answer.setSpacing(2)
        answer.addStretch(1)
        for w in (self.eyebrow, self.big, self.sub):
            answer.addWidget(w)
        answer.addSpacing(6)
        answer.addWidget(self.detail)
        answer.addStretch(1)

        hero = SimpleCardWidget()
        row = QHBoxLayout(hero)
        row.setContentsMargins(28, 24, 28, 24)
        row.setSpacing(48)
        row.addLayout(form, 4)
        row.addLayout(answer, 5)
        self.vbox.addWidget(hero)

        self.now = StatCard(tr("Balance now"))
        self.repeating = StatCard(tr("Repeating entries a month"))
        self.everyday = StatCard(tr("Everyday spending a month"))
        self.year = StatCard(tr("In a year##a year from now"))
        self.vbox.addLayout(self._cards(self.now, self.repeating, self.everyday, self.year))

        self.chart = BalanceChart(height=300)
        self.chart_card, _ = header_card("", self.chart)         # refresh() says how far ahead
        self.vbox.addWidget(self.chart_card)

        # a purchase in installments
        self.vbox.addSpacing(12)
        self.vbox.addWidget(SubtitleLabel(tr("Installments")))
        note = secondary(BodyLabel(tr("Try a purchase paid in monthly installments against your own "
                                      "balance, before you make it.")))
        note.setWordWrap(True)
        self.vbox.addWidget(note)
        self.price, self.down = AmountEdit(), AmountEdit(allow_negative=True)     # 0 is none
        self.down.setPlaceholderText(tr("None##no down payment"))
        self.count = _Count()
        self.count.setRange(1, 360)
        self.count.setValue(12)
        self.rate = _Percent()
        self.rate.setRange(0, 99.99)
        self.rate.setDecimals(2)
        self.rate.setSingleStep(0.5)
        self.first = picker(dt.date.today())
        self.name = LineEdit()
        self.name.setPlaceholderText(tr("What is it? (optional)"))
        self.name.setClearButtonEnabled(True)
        grid = QGridLayout()
        grid.setHorizontalSpacing(16)
        grid.setVerticalSpacing(10)
        for column in (1, 3):
            grid.setColumnStretch(column, 1)
        times, percent = QHBoxLayout(), QHBoxLayout()
        self.count_text = BodyLabel("")
        self.count.valueChanged.connect(self._count_changed)
        self._count_changed()
        for box, field, unit in (
                (times, self.count, self.count_text),
                (percent, self.rate, BodyLabel(tr("% a year##after a number box: Interest 5 % a year")))):
            box.setSpacing(8)
            box.addWidget(field)
            box.addWidget(unit)
            box.addStretch(1)
        cells = [(tr("Price"), self._amount(self.price), tr("Down payment"), self._amount(self.down)),
                 (tr("Paid in##before a number box: Paid in 12 monthly payments"), times,
                  tr("Interest##before the box for the yearly rate"), percent),
                 (tr("First payment"), self.first, tr("Name##of the thing that is bought"), self.name)]
        for r, cell in enumerate(cells):
            for c in (0, 2):
                grid.addWidget(label(cell[c]), r, c)
                field = cell[c + 1]
                if field is self.first:
                    grid.addWidget(field, r, c + 1, Qt.AlignLeft)
                elif isinstance(field, QHBoxLayout):
                    grid.addLayout(field, r, c + 1)
                else:
                    grid.addWidget(field, r, c + 1)
        inputs = SimpleCardWidget()
        box = QVBoxLayout(inputs)
        box.setContentsMargins(28, 20, 28, 20)
        box.addLayout(grid)
        self.vbox.addWidget(inputs)

        self.payment = StatCard(tr("Each payment"))
        self.total = StatCard(tr("In all##what a purchase costs with everything"))
        self.low = StatCard(tr("Lowest balance while paying"))
        self.later = StatCard(tr("Your target##above the day it is reached, or “Not in 40 years”"))
        self.vbox.addLayout(self._cards(self.payment, self.total, self.low, self.later))
        self.add = PushButton(FIF.ADD, tr("Add as repeating entry…"))
        self.add.clicked.connect(self._add)
        self.add_note = tertiary(CaptionLabel(""))
        self.add_note.setWordWrap(lang.code() != "en")
        bar = QHBoxLayout()
        bar.setSpacing(12)
        bar.addWidget(self.add)
        bar.addWidget(self.add_note, 1)
        self.vbox.addLayout(bar)
        self.vbox.addStretch(1)

        # typing shows right away; what was typed is kept when the box is left
        self._soon = QTimer(self, singleShot=True, interval=200)
        self._soon.timeout.connect(self.refresh)
        for box in (self.target, self.spending, self.price, self.down, self.count, self.rate):
            box.valueChanged.connect(self._later)
        self.first.dateChanged.connect(self._later)
        for box in (self.target, self.spending):
            box.editingFinished.connect(self._save)
        self.history.currentIndexChanged.connect(self._save)
        app.data_changed.connect(self._data_changed)
        self._plan = None                # the purchase the cards show, for the button
        self._shown = {}                 # what each box said when it was last filled in or kept

    @staticmethod
    def _cards(*cards):
        row = QHBoxLayout()
        row.setSpacing(12)
        for card in cards:
            row.addWidget(card, 1)           # the same width, whatever they say
        return row

    def _amount(self, edit):
        symbol = BodyLabel(money.symbol())
        self.symbols.append(symbol)
        row = QHBoxLayout()
        row.setSpacing(8)
        row.addWidget(edit, 1)
        row.insertWidget(1 if lang.numbers().after else 0, symbol)
        return row

    def _count_changed(self, *_):
        self.count_text.setText(trn(self.count.value(),
                                    "monthly payment##after a number box: Paid in 1 monthly payment",
                                    "monthly payments##after a number box: Paid in 12 monthly payments"))

    def _later(self, *_):
        self._soon.start()            # not connected directly: a signal's value would be its delay

    def activate(self):
        self._load()
        self.refresh()

    def _data_changed(self):
        if self.isVisible():
            self._load()
            self.refresh()

    def _load(self):
        """What was kept, into the boxes. One that's being typed in is left alone: it has the
        cursor, and no longer says what was last put in it."""
        target, spending, months = self.app.estimate()
        for box, value in ((self.target, target), (self.spending, spending)):
            if box.hasFocus() and box.text() != self._shown.get(box, ""):
                continue
            if box.value() != value:
                box.set_value(value)
            self._shown[box] = box.text()
        index = max(0, self.history.findData(months))
        if index != self.history.currentIndex():
            self.history.blockSignals(True)
            self.history.setCurrentIndex(index)
            self.history.blockSignals(False)
        for symbol in self.symbols:
            symbol.setText(money.symbol())

    def _save(self, *_):
        """Keep what was typed. A box that doesn't hold an amount changes nothing, and neither
        does one that still says what was put in it: what it stands for may have come from
        another device since."""
        kept = list(self.app.estimate()[:2])
        for i, box in enumerate((self.target, self.spending)):
            if box.is_valid() and box.text() != self._shown.get(box, ""):
                kept[i] = box.value()
                self._shown[box] = box.text()
        if not self.app.set_estimate(*kept, self.history.currentData()):
            self.refresh()               # a change has refreshed the page already

    def refresh(self):
        if not self.isVisible():
            return
        app, today, fmt = self.app, dt.date.today(), money.fmt
        ledger = app.ledger
        floor = ledger.plan.min_balance
        target = self.target.value()
        average, based = usual_spending(ledger, today, self.history.currentData())
        typed = self.spending.value()
        monthly = average if typed is None else typed
        self.spending.setPlaceholderText(fmt(average, symbol=False))
        if not based:
            text = tr("No entries yet to work an average out from.")
        elif average >= 0:
            text = trn(based, "Beyond your repeating entries, {amount} a month went out over the last day.",
                       "Beyond your repeating entries, {amount} a month went out over the last {n} days.",
                       amount=fmt(average))
        else:
            text = trn(based, "Beyond your repeating entries, {amount} a month more came in than went out "
                              "over the last day.",
                       "Beyond your repeating entries, {amount} a month more came in than went out "
                       "over the last {n} days.", amount=fmt(-average))
        if based:
            text = lang.sentences(text, tr("Type another figure to try it.") if typed is None
                                  else tr("Empty the box to use that.##that: the average"))
        self.average.setText(text)

        now = ledger.days(today, today)[today].balance
        in_year = forecast(ledger, today, add_months(today, 12), monthly)[-1].balance
        saving = (in_year - now) // 12
        first = steady = None
        if target is not None:
            first, steady = reach(ledger, today, target, monthly)
        self._answer(today, target, now, first, steady, saving)

        # cards
        self.now.set(fmt(now), tr("{amount} to go##until the target is reached", amount=fmt(target - now))
                     if target is not None and now < target else "", "critical" if now < floor else None)
        active = [r for r in ledger.rules if (last_date(r) or today) >= today]
        income = sum(per_month(r) for r in active if r.kind == "income")
        expense = sum(per_month(r) for r in active if r.kind == "expense")
        self.repeating.set(fmt(income - expense, sign=True),
                           tr("{income} in, {expense} out, averaged##what comes in and goes out a month",
                              income=fmt(income), expense=fmt(expense)),
                           "critical" if income < expense else None)
        self.everyday.set(fmt(-monthly, sign=True), tr("Your average") if typed is None
                          else tr("Typed · your average is {amount}##the amount above was typed in",
                                  amount=fmt(average)))
        self.year.set("≈ " + fmt(in_year),
                      tr("{amount} from today##how much the balance changes by then",
                         amount=fmt(in_year - now, sign=True)) + " · "
                      + tr("about {amount} a month", amount=fmt(saving, sign=True)),
                      "critical" if in_year < floor else None)

        # the chart: a month back, and a little past the day the target is reached
        if first is None:
            months = AHEAD[1] if target is not None else AHEAD[0]
        else:
            last = steady or first
            months = (last.year - today.year) * 12 + last.month - today.month
            months = min(max(AHEAD[0], months + max(2, months // 6)), AHEAD[2])
        days = forecast(ledger, today, add_months(today, months), monthly,
                        start=today - dt.timedelta(days=BACK))
        self.chart.set_data(days, today, floor, target=target)
        self.chart_card.setTitle(
            trn(months // 12, "Balance ahead · the next year", "Balance ahead · the next {n} years")
            if months % 12 == 0
            else trn(months, "Balance ahead · the next month", "Balance ahead · the next {n} months"))
        self._installments(today, target, monthly, floor, first, steady)

    def _answer(self, today, target, now, first, steady, saving):
        fmt = money.fmt
        tone(self.big)
        detail = ""
        if target is None:
            eyebrow, big = tr("You'll have it on##above a date"), "–"
            sub = tr("Enter the amount you want to have.")
        elif first is None:
            eyebrow = tr("You won't have {amount}##above: Not in 40 years", amount=fmt(target))
            big = trn(YEARS, "Not in {n} year", "Not in {n} years")
            tone(self.big, "critical")
            sub = (tr("At this pace your balance goes down by about {amount} a month.", amount=fmt(-saving))
                   if saving < 0 else tr("At this pace it takes longer than KaiJi looks ahead."))
        elif first == today:
            eyebrow = tr("You have {amount}", amount=fmt(target))
            big = tr("Already there##the target is reached already")
            sub = tr("Your balance is {amount} today.", amount=fmt(now))
        else:
            eyebrow, big = tr("You'll have {amount} on##above a date", amount=fmt(target)), fmt_date(first)
            sub = tr("A {weekday}, in {span}.##the day a target is reached: A Friday, in 9 months and 4 days.",
                     weekday=weekday_name(first), span=span_text(today, first, after_in=True))
        if first is not None and steady is None:
            detail = trn(YEARS, "It drops below again after that, and doesn't stay above in the {n} year "
                                "KaiJi looks ahead.",
                         "It drops below again after that, and doesn't stay above in the {n} years "
                         "KaiJi looks ahead.")
        elif first is not None and steady != first:
            detail = tr("It drops below again after that, and stays above from {date} ({span} from today).",
                        date=fmt_date(steady), span=span_text(today, steady))
        if detail:
            tone(self.detail, "caution")
        else:
            tertiary(self.detail)
            if target is not None and first is not None:
                detail = tr("At this pace, about {amount} a month over the next year.",
                            amount=fmt(saving, sign=True))
        self.eyebrow.setText(eyebrow)
        self.big.setText(big)
        self.sub.setText(sub)
        self.detail.setText(detail)
        self.detail.setVisible(bool(detail))

    def _installments(self, today, target, monthly, floor, first, steady):
        fmt, ledger = money.fmt, self.app.ledger
        price, down = self.price.value(), self.down.value() or 0
        count, rate = self.count.value(), self.rate.value()
        self._plan = None
        missing = (tr("Enter a price") if price is None
                   else tr("The down payment isn't an amount") if not self.down.is_valid() or down < 0
                   else tr("The down payment is the whole price") if down >= price else "")
        if missing:
            self.payment.set("–", missing)
            for card in (self.total, self.low, self.later):
                card.set("–")
            self.add.setEnabled(False)
            self.add_note.setText("")
            return
        payment, total, interest = installment(price - down, count, rate,
                                               100 if money.decimals() == 0 else 1)
        start = self.first.getDate().toPython()
        extra = purchase(start, down, payment, count)
        last = extra[-1][0]
        self._plan = (start, payment, count)
        note = trn(count, "One payment, on {date}", "{n} payments, the last on {date}", date=fmt_date(last))
        if down:
            note += " · " + tr("{amount} down##the down payment", amount=fmt(down))
        self.payment.set(fmt(payment), note)
        if rate > 0:
            cost = tr("{amount} of it interest##of the total", amount=fmt(interest))
        elif interest:
            cost = tr("{amount} more than the price, from rounding", amount=fmt(interest))
        else:
            cost = tr("No interest##the loan costs nothing")
        self.total.set(fmt(down + total), cost)

        paying = max(start, today), max(last, today)        # from the first payment to the last
        low_day, low = lowest(forecast(ledger, today, paying[1], monthly, extra, paying[0]))
        _, without = lowest(forecast(ledger, today, paying[1], monthly, start=paying[0]))
        if low >= floor:
            note = tr("{amount} without it##without the purchase", amount=fmt(without))
        elif floor:
            note = tr("below your minimum of {amount}", amount=fmt(floor))
        else:
            note = tr("below zero")
        self.low.set(fmt(low), f"{fmt_date(low_day)} · {note}", "critical" if low < floor else None)
        if target is None:
            self.later.set("–", tr("Enter an amount above##above on the page"))
        elif first is None:
            self.later.set("–", tr("Not reached either way##with the purchase or without it"))
        else:
            then, stays = reach(ledger, today, target, monthly, extra)
            if then is None:
                self.later.set(trn(YEARS, "Not in {n} year", "Not in {n} years"),
                               tr("Instead of {date}##the day it is reached without the purchase",
                                  date=fmt_date(first)), "critical")
            else:
                # the day it's reached, and the day it stays above from, each against the answer's
                late = span_text(first, then) if then > first else ""
                lost = stays is None and steady is not None
                if lost:
                    note = (tr("{span} later · then drops below, and doesn't stay above##the target", span=late)
                            if late else tr("Then drops below, and doesn't stay above##the target"))
                elif stays and steady and stays > steady and stays != then:
                    note = (tr("{span} later · stays above from {date}##above the target", span=late,
                               date=fmt_date(stays)) if late
                            else tr("Stays above from {date}, {span} later"
                                    "##above the target; later than without the purchase",
                                    date=fmt_date(stays), span=span_text(steady, stays)))
                elif late:
                    note = tr("{span} later##than without the purchase", span=late)
                else:
                    note = tr("No later than without it##without the purchase")
                self.later.set(tr("Already there##the target is reached already") if then == today
                               else fmt_date(then), note, "caution" if lost else None)
        self.add.setEnabled(True)
        self.add_note.setText(tr("The down payment of {amount} isn't part of the repeating entry: "
                                 "add it as an expense on its day.", amount=fmt(down)) if down else "")

    def _add(self):
        if self._plan is None:
            return
        start, payment, count = self._plan
        added = self.window.add_entry(start, "expense", values={
            "amount": payment, "note": self.name.text().strip(), "freq": "month", "every": 1,
            "times": count})
        if added:                        # it's in the forecast now: not to be tried on top of itself
            for box in (self.price, self.down):
                box.set_value(None)
            self.name.clear()
