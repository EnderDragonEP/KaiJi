"""Settings with QFluentWidgets setting cards; changes apply as soon as they're made."""
import csv
import datetime as dt
import os
from functools import partial

from PySide6.QtCore import QDate, QEvent, Qt, QTimer, QUrl
from PySide6.QtGui import QColor
from PySide6.QtWidgets import QFileDialog, QHBoxLayout, QLabel, QWidget
from qfluentwidgets import (
    BodyLabel, CalendarPicker, ColorDialog, ComboBox, EditableComboBox, ExpandGroupSettingCard,
    FluentIcon as FIF, HyperlinkLabel, IconWidget, InfoBar, InfoBarPosition,
    PushButton, SettingCard, SettingCardGroup, SwitchButton, ToolTipFilter, TransparentToolButton,
    setCustomStyleSheet, themeColor,
)

from . import credentials, lang, money, sync
from .config import APP_DIR, APP_VERSION, BACKUP_DIR, LICENSES_URL, REPO_URL
from .dialogs import (
    CategoryDialog, DeleteCategoryDialog, FirstSyncDialog, SyncDialog, confirm, decimal_choices,
)
from .fluent import AmountEdit, ExpandLayout, Page, category_icon
from .icons import make_icon
from .lang import mark, tr, trn
from .ledger import DAY, WEEKDAY, describe_rule, picker_format
from .store import Plan

THEMES = [("system", mark("Use system setting")), ("light", mark("Light##theme")),
          ("dark", mark("Dark##theme"))]
ACCENTS = [("", mark("Windows accent color")), ("custom", mark("Custom color"))]
BASES = [("income", mark("This month's income")), ("balance", mark("Everything I have"))]


def translated(choices):
    return [(value, tr(text)) for value, text in choices]


def choice_box(choices, current):
    """ComboBox over (value, text)."""
    box = ComboBox()
    for value, text in choices:
        box.addItem(text, userData=value)
    values = [v for v, _ in choices]
    box.setCurrentIndex(values.index(current) if current in values else 0)
    return box


class Card(SettingCard):
    """A SettingCard whose text wraps, in a card that is higher when the text takes many lines."""

    def __init__(self, icon, title, content):
        super().__init__(icon, title, content)
        self.contentLabel.setWordWrap(True)
        self.vBoxLayout.setAlignment(self.contentLabel, Qt.AlignmentFlag(0))
        # in the middle by stretches: aligned there, a layout has no room for a second line
        self.hBoxLayout.setAlignment(self.vBoxLayout, Qt.AlignmentFlag(0))
        self.vBoxLayout.insertStretch(0, 1)
        self.vBoxLayout.addStretch(1)
        self.least = self.height()

    def event(self, e):
        done = super().event(e)
        if e.type() in (QEvent.Resize, QEvent.LayoutRequest):
            width = self.vBoxLayout.geometry().width()          # the layout has had the event first
            height = max(self.least, self.vBoxLayout.heightForWidth(width) + 16) if width else self.least
            if height != self.height():
                self.setFixedHeight(height)
                self.hBoxLayout.setGeometry(self.rect())     # it isn't told while the page is hidden
        return done


def card(icon, title, content, *controls):
    """A Card with the controls on its right."""
    c = Card(icon, title, content)
    # the text takes the free width and wraps only when the controls need the room
    for i in reversed(range(c.hBoxLayout.count())):
        spacer = c.hBoxLayout.itemAt(i).spacerItem()
        if spacer and spacer.expandingDirections() & Qt.Horizontal:
            c.hBoxLayout.takeAt(i)               # the card's own stretch: the text gets that room
    c.hBoxLayout.setStretchFactor(c.vBoxLayout, 1)
    for control in controls:
        c.hBoxLayout.addWidget(control, 0, Qt.AlignRight)
        c.hBoxLayout.addSpacing(8)
    c.hBoxLayout.addSpacing(8)
    return c


