"""Statistics: totals, the money's flow from its sources to where it went, both by category,
spending per day and month, and the balance over a date range - with every entry in a table (and
CSV)."""
import csv
import datetime as dt

from PySide6.QtCore import QDate, Qt, QTimer
from PySide6.QtWidgets import (
    QAbstractItemView, QFileDialog, QGridLayout, QHBoxLayout, QHeaderView, QTableWidgetItem,
)
from qfluentwidgets import (
    BodyLabel, CalendarPicker, ComboBox, FluentIcon as FIF, InfoBar, InfoBarPosition, PushButton,
    TableWidget,
)

from . import fluent, lang, money
from .charts import BalanceChart, BarList, ColumnChart, FlowChart, day_title, share_text
from .entry_list import describe_item
from .fluent import Page, StatCard, category_icon, header_card
from .lang import mark, tr, trn
from .ledger import (
    add_months, describe_rule, fmt_date, fmt_month, fmt_short, money_flow, month_bounds,
    month_short, picker_format, totals_by_category, totals_by_month, weekday_short,
)

RANGES = [mark("This month"), mark("Last month##the calendar month before this one"),
          mark("Last 3 months"), mark("Last 6 months"), mark("This year"), mark("Last 12 months"),
          mark("Custom##other dates than those of the list")]
HEADERS = [mark("Date"), mark("Day##of the week"), mark("Category"), mark("Note##what an entry was"),
           mark("Amount"), mark("Repeats##how often an entry comes back")]
DAILY_LIMIT = 93                   # longer ranges show months only
FLOW_LIMIT = 8                     # categories a side of the money flow shows before "Other"
# what money_flow() adds to the categories, by name
FLOW_NAMES = {"saved": mark("Saved##the income that wasn't spent"), "balance": mark("From your balance"),
              "other": mark("Other categories")}
ROW_HEIGHT = 38


class _SortItem(QTableWidgetItem):
    """Sorts by the key in UserRole, so amounts sort as numbers and days in week order."""

    def __lt__(self, other):
        a, b = self.data(Qt.UserRole), other.data(Qt.UserRole)
        if a is None or b is None:
            return super().__lt__(other)
        return a < b


