"""Take the README's pictures of Kaiji for Windows, .asset/screenshot-*.png:

    python Kaiji.Windows/tools/make_screenshots.py --out FOLDER
    python Kaiji.Windows/tools/make_screenshots.py --out FOLDER --only today calendar
    python Kaiji.Windows/tools/make_screenshots.py --out FOLDER --language zh-TW

With a language, they are the pictures of the README in that language, .asset/LANGUAGE/.

They are pictures of the app itself, as it is in the working tree: its window, 1320 x 880, with
one page after the other opened in it. So that they come out the same another day:

  - the household in them is made up (sample() below; Kaiji.Mobile/test/sample.dart is the same
    one, for the phone's pictures and tests);
  - today is 2026-10-30, whatever the day is;
  - Kaiji is in dark mode, and in its own green instead of the PC's accent color;
  - its title is the name in full, "KaiJi 開吉", whatever languages the PC has;
  - a pixel of the window is a pixel of the picture, whatever the display's scaling is, and
    text is smoothed in grays, whether or not the PC has ClearType on.

On one PC, two runs give the same pictures to the pixel. Another PC does not: another PySide6
draws some text a pixel wider or narrower, and each PC's own text settings weigh the edges of
letters a little differently. To see what a change did, compare with pictures taken on the same
PC before it, not with those of another PC.

Nothing of the Kaiji on this PC is read or changed: the app gets a data folder of its own, which
is deleted afterwards. No window opens on the desktop.
"""
import argparse
import datetime
import os
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TODAY = (2026, 10, 30)
GREEN = "#1BAF7A"          # the balance line's green, and the icon's: fluent.py, icons.py
# The pictures, in the order they are taken: (the file, the page's key in MainWindow.pages)
SCENES = {
    "today": ("screenshot-today.png", "today"),
    "calendar": ("screenshot-calendar.png", "calendar"),
    "statistics": ("screenshot-statistics.png", "stats"),
    "repeating": ("screenshot-repeating.png", "repeating"),
    "estimator": ("screenshot-estimator.png", "estimator"),
}
CALENDAR_DAY = (2026, 10, 28)   # the day selected in the calendar's picture: an installment's


def hold_today():
    """Makes datetime.date.today() answer TODAY, for all of the app."""
    real = datetime.date

    class AnyDate(type):
        def __instancecheck__(cls, value):       # a date from Qt or SQLite is still a date
            return isinstance(value, real)

    class Day(real, metaclass=AnyDate):
        @classmethod
        def today(cls):
            return cls(*TODAY)

    datetime.date = Day


def hold_language(language):
    """Makes the app speak this language, and its titles say its name in full, as they do where
    Chinese is read, whatever languages this PC has."""
    from kaiji_app import lang, name
    name.device = lambda: (["zh-TW"], "TW")
    lang.use(language)


# What the household writes in another language: the notes of sample(), by their English
NOTES = {"zh-TW": {"Salary": "薪水", "Rent": "房租", "Phone bill": "電話費", "Insurance": "保險費",
                   "Laptop": "筆電", "Lunch": "午餐", "Coffee": "咖啡", "MRT": "捷運", "Groceries": "買菜",
                   "Dinner with friends": "朋友聚餐", "Shoe refund": "退鞋款", "Train to Tainan": "台南車票"}}


def translate(store, language):
    """The notes of the household in its own language; Kaiji.Mobile/tools/screenshots.dart has the
    same ones."""
    for table in ("entries", "rules"):
        store.db.executemany(f"UPDATE {table} SET note = ? WHERE note = ?",
                             [(own, english) for english, own in NOTES.get(language, {}).items()])
    store.db.commit()


