/// Estimator: when your balance reaches an amount, and what a purchase paid in installments does
/// to it. The numbers are estimate.dart's; what's typed here is kept with the data. The
/// desktop's page_estimator.py, for a phone.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../estimate.dart';
import '../ledger.dart';
import '../money.dart' as money;
import 'actions.dart';
import 'charts.dart';
import 'look.dart';
import 'settings_page.dart';
import 'widgets.dart';

const _history = {1: 'Last month', 3: 'Last 3 months', 6: 'Last 6 months', 12: 'Last 12 months'};
const _back = 30; // days before today on the chart
const _ahead = (12, 60, 180); // months on the chart: at least, unreached, at most
const _notAmount = "That isn't an amount.";

class EstimatorPage extends StatefulWidget {
  const EstimatorPage({super.key});

  @override
  State<EstimatorPage> createState() => _EstimatorPageState();
}

class _EstimatorPageState extends State<EstimatorPage> {
  late KaijiState state;
  final target = TextEditingController(), spending = TextEditingController();
  final targetFocus = FocusNode(), spendingFocus = FocusNode();
  // a purchase in installments: tried here, not kept
  final price = TextEditingController(), down = TextEditingController();
  final count = TextEditingController(text: '12'), rate = TextEditingController();
  final name = TextEditingController();
  DateTime? _first; // the first payment's day, once picked: today until then
  bool _loading = false; // the boxes are being filled from what was kept
  final _shown = <TextEditingController, String>{}; // what a box said when last filled in or kept
  late final AppLifecycleListener _leaving;
  // reach() looks up to 40 years ahead: its answers are kept until the data or the day changes
  final _reached = <String, (DateTime?, DateTime?)>{};
  Ledger? _reachedIn;
  DateTime? _reachedOn;

  DateTime get firstPayment => _first ?? today();

  List<TextEditingController> get _boxes => [target, spending, price, down, count, rate, name];

  @override
  void initState() {
    super.initState();
    // typing shows right away; what was typed is kept when the box is left
    for (final box in _boxes) {
      box.addListener(_typed);
    }
    targetFocus.addListener(_left);
    spendingFocus.addListener(_left);
    // a box keeps its cursor when Kaiji is left: what's typed in it is kept then, not lost
    _leaving = AppLifecycleListener(onInactive: _save);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    state = KaijiScope.of(context); // again whenever the data changes: here, or by sync
    _load();
  }

  @override
  void dispose() {
    _leaving.dispose();
    targetFocus.removeListener(_left);
    spendingFocus.removeListener(_left);
    for (final box in _boxes) {
      box.dispose();
    }
    targetFocus.dispose();
    spendingFocus.dispose();
    super.dispose();
  }

  void _typed() {
    if (!_loading) setState(() {});
  }

  /// A box was entered or left: keeping what's there costs nothing when nothing changed.
  void _left() => _save();

  int? _cents(TextEditingController box, {bool negative = false}) =>
      money.tryParse(box.text, allowNegative: negative);

  bool _valid(TextEditingController box, {bool negative = false}) =>
      box.text.trim().isEmpty || _cents(box, negative: negative) != null;

  /// What was kept, into the boxes. One that's being typed in is left alone: it has the cursor,
  /// and no longer says what was last put in it.
  void _load() {
    final (kept, typed, _) = state.estimate;
    _loading = true;
    for (final (box, focus, value, negative) in [
      (target, targetFocus, kept, false),
      (spending, spendingFocus, typed, true),
    ]) {
      if (focus.hasFocus && box.text != (_shown[box] ?? '')) continue;
      if (_cents(box, negative: negative) != value) box.text = value == null ? '' : money.editText(value);
      _shown[box] = box.text;
    }
    _loading = false;
  }

