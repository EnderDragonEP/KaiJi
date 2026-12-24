"""The app window: a QFluentWidgets FluentWindow (frameless, Mica, navigation pane), and the
entry actions every page shares - add, edit, skip and delete, with undo."""
import datetime as dt
import threading

from PySide6.QtCore import QUrl, Signal
from PySide6.QtGui import QDesktopServices, QGuiApplication, QKeySequence, QShortcut
from qfluentwidgets import (
    Action, FluentIcon as FIF, FluentWindow, InfoBar, InfoBarIcon, InfoBarPosition,
    NavigationItemPosition, PushButton, RoundMenu,
)

from . import lang, money, updates
from .config import APP_VERSION
from .dialogs import EntryDialog, WelcomeDialog, confirm
from .icons import make_icon
from .lang import tr
from .ledger import date_number, fmt_date
from .page_calendar import CalendarPage
from .page_estimator import EstimatorPage
from .page_repeating import RepeatingPage
from .page_settings import SettingsPage
from .page_stats import StatisticsPage
from .page_today import TodayPage


def entry_values(source, day=None):
    """Dialog values from an entry, a rule or a ledger item."""
    return {"kind": source.kind, "amount": source.amount, "category_id": source.category_id,
            "note": source.note, "day": day or getattr(source, "day", None),
            "freq": getattr(source, "freq", None), "every": getattr(source, "every", 1),
            "until": getattr(source, "until", None), "times": getattr(source, "times", None)}


