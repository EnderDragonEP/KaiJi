"""Charts for Today, Statistics and the Estimator, painted with the library's fonts and theme
colors. QtCharts can't round bar ends or draw a snapping crosshair; these follow the data-viz
specs instead: thin marks with 4px rounded data-ends, hairline grids, 2px lines, a legend for two
series, selective direct labels, and every value in a tooltip (and in the Entries table)."""
import html
import math
import types

from PySide6.QtCore import QPoint, QPointF, QRectF, Qt
from PySide6.QtGui import (
    QFont, QFontMetrics, QGuiApplication, QLinearGradient, QPainter, QPainterPath, QPen,
)
from PySide6.QtWidgets import QSizePolicy, QWidget
from qfluentwidgets import ToolTip, getFont, isDarkTheme

from . import fluent, lang, money
from .fluent import color
from .lang import tr, trn
from .ledger import fmt_date, fmt_short, month_short, weekday_short

MAX_BAR = 24                  # bar thickness cap
RADIUS = 4                    # rounded data-end


def nice_ticks(lo, hi, count=4):
    """Round tick values (in cents) covering [lo, hi]: steps of 1, 2 or 5 x 10^n units."""
    if hi <= lo:
        hi = lo + 100
    raw = max((hi - lo) / count, 100 if money.decimals() == 0 else 1)
    magnitude = 10 ** math.floor(math.log10(raw))
    step = next(m * magnitude for m in (1, 2, 5, 10) if m * magnitude >= raw)
    first = math.floor(lo / step) * step
    ticks = [first]
    while ticks[-1] < hi - step * 1e-9:
        ticks.append(ticks[-1] + step)
    return ticks


def column_path(rect, radius):
    """A column rounded at the top (its data end), square at the baseline."""
    r = min(radius, rect.width() / 2, rect.height())
    path = QPainterPath()
    path.moveTo(rect.left(), rect.bottom())
    path.lineTo(rect.left(), rect.top() + r)
    path.arcTo(QRectF(rect.left(), rect.top(), 2 * r, 2 * r), 180, -90)
    path.lineTo(rect.right() - r, rect.top())
    path.arcTo(QRectF(rect.right() - 2 * r, rect.top(), 2 * r, 2 * r), 90, -90)
    path.lineTo(rect.right(), rect.bottom())
    path.closeSubpath()
    return path


def bar_path(rect, radius):
    """A horizontal bar rounded at the right (its data end), square at the baseline."""
    r = min(radius, rect.height() / 2, rect.width())
    path = QPainterPath()
    path.moveTo(rect.left(), rect.top())
    path.lineTo(rect.right() - r, rect.top())
    path.arcTo(QRectF(rect.right() - 2 * r, rect.top(), 2 * r, 2 * r), 90, -90)
    path.lineTo(rect.right(), rect.bottom() - r)
    path.arcTo(QRectF(rect.right() - 2 * r, rect.bottom() - 2 * r, 2 * r, 2 * r), 0, -90)
    path.lineTo(rect.left(), rect.bottom())
    path.closeSubpath()
    return path


def day_title(day):
    """A tooltip's heading: Fri 2026/10/30."""
    return tr("{weekday} {date}##a short weekday and a date: Fri 2026/10/30",
              weekday=weekday_short(day), date=fmt_date(day))


def share_text(key, percent):
    """83% of the income, or of the spending, by the color key of the one that is meant."""
    if key == "income":
        return tr("{percent} of income", percent=percent)
    return tr("{percent} of spending", percent=percent)


def tip_row(key, value, label):
    """A tooltip line: a short stroke in the series color, the value in bold, then its label."""
    return (f"<div><span style='color:{fluent.hex_color(key)}'>━━</span>&nbsp; "
            f"<b>{html.escape(value)}</b>&nbsp; {html.escape(label)}</div>")


def tip_head(text):
    return f"<div style='margin-bottom:3px'>{html.escape(text)}</div>"


def tip_line(text):
    return f"<div>{html.escape(text)}</div>"


class ChartTip:
    """One Fluent tooltip that follows the pointer over a chart."""

    def __init__(self, widget):
        self.widget = widget
        self.tip = None
        self.text = None

    def show(self, text, global_pos):
        if self.tip is None:
            self.tip = ToolTip("", self.widget.window())
            self.tip.setDuration(-1)
        if text != self.text:
            self.text = text
            self.tip.setText(text)
        screen = QGuiApplication.screenAt(global_pos)
        area = screen.availableGeometry() if screen else self.widget.window().geometry()
        x, y = global_pos.x() + 8, global_pos.y() + 4
        if x + self.tip.width() > area.right():
            x = global_pos.x() - self.tip.width() - 4
        y = min(y, area.bottom() - self.tip.height())
        self.tip.move(QPoint(x, y))
        if not self.tip.isVisible():
            self.tip.show()

    def hide(self):
        if self.tip is not None:
            self.tip.hide()
        self.text = None