  /// Keep what was typed. A box that doesn't hold an amount changes nothing, and neither does one
  /// that still says what was put in it: what it stands for may have come from another device
  /// since. A calculation turns into its result once its box is left.
  Future<void> _save({int? months}) async {
    var (kept, typed, history) = state.estimate;
    if (_valid(target) && target.text != (_shown[target] ?? '')) {
      kept = _cents(target);
      _shown[target] = target.text;
    }
    if (_valid(spending, negative: true) && spending.text != (_shown[spending] ?? '')) {
      typed = _cents(spending, negative: true);
      _shown[spending] = spending.text;
    }
    await state.setEstimate(kept, typed, months ?? history);
    if (!mounted) return;
    for (final (box, focus, negative) in [(target, targetFocus, false), (spending, spendingFocus, true)]) {
      final cents = _cents(box, negative: negative);
      if (cents != null && !focus.hasFocus && money.isExpression(box.text)) {
        box.text = money.editText(cents);
        _shown[box] = box.text;
      }
    }
  }

  /// [reach], remembered for the data and the day it was worked out from: the page is built again
  /// at every key, and the search can go 40 years ahead.
  (DateTime?, DateTime?) _reach(DateTime now, int goal, int monthly,
      [List<(DateTime, int)> extra = const []]) {
    if (!identical(state.ledger, _reachedIn) || now != _reachedOn || _reached.length > 40) {
      _reached.clear();
      _reachedIn = state.ledger;
      _reachedOn = now;
    }
    final key = '$goal $monthly ${[for (final (day, cents) in extra) '${iso(day)} $cents'].join(' ')}';
    return _reached[key] ??= reach(state.ledger, now, goal, monthly: monthly, extra: extra);
  }

  Future<void> _pickFirst() async {
    final picked = await showDatePicker(
        context: context, initialDate: firstPayment, firstDate: DateTime.utc(2000), lastDate: DateTime.utc(2100));
    if (picked != null) setState(() => _first = dateOf(picked));
  }

  InputDecoration _box(String label, {String? hint, String? error, String? helper, String? prefix, String? suffix}) {
    final beside = TextStyle(color: secondaryText(context)); // the currency and the unit, as elsewhere
    return InputDecoration(
      labelText: label,
      hintText: hint,
      // fainter than what's typed: it's what counts while the box is empty
      hintStyle: TextStyle(color: secondaryText(context).withValues(alpha: 0.5)),
      prefixText: prefix,
      prefixStyle: beside,
      suffixText: suffix,
      suffixStyle: beside,
      errorText: error,
      helperText: helper,
      border: const OutlineInputBorder(),
      floatingLabelBehavior: FloatingLabelBehavior.always, // the hint and the currency show without a tap
    );
  }

