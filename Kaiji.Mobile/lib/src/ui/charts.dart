/// Charts for Today, Statistics and the Estimator, painted to the same specs as the desktop's
/// charts.py: thin marks with 4px rounded data ends, hairline grids, 2px lines, a legend for two
/// series, a few direct labels. On a phone you tap or drag instead of hovering, and the values
/// read out above the chart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../models.dart';
import '../money.dart' as money;
import 'look.dart';

const _maxBar = 24.0;
const _radius = 4.0;
const _barName = 104.0; // the room of a category's name beside its bar
const _margin = 12.0; // room beside a chart, in its card

/// Round tick values (in cents) covering [lo, hi]: steps of 1, 2 or 5 x 10^n units.
List<int> niceTicks(int lo, int hi, [int count = 4]) {
  if (hi <= lo) hi = lo + 100;
  final raw = math.max((hi - lo) / count, money.decimals == 0 ? 100.0 : 1.0);
  final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 5, 10].map((m) => m * magnitude).firstWhere((s) => s >= raw - 1e-9);
  final ticks = <double>[(lo / step).floor() * step];
  while (ticks.last < hi - step * 1e-9) {
    ticks.add(ticks.last + step);
  }
  return [for (final t in ticks) t.round()];
}

Path _dashed(Path source, double dash, double gap) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += dash + gap) {
      out.addPath(metric.extractPath(d, math.min(d + dash, metric.length)), Offset.zero);
    }
  }
  return out;
}

/// The locale is for Chinese, Japanese and Korean, which write some characters differently.
TextPainter _layout(String text, TextStyle style, [TextScaler scaler = TextScaler.noScaling]) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    locale: lang.locale)
  ..layout();

/// A readout's heading: Fri 2026/10/30.
String dayTitle(DateTime d) => tr('{weekday} {date}##a short weekday and a date: Fri 2026/10/30',
    {'weekday': weekdayShort(d.weekday), 'date': fmtDate(d)});

/// 83% of the income, or of the spending, by the color key of the one that is meant.
String shareText(String key, String percent) => key == 'income'
    ? tr('{percent} of income', {'percent': percent})
    : tr('{percent} of spending', {'percent': percent});

/// Colors and text styles the painters need, taken from the theme once per build.
class _Ink {
  _Ink(BuildContext context)
      : axis = Theme.of(context).textTheme.labelSmall!.copyWith(color: tertiaryText(context)),
        label = Theme.of(context).textTheme.labelSmall!.copyWith(
            color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600),
        text = Theme.of(context).textTheme.bodySmall!.copyWith(color: Theme.of(context).colorScheme.onSurface),
        dark = isDark(context),
        grid = Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
        baseline = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.22),
        hover = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
        surface = Theme.of(context).colorScheme.surfaceContainerLow,
        secondary = secondaryText(context),
        critical = Theme.of(context).colorScheme.error,
        income = series(context, 'income'),
        expense = series(context, 'expense'),
        balance = series(context, 'balance');
  final TextStyle axis, label, text;
  final bool dark;
  final Color grid, baseline, hover, surface, secondary, critical, income, expense, balance;

  Color of(String key) => switch (key) { 'income' => income, 'expense' => expense, _ => balance };
}

double _axisWidth(List<int> ticks, TextStyle style) =>
    ticks.map((t) => _layout(money.compact(t), style).width).reduce(math.max) + 8;

void _valueAxis(Canvas canvas, Rect plot, List<int> ticks, double Function(int) yOf, _Ink ink) {
  final grid = Paint()
    ..color = ink.grid
    ..strokeWidth = 1;
  for (final t in ticks) {
    final y = yOf(t).roundToDouble() + 0.5;
    canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    final tp = _layout(money.compact(t), ink.axis);
    tp.paint(canvas, Offset(plot.left - tp.width - 6, y - tp.height / 2));
  }
}

/// Swatch + name per series, above a chart with two of them.
class _Legend extends StatelessWidget {
  const _Legend(this.items);
  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 16, children: [
        for (final (name, c) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 6),
            Text(name, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: secondaryText(context))),
          ]),
      ]);
}

/// The line above a chart: what's selected, or how to select.
class _Readout extends StatelessWidget {
  const _Readout(this.spans, {this.wraps = false});
  final List<InlineSpan> spans;
  final bool wraps; // a sentence too long for a line goes on, where one line would cut a figure off

  /// Two series of values are a line in English, and often more than one in another language.
  static bool longer(int series) => series > 1 && lang.code != 'en';

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: secondaryText(context));
    if (wraps) {
      // two lines' height in the usual case, so the chart under it stays where it is
      return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Text.rich(TextSpan(children: spans), style: style));
    }
    final line = Text.rich(TextSpan(children: spans), maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    // a translation that is too long for the line is written smaller, not cut off
    return SizedBox(
      height: 20,
      child: lang.code == 'en'
          ? line
          : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: line),
    );
  }
}

InlineSpan _value(String text, Color key) => TextSpan(children: [
      WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(width: 12, height: 3, margin: const EdgeInsets.only(right: 4), color: key)),
      TextSpan(text: text, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]);

