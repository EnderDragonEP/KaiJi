"""KaiJi 開吉: the controller every page talks to (it owns the data and tells the pages when it
changes), and main()."""
import dataclasses
import datetime as dt
import os
import sqlite3
import sys

from PySide6.QtCore import QLockFile, QObject, QTimer, Signal
from PySide6.QtWidgets import QApplication, QMessageBox

from . import credentials, fluent, lang, money, sync
from .config import APP_DIR, APP_NAME, BACKUP_DIR, DB_PATH, LOCK_PATH, Settings
from .icons import make_icon
from .lang import tr
from .ledger import DAY, Ledger, times_before
from .store import Category, Store, category_name


class Kaiji(QObject):
    data_changed = Signal()            # entries, repeating entries, categories or the plan changed
    settings_applied = Signal(object)  # set of changed setting names

    def __init__(self, qapp, settings, store):
        super().__init__()
        self.qapp, self.settings, self.store = qapp, settings, store
        self.ledger = Ledger(store)
        self._categories = self._notes = None
        money.configure(*store.currency())
        self.day = dt.date.today()
        # past midnight, "today" moves: planned entries become real and the views follow
        self.timer = QTimer(self, interval=30_000, timeout=self._tick)
        self.timer.start()
        self.syncer = sync.Syncer(self)
        from .main_window import MainWindow
        self.window = MainWindow(self)

    def _tick(self):
        if dt.date.today() != self.day:
            self.day = dt.date.today()
            self.data_changed.emit()

    # ---- reading
    def categories(self):
        """{id: Category}, with their names as the pages show them (store.category_name)."""
        if self._categories is None:
            self._categories = {c.id: dataclasses.replace(c, name=category_name(c.kind, c.name))
                                for c in self.store.categories()}
        return self._categories

    def category(self, category_id):
        return (self.categories().get(category_id)
                or Category(0, "expense", tr("Uncategorized"), "TAG"))

    def kind_categories(self, kind):
        return [c for c in self.categories().values() if c.kind == kind]

    def rule(self, rule_id):
        return next((r for r in self.ledger.rules if r.id == rule_id), None)

    def notes(self):
        """{note: (kind, category_id)} from recent entries, for completing notes."""
        if self._notes is None:
            self._notes = self.store.recent_notes()
        return self._notes

    # ---- changing
    def changed(self):
        self.ledger.invalidate()
        self._categories = self._notes = None
        self.data_changed.emit()
        self.syncer.soon()

    def remote_changed(self):
        """A sync round brought changes from another device."""
        money.configure(*self.store.currency())
        self.ledger.invalidate()
        self._categories = self._notes = None
        self.data_changed.emit()

    def save_entry(self, v, entry_id=None):
        """Add an entry, or a repeating entry when v["freq"] is set; replaces entry_id if given."""
        s = self.store
        if v["freq"]:
            if entry_id:
                s.delete_entry(entry_id)
            s.add_rule(v["kind"], v["amount"], v["category_id"], v["note"], v["freq"], v["every"],
                       v["day"], v["until"], v.get("times"))
        elif entry_id:
            s.update_entry(entry_id, v["day"], v["kind"], v["amount"], v["category_id"], v["note"])
        else:
            s.add_entry(v["day"], v["kind"], v["amount"], v["category_id"], v["note"])
        self.changed()

    def save_rule(self, rule_id, v):
        """Every date of a repeating entry changes."""
        self.store.update_rule(rule_id, v["kind"], v["amount"], v["category_id"], v["note"],
                               v["freq"], v["every"], v["day"], v["until"], v.get("times"))
        self.changed()

    def change_from(self, rule_id, v):
        """A repeating entry changes from v["day"] on: the old one ends the day before and a new
        one carries on (with the dates the old one skipped from then on, and v["times"] being
        the times left)."""
        rule = self.store.rule(rule_id)
        if v["day"] <= rule.start:
            return self.save_rule(rule_id, v)
        self._end_before(rule, v["day"])
        self.store.add_rule(v["kind"], v["amount"], v["category_id"], v["note"], v["freq"],
                            v["every"], v["day"], v["until"], v.get("times"),
                            skips=[d for d in rule.skips if d >= v["day"]])
        self.changed()

    def edit_date(self, rule_id, day, v):
        """Only one date of a repeating entry changes: it's skipped and an entry takes its place."""
        self.store.skip(rule_id, day)
        self.store.add_entry(v["day"], v["kind"], v["amount"], v["category_id"], v["note"])
        self.changed()

    def skip(self, rule_id, day):
        self.store.skip(rule_id, day)
        self.changed()

        def undo():
            self.store.unskip(rule_id, day)
            self.changed()
        return undo

    def _end_before(self, rule, day):
        """End a repeating entry before day: one that ends after a number of times keeps fewer
        times ("After 4 times" stays truthful), any other ends the day before."""
        until = rule.until if rule.until and rule.until < day else None
        if rule.times:
            self.store.set_rule_end(rule.id, until, times_before(rule, day))
        else:
            self.store.set_rule_end(rule.id, until or day - DAY)

    def stop_after(self, rule_id, day):
        rule = self.store.rule(rule_id)
        self._end_before(rule, day + DAY)
        self.changed()

        def undo():
            self.store.set_rule_end(rule_id, rule.until, rule.times)
            self.changed()
        return undo

    def delete_entry(self, entry_id):
        e = self.store.entry(entry_id)
        self.store.delete_entry(entry_id)
        self.changed()

        def undo():
            self.store.add_entry(e.day, e.kind, e.amount, e.category_id, e.note)
            self.changed()
        return undo

    def delete_rule(self, rule_id):
        r = self.store.rule(rule_id)
        self.store.delete_rule(rule_id)
        self.changed()

        def undo():
            self.store.add_rule(r.kind, r.amount, r.category_id, r.note, r.freq, r.every, r.start,
                                r.until, r.times, skips=r.skips)
            self.changed()
        return undo

    def set_plan(self, plan):
        self.store.set_plan(plan)
        self.changed()

    def set_currency(self, symbol, decimals):
        self.store.set_currency(symbol, decimals)
        money.configure(symbol, decimals)
        self.changed()

    def estimate(self):
        """What the Estimator was left with: (the amount to reach or None, the everyday spending
        per month typed over the average or None, the months the average looks back). Kept with
        the data, so it's in backups and goes to the other devices."""
        def cents(key):
            text = self.store.meta(key) or ""
            return int(text) if text.lstrip("-").isdigit() else None
        return cents("estimate_target"), cents("estimate_spending"), cents("estimate_months") or 3

    def set_estimate(self, target, spending, months):
        """True if any of them changed (the pages have then been told, like after any change)."""
        old, new = self.estimate(), (target, spending, months)
        if new == old:
            return False
        for key, was, value in zip(("estimate_target", "estimate_spending", "estimate_months"),
                                   old, new):
            if value != was:
                self.store.set_meta(key, "" if value is None else value)
        self.changed()
        return True

    def add_category(self, kind, name, icon):
        self.store.add_category(kind, name, icon)
        self.changed()

    def update_category(self, category_id, name, icon):
        # a built-in one whose name was left as it was shown keeps its English name in the data
        for c in self.store.categories():
            if c.id == category_id and name == category_name(c.kind, c.name):
                name = c.name
        self.store.update_category(category_id, name, icon)
        self.changed()

    def move_category(self, category_id, step):
        self.store.move_category(category_id, step)
        self.changed()

    def delete_category(self, category_id, move_to=None):
        self.store.delete_category(category_id, move_to)
        self.changed()

    def keep_copy(self, why):
        """A copy of the database in the backups folder before it's replaced."""
        os.makedirs(BACKUP_DIR, exist_ok=True)
        stamp = dt.datetime.now().strftime("%Y-%m-%d %H%M%S")
        self.store.backup_to(os.path.join(BACKUP_DIR, f"before {why} {stamp}.db"))

    def restore(self, path):
        """Replace everything with a backup, after keeping a copy of what's there now. While
        syncing, the backup replaces the server's data too."""
        self.keep_copy("restore")
        self.syncer.stop()                 # a round under way mustn't write over the restore
        self.store.restore_from(path)
        sync.reset(self.store.db)          # the backup's sync state isn't this device's now
        if self.settings.sync:
            sync.set_state(self.store.db, "first", "replace")
            self.syncer.start()
        money.configure(*self.store.currency())
        self.changed()

    # ---- sync
    def start_sync(self, values, password, first=None):
        """Turn sync on with these settings. first: "take" (this device gets the server's data,
        after keeping a copy of its own), "replace" (the server gets this device's), or None to
        carry on where it was (the same server, a new password say)."""
        if first == "take" and sync.has_own_data(self.store.db):
            self.keep_copy("sync")
        credentials.save(values["sync_user"], password)
        for key, value in values.items():
            setattr(self.settings, key, value)
        self.settings.sync = True
        self.settings.save()
        self.syncer.stop()
        if first:
            sync.reset(self.store.db)
            sync.set_state(self.store.db, "first", first)
        self.syncer.start()

    def stop_sync(self):
        """Back to this PC only; its data stays as it is."""
        self.syncer.stop()
        self.settings.sync = False
        self.settings.save()
        credentials.forget()
        sync.reset(self.store.db)

    def apply_settings(self, keys):
        """React to settings the Settings page just changed."""
        keys = set(keys)
        if "theme" in keys:
            fluent.apply_theme(self.settings.theme)
        if "accent_color" in keys:
            fluent.apply_accent(self.settings.accent_color)
        self.settings_applied.emit(keys)

    def set_language(self, code):
        """Another language (lang.LANGUAGES, or "" for the one of Windows). Every text was put in
        the window when it was made, so it's made again, in the same place and on the same page."""
        from .main_window import MainWindow
        self.settings.language = code
        self.settings.save()
        old = self.window
        old.leave()
        lang.use(code)
        fluent.apply_language()
        QApplication.setApplicationDisplayName(lang.app_title())
        self._categories = None
        self.window = MainWindow(self)
        self.window.take_over(old)
        old.hide()
        old.deleteLater()