  /// An amount box: arithmetic works, and it says so while what's in it isn't an amount.
  Widget _amount(TextEditingController box, String label,
      {FocusNode? focus, String? hint, bool negative = false, bool wrong = false, VoidCallback? onDone}) {
    final cents = _cents(box, negative: negative);
    return TextField(
      controller: box,
      focusNode: focus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      decoration: _box(label,
          hint: hint,
          prefix: '${money.symbol} ',
          error: _valid(box, negative: negative) && !wrong ? null : _notAmount,
          helper: cents != null && money.isExpression(box.text) ? '= ${money.fmt(cents)}' : null),
      onSubmitted: (_) => onDone?.call(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fmt = money.fmt;
    final ledger = state.ledger;
    final now = today();
    final floor = state.plan.minBalance;
    final history = state.estimate.$3;
    final goal = _cents(target);
    final (average, based) = usualSpending(ledger, now, history);
    final typed = _cents(spending, negative: true);
    final monthly = typed ?? average;
    var averageText = 'No entries yet to work an average out from.';
    if (based != 0) {
      final over = based != 1 ? 'over the last $based days' : 'over the last day';
      averageText = average >= 0
          ? 'Beyond your repeating entries, ${fmt(average)} a month went out $over.'
          : 'Beyond your repeating entries, ${fmt(-average)} a month more came in than went out $over.';
      averageText += typed == null ? ' Type another figure to try it.' : ' Empty the box to use that.';
    }

    final balance = ledger.days(now, now).first.balance;
    final inYear = forecast(ledger, now, addMonths(now, 12), monthly: monthly).last.balance;
    final saving = ((inYear - balance) / 12).floor();
    final (first, steady) = goal == null ? (null, null) : _reach(now, goal, monthly);

    // the answer
    final String eyebrow, big, sub;
    Color? bigColor;
    if (goal == null) {
      (eyebrow, big, sub) = ("You'll have it on", '–', 'Enter the amount you want to have.');
    } else if (first == null) {
      (eyebrow, big) = ("You won't have ${fmt(goal)}", 'Not in $estimateYears years');
      bigColor = critical(context);
      sub = saving < 0
          ? 'At this pace your balance goes down by about ${fmt(-saving)} a month.'
          : 'At this pace it takes longer than Kaiji looks ahead.';
    } else if (first == now) {
      (eyebrow, big, sub) = ('You have ${fmt(goal)}', 'Already there', 'Your balance is ${fmt(balance)} today.');
    } else {
      (eyebrow, big) = ("You'll have ${fmt(goal)} on", fmtDate(first));
      sub = 'A ${weekdays[first.weekday - 1]}, in ${spanText(now, first)}.';
    }
    var detail = '';
    if (first != null && steady == null) {
      detail = "It drops below again after that, and doesn't stay above in the $estimateYears years Kaiji "
          'looks ahead.';
    } else if (first != null && steady != first) {
      detail = 'It drops below again after that, and stays above from ${fmtDate(steady!)} '
          '(${spanText(now, steady)} from today).';
    }
    final caution = detail.isNotEmpty;
    if (!caution && goal != null && first != null) {
      detail = 'At this pace, about ${fmt(saving, sign: true)} a month over the next year.';
    }

    // the tiles
    final live = ledger.rules.where((r) => (lastDate(r) ?? now).compareTo(now) >= 0);
    final income = live.where((r) => r.kind == 'income').fold(0, (s, r) => s + perMonth(r));
    final expense = live.where((r) => r.kind == 'expense').fold(0, (s, r) => s + perMonth(r));

    // the chart: a month back, and a little past the day the target is reached
    var ahead = goal != null ? _ahead.$2 : _ahead.$1;
    if (first != null) {
      final last = steady ?? first;
      final months = (last.year - now.year) * 12 + last.month - now.month;
      ahead = (months + (months ~/ 6 > 2 ? months ~/ 6 : 2)).clamp(_ahead.$1, _ahead.$3).toInt();
    }
    final days = forecast(ledger, now, addMonths(now, ahead), monthly: monthly, start: addDays(now, -_back));
    final span = ahead == 12 ? 'year' : (ahead % 12 == 0 ? '${ahead ~/ 12} years' : '$ahead months');

    return CustomScrollView(slivers: [
      const SliverAppBar.large(title: Text('Estimator'), actions: [SettingsButton(), SizedBox(width: 4)]),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        sliver: SliverList.list(children: [
          Text(
              'When will you have a certain amount? Kaiji carries your repeating entries forward and takes off '
              'what you usually spend from day to day.',
              style: text.bodyMedium?.copyWith(color: secondaryText(context))),
          const SizedBox(height: 12),
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(eyebrow, style: text.bodyMedium?.copyWith(color: secondaryText(context))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(big, style: text.displaySmall?.copyWith(fontWeight: FontWeight.w600, color: bigColor)),
                ),
                Text(sub, style: text.bodyMedium?.copyWith(color: secondaryText(context))),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(detail,
                      style: text.bodySmall
                          ?.copyWith(color: caution ? series(context, 'caution') : tertiaryText(context))),
                ],
                const SizedBox(height: 20),
                _amount(target, 'I want to have', focus: targetFocus, onDone: _save),
                const SizedBox(height: 16),
                _amount(spending, 'Everyday spending a month',
                    focus: spendingFocus, hint: fmt(average, symbol: false), negative: true, onDone: _save),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  key: ValueKey(history), // what was kept can change underneath
                  initialValue: _history.containsKey(history) ? history : 3,
                  decoration: _box('Averaged over'),
                  items: [for (final e in _history.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => _save(months: v),
                ),
                const SizedBox(height: 8),
                Text(averageText, style: text.bodySmall?.copyWith(color: tertiaryText(context))),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          TileGrid([
            StatTile(
              caption: 'Balance now',
              value: fmt(balance),
              note: goal != null && balance < goal ? '${fmt(goal - balance)} to go' : '',
              color: balance < floor ? critical(context) : null,
            ),
            StatTile(
              caption: 'Repeating entries a month',
              value: fmt(income - expense, sign: true),
              note: '${fmt(income)} in, ${fmt(expense)} out, averaged',
              noteLines: 4,
              color: income < expense ? critical(context) : null,
            ),
            StatTile(
              caption: 'Everyday spending a month',
              value: fmt(-monthly, sign: true),
              note: typed == null ? 'Your average' : 'Typed · your average is ${fmt(average)}',
              noteLines: 4,
            ),
            StatTile(
              caption: 'In a year',
              value: '≈ ${fmt(inYear)}',
              note: '${fmt(inYear - balance, sign: true)} from today · about ${fmt(saving, sign: true)} a month',
              noteLines: 4,
              color: inYear < floor ? critical(context) : null,
            ),
          ]),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Balance ahead · the next $span',
            child: BalanceChart(days: days, today: now, floor: floor, target: goal),
          ),
          const SizedBox(height: 28),
          Text('Installments', style: text.titleLarge),
          const SizedBox(height: 4),
          Text('Try a purchase paid in monthly installments against your own balance, before you make it.',
              style: text.bodyMedium?.copyWith(color: secondaryText(context))),
          const SizedBox(height: 16),
          ..._installments(context, now, goal, monthly, floor, first, steady),
        ]),
      ),
    ]);
  }

