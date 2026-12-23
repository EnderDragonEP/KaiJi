"""Estimator: when your balance reaches an amount, and what a purchase paid in installments
does to it. The numbers are estimate.py's; what's typed here is kept with the data."""
import datetime as dt

from PySide6.QtCore import Qt, QTimer
from PySide6.QtWidgets import QGridLayout, QHBoxLayout, QVBoxLayout
from qfluentwidgets import (
    BodyLabel, CaptionLabel, ComboBox, CompactDoubleSpinBox, CompactSpinBox, FluentIcon as FIF,
    LargeTitleLabel, LineEdit, PushButton, SimpleCardWidget, SubtitleLabel,
)

from . import money
from .charts import BalanceChart
from .dialogs import label, picker
from .estimate import (
    YEARS, forecast, installment, lowest, purchase, reach, span_text, usual_spending,
)
from .fluent import AmountEdit, Page, StatCard, header_card, secondary, tertiary, tone
from .ledger import WEEKDAY, add_months, fmt_date, fmt_short, last_date, per_month

HISTORY = [(1, "Last month"), (3, "Last 3 months"), (6, "Last 6 months"), (12, "Last 12 months")]
BACK = 30                          # days before today on the chart
AHEAD = (12, 60, 180)              # months on the chart: at least, unreached, at most