def sample(store):
    """A few months of believable data around today: Kaiji.Mobile/test/sample.dart, line for
    line. Change both, or the PC's pictures and the phone's show two households."""
    from kaiji_app.ledger import add_months
    from kaiji_app.store import Plan

    day = datetime.timedelta(days=1)
    now = datetime.date.today()
    first = add_months(now.replace(day=1), -1)
    c = {f"{x.kind}:{x.name}": x.id for x in store.categories()}
    store.set_currency("NT$", 0)
    store.set_plan(Plan(start_balance=3850000, start_date=first, savings_goal=500000, min_balance=1000000))
    store.set_meta("estimate_target", 30000000)

    store.add_rule("income", 4800000, c["income:Salary"], "Salary", "month", 1, datetime.date(2026, 1, 5))
    store.add_rule("expense", 1600000, c["expense:Housing"], "Rent", "month", 1, datetime.date(2026, 1, 1))
    store.add_rule("expense", 59900, c["expense:Bills"], "Phone bill", "month", 1, datetime.date(2026, 1, 20))
    store.add_rule("expense", 39000, c["expense:Entertainment"], "Netflix", "month", 1, datetime.date(2026, 2, 12))
    store.add_rule("expense", 1250000, c["expense:Bills"], "Insurance", "year", 1, add_months(now + 19 * day, -12))
    store.add_rule("expense", 250000, c["expense:Shopping"], "Laptop", "month", 1, add_months(now - 2 * day, -4),
                   times=12)

    # day-to-day spending since the start, the same every run
    seed = 7

    def roll(n):
        nonlocal seed
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        return seed % n

    d = first
    while d <= now:
        store.add_entry(d, "expense", (90 + roll(80)) * 100, c["expense:Food"], "Lunch")
        if roll(3) == 0:
            store.add_entry(d, "expense", 6500, c["expense:Food"], "Coffee")
        if d.isoweekday() <= 5:
            store.add_entry(d, "expense", (30 + roll(30)) * 100, c["expense:Transport"], "MRT")
        if d.isoweekday() == 6:
            store.add_entry(d, "expense", (900 + roll(800)) * 100, c["expense:Food"], "Groceries")
        if roll(13) == 0:
            store.add_entry(d, "expense", (300 + roll(1500)) * 100, c["expense:Shopping"], "Uniqlo")
        if roll(17) == 0:
            store.add_entry(d, "expense", (300 + roll(900)) * 100, c["expense:Social & gifts"], "Dinner with friends")
        d += day
    store.add_entry(now - 9 * day, "income", 128000, c["income:Refunds"], "Shoe refund")
    store.add_entry(now - 15 * day, "expense", 168000, c["expense:Travel"], "Train to Tainan")


def main():
    parser = argparse.ArgumentParser(description="Take the README's pictures of Kaiji for Windows.")
    parser.add_argument("--out", required=True,
                        help="the folder to save them in: one to look at them in, before any replaces the README's")
    parser.add_argument("--only", nargs="+", choices=list(SCENES), metavar="SCENE",
                        help=f"take only these ({', '.join(SCENES)})")
    parser.add_argument("--language", default="en", help="the app's language: en, zh-TW...")
    args = parser.parse_args()

    # Before the app is imported: where it keeps its data, what day it is, what it is called, and
    # a display of 96 dpi without scaling, so that the pictures are the same size and type on any PC.
    data = tempfile.TemporaryDirectory(prefix="kaiji-pictures-")
    os.environ["APPDATA"] = data.name
    os.environ.update(QT_ENABLE_HIGHDPI_SCALING="0", QT_SCALE_FACTOR="1", QT_FONT_DPI="96")
    hold_today()
    sys.path.insert(0, os.path.join(ROOT, "Kaiji.Windows"))
    hold_language(args.language)

    from PySide6.QtCore import QEventLoop, Qt, QTimer
    from PySide6.QtGui import QImage
    from PySide6.QtWidgets import QApplication

    from kaiji_app import fluent, lang
    from kaiji_app.app import Kaiji
    from kaiji_app.config import APP_NAME, DB_PATH, Settings
    from kaiji_app.store import Store

    def wait(milliseconds):
        loop = QEventLoop()
        QTimer.singleShot(milliseconds, loop.quit)
        loop.exec()

    # sample() writes into the database: it must be the temporary one, never this PC's own
    if os.path.commonpath([os.path.realpath(DB_PATH), os.path.realpath(data.name)]) != os.path.realpath(data.name):
        sys.exit(f"The app would keep its data in {DB_PATH}, not in the temporary folder: nothing was done.")

    QApplication.setApplicationName(APP_NAME)
    QApplication.setApplicationDisplayName(lang.app_title())
    qapp = QApplication(sys.argv[:1])
    settings = Settings(theme="dark", accent_color=GREEN, welcomed=True, check_updates=False)
    fluent.setup(qapp, settings)
    store = Store(DB_PATH)
    try:
        sample(store)
        translate(store, args.language)
        window = Kaiji(qapp, settings, store).window
        window.setMicaEffectEnabled(False)               # Mica is the desktop showing through
        window.setAttribute(Qt.WA_DontShowOnScreen)      # laid out and painted, but not on the desktop
        window.show()

        os.makedirs(args.out, exist_ok=True)
        for scene, (file, page) in SCENES.items():
            if args.only and scene not in args.only:
                continue
            window.show_page(page)
            if scene == "calendar":
                window.pages[page].show_day(datetime.date(*CALENDAR_DAY))
            wait(1200)                                   # the page slides in, the charts draw
            # Painted into a picture of this format, text is smoothed in grays. In the formats Qt
            # paints a window in, it is smoothed in colors (ClearType) on a PC that has that on.
            picture = QImage(window.size(), QImage.Format_RGB888)
            picture.fill(Qt.black)
            window.render(picture)
            path = os.path.join(args.out, file)
            if not picture.save(path, "PNG"):
                sys.exit(f"Couldn't write {path}")
            print(f"Wrote {path}")
    finally:
        # closing as the app does stops the thread that watches Windows' light and dark mode
        QTimer.singleShot(0, qapp.quit)
        qapp.exec()
        store.db.close()
        data.cleanup()


if __name__ == "__main__":
    main()
