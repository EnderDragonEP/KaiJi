"""Write the Android launcher icons and the in-app logo from the desktop icon
(Kaiji.Windows/kaiji_app/icons.py): python Kaiji.Mobile/tools/make_icons.py"""
import os
import sys

MOBILE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(MOBILE), "Kaiji.Windows"))

from PySide6.QtCore import QRectF, Qt  # noqa: E402
from PySide6.QtGui import QGuiApplication, QPainter, QPixmap  # noqa: E402

from kaiji_app.icons import draw_mark, make_pixmap  # noqa: E402

RES = os.path.join(MOBILE, "android", "app", "src", "main", "res")
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def layer(size, mono=False):
    """The calendar alone on a 108dp adaptive-icon layer, of which launchers show the middle 72dp:
    in its colors, or in white for the monochrome layer that themed icons tint."""
    pm = QPixmap(size, size)
    pm.fill(Qt.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.Antialiasing)
    shown = size * 72 / 108
    draw_mark(p, QRectF((size - shown) / 2, (size - shown) / 2, shown, shown), mono)
    p.end()
    return pm


def save(pm, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pm.save(path, "PNG")
    print("wrote", os.path.relpath(path, MOBILE))


def main():
    QGuiApplication(sys.argv[:1])   # pixmaps need a GUI application
    for name, scale in DENSITIES.items():
        folder = os.path.join(RES, f"mipmap-{name}")
        save(make_pixmap(round(48 * scale)), os.path.join(folder, "ic_launcher.png"))
        save(layer(round(108 * scale)), os.path.join(folder, "ic_launcher_foreground.png"))
        save(layer(round(108 * scale), mono=True), os.path.join(folder, "ic_launcher_monochrome.png"))
    save(make_pixmap(192), os.path.join(MOBILE, "assets", "kaiji.png"))


if __name__ == "__main__":
    main()