class MainWindow(FluentWindow):
    _update_found = Signal(object, bool)     # from the update check's thread: (result, asked)

    def __init__(self, app):
        super().__init__()
        self.app = app
        self.setWindowTitle(lang.app_title())
        self.setWindowIcon(make_icon())
        self.setMicaEffectEnabled(True)            # Windows 11; a plain background elsewhere
        self.navigationInterface.setReturnButtonVisible(False)

        self.pages = {"today": TodayPage(app, self), "calendar": CalendarPage(app, self),
                      "stats": StatisticsPage(app, self), "repeating": RepeatingPage(app, self),
                      "estimator": EstimatorPage(app, self), "settings": SettingsPage(app, self)}
        items = [
            self.addSubInterface(self.pages["today"], FIF.HOME, tr("Today##page")),
            self.addSubInterface(self.pages["calendar"], FIF.CALENDAR, tr("Calendar##page")),
            self.addSubInterface(self.pages["stats"], FIF.PIE_SINGLE, tr("Statistics##page")),
            self.addSubInterface(self.pages["repeating"], FIF.SYNC, tr("Repeating##page")),
            self.addSubInterface(self.pages["estimator"], FIF.MARKET, tr("Estimator##page"))]
        # shown while sync is on; it doesn't open a page
        self.sync_item = self.navigationInterface.addItem(
            "sync", FIF.CLOUD, tr("Sync now"), onClick=self.sync_now, selectable=False,
            position=NavigationItemPosition.BOTTOM)
        items += [self.sync_item,
                  self.addSubInterface(self.pages["settings"], FIF.SETTING, tr("Settings##page"),
                                       NavigationItemPosition.BOTTOM)]
        # beside an item's text there are 44 px for its icon and 23 px to the edge of the pane
        longest = max(item.itemWidget.fontMetrics().horizontalAdvance(item.text()) for item in items)
        self.navigationInterface.setExpandWidth(max(220, longest + 70))
        self.stackedWidget.currentChanged.connect(lambda _: self.current_page().activate())
        QShortcut(QKeySequence.New, self, activated=lambda: self.add_entry())
        QShortcut(QKeySequence.Refresh, self, activated=self.sync_now)          # F5
        app.syncer.changed.connect(self._sync_changed)
        self._sync_changed()
        self._update_found.connect(self._show_update)

        self.resize(1320, 880)
        self.setMinimumSize(1100, 700)
        screen = QGuiApplication.primaryScreen().availableGeometry()
        self.move(screen.center() - self.rect().center())
        self.navigationInterface.expand(useAni=False)      # labels shown, like Windows Settings

    def sync_now(self):
        """A sync round now; how it went shows as an info bar (the Settings page's report)."""
        self.app.syncer.sync(manual=True)

    def _sync_changed(self):
        syncer = self.app.syncer
        self.sync_item.setVisible(syncer.state != "off")
        self.sync_item.setEnabled(not syncer.busy)
        self.sync_item.setToolTip(syncer.describe())

    # ---- another language: a new window takes this one's place (app.set_language)
    def leave(self):
        """This window is about to go: keep what's half-way, and hear nothing more of syncing."""
        self.pages["settings"].leave()
        self.app.syncer.changed.disconnect(self._sync_changed)

    def take_over(self, old):
        """Show this window where the old one is, with the same page open."""
        if old.navigationInterface.panel.isCollapsed():
            panel = self.navigationInterface.panel
            panel.collapse()
            panel.expandAni.setCurrentTime(panel.expandAni.duration())       # at once
        # the page beside the pane from the start: the pane asks for its width only once it's shown
        self.navigationInterface.setFixedWidth(self.navigationInterface.panel.width())
        key = next(k for k, page in old.pages.items() if page is old.current_page())
        self.stackedWidget.setAnimationEnabled(False)
        self.show_page(key)
        self.stackedWidget.setAnimationEnabled(True)
        if old.isMaximized():
            # Windows itself has to know the size to go back to: Qt only tells it as the window shows
            self.setGeometry(old.normalGeometry())
            self.windowHandle().setGeometry(old.normalGeometry())
            self.showMaximized()
        else:
            self.setGeometry(old.geometry())
            self.show()
        if key == "settings":
            self.pages[key].verticalScrollBar().setValue(old.pages[key].verticalScrollBar().value())

    # ---- updates
    def check_updates(self, asked=False):
        """Ask GitHub for the latest release in the background. Asked (Settings → Check for
        updates), every outcome is told; at start-up, only a newer version."""
        def work():
            try:
                result = updates.latest()
            except Exception as e:           # offline, GitHub down, an odd answer
                result = e
            try:
                self._update_found.emit(result, asked)
            except RuntimeError:             # the window is gone: another language, or closing
                pass
        threading.Thread(target=work, daemon=True).start()

    def _show_update(self, result, asked):
        if isinstance(result, Exception):
            if asked:
                self.tell("warning", tr("Couldn't check for updates"),
                          tr("GitHub can't be reached right now. Try again later."))
        elif result and updates.newer(result[0]):
            version, page = result
            self.notice("info", tr("KaiJi {version} is out", version=version),
                        tr("Current: {version}", version=APP_VERSION), -1,
                        tr("Download##button"), lambda: QDesktopServices.openUrl(QUrl(page)))
        elif asked:
            self.tell("success", tr("KaiJi is up to date"),
                      tr("Version {version} is the latest.", version=APP_VERSION))

    def show_page(self, key):
        page = self.pages[key]
        if self.current_page() is page:
            page.activate()
        else:
            self.switchTo(page)                    # activates it through currentChanged

    def current_page(self):
        return self.stackedWidget.currentWidget()

    def show_day(self, day):
        self.show_page("calendar")
        self.pages["calendar"].show_day(day)

    def showEvent(self, event):
        super().showEvent(event)
        self.current_page().activate()

    def tell(self, kind, title, content="", undo=None):
        return self.notice(kind, title, content, 6000 if undo else 4000, tr("Undo"), undo)

    def notice(self, kind, title, content, duration, label=None, action=None):
        """An info bar at the top right, with a button if there's an action. The button goes in
        before the bar shows: the bar takes its place on screen when it shows, at its size then."""
        icon = InfoBarIcon.INFORMATION if kind == "info" else getattr(InfoBarIcon, kind.upper())
        bar = InfoBar(icon, title, content, duration=duration,
                      position=InfoBarPosition.TOP_RIGHT, parent=self)
        if action:
            button = PushButton(label)
            button.clicked.connect(lambda: (action(), bar.close()))
            bar.addWidget(button)
        bar.show()
        return bar

    def default_day(self):
        """New entries go on the day selected in the calendar while it's showing, else today."""
        if self.current_page() is self.pages["calendar"]:
            return self.pages["calendar"].grid.current
        return dt.date.today()

    def welcome(self):
        dialog = WelcomeDialog(self, self.app)
        if dialog.exec():
            dialog.apply()
        self.app.settings.welcomed = True
        self.app.settings.save()

    # ---- entries
    def add_entry(self, day=None, kind="expense", repeat=None, values=None):
        """The dialog for a new entry, filled in with values if any. True if it was added."""
        values = dict(values or {}, freq=repeat or (values or {}).get("freq"))
        dialog = EntryDialog(self, self.app, "new", day or self.default_day(), kind, values)
        if not dialog.exec():
            return False
        self.app.save_entry(dialog.values())
        return True

    def edit_item(self, item):
        """Clicking an entry edits it; a repeating date edits the whole repeating entry."""
        if item.repeating:
            self.edit_rule(item.rule_id)
        else:
            self.edit_entry(item.entry_id)

    def edit_entry(self, entry_id):
        entry = self.app.store.entry(entry_id)
        if entry is None:
            return
        dialog = EntryDialog(self, self.app, "entry", values=entry_values(entry))
        if not dialog.exec():
            return
        if dialog.deleted:
            self.delete_entry(entry_id)
        else:
            self.app.save_entry(dialog.values(), entry_id)

    def edit_rule(self, rule_id, mode="series", day=None):
        """mode: "series" (every date), "later" (from day on) or "date" (only day)."""
        rule = self.app.store.rule(rule_id)
        if rule is None:
            return
        values = entry_values(rule, day or rule.start)
        if mode == "later" and rule.times:
            # from the 5th of 12 times on, 8 are left
            values["times"] = max(1, rule.times - date_number(rule, day) + 1)
        dialog = EntryDialog(self, self.app, mode, values=values)
        if not dialog.exec():
            return
        if dialog.deleted:
            self.delete_rule(rule_id, ask=True)
        elif mode == "series":
            self.app.save_rule(rule_id, dialog.values())
        elif mode == "later":
            self.app.change_from(rule_id, dialog.values())
        else:
            self.app.edit_date(rule_id, day, dialog.values())

    def item_menu(self, item, pos):
        menu = RoundMenu(parent=self)
        if item.repeating:
            r, d = item.rule_id, item.day
            menu.addActions([
                Action(FIF.EDIT, tr("Edit this date only…"),
                       triggered=lambda: self.edit_rule(r, "date", d)),
                Action(FIF.DATE_TIME, tr("Edit this and later dates…"),
                       triggered=lambda: self.edit_rule(r, "later", d)),
                Action(FIF.SYNC, tr("Edit all dates…"), triggered=lambda: self.edit_rule(r)),
            ])
            menu.addSeparator()
            menu.addActions([
                Action(FIF.REMOVE, tr("Skip this date"), triggered=lambda: self.skip(r, d)),
                Action(FIF.PAUSE, tr("Stop after this date"), triggered=lambda: self.stop_after(r, d)),
                Action(FIF.DELETE, tr("Delete all dates…"),
                       triggered=lambda: self.delete_rule(r, ask=True)),
            ])
        else:
            e = item.entry_id
            menu.addActions([
                Action(FIF.EDIT, tr("Edit…"), triggered=lambda: self.edit_entry(e)),
                Action(FIF.COPY, tr("Duplicate…"),
                       triggered=lambda: self.add_entry(item.day, item.kind, values=entry_values(item))),
            ])
            menu.addSeparator()
            menu.addAction(Action(FIF.DELETE, tr("Delete"), triggered=lambda: self.delete_entry(e)))
        menu.exec(pos)

    def delete_entry(self, entry_id):
        entry = self.app.store.entry(entry_id)
        undo = self.app.delete_entry(entry_id)
        self.tell("success", tr("Entry deleted"),
                  f"{entry.note or self.app.category(entry.category_id).name} · "
                  f"{money.fmt(entry.amount)} · {fmt_date(entry.day)}", undo)

    def delete_rule(self, rule_id, ask=False):
        rule = self.app.store.rule(rule_id)
        if rule is None:
            return
        if ask and not confirm(self, tr("Delete this repeating entry?"),
                               tr("Every date it falls on goes, past ones too. To keep the past, use "
                                  "“Stop after this date” on a date in the calendar instead."
                                  "##“Stop after this date” is in the menu of a date")):
            return
        undo = self.app.delete_rule(rule_id)
        self.tell("success", tr("Repeating entry deleted"),
                  rule.note or self.app.category(rule.category_id).name, undo)

    def skip(self, rule_id, day):
        undo = self.app.skip(rule_id, day)
        self.tell("success", tr("Date skipped"),
                  tr("Nothing on {date} for this one.##this repeating entry", date=fmt_date(day)), undo)

    def stop_after(self, rule_id, day):
        undo = self.app.stop_after(rule_id, day)
        self.tell("success", tr("Stopped##a repeating entry, after one of its dates"),
                  tr("The last date is {date}.", date=fmt_date(day)), undo)