class EstimatorPage(Page):
    def __init__(self, app, window):
        super().__init__("estimator", "Estimator")
        self.app, self.window = app, window
        intro = secondary(BodyLabel(
            "When will you have a certain amount? Kaiji carries your repeating entries forward "
            "and takes off what you usually spend from day to day."))
        intro.setWordWrap(True)
        self.vbox.addWidget(intro)

        # what's asked, and the answer
        self.target = AmountEdit()
        self.spending = AmountEdit(allow_negative=True)
        self.history = ComboBox()
        for months, text in HISTORY:
            self.history.addItem(text, userData=months)
        self.history.setMinimumWidth(170)
        self.average = tertiary(CaptionLabel(""))
        self.average.setWordWrap(True)
        self.symbols = []                # the currency in front of the amount boxes
        form = QGridLayout()
        form.setHorizontalSpacing(16)
        form.setVerticalSpacing(10)
        form.setColumnMinimumWidth(1, 200)
        for r, (text, field) in enumerate((("I want to have", self.target),
                                           ("Everyday spending a month", self.spending))):
            form.addWidget(label(text), r, 0)
            form.addLayout(self._amount(field), r, 1)
        form.addWidget(label("Averaged over"), 2, 0)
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

        self.now = StatCard("Balance now")
        self.repeating = StatCard("Repeating entries a month")
        self.everyday = StatCard("Everyday spending a month")
        self.year = StatCard("In a year")
        self.vbox.addLayout(self._cards(self.now, self.repeating, self.everyday, self.year))

        self.chart = BalanceChart(height=300)
        self.chart_card, _ = header_card("Balance ahead", self.chart)
        self.vbox.addWidget(self.chart_card)

        # a purchase in installments
        self.vbox.addSpacing(12)
        self.vbox.addWidget(SubtitleLabel("Installments"))
        note = secondary(BodyLabel("Try a purchase paid in monthly installments against your own "
                                   "balance, before you make it."))
        note.setWordWrap(True)
        self.vbox.addWidget(note)
        self.price, self.down = AmountEdit(), AmountEdit()
        self.down.setPlaceholderText("None")
        self.count = CompactSpinBox()
        self.count.setRange(1, 360)
        self.count.setValue(12)
        self.rate = CompactDoubleSpinBox()
        self.rate.setRange(0, 99.99)
        self.rate.setDecimals(2)
        self.rate.setSingleStep(0.5)
        self.first = picker(dt.date.today())
        self.name = LineEdit()
        self.name.setPlaceholderText("What is it? (optional)")
        self.name.setClearButtonEnabled(True)
        grid = QGridLayout()
        grid.setHorizontalSpacing(16)
        grid.setVerticalSpacing(10)
        for column in (1, 3):
            grid.setColumnStretch(column, 1)
        times, percent = QHBoxLayout(), QHBoxLayout()
        for box, field, unit in ((times, self.count, "monthly payments"),
                                 (percent, self.rate, "% a year")):
            box.setSpacing(8)
            box.addWidget(field)
            box.addWidget(BodyLabel(unit))
            box.addStretch(1)
        cells = [("Price", self._amount(self.price), "Down payment", self._amount(self.down)),
                 ("Paid in", times, "Interest", percent),
                 ("First payment", self.first, "Name", self.name)]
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

        self.payment = StatCard("Each payment")
        self.total = StatCard("In all")
        self.low = StatCard("Lowest balance while paying")
        self.later = StatCard("Your target")
        self.vbox.addLayout(self._cards(self.payment, self.total, self.low, self.later))
        self.add = PushButton(FIF.ADD, "Add as repeating entry…")
        self.add.clicked.connect(self._add)
        self.add_note = tertiary(CaptionLabel(""))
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
        row.addWidget(symbol)
        row.addWidget(edit, 1)
        return row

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
        """What was kept, into the boxes; one that's being typed in is left alone."""
        target, spending, months = self.app.estimate()
        for box, value in ((self.target, target), (self.spending, spending)):
            if not box.hasFocus() and box.value() != value:
                box.set_value(value)
        index = max(0, self.history.findData(months))
        if index != self.history.currentIndex():
            self.history.blockSignals(True)
            self.history.setCurrentIndex(index)
            self.history.blockSignals(False)
        for symbol in self.symbols:
            symbol.setText(money.symbol())

    def _save(self, *_):
        """Keep what's in the boxes; one that doesn't hold an amount keeps what it had."""
        target, spending, _ = self.app.estimate()
        if self.target.is_valid():
            target = self.target.value()
        if self.spending.is_valid():
            spending = self.spending.value()
        self.app.set_estimate(target, spending, self.history.currentData())
        self.refresh()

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
            text = "No entries yet to work an average out from."
        elif average >= 0:
            text = (f"Your entries that don't repeat came to {fmt(average)} a month over the "
                    f"last {based} days.")
        else:
            text = (f"Your entries that don't repeat brought in {fmt(-average)} a month more than "
                    f"they took, over the last {based} days.")
        if based:
            text += (" Type another figure to try it." if typed is None
                     else " Empty the box to use that.")
        self.average.setText(text)

        now = ledger.days(today, today)[today].balance
        in_year = forecast(ledger, today, add_months(today, 12), monthly)[-1].balance
        saving = (in_year - now) // 12
        first = steady = None
        if target is not None:
            first, steady = reach(ledger, today, target, monthly)
        self._answer(today, target, now, first, steady, saving)

        # cards
        self.now.set(fmt(now), f"{fmt(target - now)} to go" if target is not None and now < target
                     else "", "critical" if now < floor else None)
        active = [r for r in ledger.rules if (last_date(r) or today) >= today]
        income = sum(per_month(r) for r in active if r.kind == "income")
        expense = sum(per_month(r) for r in active if r.kind == "expense")
        self.repeating.set(fmt(income - expense, sign=True),
                           f"{fmt(income)} in, {fmt(expense)} out, averaged",
                           "critical" if income < expense else None)
        self.everyday.set(fmt(-monthly, sign=True),
                          "Your average" if typed is None else f"Typed · your average is {fmt(average)}")
        self.year.set("≈ " + fmt(in_year), f"{fmt(in_year - now, sign=True)} from today · about "
                      f"{fmt(saving, sign=True)} a month", "critical" if in_year < floor else None)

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
        ahead = ("year" if months == 12 else f"{months // 12} years" if months % 12 == 0
                 else f"{months} months")
        self.chart_card.setTitle(f"Balance ahead · the next {ahead}")
        self._installments(today, target, monthly, floor, first)

    def _answer(self, today, target, now, first, steady, saving):
        fmt = money.fmt
        tone(self.big)
        detail = ""
        if target is None:
            eyebrow, big = "You'll have it on", "–"
            sub = "Enter the amount you want to have."
        elif first is None:
            eyebrow, big = f"You won't have {fmt(target)}", f"Not in {YEARS} years"
            tone(self.big, "critical")
            sub = (f"At this pace your balance goes down by about {fmt(-saving)} a month."
                   if saving < 0 else "At this pace it takes longer than Kaiji looks ahead.")
        elif first == today:
            eyebrow, big = f"You have {fmt(target)}", "Already there"
            sub = f"Your balance is {fmt(now)} today."
        else:
            eyebrow, big = f"You'll have {fmt(target)} on", fmt_date(first)
            sub = f"A {WEEKDAY[first.weekday()]}, in {span_text(today, first)}."
        if first is not None and steady is None:
            detail = "It drops below again after that, and isn't back above a year later."
        elif first is not None and steady != first:
            detail = (f"It drops below again after that, and stays above from {fmt_date(steady)} "
                      f"({span_text(today, steady)} from today).")
        if detail:
            tone(self.detail, "caution")
        else:
            tertiary(self.detail)
            if target is not None and first is not None:
                detail = f"At this pace, about {fmt(saving, sign=True)} a month over the next year."
        self.eyebrow.setText(eyebrow)
        self.big.setText(big)
        self.sub.setText(sub)
        self.detail.setText(detail)
        self.detail.setVisible(bool(detail))

    def _installments(self, today, target, monthly, floor, first):
        fmt, ledger = money.fmt, self.app.ledger
        price, down = self.price.value(), self.down.value() or 0
        count, rate = self.count.value(), self.rate.value()
        self._plan = None
        if price is None or not self.down.is_valid() or down >= price:
            short = price is not None and self.down.is_valid()
            self.payment.set("–", "The down payment is the whole price" if short else "Enter a price")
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
        self.payment.set(fmt(payment), (f"{count} payments, the last on {fmt_date(last)}" if count > 1
                                        else f"One payment, on {fmt_date(last)}")
                         + (f" · {fmt(down)} down" if down else ""))
        if rate > 0:
            cost = f"{fmt(interest)} of it interest"
        elif interest:
            cost = f"{fmt(interest)} more than the price, from rounding"
        else:
            cost = "No interest"
        self.total.set(fmt(down + total), cost)

        paying = max(start, today), max(last, today)        # from the first payment to the last
        low_day, low = lowest(forecast(ledger, today, paying[1], monthly, extra, paying[0]))
        _, without = lowest(forecast(ledger, today, paying[1], monthly, start=paying[0]))
        below = "your minimum of " + fmt(floor) if floor else "zero"
        self.low.set(fmt(low), f"{fmt_short(low_day)} · " + (f"below {below}" if low < floor
                                                            else f"{fmt(without)} without it"),
                     "critical" if low < floor else None)
        if target is None:
            self.later.set("–", "Enter an amount above")
        elif first is None:
            self.later.set("–", "Not reached either way")
        else:
            then, _ = reach(ledger, today, target, monthly, extra)
            if then is None:
                self.later.set(f"Not in {YEARS} years", f"Instead of {fmt_date(first)}", "critical")
            else:
                self.later.set("Already there" if then == today else fmt_date(then),
                               "No later than without it" if then <= first
                               else f"{span_text(first, then)} later")
        self.add.setEnabled(True)
        self.add_note.setText(f"The down payment of {fmt(down)} isn't part of the repeating entry: "
                              "add it as an expense on its day." if down else "")

    def _add(self):
        if self._plan is None:
            return
        start, payment, count = self._plan
        self.window.add_entry(start, "expense", values={
            "amount": payment, "note": self.name.text().strip(), "freq": "month", "every": 1,
            "times": count})