class _Empty extends StatelessWidget {
  const _Empty(this.text, this.height);
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
      height: height,
      child: Center(child: Text(text, style: TextStyle(color: tertiaryText(context)))));
}

// ---------------------------------------------------------------- columns

/// Columns per slot (a day or a month) for one or two series from a zero baseline. Planned
/// values (after today) are lighter; a dashed line can mark a reference such as the average.
class ColumnChart extends StatefulWidget {
  const ColumnChart({
    super.key,
    required this.labels,
    required this.titles,
    required this.series,
    this.planned,
    this.reference,
    this.height = 200,
    this.empty,
  });
  final List<String> labels; // x-axis text per slot, "" to skip
  final List<String> titles; // readout heading per slot
  final List<(String, String, List<int>)> series; // (name, color key, cents per slot)
  final List<bool>? planned;
  final (int, String)? reference;
  final double height;
  final String? empty; // what it says without data

  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart> {
  int? selected;

  bool get _isEmpty => widget.labels.isEmpty || !widget.series.any((s) => s.$3.any((v) => v > 0));

  void _select(Offset at, double width, Rect Function(Size) plotOf) {
    final plot = plotOf(Size(width, widget.height));
    final i = ((at.dx - plot.left) / (plot.width / widget.labels.length)).floor();
    setState(() => selected = i >= 0 && i < widget.labels.length ? i : null);
  }

  @override
  Widget build(BuildContext context) {
    if (_isEmpty) return _Empty(widget.empty ?? tr('Nothing to show yet.'), widget.height);
    final ink = _Ink(context);
    // what's selected, unless the range changed under it
    final i = selected != null && selected! < widget.labels.length ? selected : null;
    final painter = _ColumnPainter(widget, ink, i);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.series.length > 1) ...[
        _Legend([for (final (name, key, _) in widget.series) (name, ink.of(key))]),
        const SizedBox(height: 6),
      ],
      _Readout(i == null
          ? [TextSpan(text: tr('Tap a column for its amount'))]
          : [
              TextSpan(text: '${widget.titles[i]}   '),
              for (final (name, key, values) in widget.series) ...[
                _value(money.fmt(values[i]), ink.of(key)),
                TextSpan(text: ' $name   '),
              ],
              if (widget.planned?[i] ?? false)
                TextSpan(text: tr('planned##after the amounts of a day or a month to come')),
            ], wraps: _Readout.longer(widget.series.length)),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, box) {
        void pick(Offset at) => _select(at, box.maxWidth, painter.plotOf);
        return GestureDetector(
          onTapDown: (e) => pick(e.localPosition),
          onHorizontalDragUpdate: (e) => pick(e.localPosition),
          child: CustomPaint(size: Size(box.maxWidth, widget.height), painter: painter),
        );
      }),
    ]);
  }
}

class _ColumnPainter extends CustomPainter {
  _ColumnPainter(this.chart, this.ink, this.selected)
      : peak = [
          for (final s in chart.series) ...s.$3,
          if (chart.reference != null) chart.reference!.$1,
        ].reduce(math.max);
  final ColumnChart chart;
  final _Ink ink;
  final int? selected;
  final int peak;

  List<int> get ticks => niceTicks(0, peak);

  Rect plotOf(Size size) => Rect.fromLTRB(_axisWidth(ticks, ink.axis), 4, size.width - 2, size.height - 20);

  @override
  void paint(Canvas canvas, Size size) {
    final ticks = this.ticks, plot = plotOf(size), top = ticks.last;
    double yOf(int v) => plot.bottom - v / top * plot.height;
    _valueAxis(canvas, plot, ticks, yOf, ink);

    final n = chart.labels.length, count = chart.series.length;
    final slot = plot.width / n;
    const gap = 2.0;
    final width = ((slot * 0.72 - gap * (count - 1)) / count).clamp(1.5, _maxBar);
    final group = width * count + gap * (count - 1);
    for (var i = 0; i < n; i++) {
      final x = plot.left + slot * i + (slot - group) / 2;
      if (i == selected) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(plot.left + slot * i, plot.top, slot, plot.height),
                const Radius.circular(4)),
            Paint()..color = ink.hover);
      }
      for (var s = 0; s < count; s++) {
        final (_, key, values) = chart.series[s];
        final v = values[i];
        if (v <= 0) continue;
        final h = math.max(1.5, v / top * plot.height);
        var c = ink.of(key);
        if (chart.planned?[i] ?? false) c = c.withValues(alpha: 0.42);
        final r = math.min(_radius, math.min(width / 2, h));
        canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x + s * (width + gap), plot.bottom - h, width, h),
                topLeft: Radius.circular(r), topRight: Radius.circular(r)),
            Paint()..color = c);
      }
    }
    canvas.drawLine(Offset(plot.left, plot.bottom + 0.5), Offset(plot.right, plot.bottom + 0.5),
        Paint()..color = ink.baseline);

    final ref = chart.reference;
    if (ref != null && ref.$1 > 0) {
      final y = yOf(ref.$1);
      canvas.drawPath(_dashed(Path()..moveTo(plot.left, y)..lineTo(plot.right, y), 4, 3),
          Paint()
            ..color = ink.secondary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
      final tp = _layout(ref.$2, ink.axis.copyWith(color: ink.secondary));
      final box = Rect.fromLTWH(plot.right - tp.width - 8, y - tp.height - 4, tp.width + 8, tp.height + 2);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(4)),
          Paint()..color = ink.surface.withValues(alpha: 0.85));
      tp.paint(canvas, Offset(box.left + 4, box.top + 1));
    }

    var last = -1e9;
    for (var i = 0; i < n; i++) {
      final text = chart.labels[i];
      if (text.isEmpty) continue;
      final tp = _layout(text, ink.axis);
      final left = plot.left + slot * (i + 0.5) - tp.width / 2;
      if (left < last + 6) continue;
      last = left + tp.width;
      tp.paint(canvas, Offset(left, plot.bottom + 4));
    }
  }

  @override
  bool shouldRepaint(_ColumnPainter old) => true;
}