class Chart(QWidget):
    """Hover tracking, the tooltip, an empty state and the value axis shared by the charts."""

    def __init__(self, empty="", parent=None):
        super().__init__(parent)
        self.setMouseTracking(True)
        self.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Fixed)
        self.empty_text = empty or tr("Nothing to show yet.")
        self.hover = None
        self.tip = ChartTip(self)
        fluent.on_theme_change(self.update)

    def set_hover(self, index, text=None, pos=None):
        if index != self.hover:
            self.hover = index
            self.update()
        if index is None or not text:
            self.tip.hide()
        else:
            self.tip.show(text, pos)

    def leaveEvent(self, e):
        self.set_hover(None)

    def hideEvent(self, e):
        self.tip.hide()
        super().hideEvent(e)

    def painter(self):
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.setRenderHint(QPainter.TextAntialiasing)
        return p

    def paint_empty(self, p):
        p.setFont(getFont(13))
        p.setPen(color("tertiary"))
        p.drawText(QRectF(self.rect()), Qt.AlignCenter, self.empty_text)

    @staticmethod
    def axis_width(ticks):
        fm = QFontMetrics(getFont(12))
        return max(fm.horizontalAdvance(money.compact(t)) for t in ticks) + 10

    @staticmethod
    def paint_value_axis(p, plot, ticks, y_of):
        """Hairline gridlines with compact labels on the left."""
        p.setFont(getFont(12))
        for t in ticks:
            y = round(y_of(t)) + 0.5
            p.setPen(QPen(color("divider"), 1))
            p.drawLine(QPointF(plot.left(), y), QPointF(plot.right(), y))
            p.setPen(color("tertiary"))
            p.drawText(QRectF(0, y - 9, plot.left() - 8, 18), Qt.AlignRight | Qt.AlignVCenter,
                       money.compact(t))

    @staticmethod
    def paint_legend(p, x, y, series):
        """Rect swatches (the marks are bars) with the series names, from (x, y)."""
        p.setFont(getFont(12))
        fm = QFontMetrics(p.font())
        for name, key in series:
            p.setPen(Qt.NoPen)
            p.setBrush(color(key))
            p.drawRoundedRect(QRectF(x, y + 3, 10, 10), 2, 2)
            p.setPen(color("secondary"))
            w = fm.horizontalAdvance(name)
            p.drawText(QRectF(x + 15, y, w + 2, 16), Qt.AlignLeft | Qt.AlignVCenter, name)
            x += 15 + w + 18


class ColumnChart(Chart):
    """Columns per slot (a day or a month) for one or two series from a zero baseline. Planned
    values (after today) are lighter; a dashed line can mark a reference such as the average."""

    def __init__(self, empty="", height=260, parent=None):
        super().__init__(empty, parent)
        self.setFixedHeight(height)
        self.labels, self.titles, self.series, self.planned, self.ref = [], [], [], [], None

    def set_data(self, labels, titles, series, planned=None, ref=None):
        """labels: x-axis text per slot ("" to skip); titles: tooltip heading per slot;
        series: [(name, color key, [cents per slot])]; planned: [bool] per slot;
        ref: (cents, label) for a dashed reference line."""
        self.labels, self.titles, self.series = labels, titles, series
        self.planned = planned or [False] * len(labels)
        self.ref = ref
        self.set_hover(None)
        self.update()

    def _geometry(self):
        top = 30 if len(self.series) > 1 else 10
        peak = max([max(v) for _, _, v in self.series if v] + [self.ref[0] if self.ref else 0])
        ticks = nice_ticks(0, peak)
        plot = QRectF(self.axis_width(ticks), top, 0, 0)
        plot.setRight(self.width() - 4)
        plot.setBottom(self.height() - 26)
        return plot, ticks

    def _empty(self):
        return not self.labels or not any(any(v) for _, _, v in self.series)

    def paintEvent(self, e):
        p = self.painter()
        if self._empty():
            self.paint_empty(p)
            return
        plot, ticks = self._geometry()
        top = ticks[-1]

        def y_of(v):
            return plot.bottom() - v / top * plot.height()

        self.paint_value_axis(p, plot, ticks, y_of)
        if len(self.series) > 1:
            self.paint_legend(p, plot.left(), 0, [(n, k) for n, k, _ in self.series])

        n, count = len(self.labels), len(self.series)
        slot = plot.width() / n
        gap = 2
        width = max(2.0, min(MAX_BAR, (slot * 0.72 - gap * (count - 1)) / count))
        group = width * count + gap * (count - 1)
        for i in range(n):
            x = plot.left() + slot * i + (slot - group) / 2
            if i == self.hover:
                p.setPen(Qt.NoPen)
                p.setBrush(color("hover"))
                p.drawRoundedRect(QRectF(plot.left() + slot * i, plot.top(), slot, plot.height()),
                                  4, 4)
            for s, (_, key, values) in enumerate(self.series):
                v = values[i]
                if v <= 0:
                    continue
                h = max(1.5, v / top * plot.height())
                c = color(key, 0.42 if self.planned[i] else None)
                p.fillPath(column_path(QRectF(x + s * (width + gap), plot.bottom() - h, width, h),
                                       RADIUS), c)
        p.setPen(QPen(color("text", 0.18), 1))           # the baseline, a step above the grid
        base = plot.bottom() + 0.5
        p.drawLine(QPointF(plot.left(), base), QPointF(plot.right(), base))

        if self.ref and self.ref[0] > 0:
            y = y_of(self.ref[0])
            pen = QPen(color("secondary"), 1.2, Qt.CustomDashLine)
            pen.setDashPattern([4, 3])
            p.setPen(pen)
            p.drawLine(QPointF(plot.left(), y), QPointF(plot.right(), y))
            p.setFont(getFont(12))
            fm = QFontMetrics(p.font())
            w = fm.horizontalAdvance(self.ref[1]) + 12
            box = QRectF(plot.right() - w, y - 19, w, 17)
            p.setPen(Qt.NoPen)
            p.setBrush(color("surface", 0.85))
            p.drawRoundedRect(box, 4, 4)
            p.setPen(color("secondary"))
            p.drawText(box, Qt.AlignCenter, self.ref[1])

        # x labels, left to right, each one that doesn't touch the one before
        p.setFont(getFont(12))
        fm = QFontMetrics(p.font())
        p.setPen(color("tertiary"))
        last = -1e9
        for i, text in enumerate(self.labels):
            if not text:
                continue
            w = fm.horizontalAdvance(text)
            left = plot.left() + slot * (i + 0.5) - w / 2
            if left < last + 8:
                continue
            last = left + w
            p.drawText(QRectF(left, plot.bottom() + 4, w + 2, 20), Qt.AlignLeft | Qt.AlignTop, text)

    def mouseMoveEvent(self, e):
        if self._empty():
            return
        plot, _ = self._geometry()
        x = e.position().x()
        if not plot.left() <= x <= plot.right():
            self.set_hover(None)
            return
        i = min(len(self.labels) - 1, int((x - plot.left()) / (plot.width() / len(self.labels))))
        text = tip_head(self.titles[i])
        text += "".join(tip_row(key, money.fmt(values[i]), name) for name, key, values in self.series)
        if self.planned[i]:
            text += tip_line(tr("Planned"))
        self.set_hover(i, text, e.globalPosition().toPoint())