def main():
    try:
        # its own taskbar button and icon, not python's, when run with pythonw
        import ctypes
        ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID(APP_NAME)
    except (AttributeError, OSError):
        pass
    settings = Settings.load()
    lang.use(settings.language)
    QApplication.setApplicationName(APP_NAME)
    QApplication.setApplicationDisplayName(lang.app_title())
    qapp = QApplication(sys.argv)
    fluent.setup(qapp, settings)
    qapp.setWindowIcon(make_icon())

    os.makedirs(APP_DIR, exist_ok=True)
    lock = QLockFile(LOCK_PATH)
    if not lock.tryLock(100):
        QMessageBox.information(None, lang.app_title(), tr("KaiJi is already open."))
        return 0
    store = Store(DB_PATH, money.locale_defaults())
    try:
        store.auto_backup(BACKUP_DIR)
    except (OSError, sqlite3.Error):
        pass                      # a missed daily copy shouldn't keep the app from starting

    app = Kaiji(qapp, settings, store)
    if settings.sync:
        app.syncer.start()
    qapp.aboutToQuit.connect(app.syncer.flush)
    app.window.show()
    if settings.check_updates:
        QTimer.singleShot(3000, app.window.check_updates)  # a newer version? (says only if so)
    if not settings.welcomed:
        QTimer.singleShot(500, app.window.welcome)
    return qapp.exec()