// ---------------------------------------------------------------- ranked bars

/// Ranked horizontal bars: icon, name, the bar and its amount with the share at the tip.
class BarList extends StatelessWidget {
  const BarList({super.key, required this.rows, required this.colorKey, this.empty});
  final List<(String, String, int, int)> rows; // (icon, name, cents, count), largest first
  final String colorKey;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return _Empty(empty ?? tr('Nothing to show yet.'), 84);
    final total = rows.fold(0, (s, r) => s + r.$3);
    final peak = rows.first.$3;
    final style = Theme.of(context).textTheme.bodySmall!;
    // room after the longest bar for the widest amount and a share, at the phone's text size
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text) => _layout(text, style, scaler).width;
    final labelWidth = rows.map((r) => width(money.fmt(r.$3))).reduce(math.max) + width(lang.percent(1)) + 14;
    final color = series(context, colorKey);
    final longest = rows.map((r) => width(r.$2)).reduce(math.max).ceilToDouble();
    return LayoutBuilder(builder: (context, box) {
      final room = box.maxWidth - 18 - 8 - labelWidth; // for the names and the bars
      // the built-in names are longer in some languages: they get what the bars can spare
      final nameWidth =
          lang.code == 'en' ? _barName : math.max(_barName, math.min(longest + 8, math.min(140.0, room - 64)));
      final span = math.max(4.0, room - nameWidth);
      return Column(children: [
        for (final (icon, name, cents, count) in rows)
          Tooltip(
            message: '${trn(count, '{n} entry', '{n} entries')} · '
                '${tr('average {amount}##for each entry', {'amount': money.fmt(cents ~/ count)})}',
            child: SizedBox(
              height: 32,
              child: Row(children: [
                Icon(categoryIcon(icon), size: 18, color: Theme.of(context).colorScheme.onSurface),
                const SizedBox(width: 8),
                SizedBox(
                    width: nameWidth,
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
                Container(
                  width: math.max(2.0, cents / peak * span),
                  height: 12,
                  decoration: BoxDecoration(
                      color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(_radius))),
                ),
                const SizedBox(width: 6),
                Text(money.fmt(cents), style: style),
                const SizedBox(width: 6),
                Text(lang.percent(cents / total), style: style.copyWith(color: secondaryText(context))),
              ]),
            ),
          ),
      ]);
    });
  }
}

// ---------------------------------------------------------------- money flow

const _flowNode = 8.0; // a node's width
const _flowGap = 8.0; // between two nodes of a column
const _flowRow = 32.0; // the least height a node takes with its two lines of label
const _flowThin = 2.0; // the thinnest a node is drawn
const _flowTop = 22.0, _flowBottom = 4.0; // room for the total's label; under the columns
double get _flowName => lang.code == 'en' ? 110 : 140; // the widest a label gets before it's cut short
const _flowMin = 44.0; // the least width of a ribbon: labels give way to it

/// Where the money came from and where it went (a Sankey diagram): the sources on the left flow
/// into the total in the middle, and out of it to the uses on the right. A node is as tall as
/// its amount, and its ribbon is a wash of its color. Names and amounts sit beside the nodes;
/// tap a flow for its share.
class FlowChart extends StatefulWidget {
  const FlowChart({
    super.key,
    required this.sources,
    required this.uses,
    this.total,
    this.empty,
  });
  final List<(String, int, String)> sources, uses; // (name, cents, color key) from the top down
  final String? total; // what the two sides add up to is called, above the middle node: Income
  final String? empty;

  @override
  State<FlowChart> createState() => _FlowChartState();
}

class _FlowChartState extends State<FlowChart> {
  (String, int)? selected; // ('source', i), ('use', i) or ('total', 0)

