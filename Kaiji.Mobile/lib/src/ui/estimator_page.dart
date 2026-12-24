/// Estimator: when your balance reaches an amount, and what a purchase paid in installments does
/// to it. The numbers are estimate.dart's; what's typed here is kept with the data. The
/// desktop's page_estimator.py, for a phone.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../estimate.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../ledger.dart';
import '../money.dart' as money;
import 'actions.dart';
import 'charts.dart';
import 'look.dart';
import 'settings_page.dart';
import 'widgets.dart';

Map<int, String> _histories() => {
      1: tr('Last month##the month up to today'),
      3: tr('Last 3 months'),
      6: tr('Last 6 months'),
      12: tr('Last 12 months'),
    };
const _back = 30; // days before today on the chart
const _ahead = (12, 60, 180); // months on the chart: at least, unreached, at most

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
  lang.Numbers? _numbers; // how the language wrote the amounts in the boxes
  int? _price, _down; // what the purchase's boxes say, in cents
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
    if (_loading) return;
    _price = _cents(price);
    _down = _cents(down, negative: true);
    setState(() {});
  }

  /// A box was entered or left: keeping what's there costs nothing when nothing changed.
  void _left() => _save();

  int? _cents(TextEditingController box, {bool negative = false}) =>
      money.tryParse(box.text, allowNegative: negative);

  bool _valid(TextEditingController box, {bool negative = false}) =>
      box.text.trim().isEmpty || _cents(box, negative: negative) != null;

  /// What was kept, into the boxes. One that's being typed in is left alone: it has the cursor,
  /// and no longer says what was last put in it. When the language changed, the amounts are
  /// written again in the new one: "1.234" is another amount where the point is for decimals.
  void _load() {
    final (kept, typed, _) = state.estimate;
    final again = _numbers != null && _numbers != lang.numbers;
    _numbers = lang.numbers;
    _loading = true;
    for (final (box, focus, value, negative) in [
      (target, targetFocus, kept, false),
      (spending, spendingFocus, typed, true),
    ]) {
      if (focus.hasFocus && box.text != (_shown[box] ?? '')) continue;
      if (_cents(box, negative: negative) != value || (again && value != null)) {
        box.text = value == null ? '' : money.editText(value);
      }
      _shown[box] = box.text;
    }
    // the purchase isn't kept: its boxes are written from what they said in the old language, and
    // one that didn't hold an amount yet stays as it is
    for (final (box, value) in [(price, _price), (down, _down)]) {
      if (!again || value == null) continue;
      final text = money.editText(value);
      box.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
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

  InputDecoration _box(String label, {String? hint, String? error, String? helper, String? suffix}) {
    final beside = TextStyle(color: secondaryText(context)); // the currency and the unit, as elsewhere
    return InputDecoration(
      labelText: label,
      hintText: hint,
      // fainter than what's typed: it's what counts while the box is empty
      hintStyle: TextStyle(color: secondaryText(context).withValues(alpha: 0.5)),
      prefixStyle: beside,
      suffixText: suffix,
      suffixStyle: beside,
      errorText: error,
      errorMaxLines: 3, // two of the boxes share a row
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
      decoration: withSymbol(_box(label,
          hint: hint,
          error: _valid(box, negative: negative) && !wrong ? null : tr("That isn't an amount."),
          helper: cents != null && money.isExpression(box.text) ? '= ${money.fmt(cents)}' : null)),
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
    final history = state.estimate.$3, histories = _histories();
    final goal = _cents(target);
    final (average, based) = usualSpending(ledger, now, history);
    final typed = _cents(spending, negative: true);
    final monthly = typed ?? average;
    var averageText = tr('No entries yet to work an average out from.');
    if (based != 0) {
      averageText = average >= 0
          ? trn(based, 'Beyond your repeating entries, {amount} a month went out over the last day.',
              'Beyond your repeating entries, {amount} a month went out over the last {n} days.',
              {'amount': fmt(average)})
          : trn(
              based,
              'Beyond your repeating entries, {amount} a month more came in than went out over the last day.',
              'Beyond your repeating entries, {amount} a month more came in than went out over the last {n} days.',
              {'amount': fmt(-average)});
      final then = typed == null
          ? tr('Type another figure to try it.')
          : tr('Empty the box to use that.##that: the average');
      averageText = lang.sentences([averageText, then]);
    }

    final balance = ledger.days(now, now).first.balance;
    final inYear = forecast(ledger, now, addMonths(now, 12), monthly: monthly).last.balance;
    final saving = ((inYear - balance) / 12).floor();
    final (first, steady) = goal == null ? (null, null) : _reach(now, goal, monthly);

    // the answer
    final String eyebrow, big, sub;
    Color? bigColor;
    if (goal == null) {
      (eyebrow, big) = (tr("You'll have it on##above a date"), '–');
      sub = tr('Enter the amount you want to have.');
    } else if (first == null) {
      eyebrow = tr("You won't have {amount}##above: Not in 40 years", {'amount': fmt(goal)});
      big = trn(estimateYears, 'Not in {n} year', 'Not in {n} years');
      bigColor = critical(context);
      sub = saving < 0
          ? tr('At this pace your balance goes down by about {amount} a month.', {'amount': fmt(-saving)})
          : tr('At this pace it takes longer than KaiJi looks ahead.');
    } else if (first == now) {
      eyebrow = tr('You have {amount}', {'amount': fmt(goal)});
      big = tr('Already there##the target is reached already');
      sub = tr('Your balance is {amount} today.', {'amount': fmt(balance)});
    } else {
      (eyebrow, big) = (tr("You'll have {amount} on##above a date", {'amount': fmt(goal)}), fmtDate(first));
      sub = tr('A {weekday}, in {span}.##the day a target is reached: A Friday, in 9 months and 4 days.',
          {'weekday': weekdayName(first), 'span': spanText(now, first, afterIn: true)});
    }
    var detail = '';
    if (first != null && steady == null) {
      detail = trn(
          estimateYears,
          "It drops below again after that, and doesn't stay above in the {n} year KaiJi looks ahead.",
          "It drops below again after that, and doesn't stay above in the {n} years KaiJi looks ahead.");
    } else if (first != null && steady != first) {
      detail = tr('It drops below again after that, and stays above from {date} ({span} from today).',
          {'date': fmtDate(steady!), 'span': spanText(now, steady)});
    }
    final caution = detail.isNotEmpty;
    if (!caution && goal != null && first != null) {
      detail =
          tr('At this pace, about {amount} a month over the next year.', {'amount': fmt(saving, sign: true)});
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

    return CustomScrollView(slivers: [
      SliverAppBar.large(
          title: Text(tr('Estimator##page')), actions: const [SettingsButton(), SizedBox(width: 4)]),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        sliver: SliverList.list(children: [
          Text(
              tr('When will you have a certain amount? KaiJi carries your repeating entries forward and takes '
                  'off what you usually spend from day to day.'),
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
                _amount(target, tr('I want to have##before an amount box'), focus: targetFocus, onDone: _save),
                const SizedBox(height: 16),
                _amount(spending, tr('Everyday spending a month'),
                    focus: spendingFocus, hint: fmt(average, symbol: false), negative: true, onDone: _save),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  key: ValueKey(history), // what was kept can change underneath
                  initialValue: histories.containsKey(history) ? history : 3,
                  decoration: _box(tr('Averaged over##before a choice, as Last 3 months')),
                  items: [for (final e in histories.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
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
              caption: tr('Balance now'),
              value: fmt(balance),
              note: goal != null && balance < goal
                  ? tr('{amount} to go##until the target is reached', {'amount': fmt(goal - balance)})
                  : '',
              noteLines: noteLines,
              color: balance < floor ? critical(context) : null,
            ),
            StatTile(
              caption: tr('Repeating entries a month'),
              value: fmt(income - expense, sign: true),
              note: tr('{income} in, {expense} out, averaged##what comes in and goes out a month',
                  {'income': fmt(income), 'expense': fmt(expense)}),
              noteLines: 4,
              color: income < expense ? critical(context) : null,
            ),
            StatTile(
              caption: tr('Everyday spending a month'),
              value: fmt(-monthly, sign: true),
              note: typed == null
                  ? tr('Your average')
                  : tr('Typed · your average is {amount}##the amount above was typed in', {'amount': fmt(average)}),
              noteLines: 4,
            ),
            StatTile(
              caption: tr('In a year##a year from now'),
              value: '≈ ${fmt(inYear)}',
              note: [
                tr('{amount} from today##how much the balance changes by then',
                    {'amount': fmt(inYear - balance, sign: true)}),
                tr('about {amount} a month', {'amount': fmt(saving, sign: true)}),
              ].join(' · '),
              noteLines: 4,
              color: inYear < floor ? critical(context) : null,
            ),
          ]),
          const SizedBox(height: 12),
          SectionCard(
            title: ahead % 12 == 0
                ? trn(ahead ~/ 12, 'Balance ahead · the next year', 'Balance ahead · the next {n} years')
                : trn(ahead, 'Balance ahead · the next month', 'Balance ahead · the next {n} months'),
            child: BalanceChart(days: days, today: now, floor: floor, target: goal),
          ),
          const SizedBox(height: 28),
          Text(tr('Installments'), style: text.titleLarge),
          const SizedBox(height: 4),
          Text(tr('Try a purchase paid in monthly installments against your own balance, before you make it.'),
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
      why = tr('Enter a price');
    } else if (!downOk) {
      why = tr("The down payment isn't an amount");
    } else if (paidDown >= cost) {
      why = tr('The down payment is the whole price');
    } else if (!timesOk) {
      why = tr('Enter how many payments');
    } else if (!percentOk) {
      why = tr('Enter the interest as a number');
    }

    final eachPayment = tr('Each payment'), inAll = tr('In all##what a purchase costs with everything');
    final lowestBalance = tr('Lowest balance while paying'), yourTarget = tr('Your target##above the day it is reached, or “Not in 40 years”');
    var tiles = [
      StatTile(caption: eachPayment, value: '–', note: why ?? '', noteLines: noteLines),
      StatTile(caption: inAll, value: '–'),
      StatTile(caption: lowestBalance, value: '–'),
      StatTile(caption: yourTarget, value: '–'),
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
      final String belowNote;
      if (low >= floor) {
        belowNote = tr('{amount} without it##without the purchase', {'amount': fmt(without)});
      } else if (floor != 0) {
        belowNote = tr('below your minimum of {amount}', {'amount': fmt(floor)});
      } else {
        belowNote = tr('below zero');
      }

      var later = StatTile(
          caption: yourTarget,
          value: '–',
          note: tr('Enter an amount above##above on the page'),
          noteLines: noteLines);
      if (goal != null && first == null) {
        later = StatTile(
            caption: yourTarget,
            value: '–',
            note: tr('Not reached either way##with the purchase or without it'),
            noteLines: noteLines);
      } else if (goal != null) {
        final (then, stays) = _reach(now, goal, monthly, extra);
        if (then == null) {
          later = StatTile(
              caption: yourTarget,
              value: trn(estimateYears, 'Not in {n} year', 'Not in {n} years'),
              note: tr('Instead of {date}##the day it is reached without the purchase', {'date': fmtDate(first!)}),
              noteLines: noteLines,
              color: critical(context));
        } else {
          // the day it's reached, and the day it stays above from, each against the answer's
          final late = then.isAfter(first!) ? spanText(first, then) : '';
          final lost = stays == null && steady != null;
          final String note;
          if (lost) {
            note = late.isEmpty
                ? tr("Then drops below, and doesn't stay above##the target")
                : tr("{span} later · then drops below, and doesn't stay above##the target", {'span': late});
          } else if (stays != null && steady != null && stays.isAfter(steady) && stays != then) {
            note = late.isEmpty
                ? tr('Stays above from {date}, {span} later##above the target; later than without the purchase',
                    {'date': fmtDate(stays), 'span': spanText(steady, stays)})
                : tr('{span} later · stays above from {date}##above the target',
                    {'span': late, 'date': fmtDate(stays)});
          } else if (late.isNotEmpty) {
            note = tr('{span} later##than without the purchase', {'span': late});
          } else {
            note = tr('No later than without it##without the purchase');
          }
          later = StatTile(
              caption: yourTarget,
              value: then == now ? tr('Already there##the target is reached already') : fmtDate(then),
              note: note,
              noteLines: 4,
              color: lost ? series(context, 'caution') : null);
        }
      }
      tiles = [
        StatTile(
          caption: eachPayment,
          value: fmt(payment),
          note: [
            trn(times, 'One payment, on {date}', '{n} payments, the last on {date}', {'date': fmtDate(last)}),
            if (paidDown != 0) tr('{amount} down##the down payment', {'amount': fmt(paidDown)}),
          ].join(' · '),
          noteLines: 4,
        ),
        StatTile(
          caption: inAll,
          value: fmt(paidDown + total),
          note: percent > 0
              ? tr('{amount} of it interest##of the total', {'amount': fmt(interest)})
              : (interest != 0
                  ? tr('{amount} more than the price, from rounding', {'amount': fmt(interest)})
                  : tr('No interest##the loan costs nothing')),
          noteLines: 4,
        ),
        StatTile(
          caption: lowestBalance,
          value: fmt(low),
          note: '${fmtDate(lowDay)} · $belowNote',
          noteLines: 4,
          color: low < floor ? critical(context) : null,
        ),
        later,
      ];
    }

    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _amount(price, tr('Price'))),
        const SizedBox(width: 12),
        Expanded(
            child: _amount(down, tr('Down payment'),
                hint: tr('None##no down payment'), negative: true, wrong: !downOk)),
      ]),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: TextField(
            controller: count,
            keyboardType: TextInputType.number,
            decoration: _box(tr('Monthly payments##above a number box: how many there are'),
                error: timesOk
                    ? null
                    : tr('From {least} to {most}##the numbers a box takes', {'least': 1, 'most': 360})),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _box(tr('Interest##before the box for the yearly rate'),
                hint: '0',
                suffix: tr('% a year##after a number box: Interest 5 % a year'),
                error: percentOk
                    ? null
                    : tr('From {least} to {most}##the numbers a box takes',
                        {'least': 0, 'most': lang.localize('99.99')})),
          ),
        ),
      ]),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_outlined),
        title: Text(tr('First payment')),
        trailing: Text(
            tr('{weekday}, {date}##a short weekday and a date: Fri, 2026/10/30',
                {'weekday': weekdayShort(firstPayment.weekday), 'date': fmtDate(firstPayment)}),
            style: text.bodyLarge),
        onTap: _pickFirst,
      ),
      TextField(
        controller: name,
        textCapitalization: TextCapitalization.sentences,
        decoration: _box(tr('Name##of the thing that is bought'), hint: tr('What is it? (optional)')),
      ),
      const SizedBox(height: 16),
      TileGrid(tiles),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonalIcon(
            onPressed: add, icon: const Icon(Icons.add), label: Text(tr('Add as repeating entry'))),
      ),
      if (add != null && paidDown != 0) ...[
        const SizedBox(height: 8),
        Text(
            tr(
                "The down payment of {amount} isn't part of the repeating entry: add it as an expense on its day.",
                {'amount': fmt(paidDown)}),
            style: text.bodySmall?.copyWith(color: tertiaryText(context))),
      ],
    ];
  }
}
