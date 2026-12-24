"""Draw the README's banner, .asset/banner.png: the icon, the name in full and the tagline, on
nothing, so that the page shows through.

    python Kaiji.Windows/tools/make_banner.py FOLDER

Into a folder to look at it in first, as with the screenshots (.claude/skills/readme-pictures
says how they are checked and kept). The icon is the app's own (kaiji_app/icons.py) and the name
the app's own (kaiji_app/name.py). The letters are filled outlines rather than drawn as text:
their edges are smoothed in grays on any PC.

It needs the fonts of Windows (Segoe UI, Microsoft JhengHei), so it runs on Windows, and without
QT_QPA_PLATFORM=offscreen, which doesn't see them. No window opens.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from PySide6.QtCore import Qt  # noqa: E402
from PySide6.QtGui import (  # noqa: E402
    QColor, QFont, QFontDatabase, QFontMetricsF, QGuiApplication, QImage, QPainter, QPainterPath, QTransform)

from kaiji_app import name  # noqa: E402
from kaiji_app.icons import BOTTOM, make_pixmap  # noqa: E402

FILE = "banner.png"
WIDTH, HEIGHT = 1760, 400
LATIN, HAN = "Segoe UI", "Microsoft JhengHei"
NAME = name.CHINESE_NAME
TAGLINE = "Your money, on a calendar that looks ahead."
GREEN = QColor("#1BAF7A")          # the balance line's green: fluent.py, make_screenshots.py
ICON, ICON_LEFT = 304, 36          # the square is 280 of it, in the middle (icons.py leaves an edge)
# Each line: the letters' size in pixels, where it starts, and the line the letters stand on. The
# name starts a little to the left, so that the K's stem is above the tagline's first letter.
NAME_SIZE, NAME_LEFT, NAME_BASE = 168, 392, 224
TAGLINE_SIZE, TAGLINE_LEFT, TAGLINE_BASE = 62.5, 400, 328
CHINESE = 13 / 14                  # Chinese characters fill their square: this much smaller, they are as tall as K


def outline(text, size, left, base):
    """The text as one shape: Latin letters in Segoe UI, Chinese characters in Microsoft JhengHei.
    Laid out at twice the size and halved, since a font's size in pixels is a whole number."""
    path = QPainterPath()
    path.setFillRule(Qt.WindingFill)   # strokes overlap; even-odd would cut holes where they cross
    x, run = 0.0, ""
    for ch in text + "\0":             # the \0 ends the last run
        if run and (ch == "\0" or (ord(ch) < 0x2E80) != (ord(run[0]) < 0x2E80)):
            latin = ord(run[0]) < 0x2E80
            font = QFont(LATIN if latin else HAN)
            font.setBold(True)
            font.setPixelSize(round(size * 2 * (1 if latin else CHINESE)))
            path.addText(x, 0, font, run)
            x += QFontMetricsF(font).horizontalAdvance(run)
            run = ""
        run += ch
    return QTransform.fromTranslate(left, base).scale(0.5, 0.5).map(path)


def draw():
    picture = QImage(WIDTH, HEIGHT, QImage.Format_ARGB32)
    picture.fill(Qt.transparent)
    p = QPainter(picture)
    p.setRenderHint(QPainter.Antialiasing)
    p.drawPixmap(ICON_LEFT, (HEIGHT - ICON) // 2, make_pixmap(ICON))
    p.fillPath(outline(NAME, NAME_SIZE, NAME_LEFT, NAME_BASE), GREEN)
    p.fillPath(outline(TAGLINE, TAGLINE_SIZE, TAGLINE_LEFT, TAGLINE_BASE), BOTTOM)
    p.end()
    return picture


def main(folder):
    QGuiApplication(sys.argv[:1])   # fonts need a GUI application
    missing = [family for family in (LATIN, HAN) if family not in QFontDatabase.families()]
    if missing:
        sys.exit(f"{' and '.join(missing)} isn't available to Qt here: run this on Windows, without QT_QPA_PLATFORM")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, FILE)
    if not draw().save(path, "PNG"):
        sys.exit(f"Couldn't write {path}")
    print(f"Wrote {path}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