  /// The purchase's boxes, what it comes to, and the button that makes a repeating entry of it.
  List<Widget> _installments(BuildContext context, DateTime now, int? goal, int monthly, int floor,
      DateTime? first, DateTime? steady) {
    final text = Theme.of(context).textTheme;
    final fmt = money.fmt;
    final ledger = state.ledger;
    final cost = _cents(price), paidDown = _cents(down, negative: true) ?? 0; // 0 is none
    final downOk = _valid(down, negative: true) && paidDown >= 0;
    final times = int.tryParse(count.text.trim());
    final timesOk = times != null && times >= 1 && times <= 360;
    final percent = rate.text.trim().isEmpty ? 0.0 : double.tryParse(rate.text.trim().replaceAll(',', '.'));
    final percentOk = percent != null && percent >= 0 && percent < 100;

    String? why; // nothing to work out yet
    if (cost == null) {
      why = 'Enter a price';
    } else if (!downOk) {
      why = "The down payment isn't an amount";
    } else if (paidDown >= cost) {
      why = 'The down payment is the whole price';
    } else if (!timesOk) {
      why = 'Enter how many payments';
    } else if (!percentOk) {
      why = 'Enter the interest as a number';
    }

    var tiles = [
      StatTile(caption: 'Each payment', value: '–', note: why ?? ''),
      const StatTile(caption: 'In all', value: '–'),
      const StatTile(caption: 'Lowest balance while paying', value: '–'),
      const StatTile(caption: 'Your target', value: '–'),
    ];
    VoidCallback? add;
    if (why == null) {
      final (payment, total, interest) =
          installment(cost! - paidDown, times!, rate: percent!, unit: money.decimals == 0 ? 100 : 1);
      final start = firstPayment;
      final extra = purchase(start, paidDown, payment, times);
      final last = extra.last.$1;
      add = () async {
        final added = await addEntry(context,
            from: EntryValues(
                kind: 'expense', amount: payment, categoryId: null, day: start, note: name.text.trim(),
                freq: 'month', times: times));
        if (!added || !mounted) return;
        // it's in the forecast now: not to be tried on top of itself
        for (final box in [price, down, name]) {
          box.clear();
        }
      };

      // from the first payment to the last
      final from = start.isAfter(now) ? start : now, to = last.isAfter(now) ? last : now;
      final (lowDay, low) = lowest(forecast(ledger, now, to, monthly: monthly, extra: extra, start: from));
      final (_, without) = lowest(forecast(ledger, now, to, monthly: monthly, start: from));
      final below = floor != 0 ? 'your minimum of ${fmt(floor)}' : 'zero';

      var later = const StatTile(caption: 'Your target', value: '–', note: 'Enter an amount above');
      if (goal != null && first == null) {
        later = const StatTile(caption: 'Your target', value: '–', note: 'Not reached either way');
      } else if (goal != null) {
        final (then, stays) = _reach(now, goal, monthly, extra);
        if (then == null) {
          later = StatTile(
              caption: 'Your target',
              value: 'Not in $estimateYears years',
              note: 'Instead of ${fmtDate(first!)}',
              color: critical(context));
        } else {
          // the day it's reached, and the day it stays above from, each against the answer's
          var note = then.isAfter(first!) ? '${spanText(first, then)} later' : '';
          final lost = stays == null && steady != null;
          if (lost) {
            note += "${note.isEmpty ? 'Then' : ' · then'} drops below, and doesn't stay above";
          } else if (stays != null && steady != null && stays.isAfter(steady) && stays != then) {
            note += note.isEmpty
                ? 'Stays above from ${fmtDate(stays)}, ${spanText(steady, stays)} later'
                : ' · stays above from ${fmtDate(stays)}';
          }
          later = StatTile(
              caption: 'Your target',
              value: then == now ? 'Already there' : fmtDate(then),
              note: note.isEmpty ? 'No later than without it' : note,
              noteLines: 4,
              color: lost ? series(context, 'caution') : null);
        }
      }
      tiles = [
        StatTile(
          caption: 'Each payment',
          value: fmt(payment),
          note: (times > 1 ? '$times payments, the last on ${fmtDate(last)}' : 'One payment, on ${fmtDate(last)}') +
              (paidDown != 0 ? ' · ${fmt(paidDown)} down' : ''),
          noteLines: 4,
        ),
        StatTile(
          caption: 'In all',
          value: fmt(paidDown + total),
          note: percent > 0
              ? '${fmt(interest)} of it interest'
              : (interest != 0 ? '${fmt(interest)} more than the price, from rounding' : 'No interest'),
          noteLines: 4,
        ),
        StatTile(
          caption: 'Lowest balance while paying',
          value: fmt(low),
          note: '${fmtDate(lowDay)} · ${low < floor ? 'below $below' : '${fmt(without)} without it'}',
          noteLines: 4,
          color: low < floor ? critical(context) : null,
        ),
        later,
      ];
    }

    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _amount(price, 'Price')),
        const SizedBox(width: 12),
        Expanded(child: _amount(down, 'Down payment', hint: 'None', negative: true, wrong: !downOk)),
      ]),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: TextField(
            controller: count,
            keyboardType: TextInputType.number,
            decoration: _box('Monthly payments', error: timesOk ? null : 'From 1 to 360'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _box('Interest', hint: '0', suffix: '% a year', error: percentOk ? null : 'From 0 to 99.99'),
          ),
        ),
      ]),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_outlined),
        title: const Text('First payment'),
        trailing: Text('${weekdaysShort[firstPayment.weekday - 1]}, ${fmtDate(firstPayment)}', style: text.bodyLarge),
        onTap: _pickFirst,
      ),
      TextField(
        controller: name,
        textCapitalization: TextCapitalization.sentences,
        decoration: _box('Name', hint: 'What is it? (optional)'),
      ),
      const SizedBox(height: 16),
      TileGrid(tiles),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonalIcon(
            onPressed: add, icon: const Icon(Icons.add), label: const Text('Add as repeating entry')),
      ),
      if (add != null && paidDown != 0) ...[
        const SizedBox(height: 8),
        Text(
            "The down payment of ${fmt(paidDown)} isn't part of the repeating entry: add it as an expense on its "
            'day.',
            style: text.bodySmall?.copyWith(color: tertiaryText(context))),
      ],
    ];
  }
}