  @override
  Widget build(BuildContext context) {
    final sources = [for (final r in widget.sources) if (r.$2 > 0) r];
    final uses = [for (final r in widget.uses) if (r.$2 > 0) r];
    if (sources.isEmpty || uses.isEmpty) return _Empty(widget.empty ?? tr('Nothing to show yet.'), 84);
    final ink = _Ink(context), total = widget.total ?? tr('Income');
    // a row more than the labels need, so that the larger amounts have height to show it in
    final height = _flowTop + math.max(180.0, math.max(sources.length, uses.length) * 46.0) + _flowBottom;
    int sum(List<(String, int, String)> rows, String key) =>
        rows.fold(0, (s, r) => r.$3 == key ? s + r.$2 : s);
    final income = sum(sources, 'income'), spending = sum(uses, 'expense');

    // what's selected, unless the data changed under it
    var sel = selected;
    if (sel != null && sel.$1 != 'total' && sel.$2 >= (sel.$1 == 'source' ? sources : uses).length) sel = null;
    final List<InlineSpan> readout;
    if (sel == null) {
      readout = [TextSpan(text: tr('Tap a flow for its share'))];
    } else if (sel.$1 == 'total') {
      final drawn = sum(sources, 'balance'), saved = sum(uses, 'balance');
      readout = [
        TextSpan(text: total),
        for (final (cents, color, what) in [
          (income, ink.income, tr('in##after an amount: NT\$5,000 came in')),
          (drawn, ink.balance, tr('from your balance##after an amount: NT\$5,000 from your balance')),
          (spending, ink.expense, tr('out##after an amount: NT\$5,000 went out')),
          (saved, ink.balance, tr('left##after an amount: NT\$5,000 left over')),
        ])
          if (cents > 0) ...[
            const TextSpan(text: '   '),
            _value(money.fmt(cents), color),
            TextSpan(text: ' $what'),
          ],
      ];
    } else {
      final (name, cents, key) = (sel.$1 == 'source' ? sources : uses)[sel.$2];
      // what came in is a share of the income, and so is what's left of it; what went out is a
      // share of the spending, and so is what the balance paid of it
      final ofIncome = (sel.$1 == 'source') == (key != 'balance');
      final whole = ofIncome ? income : spending;
      readout = [
        TextSpan(text: '$name   '),
        _value(money.fmt(cents), ink.of(key)),
        if (whole > 0)
          TextSpan(text: '   ${shareText(ofIncome ? 'income' : 'expense', lang.percent(cents / whole))}'),
      ];
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Readout(readout, wraps: true),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, box) {
        final layout = _FlowLayout(sources, uses, Size(box.maxWidth, height), ink);
        return GestureDetector(
          onTapDown: (e) => setState(() => selected = layout.hit(e.localPosition)),
          child: CustomPaint(
              size: Size(box.maxWidth, height), painter: _FlowPainter(layout, total, ink, sel)),
        );
      }),
    ]);
  }
}

/// One side of the flow: its rows, nodes, ribbons to the middle, the areas a tap counts in, and
/// each label's two lines with where they go.
class _FlowSide {
  _FlowSide(this.rows, this.nodes, this.ribbons, this.areas, this.labels);
  final List<(String, int, String)> rows;
  final List<Rect> nodes, areas;
  final List<Path> ribbons;
  final List<(TextPainter, Offset, TextPainter, Offset)> labels;
}