def links(c, *pairs):
    """Put (text, url) links after a card's text, on the same line and at the same size."""
    row = QHBoxLayout()
    row.setSpacing(6)
    index = c.vBoxLayout.indexOf(c.contentLabel)
    c.vBoxLayout.removeWidget(c.contentLabel)
    c.contentLabel.setWordWrap(False)
    row.addWidget(c.contentLabel, 0, Qt.AlignVCenter)
    size = "HyperlinkLabel { font-size: 11px; }"     # the card's button rule would make them 14 px
    for i, (text, url) in enumerate(pairs):
        if i:
            dot = QLabel("·", c)
            dot.setObjectName("contentLabel")         # styled like the card's text
            row.addWidget(dot, 0, Qt.AlignVCenter)
        link = HyperlinkLabel(QUrl(url), text, c)
        setCustomStyleSheet(link, size, size)
        row.addWidget(link, 0, Qt.AlignVCenter)
    row.addStretch(1)
    c.vBoxLayout.insertLayout(index, row)
    return c


def tool(icon, tip, slot, enabled=True):
    b = TransparentToolButton(icon)
    b.setToolTip(tip)
    b.installEventFilter(ToolTipFilter(b))
    b.setEnabled(enabled)
    b.clicked.connect(slot)
    return b


class SettingsPage(Page):
    def __init__(self, app, window):
        super().__init__("settings", tr("Settings##page"), layout=False)
        self.app, self.window, self.s = app, window, app.settings
        self._save_timer = QTimer(self, singleShot=True, interval=400)
        self._save_timer.timeout.connect(self.s.save)
        self._currency_timer = QTimer(self, singleShot=True, interval=600)
        self._currency_timer.timeout.connect(self._currency_changed)
        app.qapp.aboutToQuit.connect(self._flush)

        self.groups = ExpandLayout(self.view)
        self.groups.setSpacing(28)
        self.groups.setContentsMargins(36, 0, 36, 36)
        for group in (self._plan(), self._currency(), self._categories(), self._calendar(),
                      self._data(), self._sync(), self._personalization(), self._about()):
            self.groups.addWidget(group)
        app.data_changed.connect(self._data_changed)

    # ---- plumbing
    def _set(self, **fields):
        changed = {k for k, v in fields.items() if getattr(self.s, k) != v}
        for k in changed:
            setattr(self.s, k, fields[k])
        if changed:
            self._save_timer.start()
            self.app.apply_settings(changed)
        return changed

    def _flush(self):
        if self._save_timer.isActive():
            self._save_timer.stop()
            self.s.save()

    def leave(self):
        """Another window is taking this one's place: what was just changed is kept, and this page
        hears nothing more of syncing (the report of a round is told once, by the page that's there)."""
        self._flush()
        if self._currency_timer.isActive():
            self._currency_changed()
        self.app.syncer.changed.disconnect(self._sync_changed)

    def _tell(self, kind, title, content=""):
        getattr(InfoBar, kind)(title, content, duration=4000 if kind != "error" else 7000,
                               position=InfoBarPosition.TOP_RIGHT, parent=self.window)

    def _data_changed(self):
        """Something else changed the plan, the currency or the categories (the first-run
        setup, a restored backup): show what's saved now."""
        self._load_plan()
        symbol, decimals = self.app.store.currency()
        if self.symbol.text() != symbol and not self._currency_timer.isActive():
            self.symbol.setText(symbol)
        self.decimals.blockSignals(True)
        self.decimals.setCurrentIndex(0 if decimals == 0 else 1)
        self.decimals.blockSignals(False)
        for kind in self.category_cards:
            self._fill_categories(kind)

    # ---- plan
    def _plan(self):
        group = SettingCardGroup(tr("Your plan"), self.view)
        self.start_amount = AmountEdit(allow_negative=True)
        self.start_amount.setPlaceholderText(tr("Not set##the starting balance"))
        self.start_date = CalendarPicker()
        self.start_date.setDateFormat(picker_format())
        self.goal = AmountEdit()
        self.floor = AmountEdit()
        for edit in (self.start_amount, self.goal, self.floor):
            edit.setFixedWidth(170)
            edit.editingFinished.connect(self._plan_changed)
        self.start_date.dateChanged.connect(self._plan_changed)
        self.basis = choice_box(translated(BASES), "income")
        self.basis.currentIndexChanged.connect(self._plan_changed)
        self._load_plan()
        group.addSettingCard(card(FIF.FLAG, tr("Starting balance"),
                                  tr("What you had at the start of this day, all accounts together. "
                                     "Every other day's balance is worked out from it."),
                                  self.start_date, self.start_amount))
        group.addSettingCard(card(FIF.PIE_SINGLE,
                                  tr("Left to spend comes from##before a choice: “This month's income” "
                                     "or “Everything I have”"),
                                  tr("This month's income minus its expenses and your savings goal, or "
                                     "everything you have above the minimum below"),
                                  self.basis))
        group.addSettingCard(card(FIF.LEAF, tr("Monthly savings goal"),
                                  tr("Set aside from each month's income and not counted as money to "
                                     "spend"), self.goal))
        group.addSettingCard(card(FIF.VPN, tr("Keep at least##before an amount: the minimum balance"),
                                  tr("KaiJi warns you when your balance is heading below this, and never "
                                     "counts it as money to spend"), self.floor))
        return group

    def _load_plan(self):
        p = self.app.ledger.plan
        for w in (self.start_amount, self.start_date, self.goal, self.floor, self.basis):
            w.blockSignals(True)
        self.start_amount.set_value(p.start_balance if p.start_date else None)
        self.start_date.setDate(QDate(p.start_date or dt.date.today()))
        self.goal.set_value(p.savings_goal or None)
        self.floor.set_value(p.min_balance or None)
        self.basis.setCurrentIndex(0 if p.basis == "income" else 1)
        for w in (self.start_amount, self.start_date, self.goal, self.floor, self.basis):
            w.blockSignals(False)

    def _plan_changed(self, *_):
        edits = (self.start_amount, self.goal, self.floor)
        if not all(e.is_valid() for e in edits):
            return
        has_start = not self.start_amount.is_empty()
        plan = Plan(start_balance=self.start_amount.value() or 0,
                    start_date=self.start_date.getDate().toPython() if has_start else None,
                    savings_goal=self.goal.value() or 0, min_balance=self.floor.value() or 0,
                    basis=self.basis.currentData())
        if plan != self.app.ledger.plan:
            self.app.set_plan(plan)

    # ---- currency
    def _currency(self):
        group = SettingCardGroup(tr("Currency"), self.view)
        symbol, decimals = self.app.store.currency()
        self.symbol = EditableComboBox()
        self.symbol.addItems(money.CURRENCIES if symbol in money.CURRENCIES
                             else [symbol] + money.CURRENCIES)
        self.symbol.setText(symbol)
        self.symbol.setFixedWidth(120)
        self.symbol.currentTextChanged.connect(lambda _: self._currency_timer.start())
        self.decimals = choice_box(decimal_choices(), 0 if decimals == 0 else 2)
        self.decimals.currentIndexChanged.connect(lambda _: self._currency_changed())
        group.addSettingCard(card(FIF.TAG, tr("Currency symbol"),
                                  tr("Shown with every amount"),
                                  self.symbol))
        group.addSettingCard(card(FIF.UNIT, tr("Decimals"),
                                  tr("How amounts are shown; cents you enter are always kept"),
                                  self.decimals))
        return group

    def _currency_changed(self):
        self._currency_timer.stop()
        symbol = self.symbol.text().strip()
        if symbol and (symbol, self.decimals.currentData()) != self.app.store.currency():
            self.app.set_currency(symbol, self.decimals.currentData())

    # ---- categories
    def _categories(self):
        group = SettingCardGroup(tr("Categories"), self.view)
        self.category_cards = {}
        for kind, icon, title, content in (
                ("expense", FIF.SHOPPING_CART, tr("Expense categories"), tr("Where your money goes")),
                ("income", FIF.MARKET, tr("Income categories"), tr("Where your money comes from"))):
            c = ExpandGroupSettingCard(icon, title, content, group)
            self.category_cards[kind] = c
            self._fill_categories(kind)
            group.addSettingCard(c)
        return group

    def _fill_categories(self, kind):
        c = self.category_cards[kind]
        cats = self.app.kind_categories(kind)
        shown = [(cat.id, cat.name, cat.icon) for cat in cats]
        if getattr(c, "shown", None) == shown:
            return                                   # entries changed, the categories didn't
        c.shown = shown
        for w in list(c.widgets):
            c.removeGroupWidget(w)
            w.hide()
            w.deleteLater()
        for i, cat in enumerate(cats):
            c.addGroupWidget(self._category_row(cat, i, len(cats)))
        add = PushButton(FIF.ADD, tr("Add category"))
        add.clicked.connect(lambda: self._add_category(kind))
        w = QWidget()
        box = QHBoxLayout(w)
        box.setContentsMargins(48, 10, 48, 10)
        box.addWidget(add)
        box.addStretch(1)
        c.addGroupWidget(w)

    def _category_row(self, cat, index, count):
        w = QWidget()
        box = QHBoxLayout(w)
        box.setContentsMargins(48, 6, 44, 6)
        box.setSpacing(4)
        icon = IconWidget(category_icon(cat.icon))
        icon.setFixedSize(16, 16)
        box.addWidget(icon)
        box.addSpacing(12)
        box.addWidget(BodyLabel(cat.name))
        box.addStretch(1)
        app = self.app
        box.addWidget(tool(FIF.UP, tr("Move up"), lambda: app.move_category(cat.id, -1), index > 0))
        box.addWidget(tool(FIF.DOWN, tr("Move down"), lambda: app.move_category(cat.id, 1),
                           index < count - 1))
        box.addWidget(tool(FIF.EDIT, tr("Rename or change the icon"), lambda: self._edit_category(cat)))
        box.addWidget(tool(FIF.DELETE, tr("Delete"), lambda: self._delete_category(cat)))
        return w

    def _add_category(self, kind):
        dialog = CategoryDialog(self.window, tr("New expense category") if kind == "expense"
                                else tr("New income category"))
        if dialog.exec():
            self.app.add_category(kind, *dialog.values())

    def _edit_category(self, cat):
        dialog = CategoryDialog(self.window, tr("Edit category"), cat.name, cat.icon)
        if dialog.exec():
            self.app.update_category(cat.id, *dialog.values())

    def _delete_category(self, cat):
        uses = self.app.store.category_uses(cat.id)
        others = [c for c in self.app.kind_categories(cat.kind) if c.id != cat.id]
        if not uses:
            if confirm(self.window, tr("Delete “{name}”?", name=cat.name),
                       tr("No entries use it.##a category")):
                self.app.delete_category(cat.id)
            return
        if not others:
            self._tell("warning", tr("Can't delete the last category"),
                       tr("Add another one first, so its entries have somewhere to go."))
            return
        dialog = DeleteCategoryDialog(self.window, cat, uses, others)
        if dialog.exec():
            self.app.delete_category(cat.id, dialog.move_to())

    # ---- calendar
    def _calendar(self):
        group = SettingCardGroup(tr("Calendar##page"), self.view)
        # a capital first: some languages write weekdays without one inside a sentence
        week = choice_box([(day, tr(WEEKDAY[day]).capitalize()) for day in (0, 6)], self.s.week_start)
        week.currentIndexChanged.connect(lambda _: self._set(week_start=week.currentData()))
        group.addSettingCard(card(FIF.CALENDAR, tr("First day of the week"),
                                  tr("The calendar's first column"), week))
        return group

    # ---- data
    def _data(self):
        group = SettingCardGroup(tr("Your data"), self.view)
        export = PushButton(FIF.DOWNLOAD, tr("Export…"))
        export.clicked.connect(self._export_all)
        group.addSettingCard(card(FIF.DOCUMENT, tr("Export to CSV"),
                                  tr("Every entry, and the dates of repeating entries up to a year "
                                     "ahead, for Excel or another app"), export))
        backup = PushButton(FIF.SAVE, tr("Back up…"))
        backup.clicked.connect(self._backup)
        restore = PushButton(FIF.HISTORY, tr("Restore…"))
        restore.clicked.connect(self._restore)
        group.addSettingCard(card(FIF.SAVE_COPY, tr("Backup"),
                                  tr("Save a copy of all your data, or bring one back. KaiJi also "
                                     "keeps a copy of each of the last 10 days you used it."),
                                  restore, backup))
        folder = PushButton(FIF.FOLDER, tr("Open folder"))
        folder.clicked.connect(lambda: os.startfile(APP_DIR))
        group.addSettingCard(card(FIF.FOLDER, tr("Data folder"), APP_DIR, folder))
        return group

    def _export_all(self):
        today = dt.date.today()
        path, _ = QFileDialog.getSaveFileName(self, tr("Export CSV"), f"kaiji {today.isoformat()}.csv",
                                              "CSV (*.csv)")
        if not path:
            return
        first = self.app.store.first_day() or today
        items = self.app.ledger.items(first, today + 366 * DAY)
        try:
            with open(path, "w", newline="", encoding="utf-8-sig") as f:
                w = csv.writer(f)
                w.writerow([tr("Date"), tr("Type##of an entry: expense or income"), tr("Category"),
                            tr("Amount"), tr("Note##what an entry was"),
                            tr("Repeats##how often an entry comes back"),
                            tr("Planned##above a column that says yes for dates to come")])
                for item in items:
                    rule = self.app.rule(item.rule_id) if item.repeating else None
                    w.writerow([item.day.isoformat(),
                                tr("Income##one entry") if item.kind == "income" else tr("Expense##one entry"),
                                self.app.category(item.category_id).name, money.plain(item.signed),
                                item.note, describe_rule(rule) if rule else "",
                                tr("yes##in the column Planned") if item.day > today else ""])
        except OSError as e:
            self._tell("error", tr("Couldn't save the file"), str(e))
        else:
            self._tell("success", tr("Exported"), trn(len(items), "{n} entry", "{n} entries") + f" · {path}")

    def _backup(self):
        name = f"KaiJi backup {dt.date.today().isoformat()}.db"
        path, _ = QFileDialog.getSaveFileName(self, tr("Back up"), name, tr("KaiJi backup") + " (*.db)")
        if not path:
            return
        try:
            self.app.store.backup_to(path)
        except Exception as e:      # sqlite3 and OS errors alike
            self._tell("error", tr("Couldn't save the backup"), str(e))
        else:
            self._tell("success", tr("Backed up"), path)

    def _restore(self):
        path, _ = QFileDialog.getOpenFileName(self, tr("Restore a backup"), BACKUP_DIR,
                                              tr("KaiJi backup") + " (*.db)")
        if self.s.sync:
            text = tr("Everything in KaiJi now is replaced by the backup. A copy of what's there now goes "
                      "to the backups folder first. Sync is on, so the server and your other devices get "
                      "the backup's data too.")
        else:
            text = tr("Everything in KaiJi now is replaced by the backup. A copy of what's there now goes "
                      "to the backups folder first.")
        if not path or not confirm(self.window, tr("Restore this backup?"), text, tr("Restore")):
            return
        try:
            self.app.restore(path)
        except Exception as e:      # not a Kaiji backup, or unreadable
            self._tell("error", tr("Couldn't restore"), str(e))
        else:
            self._tell("success", tr("Restored"), os.path.basename(path))

    # ---- sync
    def _sync(self):
        group = SettingCardGroup(tr("Sync##noun"), self.view)
        self.sync_setup = PushButton(FIF.EDIT, tr("Set up…"))
        self.sync_setup.clicked.connect(self._setup_sync)
        self.sync_now = PushButton(FIF.SYNC, tr("Sync now"))
        self.sync_now.clicked.connect(lambda: self.app.syncer.sync(manual=True))
        self.sync_off = PushButton(tr("Turn off"))
        self.sync_off.clicked.connect(self._stop_sync)
        self.sync_card = card(FIF.CLOUD, tr("Sync with PostgreSQL"), "", self.sync_off, self.sync_now,
                              self.sync_setup)
        group.addSettingCard(self.sync_card)
        self.app.syncer.changed.connect(self._sync_changed)
        self._sync_changed()
        return group

    def _sync_changed(self):
        syncer = self.app.syncer
        on = syncer.state != "off"
        self.sync_card.setContent(syncer.describe())
        self.sync_setup.setText(tr("Change…##button") if on else tr("Set up…"))
        self.sync_now.setVisible(on)
        self.sync_now.setEnabled(not syncer.busy)
        self.sync_off.setVisible(on)
        if syncer.report:
            self._tell(*syncer.report)
            syncer.report = None

    def _setup_sync(self):
        s = self.s
        dialog = SyncDialog(self.window, s, (credentials.load() or "") if s.sync else "")
        if not dialog.exec():
            return
        v = dialog.values()
        same = s.sync and all(getattr(s, k) == v[k] for k in ("sync_host", "sync_port",
                                                              "sync_database"))
        if same:
            first = None                   # carry on with the same server
        elif dialog.server_empty:
            first = "replace"
        elif not sync.has_own_data(self.app.store.db):
            first = "take"
        else:
            choice = FirstSyncDialog(self.window, v["sync_host"])
            if not choice.exec():
                return
            first = choice.choice()
        self.app.start_sync(v, dialog.password.text(), first)

    def _stop_sync(self):
        if confirm(self.window, tr("Turn off sync?"),
                   tr("KaiJi on this PC keeps its data, and so does the server, but they no longer "
                      "share changes. The saved password is removed."), tr("Turn off")):
            self.app.stop_sync()

    # ---- personalization
    def _personalization(self):
        group = SettingCardGroup(tr("Personalization"), self.view)
        # each language by its own name, whatever the app's is
        language = choice_box([("", tr("Use system setting")), *lang.LANGUAGES.items()], self.s.language)
        # later, not from the box's signal: this page goes, box and all
        language.currentIndexChanged.connect(
            lambda _: QTimer.singleShot(0, partial(self.app.set_language, language.currentData())))
        group.addSettingCard(card(FIF.LANGUAGE, tr("Language"), tr("KaiJi's texts, dates and numbers"),
                                  language))
        mode = choice_box(translated(THEMES), self.s.theme)
        mode.currentIndexChanged.connect(lambda _: self._set(theme=mode.currentData()))
        group.addSettingCard(card(FIF.BRUSH, tr("App theme"), tr("Light or dark, or follow Windows"), mode))
        self.accent = choice_box(translated(ACCENTS), "custom" if self.s.accent_color else "")
        self.pick_color = PushButton(tr("Choose color"))
        self.pick_color.setEnabled(bool(self.s.accent_color))
        self.pick_color.clicked.connect(self._choose_color)
        self.accent.currentIndexChanged.connect(self._accent_changed)
        group.addSettingCard(card(FIF.PALETTE, tr("Accent color"),
                                  tr("Used for buttons, today in the calendar and the progress ring"),
                                  self.pick_color, self.accent))
        return group

    def _accent_changed(self, _):
        custom = self.accent.currentData() == "custom"
        self.pick_color.setEnabled(custom)
        if not custom:
            self._set(accent_color="")
        elif not self.s.accent_color:
            self._choose_color()

    def _choose_color(self):
        dialog = ColorDialog(QColor(self.s.accent_color) if self.s.accent_color else themeColor(),
                             tr("Accent color"), self.window)
        dialog.colorChanged.connect(lambda c: self._set(accent_color=c.name()))
        dialog.exec()
        if not self.s.accent_color:             # cancelled without picking: stay on Windows'
            self.accent.blockSignals(True)
            self.accent.setCurrentIndex(0)
            self.accent.blockSignals(False)
            self.pick_color.setEnabled(False)

    # ---- about
    def _about(self):
        group = SettingCardGroup(tr("About##this app"), self.view)
        welcome = PushButton(tr("Run setup again"))
        welcome.clicked.connect(self.window.welcome)
        check = PushButton(FIF.UPDATE, tr("Check for updates"))
        check.clicked.connect(lambda: self.window.check_updates(asked=True))
        about = card(make_icon(), lang.app_title(), tr("Version {version}", version=APP_VERSION) + "  ·",
                     welcome, check)
        group.addSettingCard(links(about, (tr("View source##source code"), REPO_URL),
                                   (tr("Licenses##of the app and its parts"), LICENSES_URL)))
        self.auto_check = SwitchButton()
        self.auto_check.setChecked(self.s.check_updates)
        self.auto_check.checkedChanged.connect(lambda on: self._set(check_updates=on))
        group.addSettingCard(card(FIF.UPDATE, tr("Check for updates when KaiJi starts"),
                                  tr("KaiJi asks GitHub for the latest release, and only says something "
                                     "when there's a newer one"), self.auto_check))
        return group
