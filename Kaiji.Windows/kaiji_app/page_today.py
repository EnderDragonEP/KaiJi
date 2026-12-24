"""Today: how much you can spend, at a glance, and what's coming up."""
import datetime as dt

from PySide6.QtCore import Qt
from PySide6.QtGui import QFont, QFontMetrics
from PySide6.QtWidgets import QGridLayout, QHBoxLayout, QVBoxLayout, QWidget
from qfluentwidgets import (
    BodyLabel, CaptionLabel, FluentIcon as FIF, InfoBar, InfoBarIcon, InfoBarPosition,
    LargeTitleLabel, PrimaryPushButton, ProgressRing, PushButton, SimpleCardWidget, TitleLabel,
    getFont,
)

from . import fluent, lang, money
from .charts import BalanceChart
from .entry_list import EntryList
from .fluent import Page, StatCard, header_card, secondary, tertiary, tone
from .lang import tr, trn
from .ledger import DAY, fmt_date, fmt_day, fmt_short, fmt_today, month_name

BAR_ICONS = {"info": InfoBarIcon.INFORMATION, "warning": InfoBarIcon.WARNING, "error": InfoBarIcon.ERROR}
UPCOMING_DAYS, UPCOMING_ROWS = 30, 8
LOOKAHEAD = 60                     # days the low-balance warning looks ahead
BAR_ROOM = 660                     # what an info bar's texts have in the narrowest window
FORECAST_BACK, FORECAST_AHEAD = 30, 90