/// Where everything is, for the painter and for taps.
class _FlowLayout {
  _FlowLayout(List<(String, int, String)> sources, List<(String, int, String)> uses, this.size, _Ink ink) {
    final body = size.height - _flowTop - _flowBottom;
    int sum(List<(String, int, String)> rows) => rows.fold(0, (s, r) => s + r.$2);
    amount = math.max(sum(sources), sum(uses));
    double stack(List<(String, int, String)> rows, double unit) =>
        rows.fold(0.0, (s, r) => s + math.max(_flowRow, r.$2 * unit)) + _flowGap * (rows.length - 1);
    bool fits(double unit) => math.max(stack(sources, unit), stack(uses, unit)) <= body + 1e-6;

    // the scale (px per cent): the largest at which the fuller column still fits
    var unit = 0.0, over = body / amount;
    if (fits(over)) {
      unit = over;
    } else {
      for (var i = 0; i < 40; i++) {
        final half = (unit + over) / 2;
        if (fits(half)) {
          unit = half;
        } else {
          over = half;
        }
      }
    }

    final amountStyle = ink.text.copyWith(color: ink.secondary);
    double names(List<(String, int, String)> rows) =>
        rows.map((r) => math.min(_flowName, _layout(r.$1, ink.text).width)).reduce(math.max);
    double amounts(List<(String, int, String)> rows) =>
        rows.map((r) => _layout(money.fmt(r.$2), amountStyle).width).reduce(math.max);
    final amountL = amounts(sources), amountR = amounts(uses);
    var labelL = math.max(amountL, names(sources)), labelR = math.max(amountR, names(uses));
    final room = size.width - 2 * 6 - 3 * _flowNode - 2 * _flowMin;
    if (labelL + labelR > room) {
      // a narrow card: the names are cut short, an amount never while the two widest fit
      final spare = room - amountL - amountR, longer = labelL + labelR - amountL - amountR;
      if (spare >= 0 && longer > 0) {
        labelL = amountL + (labelL - amountL) * spare / longer;
        labelR = amountR + (labelR - amountR) * spare / longer;
      } else {
        final share = math.max(0.0, room) / (labelL + labelR);
        labelL = math.max(30.0, labelL * share);
        labelR = math.max(30.0, labelR * share);
      }
    }
    final left = labelL + 6, right = size.width - labelR - 6 - _flowNode;

    (List<Rect>, List<(double, double)>) nodesOf(List<(String, int, String)> rows, double x) {
      var y = _flowTop + (body - stack(rows, unit)) / 2;
      final nodes = <Rect>[], slots = <(double, double)>[];
      for (final r in rows) {
        final slot = math.max(_flowRow, r.$2 * unit), thick = math.max(_flowThin, r.$2 * unit);
        nodes.add(Rect.fromLTWH(x, y + (slot - thick) / 2, _flowNode, thick));
        slots.add((y, slot));
        y += slot + _flowGap;
      }
      return (nodes, slots);
    }

    final (nodesL, slotsL) = nodesOf(sources, left);
    final (nodesR, slotsR) = nodesOf(uses, right);
    double tall(List<Rect> nodes) => nodes.fold(0.0, (s, n) => s + n.height);
    final height = math.max(tall(nodesL), tall(nodesR));
    mid = Rect.fromLTWH((left + right) / 2, _flowTop + (body - height) / 2, _flowNode, height);

    Path ribbon(double x0, double top0, double bottom0, double x1, double top1, double bottom1) {
      final bend = (x1 - x0) / 2;
      return Path()
        ..moveTo(x0, top0)
        ..cubicTo(x0 + bend, top0, x1 - bend, top1, x1, top1)
        ..lineTo(x1, bottom1)
        ..cubicTo(x1 - bend, bottom1, x0 + bend, bottom0, x0, bottom0)
        ..close();
    }

    // from each node to its stretch of the middle node's face, 2 px of surface between neighbours
    List<Path> ribbons(List<Rect> nodes, bool outward) {
      var y = mid.top + (height - tall(nodes)) / 2;
      final out = <Path>[];
      for (final node in nodes) {
        final gap = node.height >= 5 && nodes.length > 1 ? 1.0 : 0.0;
        final a = y + gap, b = y + node.height - gap;
        out.add(outward
            ? ribbon(mid.right, a, b, node.left, node.top, node.bottom)
            : ribbon(node.right, node.top, node.bottom, mid.left, a, b));
        y += node.height;
      }
      return out;
    }

    _FlowSide side(List<(String, int, String)> rows, List<Rect> nodes, List<(double, double)> slots, bool outward,
        double width) {
      final labels = <(TextPainter, Offset, TextPainter, Offset)>[];
      final areas = <Rect>[];
      for (var i = 0; i < rows.length; i++) {
        final name = _fit(rows[i].$1, ink.text, width), value = _fit(money.fmt(rows[i].$2), amountStyle, width);
        final (top, slot) = slots[i];
        final y = top + (slot - name.height - value.height) / 2;
        double x(TextPainter tp) => outward ? right + _flowNode + 6 : left - 6 - tp.width;
        labels.add((name, Offset(x(name), y), value, Offset(x(value), y + name.height)));
        areas.add(outward
            ? Rect.fromLTRB(right - 6, top, size.width, top + slot)
            : Rect.fromLTRB(0, top, left + _flowNode + 6, top + slot));
      }
      return _FlowSide(rows, nodes, ribbons(nodes, outward), areas, labels);
    }

    source = side(sources, nodesL, slotsL, false, labelL);
    use = side(uses, nodesR, slotsR, true, labelR);
  }

  final Size size;
  late final int amount; // what the two sides add up to
  late final Rect mid;
  late final _FlowSide source, use;

  /// What's at a point: ('source', i) or ('use', i) for a node, its label or its ribbon,
  /// ('total', 0) for the middle node, null for nothing.
  (String, int)? hit(Offset at) {
    for (final (name, side) in [('source', source), ('use', use)]) {
      for (var i = 0; i < side.areas.length; i++) {
        if (side.areas[i].contains(at)) return (name, i);
      }
    }
    if (mid.inflate(10).contains(at)) return ('total', 0);
    for (final (name, side) in [('source', source), ('use', use)]) {
      for (var i = 0; i < side.ribbons.length; i++) {
        if (side.ribbons[i].contains(at)) return (name, i);
      }
    }
    return null;
  }
}

/// [text] on one line, cut short with an ellipsis past [width].
TextPainter _fit(String text, TextStyle style, double width) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
    locale: lang.locale)
  ..layout(maxWidth: math.max(8, width));