class StatisticsPage(Page):
    def __init__(self, app, window):
        super().__init__("stats", tr("Statistics##page"))
        self.app, self.window = app, window
        self.items = []

        self.range = ComboBox()
        self.range.addItems([tr(text) for text in RANGES])
        self.range.setMinimumWidth(160)
        self.range.currentIndexChanged.connect(self._preset)
        self.date_from, self.date_to = CalendarPicker(), CalendarPicker()
        for picker in (self.date_from, self.date_to):
            picker.setDateFormat(picker_format())
            picker.dateChanged.connect(self._dates_edited)
        export = PushButton(FIF.DOWNLOAD, tr("Export CSV"))
        export.clicked.connect(self._export_csv)
        bar = QHBoxLayout()
        bar.setSpacing(8)
        for w in (self.range, self.date_from, BodyLabel("–"), self.date_to):
            bar.addWidget(w)
        bar.addStretch(1)
        bar.addWidget(export)
        self.vbox.addLayout(bar)

        self.tiles = {k: StatCard(c) for k, c in [
            ("income", tr("Income")), ("expense", tr("Expenses")),
            ("net", tr("Net##income minus expenses")), ("average", tr("Spending per day##an average")),
            ("top", tr("Biggest category")), ("largest", tr("Largest expense")),
            ("repeating", tr("Repeating expenses")), ("count", tr("Entries##how many there are"))]}
        tiles = QGridLayout()
        tiles.setSpacing(12)
        for i, tile in enumerate(self.tiles.values()):
            tiles.addWidget(tile, i // 4, i % 4)
        self.vbox.addLayout(tiles)

        self.flow = FlowChart(tr("Nothing in this period."))
        self.vbox.addWidget(header_card(tr("Money flow"), self.flow)[0])

        self.spending = BarList(tr("No expenses in this period."))
        self.earning = BarList(tr("No income in this period."))
        categories = QHBoxLayout()
        categories.setSpacing(12)
        for title, chart, stretch in ((tr("Spending by category"), self.spending, 3),
                                      (tr("Income by category"), self.earning, 2)):
            card, box = header_card(title, chart)
            box.addStretch(1)
            categories.addWidget(card, stretch)
        self.vbox.addLayout(categories)
        self.daily = ColumnChart(tr("No expenses in this period."))
        self.daily_card, _ = header_card(tr("Spending per day##a chart with a column for each day"), self.daily)
        self.monthly = ColumnChart(tr("Nothing in this period."))
        self.monthly_card, _ = header_card(tr("Income and expenses per month"), self.monthly)
        self.balance = BalanceChart()
        self.vbox.addWidget(self.daily_card)
        self.vbox.addWidget(self.monthly_card)
        self.vbox.addWidget(header_card(tr("Balance##the money there is"), self.balance)[0])

        self.table = TableWidget()
        self.table.setColumnCount(len(HEADERS))
        self.table.setHorizontalHeaderLabels([tr(text) for text in HEADERS])
        self.table.setBorderVisible(True)
        self.table.setBorderRadius(8)
        self.table.setWordWrap(False)
        self.table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.table.setSelectionBehavior(QAbstractItemView.SelectRows)
        self.table.verticalHeader().hide()
        self.table.verticalHeader().setDefaultSectionSize(ROW_HEIGHT)
        header = self.table.horizontalHeader()
        header.setSectionResizeMode(QHeaderView.Stretch)
        for column in (0, 1, 4):
            header.setSectionResizeMode(column, QHeaderView.ResizeToContents)
        self.table.cellDoubleClicked.connect(self._open_row)
        self.vbox.addWidget(header_card(tr("Entries · double-click one to edit it"), self.table)[0])

        self._reload = QTimer(self, singleShot=True, interval=250)
        self._reload.timeout.connect(self.refresh)
        app.data_changed.connect(self._data_changed)
        fluent.on_theme_change(self._data_changed)       # the category icons in the table
        self._active = False              # nothing is computed until the page is first opened
        self._preset(0)

    def activate(self):
        self._active = True
        self.refresh()

    def _data_changed(self):
        if self.isVisible():
            self.refresh()

    def _range(self):
        start, end = self.date_from.getDate().toPython(), self.date_to.getDate().toPython()
        return (start, end) if start <= end else (end, start)

    def _preset(self, index):
        today = dt.date.today()
        first = today.replace(day=1)
        month_end = month_bounds(today.year, today.month)[1]
        if index == 0:
            start, end = first, month_end
        elif index == 1:
            prev = add_months(first, -1)
            start, end = month_bounds(prev.year, prev.month)
        elif index in (2, 3, 5):
            start, end = add_months(first, -{2: 2, 3: 5, 5: 11}[index]), month_end
        elif index == 4:
            start, end = dt.date(today.year, 1, 1), dt.date(today.year, 12, 31)
        else:
            return
        for picker, value in ((self.date_from, start), (self.date_to, end)):
            picker.blockSignals(True)
            picker.setDate(QDate(value))
            picker.blockSignals(False)
        self._reload.start()

    def _dates_edited(self, *_):
        self.range.blockSignals(True)
        self.range.setCurrentIndex(len(RANGES) - 1)          # "Custom"
        self.range.blockSignals(False)
        self._reload.start()

    def refresh(self):
        if not self._active:
            return
        app, today = self.app, dt.date.today()
        start, end = self._range()
        days = app.ledger.days(start, end)
        self.items = items = [i for d in days.values() for i in d.items]
        expenses = [i for i in items if i.kind == "expense"]
        incomes = [i for i in items if i.kind == "income"]
        self._fill_tiles(start, end, today, expenses, incomes)

        def rows(kind):
            out = []
            for category_id, total, count in totals_by_category(items, kind):
                c = app.category(category_id)
                out.append((category_icon(c.icon), c.name, total, count))
            return out

        def flow(side, kind):
            """money_flow()'s (key, cents) as the chart's (name, cents, color key)."""
            return [(tr(FLOW_NAMES[key]) if isinstance(key, str) else app.category(key).name, cents,
                     "balance" if key in ("saved", "balance") else kind) for key, cents in side]

        sources, uses = money_flow(items, FLOW_LIMIT)
        # the middle is the income, or the spending when the balance paid for a part of it
        short = any(key == "balance" for key, _ in sources)
        self.flow.set_data(flow(sources, "income"), flow(uses, "expense"),
                           tr("Spending##all that was spent, a noun") if short else tr("Income"))
        self.spending.set_data(rows("expense"), "expense")
        self.earning.set_data(rows("income"), "income")

        span = (end - start).days + 1
        self.daily_card.setVisible(span <= DAILY_LIMIT)
        if span <= DAILY_LIMIT:
            dlist = list(days.values())

            def day_label(day):
                """A month: every day number that fits; longer: the 1st (as the month's name),
                8th, 15th and 22nd."""
                if day.day == 1:
                    return fmt_short(day) if span <= 31 else month_short(day.month)
                return str(day.day) if span <= 31 or day.day in (8, 15, 22) else ""

            labels = [day_label(d.day) for d in dlist]
            titles = [day_title(d.day) for d in dlist]
            past = [d for d in dlist if d.day <= today]
            average = sum(d.expense for d in past) // len(past) if past else 0
            self.daily.set_data(labels, titles, [(tr("Expenses"), "expense", [d.expense for d in dlist])],
                                planned=[d.day > today for d in dlist],
                                ref=(average, tr("Average {amount}##of a day", amount=money.fmt(average)))
                                if average else None)

        months = totals_by_month(items, start, end)
        self.monthly_card.setVisible(len(months) >= 2)
        if len(months) >= 2:
            years = len({m.year for m, _, _ in months}) > 1
            labels = [tr("{month} ’{year}##month on a chart axis", month=month_short(m.month),
                         year=f"{m.year % 100:02d}") if years else month_short(m.month)
                      for m, _, _ in months]
            titles = [fmt_month(m.year, m.month) for m, _, _ in months]
            self.monthly.set_data(labels, titles,
                                  [(tr("Income"), "income", [i for _, i, _ in months]),
                                   (tr("Expenses"), "expense", [e for _, _, e in months])],
                                  planned=[m > today for m, _, _ in months])

        self.balance.set_data(list(days.values()), today, app.ledger.plan.min_balance)
        self._fill_table(today)

    def _fill_tiles(self, start, end, today, expenses, incomes):
        t, fmt = self.tiles, money.fmt
        income, expense = sum(i.amount for i in incomes), sum(i.amount for i in expenses)
        planned_in = sum(i.amount for i in incomes if i.day > today)
        planned_out = sum(i.amount for i in expenses if i.day > today)
        for tile, total, planned, entries in ((t["income"], income, planned_in, incomes),
                                              (t["expense"], expense, planned_out, expenses)):
            tile.set(fmt(total), tr("incl. {amount} planned##a part of the total is still ahead",
                                    amount=fmt(planned)) if planned
                     else trn(len(entries), "{n} entry", "{n} entries"))
        net = income - expense
        if income and net >= 0:
            note = tr("Saved {percent} of income", percent=lang.percent(net / income))
        elif income:
            note = tr("Spent {percent} more than came in", percent=lang.percent(-net / income))
        else:
            note = ""
        t["net"].set(fmt(net, sign=True), note, "critical" if net < 0 else None)

        last = min(end, today)
        elapsed = (last - start).days + 1 if last >= start else 0
        if elapsed:
            spent = sum(i.amount for i in expenses if i.day <= today)
            t["average"].set(fmt(spent // elapsed),
                             trn(elapsed, "over {n} day so far##an average", "over {n} days so far##an average")
                             if end > today
                             else trn(elapsed, "over {n} day##an average", "over {n} days##an average"))
        else:
            span = (end - start).days + 1
            t["average"].set(fmt(expense // span), trn(span, "planned, over {n} day##an average",
                                                       "planned, over {n} days##an average"))

        by_category = totals_by_category(expenses, "expense")
        if by_category:
            category_id, total, _ = by_category[0]
            t["top"].set(self.app.category(category_id).name,
                         f"{fmt(total)} · " + share_text("expense", lang.percent(total / expense)))
        else:
            t["top"].set("–", tr("No expenses"))
        if expenses:
            biggest = max(expenses, key=lambda i: (i.amount, i.day))
            t["largest"].set(fmt(biggest.amount),
                             f"{describe_item(self.app, biggest)[0]} · {fmt_short(biggest.day)}")
        else:
            t["largest"].set("–", tr("No expenses"))
        repeating = sum(i.amount for i in expenses if i.repeating)
        t["repeating"].set(fmt(repeating), share_text("expense", lang.percent(repeating / expense)) + " · "
                           + tr("rent, bills, subscriptions") if expense else tr("Rent, bills, subscriptions"))
        days_with = len({i.day for i in expenses + incomes})
        count = len(expenses) + len(incomes)
        t["count"].set(lang.number(count), trn(days_with, "on {n} day##entries, on so many days",
                                                "on {n} days##entries, on so many days"))

    def _rows(self):
        """(cells, sort keys, item) per entry; CSV gets plain numbers."""
        for item in sorted(self.items, key=lambda i: (i.day, i.kind != "income", -i.amount)):
            title, _ = describe_item(self.app, item)
            category = self.app.category(item.category_id).name
            rule = self.app.rule(item.rule_id) if item.repeating else None
            repeats = describe_rule(rule) if rule else ""
            cells = [fmt_date(item.day), weekday_short(item.day), category, item.note,
                     money.fmt(item.signed, sign=True), repeats]
            keys = [item.day.isoformat(), item.day.weekday(), category, item.note, item.signed, repeats]
            yield cells, keys, item

    def _fill_table(self, today):
        self.table.setSortingEnabled(False)
        rows = list(self._rows())
        self.table.setRowCount(len(rows))
        for r, (cells, keys, item) in enumerate(rows):
            for c, (value, key) in enumerate(zip(cells, keys)):
                cell = _SortItem(value)
                cell.setData(Qt.UserRole, key)
                if c == 0:
                    cell.setData(Qt.UserRole + 1, item)
                if c == 2:
                    cell.setIcon(category_icon(self.app.category(item.category_id).icon).icon())
                if c == 4:
                    cell.setTextAlignment(Qt.AlignRight | Qt.AlignVCenter)
                if item.day > today:
                    cell.setToolTip(tr("Planned"))
                self.table.setItem(r, c, cell)
        self.table.setSortingEnabled(True)
        visible = min(max(len(rows), 1), 14)
        self.table.setFixedHeight(self.table.horizontalHeader().height() + visible * ROW_HEIGHT + 4)

    def _open_row(self, row, _column):
        item = self.table.item(row, 0).data(Qt.UserRole + 1)
        if item is not None:
            self.window.edit_item(item)

    def _export_csv(self):
        start, end = self._range()
        name = f"kaiji {start.isoformat()}_{end.isoformat()}.csv"
        path, _ = QFileDialog.getSaveFileName(self, tr("Export CSV"), name, "CSV (*.csv)")
        if not path:
            return
        today = dt.date.today()
        try:
            with open(path, "w", newline="", encoding="utf-8-sig") as f:
                w = csv.writer(f)
                w.writerow([tr("Date"), tr("Type##of an entry: expense or income"), tr("Category"),
                            tr("Amount"), tr("Note##what an entry was"),
                            tr("Repeats##how often an entry comes back"),
                            tr("Planned##above a column that says yes for dates to come")])
                kinds = {"income": tr("Income##one entry"), "expense": tr("Expense##one entry")}
                for cells, _, item in self._rows():
                    w.writerow([item.day.isoformat(), kinds[item.kind], cells[2],
                                money.plain(item.signed), item.note, cells[5],
                                tr("yes##in the column Planned") if item.day > today else ""])
        except OSError as e:
            InfoBar.error(tr("Couldn't save the file"), str(e), duration=7000,
                          position=InfoBarPosition.TOP_RIGHT, parent=self.window)
        else:
            InfoBar.success(tr("Exported"), path, duration=4000,
                            position=InfoBarPosition.TOP_RIGHT, parent=self.window)