class BudgetRing(QWidget):
    """The library's ProgressRing with the share of this month's money used in the middle."""

    def __init__(self, size=168, parent=None):
        super().__init__(parent)
        self.ring = ProgressRing(self)
        self.ring.setFixedSize(size, size)
        self.ring.setStrokeWidth(10)
        self.ring.setRange(0, 1000)
        self.ring.setTextVisible(False)
        self.text = TitleLabel("")
        self.caption = secondary(CaptionLabel(""))
        middle = QVBoxLayout()
        middle.setSpacing(0)
        middle.addStretch(1)
        middle.addWidget(self.text, 0, Qt.AlignHCenter)
        middle.addWidget(self.caption, 0, Qt.AlignHCenter)
        middle.addStretch(1)
        grid = QGridLayout(self)
        grid.setContentsMargins(0, 0, 0, 0)
        grid.addWidget(self.ring, 0, 0)
        grid.addLayout(middle, 0, 0)        # same cell: the labels sit over the ring

    def set_state(self, fraction, severity=None, text="", caption=""):
        if severity:
            self.ring.setCustomBarColor(fluent.LIGHT[severity], fluent.DARK[severity])
        else:
            self.ring.setCustomBarColor("", "")          # invalid colors: back to the theme color
        self.ring.setValue(round(1000 * min(1.0, max(0.0, fraction))))
        for label, words, size in ((self.text, text, 28), (self.caption, caption, 12)):
            label.setText(words)
            self._fit(label, size)

    def _fit(self, label, size):
        """A word that is long in another language is written smaller, not over the ring."""
        font, room = label.font(), self.ring.width() - 40
        font.setPixelSize(size)
        width = QFontMetrics(font).horizontalAdvance(label.text())
        if width > room:
            font.setPixelSize(max(9, size * room // width))
        label.setFont(font)


class TodayPage(Page):
    def __init__(self, app, window):
        super().__init__("today", tr("Today##page"))
        self.app, self.window = app, window
        self.date = secondary(BodyLabel(""))
        self.vbox.addWidget(self.date)
        self.bar_box = QVBoxLayout()
        self.vbox.addLayout(self.bar_box)
        self.bar, self._bar_key = None, None

        hero = SimpleCardWidget()
        row = QHBoxLayout(hero)
        row.setContentsMargins(28, 24, 28, 24)
        row.setSpacing(36)
        self.ring = BudgetRing(168)
        row.addWidget(self.ring)
        info = QVBoxLayout()
        info.setSpacing(2)
        self.eyebrow = secondary(BodyLabel(""))
        self.big = LargeTitleLabel("")
        font = self.big.font()
        font.setPixelSize(48)
        self.big.setFont(font)
        self.sub = secondary(BodyLabel(""))
        for text in (self.eyebrow, self.sub):
            text.setWordWrap(lang.code() != "en")      # a longer translation may take two lines
        self.detail = tertiary(CaptionLabel(""))
        self.detail.setWordWrap(True)
        add_expense = PrimaryPushButton(FIF.ADD, tr("Add expense"))
        add_expense.clicked.connect(lambda: window.add_entry(dt.date.today(), "expense"))
        add_income = PushButton(FIF.ADD, tr("Add income"))
        add_income.clicked.connect(lambda: window.add_entry(dt.date.today(), "income"))
        buttons = QHBoxLayout()
        buttons.setSpacing(8)
        buttons.addWidget(add_expense)
        buttons.addWidget(add_income)
        buttons.addStretch(1)
        info.addStretch(1)
        for w in (self.eyebrow, self.big, self.sub):
            info.addWidget(w)
        info.addSpacing(6)
        info.addWidget(self.detail)
        info.addSpacing(16)
        info.addLayout(buttons)
        info.addStretch(1)
        row.addLayout(info, 1)
        self.vbox.addWidget(hero)

        self.balance = StatCard(tr("Balance now"))
        self.month_end = StatCard("")               # refresh() names the month
        self.lowest = StatCard(trn(LOOKAHEAD, "Lowest in the next {n} day", "Lowest in the next {n} days"))
        self.spent = StatCard(tr("Spent today"))
        cards = QHBoxLayout()
        cards.setSpacing(12)
        for card in (self.balance, self.month_end, self.lowest, self.spent):
            cards.addWidget(card)
        self.vbox.addLayout(cards)

        self.upcoming = EntryList(tr("Nothing planned. Add your pay, rent and bills as repeating "
                                     "entries and they show up here before they happen."))
        self.upcoming.clicked.connect(window.edit_item)
        self.upcoming.menu_requested.connect(window.item_menu)
        self.more = tertiary(CaptionLabel(""))
        upcoming, box = header_card(trn(UPCOMING_DAYS, "Coming up · next {n} day", "Coming up · next {n} days"),
                                    self.upcoming, self.more)
        box.addStretch(1)
        self.forecast = BalanceChart(height=300)
        forecast, box = header_card(tr("Balance · last {back} days and next {ahead}", back=FORECAST_BACK,
                                       ahead=FORECAST_AHEAD), self.forecast)
        box.addStretch(1)
        bottom = QHBoxLayout()
        bottom.setSpacing(12)
        bottom.addWidget(upcoming, 5)
        bottom.addWidget(forecast, 6)
        self.vbox.addLayout(bottom)
        self.vbox.addStretch(1)

        app.data_changed.connect(self.refresh)

    def activate(self):
        self.refresh()

    def _show_bar(self, severity=None, title="", content="", action=None, on_action=None):
        """Inline InfoBar; rebuilt only when what it says changes."""
        key = (severity, title, content, action)
        if key == self._bar_key:
            return
        self._bar_key = key
        if self.bar is not None:
            self.bar.hide()
            self.bar.deleteLater()
            self.bar = None
        if severity is None:
            return
        # English is beside its title; a longer translation goes below it, or the page gets wider
        fm = QFontMetrics(getFont(14, QFont.DemiBold))
        wide = sum(fm.horizontalAdvance(text) for text in (title, content, action or "")) > BAR_ROOM
        below = wide and lang.code() != "en"
        self.bar = InfoBar(BAR_ICONS[severity], title, content, Qt.Vertical if below else Qt.Horizontal,
                           isClosable=False, duration=-1, position=InfoBarPosition.NONE, parent=self.view)
        if below:                        # the texts next to the icon, not in the middle of the bar
            self.bar.hBoxLayout.setStretchFactor(self.bar.textLayout, 1)
        if action:
            button = PushButton(action)
            button.clicked.connect(on_action)
            self.bar.addWidget(button)
        self.bar_box.addWidget(self.bar)

    def refresh(self):
        if not self.isVisible():
            return
        app, today = self.app, dt.date.today()
        ledger = app.ledger
        settings_plan = ledger.plan
        floor = settings_plan.min_balance
        plan = ledger.month_plan(today.year, today.month, today)
        month = month_name(today.month)
        self.date.setText(fmt_today(today))
        now = ledger.days(today, today)[today]
        low_day, low = ledger.lowest(today + DAY, today + dt.timedelta(days=LOOKAHEAD))

        # the bar: setup first, then a warning about the balance ahead, then missing income
        minimum = money.fmt(floor)
        if settings_plan.start_date is None:
            self._show_bar("info", tr("Add your current balance"),
                           tr("KaiJi works out every day's balance from it, so the calendar can show "
                              "what you'll have on any day."), tr("Set up##button"), self.window.welcome)
        elif min(low, now.balance) < floor:
            day = low_day if low < now.balance else today
            self._show_bar("warning", tr("Your balance drops to {amount} on {date}",
                                         amount=money.fmt(low), date=fmt_short(day)) if day != today
                           else tr("Your balance is {amount}##now, and it is too low", amount=money.fmt(now.balance)),
                           tr("That's below your minimum of {amount}.", amount=minimum) if floor
                           else tr("That's below zero."),
                           tr("Show in calendar"), lambda: self.window.show_day(day))
        elif plan.basis == "income" and plan.income == 0:
            self._show_bar("info", tr("No income in {month} yet", month=month),
                           tr("Left to spend comes from this month's income. Add your pay as a "
                              "repeating entry, or plan by your balance in Settings."
                              "##“Left to spend” as on this page, “Settings” as the page is called"),
                           tr("Add income"),
                           lambda: self.window.add_entry(today, "income"))
        else:
            self._show_bar()

        # hero
        left = plan.left
        used = plan.expense / (plan.expense + max(left, 0)) if plan.expense + max(left, 0) else 0
        severity = "critical" if left < 0 else "caution" if used >= 0.9 else None
        self.ring.set_state(1.0 if left < 0 else used, severity,
                            lang.percent(min(used, 1)) if left >= 0
                            else tr("Over##in the ring, when more was spent than planned"),
                            tr("used##in the ring, under a percentage: 83% used") if left >= 0
                            else tr("budget##in the ring, under the word Over: over budget"))
        tone(self.big)
        if not plan.income and not plan.expense and left == 0:
            self.eyebrow.setText(tr("Left to spend in {month}", month=month))
            self.big.setText(money.fmt(0))
            self.sub.setText(tr("Add what comes in and goes out this month, and KaiJi works out what "
                                "you can spend"))
        elif left > 0:
            self.eyebrow.setText(tr("Left to spend in {month}", month=month))
            self.big.setText(money.fmt(left))
            self.sub.setText(trn(plan.days_left, "About {amount} a day for the {n} day left",
                                 "About {amount} a day for the {n} days left",
                                 amount=money.fmt(plan.per_day)) if plan.days_left > 1
                             else tr("Today is the last day of the month"))
        elif plan.basis == "income" and plan.budget_room <= plan.cash_room:
            self.eyebrow.setText(tr("Over budget in {month}", month=month) if left < 0
                                 else tr("Nothing left to spend in {month}", month=month))
            self.big.setText(money.fmt(left))
            tone(self.big, "critical" if left < 0 else None)
            over = money.fmt(-left)
            if left < 0 and plan.goal:
                text = tr("Expenses are {amount} more than {month}'s income and your savings goal allow",
                          amount=over, month=month)
            elif left < 0:
                text = tr("Expenses are {amount} more than {month}'s income allows", amount=over, month=month)
            elif plan.goal:
                text = tr("Expenses and your savings goal use up {month}'s income", month=month)
            else:
                text = tr("Expenses use up {month}'s income", month=month)
            self.sub.setText(text)
        else:
            self.eyebrow.setText(tr("Nothing left to spend in {month}", month=month))
            self.big.setText(money.fmt(0))
            lowest, when = money.fmt(plan.lowest), fmt_short(plan.lowest_day)
            self.sub.setText(tr("Your balance is heading for {amount} on {date}, below your minimum of "
                                "{minimum}", amount=lowest, date=when, minimum=minimum) if floor
                             else tr("Your balance is heading for {amount} on {date}, below zero",
                                     amount=lowest, date=when))

        to_pay, goal = plan.planned_expense, plan.goal if plan.basis == "income" else 0
        if to_pay and goal:
            detail = tr("Already counts {amount} still to pay and {goal} for savings."
                        "##they are taken off what is left to spend",
                        amount=money.fmt(to_pay), goal=money.fmt(goal))
        elif to_pay:
            detail = tr("Already counts {amount} still to pay.##it is taken off what is left to spend",
                        amount=money.fmt(to_pay))
        elif goal:
            detail = tr("Already counts {amount} for savings.##it is taken off what is left to spend",
                        amount=money.fmt(goal))
        else:
            detail = ""
        if left > 0 and plan.limited_by_balance:
            when = fmt_short(plan.lowest_day)
            kept = (tr("Kept down so your balance stays above your minimum of {amount} on {date}."
                       "##what is left to spend is kept down", amount=minimum, date=when) if floor
                    else tr("Kept down so your balance stays above zero on {date}."
                            "##what is left to spend is kept down", date=when))
            detail = lang.sentences(kept, detail)
        if left > 0 and plan.limited_by_balance:
            tone(self.detail, "caution")
        else:
            tertiary(self.detail)
        self.detail.setText(detail)
        self.detail.setVisible(bool(detail))

        # cards
        start = settings_plan.start_date
        self.balance.set(money.fmt(now.balance),
                         tr("Counting from {amount} on {date}##the balance that was entered for that day",
                            amount=money.fmt(settings_plan.start_balance), date=fmt_date(start))
                         if start else tr("No starting balance yet"),
                         "critical" if now.balance < floor else None)
        self.month_end.caption.setText(tr("End of {month}", month=month))
        self.month_end.set("≈ " + money.fmt(plan.closing),
                           tr("{amount} from today##how much the balance changes by then",
                              amount=money.fmt(plan.closing - now.balance, sign=True)))
        note = fmt_day(low_day)
        if low < floor:
            note += " · " + (tr("below your minimum of {amount}", amount=minimum) if floor
                             else tr("below zero"))
        self.lowest.set(money.fmt(low), note, "critical" if low < floor else None)
        count = sum(1 for i in now.items if i.kind == "expense")
        self.spent.set(money.fmt(now.expense), trn(count, "{n} expense", "{n} expenses")
                       if count else tr("Nothing spent yet"))

        # coming up and the forecast
        rows = ledger.upcoming(today, UPCOMING_DAYS)
        shown = rows[:UPCOMING_ROWS]
        self.upcoming.set_items(app, [i for i, _ in shown], today, dated=True,
                                balances=[b for _, b in shown])
        more = len(rows) - len(shown)
        self.more.setText(trn(more, "…and {n} more in the calendar", "…and {n} more in the calendar")
                          if more > 0 else "")
        self.more.setVisible(more > 0)
        days = ledger.days(today - dt.timedelta(days=FORECAST_BACK),
                           today + dt.timedelta(days=FORECAST_AHEAD))
        self.forecast.set_data(list(days.values()), today, floor)