class _FlowPainter extends CustomPainter {
  _FlowPainter(this.layout, this.total, this.ink, this.selected);
  final _FlowLayout layout;
  final String total;
  final _Ink ink;
  final (String, int)? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final wash = ink.dark ? 0.30 : 0.22, lifted = ink.dark ? 0.56 : 0.46;
    final sides = [('source', layout.source), ('use', layout.use)];
    for (final (name, side) in sides) {
      for (var i = 0; i < side.rows.length; i++) {
        final on = selected == (name, i) || selected == ('total', 0);
        canvas.drawPath(
            side.ribbons[i], Paint()..color = ink.of(side.rows[i].$3).withValues(alpha: on ? lifted : wash));
      }
    }
    for (final (name, side) in sides) {
      for (var i = 0; i < side.rows.length; i++) {
        if (selected == (name, i)) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(side.areas[i], const Radius.circular(4)), Paint()..color = ink.hover);
        }
        final node = side.nodes[i];
        canvas.drawRRect(RRect.fromRectAndRadius(node, Radius.circular(math.min(2, node.height / 2))),
            Paint()..color = ink.of(side.rows[i].$3));
        final (label, at, value, under) = side.labels[i];
        label.paint(canvas, at);
        value.paint(canvas, under);
      }
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(layout.mid, const Radius.circular(2)), Paint()..color = ink.axis.color!);

    // the total, above its node: what it is, then the amount, on a patch of the surface
    final name = _layout('$total  ', ink.axis.copyWith(color: ink.secondary));
    final value = _layout(money.fmt(layout.amount), ink.label);
    final width = name.width + value.width;
    final x = (layout.mid.center.dx - width / 2).clamp(0.0, math.max(0.0, size.width - width)).toDouble();
    // wider than the space between the two columns of nodes, it would cover a row's name there:
    // it goes in the band kept free above the rows instead
    final between = layout.use.nodes.first.left - layout.source.nodes.first.right;
    final y = width + 10 <= between ? layout.mid.top - value.height - 5 : 2.0;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - 5, y - 1, width + 10, value.height + 2), const Radius.circular(4)),
        Paint()..color = ink.surface.withValues(alpha: 0.85));
    name.paint(canvas, Offset(x, y));
    value.paint(canvas, Offset(x + name.width, y));
  }

  @override
  bool shouldRepaint(_FlowPainter old) => true;
}

// ---------------------------------------------------------------- balance

/// End-of-day balance: solid up to today, dashed after it (projected), a hairline at today and
/// a dashed line at the minimum balance, and at an amount to reach if there's one. Drag across
/// it to read any day.
class BalanceChart extends StatefulWidget {
  const BalanceChart(
      {super.key, required this.days, required this.today, this.floor = 0, this.target, this.height = 200});
  final List<DayInfo> days;
  final DateTime today;
  final int floor;
  final int? target; // an amount to reach, always in view
  final double height;

  @override
  State<BalanceChart> createState() => _BalanceChartState();
}

class _BalanceChartState extends State<BalanceChart> {
  int? selected;

  bool get _isEmpty => widget.days.length < 2 || !widget.days.any((d) => d.items.isNotEmpty || d.balance != 0);

  @override
  Widget build(BuildContext context) {
    if (_isEmpty) return _Empty(tr('Nothing to show yet.'), widget.height);
    final ink = _Ink(context);
    // what's selected, unless the range changed under it
    final i = selected != null && selected! < widget.days.length ? selected : null;
    final painter = _BalancePainter(widget, ink, i);
    final d = i != null ? widget.days[i] : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Readout(d == null
          ? [TextSpan(text: tr('Drag across the line to read a day'))]
          : [
              TextSpan(text: '${dayTitle(d.day)}   '),
              _value((d.day.isAfter(widget.today) ? '≈ ' : '') + money.fmt(d.balance), ink.balance),
              if (d.income > 0) TextSpan(text: '   ${money.fmt(d.income, sign: true)}'),
              if (d.expense > 0) TextSpan(text: '   ${money.fmt(-d.expense)}'),
            ]),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, box) {
        void pick(Offset at) {
          final plot = painter.plotOf(Size(box.maxWidth, widget.height));
          final x = at.dx.clamp(plot.left, plot.right);
          setState(() => selected = ((x - plot.left) / plot.width * (widget.days.length - 1)).round());
        }

        return GestureDetector(
          onTapDown: (e) => pick(e.localPosition),
          onHorizontalDragUpdate: (e) => pick(e.localPosition),
          child: CustomPaint(size: Size(box.maxWidth, widget.height), painter: painter),
        );
      }),
    ]);
  }
}

class _BalancePainter extends CustomPainter {
  _BalancePainter(this.chart, this.ink, this.selected);
  final BalanceChart chart;
  final _Ink ink;
  final int? selected;

  List<DayInfo> get days => chart.days;

  bool get showsFloor {
    final values = days.map((d) => d.balance);
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    // unless it's so far below the balance it would flatten the line
    return chart.floor != 0 && chart.floor >= lo - (hi - lo) * 0.5;
  }

  List<int> get ticks {
    final values = days.map((d) => d.balance);
    var lo = values.reduce(math.min), hi = values.reduce(math.max);
    if (showsFloor) {
      lo = math.min(lo, chart.floor);
      hi = math.max(hi, chart.floor);
    }
    if (chart.target case final target?) {
      lo = math.min(lo, target);
      hi = math.max(hi, target);
    }
    // some room around the line; a flat one still gets distinct tick labels
    final pad = [(hi - lo) * 0.08, math.max(lo.abs(), hi.abs()) * 0.05, 100.0].reduce(math.max).round();
    // and no axis below zero for a balance that never goes there
    return niceTicks(lo >= 0 ? math.max(0, lo - pad) : lo - pad, hi + pad);
  }

