"""The app icon, drawn at runtime: a calendar that looks ahead, on a rounded square in the green of
the balance line. On its page is that line, up to a gold dot for today, and then dots for the days
to come. The phone's icons are drawn by it too (Kaiji.Mobile/tools/make_icons.py)."""
from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import QColor, QIcon, QLinearGradient, QPainter, QPainterPath, QPen, QPixmap

TOP, BOTTOM = QColor("#27c08e"), QColor("#118259")
PAGE, BAND, INK, TODAY = QColor("white"), QColor("#a5e3cb"), QColor("#0f7a53"), QColor("#f7ab00")
# 18 is the title bar's, and 23, 27 and 36 are the same on a display at 125, 150 and 200 %:
# without them Qt shrinks the next larger one, which blurs it.
SIZES = (16, 18, 20, 23, 24, 27, 32, 36, 40, 48, 64, 128, 256)


def draw_mark(p, rect, mono=False):
    """The calendar, on a grid of 100 x 100 over rect. All of it is within 45 of the middle, so
    that no launcher's shape cuts into it. In small sizes its edges are on whole pixels, or they
    would blur; in the smallest, there is less on the page, and it is larger. mono is the calendar
    in white alone, for Android to tint."""
    k = rect.width() / 100
    snap, small = rect.width() < 60, rect.width() < 26
    fit = round if snap else float

    def x(v):
        return fit(rect.left() + v * k)

    def y(v):
        return fit(rect.top() + v * k)

    def fill(path, color, alpha=1.0):
        color = QColor(PAGE if mono else color)
        color.setAlphaF(alpha)
        p.fillPath(path, color)

    def box(left, top, right, bottom, radius):
        path = QPainterPath()
        path.addRoundedRect(QRectF(QPointF(left, top), QPointF(right, bottom)), radius, radius)
        return path

    def at(px, py):                    # a point on the page; mono's has a frame, to keep clear of
        if mono:
            px, py = 50 + (px - 50) * 0.9, py - 2
        return QPointF(rect.left() + px * k, rect.top() + py * k)

    def dot(px, py, r, color, alpha=1.0):
        wide, middle = max(1, fit(2 * r * k)), at(px, py)
        path = QPainterPath()
        path.addEllipse(QRectF(fit(middle.x() - wide / 2), fit(middle.y() - wide / 2), wide, wide))
        fill(path, color, alpha)

    # the page, with a band across its top and two rings: the right half mirrors the left
    left, right = x(17), rect.left() + rect.right() - x(17)
    top, bottom, band = y(24), y(81), y(38)
    page = box(left, top, right, bottom, 10 * k)
    if mono:                           # an outline, or the line on the page would not be seen
        edge = fit(5 * k)
        page -= box(left + edge, band, right - edge, bottom - edge, 4 * k)
    fill(page, PAGE)
    if not mono:
        fill(page & box(left, top, right, band, 0), BAND)
    ring, ring_wide = x(30.5), max(2, fit(7 * k))
    for start in (ring, rect.left() + rect.right() - ring - ring_wide):
        fill(box(start, y(15.5), start + ring_wide, y(31), 0 if snap else ring_wide / 2), PAGE)

    line = QPainterPath(at(28.5, 69.5))
    line.lineTo(at(38.5, 57))
    line.lineTo(at(50, 62.5))
    p.strokePath(line, QPen(PAGE if mono else INK, (10 if small else 7.5) * k, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin))
    if small:
        dot(71, 48, 6, INK)
        dot(50, 63, 12, TODAY)
    else:                              # on whole pixels the dots need a little more room between them
        for px, py, r in ([(63, 53.5, 4.2), (74, 46, 4.2)] if snap else [(62.5, 55, 3.8), (72, 49, 3.8)]):
            dot(px, py, r, INK, 0.75)
        dot(50, 62.5, 8.2, TODAY)


def make_pixmap(size=64):
    pm = QPixmap(size, size)
    pm.fill(Qt.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.Antialiasing)
    rect = QRectF(0, 0, size, size).adjusted(size * 0.04, size * 0.04, -size * 0.04, -size * 0.04)
    gradient = QLinearGradient(QPointF(0, rect.top()), QPointF(0, rect.bottom()))
    gradient.setColorAt(0, TOP)
    gradient.setColorAt(1, BOTTOM)
    p.setPen(Qt.NoPen)
    p.setBrush(gradient)
    radius = size * 0.22
    p.drawRoundedRect(rect, radius, radius)
    draw_mark(p, rect)
    p.end()
    return pm


def make_icon():
    icon = QIcon()
    for size in SIZES:
        icon.addPixmap(make_pixmap(size))
    return icon