class BarList(Chart):
    """Ranked horizontal bars: icon, name, the bar and its amount with the share at the tip."""

    ROW = 34

    def __init__(self, empty="", parent=None):
        super().__init__(empty, parent)
        self.rows, self.key = [], "expense"
        self.setFixedHeight(self.ROW * 3)

    def set_data(self, rows, key):
        """rows: [(FluentIcon, name, cents, count)], largest first; key: series color, and what
        the rows are a share of ("income" or "expense")."""
        self.rows, self.key = rows, key
        self.setFixedHeight(max(3, len(rows)) * self.ROW + 4)
        self.set_hover(None)
        self.update()

    def _columns(self):
        fm = QFontMetrics(getFont(13))
        name_w = min(170, max(fm.horizontalAdvance(r[1]) for r in self.rows) + 12)
        label_w = max(fm.horizontalAdvance(self._label(r)) for r in self.rows) + 12
        return 26 + name_w, label_w

    def _label(self, row):
        total = sum(r[2] for r in self.rows)
        return f"{money.fmt(row[2])}   {lang.percent(row[2] / total)}" if total else money.fmt(row[2])

    def paintEvent(self, e):
        p = self.painter()
        if not self.rows:
            self.paint_empty(p)
            return
        bar_x, label_w = self._columns()
        span = max(10, self.width() - bar_x - label_w)
        peak = max(r[2] for r in self.rows)
        total = sum(r[2] for r in self.rows)
        fm13 = QFontMetrics(getFont(13))
        for i, (icon, name, cents, _) in enumerate(self.rows):
            y = 2 + i * self.ROW
            row = QRectF(0, y, self.width(), self.ROW)
            if i == self.hover:
                p.setPen(Qt.NoPen)
                p.setBrush(color("hover"))
                p.drawRoundedRect(row, 4, 4)
            icon.render(p, QRectF(4, row.center().y() - 8, 16, 16))
            p.setFont(getFont(13))
            p.setPen(color("text"))
            p.drawText(QRectF(26, y, bar_x - 32, self.ROW), Qt.AlignLeft | Qt.AlignVCenter,
                       fm13.elidedText(name, Qt.ElideRight, int(bar_x - 34)))
            length = max(2.0, cents / peak * span)
            bar = QRectF(bar_x, row.center().y() - 6, length, 12)
            p.fillPath(bar_path(bar, RADIUS), color(self.key))
            p.drawText(QRectF(bar.right() + 8, y, label_w, self.ROW), Qt.AlignLeft | Qt.AlignVCenter,
                       money.fmt(cents))
            amount_w = fm13.horizontalAdvance(money.fmt(cents))
            p.setFont(getFont(12))
            p.setPen(color("secondary"))
            p.drawText(QRectF(bar.right() + 8 + amount_w + 8, y, label_w, self.ROW),
                       Qt.AlignLeft | Qt.AlignVCenter, lang.percent(cents / total) if total else "")

    def mouseMoveEvent(self, e):
        i = int((e.position().y() - 2) // self.ROW)
        if not self.rows or not 0 <= i < len(self.rows):
            self.set_hover(None)
            return
        _, name, cents, count = self.rows[i]
        total = sum(r[2] for r in self.rows)
        text = tip_head(name) + tip_row(self.key, money.fmt(cents),
                                        share_text(self.key, lang.percent(cents / total)))
        text += tip_line(trn(count, "{n} entry", "{n} entries") + " · "
                         + tr("average {amount}##for each entry", amount=money.fmt(cents // count)))
        self.set_hover(i, text, e.globalPosition().toPoint())


class FlowChart(Chart):
    """Where the money came from and where it went (a Sankey diagram): the sources on the left
    flow into the total in the middle, and out of it to the uses on the right. A node is as tall
    as its amount, and its ribbon is a wash of its color. Names and amounts sit beside the nodes;
    the shares are in the tooltip."""

    NODE = 10                     # a node's width
    GAP = 10                      # between two nodes of a column
    ROW = 22                      # the least height a node takes with its label
    THIN = 2                      # the thinnest a node is drawn
    TOP, BOTTOM = 26, 6           # room for the total's label; under the columns
    NAME = 170                    # the widest a name gets before it's cut short
    FLOW = 110                    # the least width of a ribbon: names give way to it

    def __init__(self, empty="", parent=None):
        super().__init__(empty, parent)
        self.sources, self.uses, self.total = [], [], ""
        self.setFixedHeight(140)

    def set_data(self, sources, uses, total):
        """sources, uses: [(name, cents, color key)] from the top down, both adding up to the same
        amount; total: what that amount is called, above the middle node."""
        self.sources = [r for r in sources if r[1] > 0]
        self.uses = [r for r in uses if r[1] > 0]
        self.total = total
        rows = max(len(self.sources), len(self.uses))
        self.setFixedHeight(140 if self._empty() else self.TOP + max(200, rows * 36) + self.BOTTOM)
        self.set_hover(None)
        self.update()

    def _empty(self):
        return not self.sources or not self.uses

    def _layout(self):
        """Where everything is: per side ("source", "use") the nodes, their ribbons and the rows
        their labels are in, and the middle node."""
        fm = QFontMetrics(getFont(13))
        body = self.height() - self.TOP - self.BOTTOM
        amount = max(sum(r[1] for r in self.sources), sum(r[1] for r in self.uses))

        def stack(rows, unit):
            return sum(max(self.ROW, r[1] * unit) for r in rows) + self.GAP * (len(rows) - 1)

        def fits(unit):
            return max(stack(self.sources, unit), stack(self.uses, unit)) <= body + 1e-6

        # the scale (px per cent): the largest at which the fuller column still fits
        unit, over = 0.0, body / amount
        if fits(over):
            unit = over
        else:
            for _ in range(40):
                half = (unit + over) / 2
                unit, over = (half, over) if fits(half) else (unit, half)

        def columns(rows):
            name = min(self.NAME, max(fm.horizontalAdvance(r[0]) for r in rows))
            return name, max(fm.horizontalAdvance(money.fmt(r[1])) for r in rows)

        (name_l, value_l), (name_r, value_r) = columns(self.sources), columns(self.uses)
        room = self.width() - value_l - value_r - 4 * 8 - 3 * self.NODE - 2 * self.FLOW
        if name_l + name_r > room:            # a narrow window: the names are cut short
            share = max(0, room) / (name_l + name_r)
            name_l, name_r = max(40, int(name_l * share)), max(40, int(name_r * share))
        left = name_l + 8 + value_l + 8
        right = self.width() - name_r - 8 - value_r - 8 - self.NODE
        middle = (left + right) / 2

        def column(rows, x):
            y = self.TOP + (body - stack(rows, unit)) / 2
            nodes, slots = [], []
            for _, cents, _ in rows:
                slot, thick = max(self.ROW, cents * unit), max(self.THIN, cents * unit)
                nodes.append(QRectF(x, y + (slot - thick) / 2, self.NODE, thick))
                slots.append((y, slot))
                y += slot + self.GAP
            return nodes, slots

        def ribbon(x0, top0, bottom0, x1, top1, bottom1):
            bend = (x1 - x0) / 2
            path = QPainterPath(QPointF(x0, top0))
            path.cubicTo(QPointF(x0 + bend, top0), QPointF(x1 - bend, top1), QPointF(x1, top1))
            path.lineTo(QPointF(x1, bottom1))
            path.cubicTo(QPointF(x1 - bend, bottom1), QPointF(x0 + bend, bottom0),
                         QPointF(x0, bottom0))
            path.closeSubpath()
            return path

        nodes_l, slots_l = column(self.sources, left)
        nodes_r, slots_r = column(self.uses, right)
        tall = max(sum(n.height() for n in nodes_l), sum(n.height() for n in nodes_r))
        mid = QRectF(middle, self.TOP + (body - tall) / 2, self.NODE, tall)

        def ribbons(nodes, outward):
            """From each node to its stretch of the middle node's face, 2 px of surface between
            neighbours there."""
            y = mid.top() + (tall - sum(n.height() for n in nodes)) / 2
            out = []
            for node in nodes:
                gap = 1 if node.height() >= 5 and len(nodes) > 1 else 0
                a, b = y + gap, y + node.height() - gap
                if outward:
                    out.append(ribbon(mid.right(), a, b, node.left(), node.top(), node.bottom()))
                else:
                    out.append(ribbon(node.right(), node.top(), node.bottom(), mid.left(), a, b))
                y += node.height()
            return out

        def side(rows, nodes, slots, paths, x, name, value, name_first_at):
            return types.SimpleNamespace(
                rows=rows, nodes=nodes, ribbons=paths,
                areas=[QRectF(x, y, name + 8 + value + 8 + self.NODE + 6, h) for y, h in slots],
                names=[QRectF(name_first_at, y, name, h) for y, h in slots],
                values=[QRectF(name_first_at + name + 8, y, value, h) for y, h in slots])

        return types.SimpleNamespace(
            mid=mid, amount=amount,
            source=side(self.sources, nodes_l, slots_l, ribbons(nodes_l, False), 0, name_l,
                        value_l, 0),
            use=side(self.uses, nodes_r, slots_r, ribbons(nodes_r, True), right - 6, name_r,
                     value_r, right + self.NODE + 8))

    def hit(self, pos):
        """What's at a point: ("source", i) or ("use", i) for a node, its label or its ribbon,
        ("total", 0) for the middle node, None for nothing."""
        if self._empty():
            return None
        g = self._layout()
        for name in ("source", "use"):
            for i, area in enumerate(getattr(g, name).areas):
                if area.contains(pos):
                    return name, i
        if g.mid.adjusted(-7, -4, 7, 4).contains(pos):
            return "total", 0
        for name in ("source", "use"):
            for i, path in enumerate(getattr(g, name).ribbons):
                if path.contains(pos):
                    return name, i
        return None

    def paintEvent(self, e):
        p = self.painter()
        if self._empty():
            self.paint_empty(p)
            return
        g = self._layout()
        wash, lifted = (0.30, 0.56) if isDarkTheme() else (0.22, 0.46)
        p.setPen(Qt.NoPen)
        for name in ("source", "use"):
            s = getattr(g, name)
            for i, (path, (_, _, key)) in enumerate(zip(s.ribbons, s.rows)):
                on = self.hover in ((name, i), ("total", 0))
                p.fillPath(path, color(key, lifted if on else wash))
        for name in ("source", "use"):
            s = getattr(g, name)
            fm = QFontMetrics(getFont(13))
            for i, ((label, cents, key), node) in enumerate(zip(s.rows, s.nodes)):
                if self.hover == (name, i):
                    p.setPen(Qt.NoPen)
                    p.setBrush(color("hover"))
                    p.drawRoundedRect(s.areas[i].adjusted(-2 if name == "source" else 0, 0,
                                                          2 if name == "use" else 0, 0), 4, 4)
                p.setPen(Qt.NoPen)
                p.setBrush(color(key))
                p.drawRoundedRect(node, min(2, node.height() / 2), min(2, node.height() / 2))
                p.setFont(getFont(13))
                p.setPen(color("text"))
                align = Qt.AlignRight if name == "source" else Qt.AlignLeft
                p.drawText(s.names[i], align | Qt.AlignVCenter,
                           fm.elidedText(label, Qt.ElideRight, int(s.names[i].width())))
                p.drawText(s.values[i], Qt.AlignRight | Qt.AlignVCenter, money.fmt(cents))
        p.setPen(Qt.NoPen)
        p.setBrush(color("tertiary"))
        p.drawRoundedRect(g.mid, 2, 2)

        # the total, above its node: what it is, then the amount
        name_font, value_font = getFont(12), getFont(12, QFont.DemiBold)
        value = money.fmt(g.amount)
        name_w = QFontMetrics(name_font).horizontalAdvance(self.total + "  ")
        x = g.mid.center().x() - (name_w + QFontMetrics(value_font).horizontalAdvance(value)) / 2
        row = QRectF(x, g.mid.top() - 22, 600, 16)
        p.setPen(Qt.NoPen)
        p.setBrush(color("surface", 0.85))
        p.drawRoundedRect(QRectF(x - 6, row.top() - 1, 2 * (g.mid.center().x() - x) + 12, 18), 4, 4)
        p.setFont(name_font)
        p.setPen(color("secondary"))
        p.drawText(row, Qt.AlignLeft | Qt.AlignVCenter, self.total)
        p.setFont(value_font)
        p.setPen(color("text"))
        p.drawText(row.adjusted(name_w, 0, 0, 0), Qt.AlignLeft | Qt.AlignVCenter, value)

    def tip_text(self, hit):
        """The tooltip for what hit() found: the amount, and its share of the income or of the
        spending."""
        income = sum(c for _, c, key in self.sources if key == "income")
        spending = sum(c for _, c, key in self.uses if key == "expense")
        kind, i = hit
        if kind == "total":
            drawn = sum(c for _, c, key in self.sources if key == "balance")
            saved = sum(c for _, c, key in self.uses if key == "balance")
            text = tip_head(self.total)
            for key, cents, label in (
                    ("income", income, tr("came in##after an amount: NT$5,000 came in")),
                    ("balance", drawn, tr("from your balance##after an amount: NT$5,000 from your balance")),
                    ("expense", spending, tr("went out##after an amount: NT$5,000 went out")),
                    ("balance", saved, tr("left over##after an amount: NT$5,000 left over"))):
                if cents:
                    text += tip_row(key, money.fmt(cents), label)
            return text
        name, cents, key = (self.sources if kind == "source" else self.uses)[i]
        # what came in is a share of the income, and so is what's left of it; what went out is
        # a share of the spending, and so is what the balance paid of it
        of_income = (kind == "source") == (key != "balance")
        whole, part_of = (income, "income") if of_income else (spending, "expense")
        share = math.floor(cents / whole * 100 + 0.5) if whole else 0      # a half goes up, as on the phone
        return tip_head(name) + tip_row(key, money.fmt(cents),
                                        share_text(part_of, tr("{n}%", n=share)) if whole else "")

    def mouseMoveEvent(self, e):
        hit = self.hit(e.position())
        self.set_hover(hit, self.tip_text(hit) if hit else None, e.globalPosition().toPoint())


class BalanceChart(Chart):
    """End-of-day balance: solid up to today, dashed after it (projected), a hairline at today
    and a dashed line at the minimum balance, and at an amount to reach if there's one. A
    crosshair snaps to the nearest day."""

    def __init__(self, empty="", height=260, parent=None):
        super().__init__(empty, parent)
        self.setFixedHeight(height)
        self.days, self.today, self.floor, self.target = [], None, 0, None

    def set_data(self, days, today, floor=0, target=None):
        """days: [ledger.Day] in date order; floor: the minimum balance (0 = none shown);
        target: an amount to reach, always in view (None = none)."""
        self.days, self.today, self.floor, self.target = days, today, floor, target
        self.set_hover(None)
        self.update()

    def _shows_floor(self):
        """The minimum line, unless it's so far below the balance it would flatten the line."""
        values = [d.balance for d in self.days]
        lo, hi = min(values), max(values)
        return bool(self.floor) and self.floor >= lo - (hi - lo) * 0.5

    def _geometry(self):
        values = [d.balance for d in self.days]
        lo, hi = min(values), max(values)
        if self._shows_floor():
            lo, hi = min(lo, self.floor), max(hi, self.floor)
        if self.target is not None:
            lo, hi = min(lo, self.target), max(hi, self.target)
        # some room around the line; a flat one still gets distinct tick labels
        pad = max((hi - lo) * 0.08, max(abs(lo), abs(hi)) * 0.05, 100)
        # and no axis below zero for a balance that never goes there
        ticks = nice_ticks(max(0, lo - pad) if lo >= 0 else lo - pad, hi + pad)
        plot = QRectF(self.axis_width(ticks), 22, 0, 0)
        plot.setRight(self.width() - 12)
        plot.setBottom(self.height() - 26)
        return plot, ticks

    def _today_index(self):
        for i, d in enumerate(self.days):
            if d.day >= self.today:
                return i if d.day == self.today else max(0, i - 1)
        return len(self.days) - 1

    def _empty(self):
        return len(self.days) < 2 or not any(d.items or d.balance for d in self.days)

    def paintEvent(self, e):
        p = self.painter()
        if self._empty():
            self.paint_empty(p)
            return
        plot, ticks = self._geometry()
        lo, hi = ticks[0], ticks[-1]
        n = len(self.days)

        def x_of(i):
            return plot.left() + i / (n - 1) * plot.width()

        def y_of(v):
            return plot.bottom() - (v - lo) / (hi - lo) * plot.height()

        self.paint_value_axis(p, plot, ticks, y_of)
        if lo < 0 < hi:
            p.setPen(QPen(color("secondary"), 1))
            y = round(y_of(0)) + 0.5
            p.drawLine(QPointF(plot.left(), y), QPointF(plot.right(), y))

        # x_of and y_of written out: a long forecast has thousands of days
        left, width, bottom, height, last, span = (plot.left(), plot.width(), plot.bottom(),
                                                   plot.height(), n - 1, hi - lo)
        points = [QPointF(left + i / last * width, bottom - (d.balance - lo) / span * height)
                  for i, d in enumerate(self.days)]
        ti = self._today_index()
        future = self.today is not None and self.days[-1].day > self.today

        # a soft wash under the line, fading out towards the bottom
        area = QPainterPath(QPointF(points[0].x(), plot.bottom()))
        for pt in points:
            area.lineTo(pt)
        area.lineTo(QPointF(points[-1].x(), plot.bottom()))
        area.closeSubpath()
        wash = QLinearGradient(QPointF(0, plot.top()), QPointF(0, plot.bottom()))
        wash.setColorAt(0, color("balance", 0.16))
        wash.setColorAt(1, color("balance", 0.0))
        p.fillPath(area, wash)

        # direct labels: today, the lowest point ahead, the last day. Where they go is worked out
        # before anything is drawn, so that the lines' own labels can keep clear of them.
        marks = [(ti, False)]
        if future:
            low = min(range(ti + 1, n), key=lambda i: (self.days[i].balance, i))
            if self.days[low].balance < self.days[ti].balance and low != n - 1:
                marks.append((low, True))
            marks.append((n - 1, False))
        labels, taken = {}, []
        dots = {i: QRectF(points[i].x() - 7, points[i].y() - 7, 14, 14) for i, _ in marks}
        fm = QFontMetrics(getFont(12, QFont.DemiBold))
        for i, is_low in marks:
            pt = points[i]
            approx = "≈ " if self.today is not None and self.days[i].day > self.today else ""
            text = approx + money.fmt(self.days[i].balance)
            if is_low:
                text = tr("Low {amount}##the lowest point of the balance's line", amount=text)
            w = fm.horizontalAdvance(text) + 8
            box = QRectF(min(max(pt.x() - w / 2, plot.left()), plot.right() - w), pt.y() - 26, w, 18)
            other = QRectF(box.left(), pt.y() + 8, w, 18)
            if box.top() < plot.top():                   # keep clear of the "Today" label
                box, other = other, box
            others = [dot for j, dot in dots.items() if j != i]
            if any(box.intersects(dot) for dot in others):
                # it would cover another point: the other side of its own, if that's free
                if (other.top() < plot.top() or other.bottom() > plot.bottom()
                        or any(other.intersects(dot) for dot in others)):
                    continue
                box = other
            if not any(box.intersects(t) for t in taken):
                taken.append(box)
                labels[i] = (box, Qt.AlignCenter, text)
        busy = taken + list(dots.values())           # where the lines' labels can't go

        if self._shows_floor():
            y = y_of(self.floor)
            pen = QPen(color("critical"), 1.2, Qt.CustomDashLine)
            pen.setDashPattern([4, 3])
            p.setPen(pen)
            p.drawLine(QPointF(plot.left(), y), QPointF(plot.right(), y))
            p.setFont(getFont(12))
            p.setPen(color("critical"))
            text = tr("Minimum {amount}##at a line: the balance to stay above", amount=money.fmt(self.floor))
            w = QFontMetrics(p.font()).horizontalAdvance(text)
            # above the line at its left end; under a dot or a label there, at its right end
            # (clear of the last day's dot), in its middle, or below it
            left, right, middle = plot.left() + 6, plot.right() - w - 10, plot.center().x() - w / 2
            spots = [QRectF(x, top, w, 16) for x, top in ((left, y - 18), (right, y - 18),
                                                          (middle, y - 18), (left, y + 2),
                                                          (right, y + 2))]
            spots = spots[:1] + [b for b in spots[1:] if b.bottom() <= plot.bottom()]
            box = next((b for b in spots if not any(b.intersects(t) for t in busy)), spots[0])
            p.drawText(QRectF(box.left(), box.top(), w + 2, 16), Qt.AlignLeft | Qt.AlignVCenter, text)
            busy.append(box)

        if self.target is not None:       # a reference line: under the balance line, in text gray
            y = y_of(self.target)
            pen = QPen(color("secondary"), 1.2, Qt.CustomDashLine)
            pen.setDashPattern([4, 3])
            p.setPen(pen)
            p.drawLine(QPointF(plot.left(), y), QPointF(plot.right(), y))

        if self.today is not None and self.days[0].day <= self.today <= self.days[-1].day:
            x = round(x_of(ti)) + 0.5
            p.setPen(QPen(color("tertiary"), 1))
            p.drawLine(QPointF(x, plot.top() - 4), QPointF(x, plot.bottom()))
            p.setFont(getFont(12))
            text = tr("Today##the day")
            half = max(22, QFontMetrics(p.font()).horizontalAdvance(text) / 2 + 4)
            x = min(max(x, half), self.width() - half)            # whole, also at the edge
            p.drawText(QRectF(x - 2 * half, 0, 4 * half, 16), Qt.AlignCenter, text)
            busy.append(QRectF(x - half, 0, 2 * half, 16))

        solid = QPen(color("balance"), 2, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin)
        dashed = QPen(color("balance"), 2, Qt.CustomDashLine, Qt.RoundCap, Qt.RoundJoin)
        dashed.setDashPattern([2.5, 2.5])
        p.setBrush(Qt.NoBrush)
        split = ti if future else n - 1
        for pen, part in ((solid, points[:split + 1]), (dashed, points[split:])):
            if len(part) > 1:
                path = QPainterPath(part[0])
                for pt in part[1:]:
                    path.lineTo(pt)
                p.setPen(pen)
                p.drawPath(path)

        p.setFont(getFont(12, QFont.DemiBold))
        for i, _ in marks:
            self._dot(p, points[i])
            if i in labels:
                p.setPen(color("text"))
                p.drawText(*labels[i])

        if self.target is not None:
            self._target_label(p, plot, y_of(self.target), points, busy)

        if self.hover is not None:
            x = round(points[self.hover].x()) + 0.5
            p.setPen(QPen(color("secondary"), 1))
            p.drawLine(QPointF(x, plot.top()), QPointF(x, plot.bottom()))
            self._dot(p, points[self.hover])

        self._x_labels(p, plot, x_of)

    @staticmethod
    def _dot(p, pt):
        p.setPen(QPen(color("surface"), 2))
        p.setBrush(color("balance"))
        p.drawEllipse(pt, 5, 5)

    def _target_text(self):
        return tr("Target {amount}##the balance to reach", amount=money.fmt(self.target))

    def _target_label(self, p, plot, y, points, taken):
        """The target's name and amount at an end of its line (or in its middle), above it or
        below: the first of those places that is clear of the other labels and of the balance
        line."""
        p.setFont(getFont(12))
        text = self._target_text()
        w = QFontMetrics(p.font()).horizontalAdvance(text) + 12
        spots = [QRectF(x, top, w, 17)
                 for x in (plot.left() + 4, plot.right() - w, plot.center().x() - w / 2)
                 for top in (y - 20, y + 3)]
        spots = [b for b in spots if b.top() >= 0 and b.bottom() <= plot.bottom()] or spots
        free = [b for b in spots if not any(b.intersects(t) for t in taken)] or spots
        per_point = plot.width() / (len(points) - 1)

        def crossed(box):
            first = max(0, int((box.left() - plot.left()) / per_point))
            last = min(len(points) - 1, int((box.right() - plot.left()) / per_point) + 1)
            return any(box.top() - 2 <= pt.y() <= box.bottom() + 2 for pt in points[first:last + 1])

        box = next((b for b in free if not crossed(b)), free[0])
        p.setPen(Qt.NoPen)
        p.setBrush(color("surface", 0.85))
        p.drawRoundedRect(box, 4, 4)
        p.setPen(color("secondary"))
        p.drawText(box, Qt.AlignCenter, text)

    def _x_labels(self, p, plot, x_of):
        n = len(self.days)
        p.setFont(getFont(12))
        p.setPen(color("tertiary"))
        if n > 366:           # more than a year: month names alone would repeat
            self._year_labels(p, plot, x_of)
            return
        if n > 75:            # month starts
            picks = [(i, month_short(d.day.month)) for i, d in enumerate(self.days) if d.day.day == 1]
        else:
            step = max(1, round(n / 6))
            picks = [(i, fmt_short(self.days[i].day)) for i in range(0, n, step)]
        fm = QFontMetrics(p.font())
        last = -1e9
        for i, text in picks:
            x = x_of(i)
            w = fm.horizontalAdvance(text)
            left = min(max(x - w / 2, plot.left() - 8), self.width() - w)
            if left < last + 12:
                continue
            last = left + w
            p.drawText(QRectF(left, plot.bottom() + 4, w + 2, 20), Qt.AlignLeft | Qt.AlignTop, text)

    def _year_labels(self, p, plot, x_of):
        """Each January 1st as its year - every 2nd, 5th, 10th... where they'd touch - and, up to
        three years, the months between that fit: every month, or every quarter past 18 months."""
        n = len(self.days)
        fm = QFontMetrics(p.font())
        placed = []

        def put(i, text):
            w = fm.horizontalAdvance(text)
            left = min(max(x_of(i) - w / 2, plot.left() - 8), self.width() - w)
            if any(left < b + 12 and a < left + w + 12 for a, b in placed):
                return
            placed.append((left, left + w))
            p.drawText(QRectF(left, plot.bottom() + 4, w + 2, 20), Qt.AlignLeft | Qt.AlignTop, text)

        starts = [(i, d.day) for i, d in enumerate(self.days) if d.day.day == 1]
        per_year = plot.width() * 365.25 / (n - 1)
        room = fm.horizontalAdvance("2000") + 14
        step = next((s for s in (1, 2, 5, 10, 20, 50) if s * per_year >= room), 100)
        for i, day in starts:
            if day.month == 1 and day.year % step == 0:
                put(i, str(day.year))
        if n <= 1100:
            for i, day in starts:
                if day.month != 1 and (n <= 550 or day.month in (4, 7, 10)):
                    put(i, month_short(day.month))

    def mouseMoveEvent(self, e):
        if self._empty():
            return
        plot, _ = self._geometry()
        x = min(max(e.position().x(), plot.left()), plot.right())
        i = round((x - plot.left()) / plot.width() * (len(self.days) - 1))
        d = self.days[i]
        projected = self.today is not None and d.day > self.today
        text = tip_head(day_title(d.day)
                        + (" · " + tr("projected##a balance worked out for a day ahead") if projected else ""))
        text += tip_row("balance", money.fmt(d.balance), tr("balance at day end##after an amount"))
        if d.income:
            text += tip_row("income", money.fmt(d.income, sign=True), tr("income##after an amount"))
        if d.expense:
            text += tip_row("expense", money.MINUS + money.fmt(d.expense), tr("expenses##after an amount"))
        if self.target is not None:
            text += tip_line(self._target_text())
        self.set_hover(i, text, e.globalPosition().toPoint())