  Rect plotOf(Size size) => Rect.fromLTRB(_axisWidth(ticks, ink.axis), 18, size.width - 8, size.height - 20);

  int get todayIndex {
    for (var i = 0; i < days.length; i++) {
      if (!days[i].day.isBefore(chart.today)) return days[i].day == chart.today ? i : math.max(0, i - 1);
    }
    return days.length - 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ticks = this.ticks, plot = plotOf(size);
    final lo = ticks.first, hi = ticks.last, n = days.length;
    double xOf(int i) => plot.left + i / (n - 1) * plot.width;
    double yOf(int v) => plot.bottom - (v - lo) / (hi - lo) * plot.height;
    _valueAxis(canvas, plot, ticks, yOf, ink);
    if (lo < 0 && hi > 0) {
      final y = yOf(0).roundToDouble() + 0.5;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), Paint()..color = ink.secondary);
    }

    final points = [for (var i = 0; i < n; i++) Offset(xOf(i), yOf(days[i].balance))];
    final ti = todayIndex;
    final future = days.last.day.isAfter(chart.today);
    // the points that get a dot and a label: today, the lowest point ahead and the last day
    final marks = [(ti, false)];
    if (future) {
      var low = ti + 1;
      for (var i = ti + 1; i < n; i++) {
        if (days[i].balance < days[low].balance) low = i;
      }
      if (days[low].balance < days[ti].balance && low != n - 1) marks.add((low, true));
      marks.add((n - 1, false));
    }
    final dots = [for (final (i, _) in marks) Rect.fromCircle(center: points[i], radius: 6)];

    // a soft wash under the line, fading out towards the bottom
    final area = Path()..moveTo(points.first.dx, plot.bottom);
    for (final p in points) {
      area.lineTo(p.dx, p.dy);
    }
    area
      ..lineTo(points.last.dx, plot.bottom)
      ..close();
    canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [ink.balance.withValues(alpha: 0.18), ink.balance.withValues(alpha: 0)],
          ).createShader(plot));

    Rect? floorLabel;
    if (showsFloor) {
      final y = yOf(chart.floor);
      canvas.drawPath(_dashed(Path()..moveTo(plot.left, y)..lineTo(plot.right, y), 4, 3),
          Paint()
            ..color = ink.critical
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
      final tp = _layout(
          tr('Minimum {amount}##at a line: the balance to stay above', {'amount': money.fmt(chart.floor)}),
          ink.axis.copyWith(color: ink.critical));
      // above the line at its left end; under a dot there, at its right end (clear of the last
      // day's dot) or in its middle
      final spots = [
        for (final x in [plot.left + 4, plot.right - tp.width - 10, plot.center.dx - tp.width / 2])
          Offset(x, y - math.max(15.0, tp.height + 1)) & tp.size, // Korean letters are taller
      ];
      floorLabel = spots.where((b) => !dots.any((d) => d.overlaps(b))).firstOrNull ?? spots.first;
      tp.paint(canvas, floorLabel.topLeft);
    }

    final target = chart.target;
    if (target != null) {
      // a reference line: under the balance line, in text gray
      final y = yOf(target);
      canvas.drawPath(_dashed(Path()..moveTo(plot.left, y)..lineTo(plot.right, y), 4, 3),
          Paint()
            ..color = ink.secondary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
    }

    Rect? todayLabel;
    if (!chart.today.isBefore(days.first.day) && !chart.today.isAfter(days.last.day)) {
      final x = xOf(ti).roundToDouble() + 0.5;
      canvas.drawLine(Offset(x, plot.top - 2), Offset(x, plot.bottom), Paint()..color = ink.axis.color!);
      final tp = _layout(tr('Today##the day'), ink.axis);
      // a longer word than the English one, at an end of the chart, stays in the card's margin
      final left = math.max(-_margin, math.min(x - tp.width / 2, size.width + _margin - tp.width));
      todayLabel = Offset(left, 0) & tp.size;
      tp.paint(canvas, todayLabel.topLeft);
    }

    final line = Paint()
      ..color = ink.balance
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final split = future ? ti : n - 1;
    Path pathOf(List<Offset> part) {
      final p = Path()..moveTo(part.first.dx, part.first.dy);
      for (final o in part.skip(1)) {
        p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    if (split > 0) canvas.drawPath(pathOf(points.sublist(0, split + 1)), line);
    if (split < n - 1) canvas.drawPath(_dashed(pathOf(points.sublist(split)), 5, 5), line);

    // direct labels, each above its dot or below it (the low one below first: the line rises on
    // both sides of it), or left out when neither clears the dots and the other labels
    final taken = [...dots, ?floorLabel];
    for (final (i, lowest) in marks) {
      final p = points[i];
      final amount = (days[i].day.isAfter(chart.today) ? '≈ ' : '') + money.fmt(days[i].balance);
      final tp = _layout(
          lowest ? tr("Low {amount}##the lowest point of the balance's line", {'amount': amount}) : amount, ink.label);
      final left = math.max(plot.left, math.min(p.dx - tp.width / 2, plot.right - tp.width));
      final above = Rect.fromLTWH(left, p.dy - tp.height - 8, tp.width, tp.height);
      final below = Rect.fromLTWH(left, p.dy + 8, tp.width, tp.height);
      final box = (lowest ? [below, above] : [above, below])
          .where((b) => b.top >= plot.top && b.bottom <= plot.bottom && !taken.any((t) => t.overlaps(b)))
          .firstOrNull;
      _dot(canvas, p);
      if (box == null) continue;
      taken.add(box);
      tp.paint(canvas, box.topLeft);
    }

    if (target != null) _targetLabel(canvas, plot, yOf(target), points, [...taken, ?todayLabel]);

    final sel = selected;
    if (sel != null && sel < n) {
      final x = points[sel].dx.roundToDouble() + 0.5;
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), Paint()..color = ink.secondary);
      _dot(canvas, points[sel]);
    }

    // x labels: years past a year (month names alone would repeat), month starts for long
    // spans, a few dates otherwise
    if (n > 366) {
      _yearLabels(canvas, size, plot, xOf);
      return;
    }
    final picks = <(int, String)>[];
    if (n > 75) {
      for (var i = 0; i < n; i++) {
        if (days[i].day.day == 1) picks.add((i, monthShort(days[i].day.month)));
      }
    } else {
      final step = math.max(1, (n / 5).round());
      for (var i = 0; i < n; i += step) {
        picks.add((i, fmtShort(days[i].day)));
      }
    }
    var last = -1e9;
    for (final (i, text) in picks) {
      final tp = _layout(text, ink.axis);
      final left = (xOf(i) - tp.width / 2).clamp(0.0, size.width - tp.width);
      if (left < last + 10) continue;
      last = left + tp.width;
      tp.paint(canvas, Offset(left, plot.bottom + 4));
    }
  }

  /// The target's name and amount at an end of its line (or in its middle), above it or below:
  /// the first of those places that is clear of the other labels and of the balance line.
  void _targetLabel(Canvas canvas, Rect plot, double y, List<Offset> points, List<Rect> taken) {
    final tp = _layout(tr('Target {amount}##the balance to reach', {'amount': money.fmt(chart.target!)}),
        ink.axis.copyWith(color: ink.secondary));
    final w = tp.width + 8, h = tp.height + 2;
    final spots = [
      for (final x in [plot.left + 4, plot.right - w, plot.center.dx - w / 2])
        for (final top in [y - h - 3, y + 3]) Rect.fromLTWH(x, top, w, h),
    ];
    final inside = [for (final b in spots) if (b.top >= 0 && b.bottom <= plot.bottom) b];
    final fits = inside.isEmpty ? spots : inside;
    final free = [for (final b in fits) if (!taken.any((t) => t.overlaps(b))) b];
    final clear = free.isEmpty ? fits : free;
    final perPoint = plot.width / (points.length - 1);
    bool crossed(Rect b) {
      final first = math.max(0, ((b.left - plot.left) / perPoint).floor());
      final last = math.min(points.length - 1, ((b.right - plot.left) / perPoint).floor() + 1);
      for (var i = first; i <= last; i++) {
        if (points[i].dy >= b.top - 2 && points[i].dy <= b.bottom + 2) return true;
      }
      return false;
    }

    final box = clear.where((b) => !crossed(b)).firstOrNull ?? clear.first;
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = ink.surface.withValues(alpha: 0.85));
    tp.paint(canvas, Offset(box.left + 4, box.top + 1));
  }

  /// Each January 1st as its year - every 2nd, 5th, 10th... where they'd touch - and, up to three
  /// years, the months between that fit: every month, or every quarter past 18 months.
  void _yearLabels(Canvas canvas, Size size, Rect plot, double Function(int) xOf) {
    final n = days.length;
    final placed = <(double, double)>[];
    void put(int i, String text) {
      final tp = _layout(text, ink.axis);
      final left = (xOf(i) - tp.width / 2).clamp(0.0, size.width - tp.width);
      if (placed.any((p) => left < p.$2 + 10 && p.$1 < left + tp.width + 10)) return;
      placed.add((left, left + tp.width));
      tp.paint(canvas, Offset(left, plot.bottom + 4));
    }

    final starts = [for (var i = 0; i < n; i++) if (days[i].day.day == 1) i];
    final perYear = plot.width * 365.25 / (n - 1);
    final room = _layout('2000', ink.axis).width + 12;
    final step = const [1, 2, 5, 10, 20, 50].firstWhere((s) => s * perYear >= room, orElse: () => 100);
    for (final i in starts) {
      final day = days[i].day;
      if (day.month == 1 && day.year % step == 0) put(i, '${day.year}');
    }
    if (n <= 1100) {
      for (final i in starts) {
        final month = days[i].day.month;
        if (month != 1 && (n <= 550 || const {4, 7, 10}.contains(month))) put(i, monthShort(month));
      }
    }
  }

  void _dot(Canvas canvas, Offset p) {
    canvas.drawCircle(p, 5, Paint()..color = ink.surface);
    canvas.drawCircle(p, 3.5, Paint()..color = ink.balance);
  }

  @override
  bool shouldRepaint(_BalancePainter old) => true;
}
