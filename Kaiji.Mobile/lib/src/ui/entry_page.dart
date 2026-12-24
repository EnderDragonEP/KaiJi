/// Add or edit an entry. "Repeats" makes it a repeating entry (salary, rent, subscriptions) that
/// the calendar shows on every date it falls on. The desktop's EntryDialog, for a phone.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../ledger.dart';
import '../models.dart';
import '../money.dart' as money;
import 'look.dart';
import 'widgets.dart';

/// add; entry: a one-off entry; series: every date of a repeating entry; later: a repeating
/// entry from one date on; date: one date of a repeating entry.
enum EntryMode { add, entry, series, later, date }

/// What the editor hands back: the values, or that the entry is to be deleted.
class EntryResult {
  const EntryResult(this.values, {this.deleted = false});
  final EntryValues? values;
  final bool deleted;
}

Map<String?, String> _repeats() => {
      null: tr("Doesn't repeat"), 'day': tr('Daily'), 'week': tr('Weekly'), 'month': tr('Monthly'), //
      'year': tr('Yearly'),
    };

/// Which dates an edit changes, where that needs saying.
String? _scope(EntryMode mode) => switch (mode) {
      EntryMode.series => tr('Changes apply to every date, past ones too. To change only from some date on '
          '(a raise, new rent), find that date in the calendar and long-press this entry there.'),
      EntryMode.later => tr('Dates before this one stay as they were.'),
      EntryMode.date => tr('Only this date changes; the other dates stay as they are.'),
      _ => null,
    };

/// What the page says about a repeating entry: "Every month on the 5th, from 2026/10/05, 12 times:
/// the last is on 2027/09/05." Each kind is written out, so that it can be translated.
String repeatSentence(Rule rule) {
  final n = rule.every < 1 ? 1 : rule.every, first = rule.start, freq = rule.freq;
  final short = freq == 'month' && first.day > 28; // a day that some months don't have
  final v = <String, Object>{
    'weekday': weekdayName(first), 'day': ordinal(first.day), 'date': fmtShort(first), 'start': fmtDate(first), //
  };
  if (rule.times == 1) {
    if (freq == 'day') {
      return trn(n, 'Every day, from {start}, just once.', 'Every {n} days, from {start}, just once.', v);
    }
    if (freq == 'week') {
      return trn(n, 'Every week on {weekday}, from {start}, just once.',
          'Every {n} weeks on {weekday}, from {start}, just once.', v);
    }
    if (freq == 'year') {
      return trn(n, 'Every year on {date}, from {start}, just once.',
          'Every {n} years on {date}, from {start}, just once.', v);
    }
    if (short) {
      return trn(n, 'Every month on the {day} (or the last day of shorter months), from {start}, just once.',
          'Every {n} months on the {day} (or the last day of shorter months), from {start}, just once.', v);
    }
    return trn(n, 'Every month on the {day}, from {start}, just once.',
        'Every {n} months on the {day}, from {start}, just once.', v);
  }
  if (rule.times != null) {
    v['times'] = lang.number(rule.times!);
    v['last'] = fmtDate(lastDate(rule)!);
    if (freq == 'day') {
      return trn(n, 'Every day, from {start}, {times} times: the last is on {last}.',
          'Every {n} days, from {start}, {times} times: the last is on {last}.', v);
    }
    if (freq == 'week') {
      return trn(n, 'Every week on {weekday}, from {start}, {times} times: the last is on {last}.',
          'Every {n} weeks on {weekday}, from {start}, {times} times: the last is on {last}.', v);
    }
    if (freq == 'year') {
      return trn(n, 'Every year on {date}, from {start}, {times} times: the last is on {last}.',
          'Every {n} years on {date}, from {start}, {times} times: the last is on {last}.', v);
    }
    if (short) {
      return trn(
          n,
          'Every month on the {day} (or the last day of shorter months), from {start}, {times} times: '
              'the last is on {last}.',
          'Every {n} months on the {day} (or the last day of shorter months), from {start}, {times} times: '
              'the last is on {last}.',
          v);
    }
    return trn(n, 'Every month on the {day}, from {start}, {times} times: the last is on {last}.',
        'Every {n} months on the {day}, from {start}, {times} times: the last is on {last}.', v);
  }
  if (rule.until != null) {
    v['end'] = fmtDate(rule.until!);
    if (freq == 'day') {
      return trn(n, 'Every day, from {start} until {end}.', 'Every {n} days, from {start} until {end}.', v);
    }
    if (freq == 'week') {
      return trn(n, 'Every week on {weekday}, from {start} until {end}.',
          'Every {n} weeks on {weekday}, from {start} until {end}.', v);
    }
    if (freq == 'year') {
      return trn(n, 'Every year on {date}, from {start} until {end}.',
          'Every {n} years on {date}, from {start} until {end}.', v);
    }
    if (short) {
      return trn(n, 'Every month on the {day} (or the last day of shorter months), from {start} until {end}.',
          'Every {n} months on the {day} (or the last day of shorter months), from {start} until {end}.', v);
    }
    return trn(n, 'Every month on the {day}, from {start} until {end}.',
        'Every {n} months on the {day}, from {start} until {end}.', v);
  }
  if (freq == 'day') {
    return trn(n, 'Every day, from {start}, with no end date.', 'Every {n} days, from {start}, with no end date.', v);
  }
  if (freq == 'week') {
    return trn(n, 'Every week on {weekday}, from {start}, with no end date.',
        'Every {n} weeks on {weekday}, from {start}, with no end date.', v);
  }
  if (freq == 'year') {
    return trn(n, 'Every year on {date}, from {start}, with no end date.',
        'Every {n} years on {date}, from {start}, with no end date.', v);
  }
  if (short) {
    return trn(n, 'Every month on the {day} (or the last day of shorter months), from {start}, with no end date.',
        'Every {n} months on the {day} (or the last day of shorter months), from {start}, with no end date.', v);
  }
  return trn(n, 'Every month on the {day}, from {start}, with no end date.',
      'Every {n} months on the {day}, from {start}, with no end date.', v);
}

/// What the "every" box counts.
/// What stands before the number: the same in English, but not where the word goes with what is
/// counted (tous les 2 mois, toutes les 2 semaines).
String _each(String freq, int every) => switch (freq) {
      'day' => trn(every, 'Every##before the number box, as in every 2 days',
          'Every##before the number box, as in every 2 days'),
      'week' => trn(every, 'Every##before the number box, as in every 2 weeks',
          'Every##before the number box, as in every 2 weeks'),
      'year' => trn(every, 'Every##before the number box, as in every 2 years',
          'Every##before the number box, as in every 2 years'),
      _ => trn(every, 'Every##before the number box, as in every 2 months',
          'Every##before the number box, as in every 2 months'),
    };

String _unit(String freq, int every) => switch (freq) {
      'day' => trn(every, 'day##after the number box, as in every 2 days',
          'days##after the number box, as in every 2 days'),
      'week' => trn(every, 'week##after the number box, as in every 2 weeks',
          'weeks##after the number box, as in every 2 weeks'),
      'month' => trn(every, 'month##after the number box, as in every 2 months',
          'months##after the number box, as in every 2 months'),
      _ => trn(every, 'year##after the number box, as in every 2 years',
          'years##after the number box, as in every 2 years'),
    };

class EntryPage extends StatefulWidget {
  const EntryPage({super.key, required this.state, required this.mode, required this.initial});
  final KaijiState state;
  final EntryMode mode;
  final EntryValues initial; // amount 0 when adding

  @override
  State<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends State<EntryPage> {
  late String kind = widget.initial.kind;
  late final amount = TextEditingController(
      text: widget.initial.amount > 0 ? money.editText(widget.initial.amount) : '');
  late final note = TextEditingController(text: widget.initial.note);
  final noteFocus = FocusNode();
  late int? categoryId = widget.initial.categoryId;
  late bool chosen = widget.mode != EntryMode.add; // a category picked by hand isn't overridden
  late DateTime day = widget.initial.day;
  late String? freq = widget.initial.freq;
  late int every = widget.initial.every;
  late String ends = widget.initial.times != null ? 'times' : (widget.initial.until != null ? 'date' : 'never');
  late DateTime until = widget.initial.until ?? addMonths(widget.initial.day, 12);
  late final times = TextEditingController(text: '${widget.initial.times ?? 12}');
  late final Map<String, (String, int?)> notes = widget.state.notes();
  bool tried = false; // Save was pressed: show what's missing

  @override
  void initState() {
    super.initState();
    _pickCategory();
    note.addListener(_noteChanged);
    amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    noteFocus.dispose();
    times.dispose();
    super.dispose();
  }

  List<Category> get _categories => widget.state.kindCategories(kind);

  void _pickCategory() {
    final ids = [for (final c in _categories) c.id];
    if (!ids.contains(categoryId)) {
      final usual = widget.state.usualCategory(kind);
      categoryId = ids.contains(usual) ? usual : (ids.isEmpty ? null : ids.first);
      chosen = false;
    }
  }

  /// A note typed before brings its category along (until one is picked by hand).
  void _noteChanged() {
    final known = notes[note.text.trim()];
    if (chosen || known == null || known.$1 != kind || known.$2 == null) return;
    if (_categories.any((c) => c.id == known.$2)) setState(() => categoryId = known.$2);
  }

  int? get _amount => money.tryParse(amount.text);
  int? get _times => ends == 'times' ? int.tryParse(times.text) : null;
  DateTime? get _until => ends == 'date' ? until : null;

  // short enough to fit beside Delete and Save; the menu that opened it said which dates
  String get _title {
    final date = fmtShort(widget.initial.day);
    return switch (widget.mode) {
      EntryMode.add => kind == 'expense' ? tr('Add expense') : tr('Add income'),
      EntryMode.entry => kind == 'expense' ? tr('Edit expense') : tr('Edit income'),
      EntryMode.series => tr('Edit all dates'),
      EntryMode.later => tr('Edit from {date}##a short title: every date of a repeating entry from this one on',
          {'date': date}),
      EntryMode.date => tr('Edit {date} only##a short title: one date of a repeating entry', {'date': date}),
    };
  }

  String? get _repeatHint {
    if (freq == null) return null;
    if (_until != null && _until!.isBefore(day)) return tr('The end date is before the first date.');
    if (ends == 'times' && (_times == null || _times! < 1)) return tr('Enter how many times.');
    return repeatSentence(Rule(0, kind, 0, null, '', freq!, every, day, until: _until, times: _times));
  }

  bool get _repeatOk =>
      freq == null || ((_until == null || !_until!.isBefore(day)) && (ends != 'times' || (_times ?? 0) >= 1));

  void _save() {
    setState(() => tried = true);
    final cents = _amount;
    if (cents == null || !_repeatOk) return;
    Navigator.pop(
        context,
        EntryResult(EntryValues(
          kind: kind, amount: cents, categoryId: categoryId, day: day, note: note.text.trim(),
          freq: freq, every: freq != null ? every : 1, until: freq != null ? _until : null,
          times: freq != null ? _times : null,
        )));
  }

  void _insert(String op) {
    final sel = amount.selection;
    final text = amount.text;
    final start = sel.isValid ? sel.start : text.length, end = sel.isValid ? sel.end : text.length;
    amount.value = TextEditingValue(
        text: text.replaceRange(start, end, op), selection: TextSelection.collapsed(offset: start + op.length));
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
        context: context, initialDate: day, firstDate: DateTime.utc(2000), lastDate: DateTime.utc(2100));
    if (picked != null) setState(() => day = dateOf(picked));
  }

  Future<void> _pickUntil() async {
    final picked = await showDatePicker(
        context: context, initialDate: until, firstDate: DateTime.utc(2000), lastDate: DateTime.utc(2100));
    if (picked != null) setState(() => until = dateOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mode = widget.mode;
    final cents = _amount;
    final String? amountError = amount.text.trim().isEmpty
        ? (tried ? tr('Enter an amount.') : null)
        : (cents == null ? tr("That isn't an amount. Use numbers and + − × ÷.") : null);
    final repeats = _repeats(), scope = _scope(mode);
    if (mode != EntryMode.add && mode != EntryMode.entry) repeats.remove(null);
    final hint = _repeatHint;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            icon: const Icon(Icons.close), tooltip: tr('Cancel'), onPressed: () => Navigator.pop(context)),
        title: BarTitle(_title),
        actions: [
          if (mode == EntryMode.entry || mode == EntryMode.series)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: tr('Delete'),
              onPressed: () => Navigator.pop(context, const EntryResult(null, deleted: true)),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
                onPressed: _save, child: Text(mode == EntryMode.add ? tr('Add##button') : tr('Save##button'))),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'expense', label: Text(tr('Expense##one entry')), icon: const Icon(Icons.remove)),
            ButtonSegment(value: 'income', label: Text(tr('Income##one entry')), icon: const Icon(Icons.add)),
          ],
          selected: {kind},
          onSelectionChanged: (s) => setState(() {
            kind = s.first;
            _pickCategory();
            _noteChanged();
          }),
        ),
        if (scope != null) ...[
          const SizedBox(height: 12),
          Text(scope, style: text.bodySmall?.copyWith(color: tertiaryText(context))),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: amount,
          autofocus: mode == EntryMode.add,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: text.headlineMedium,
          decoration: withSymbol(InputDecoration(
            labelText: tr('Amount'),
            border: const OutlineInputBorder(),
            errorText: amountError,
            errorMaxLines: 2,
            helperText: cents != null && money.isExpression(amount.text)
                ? '= ${money.fmt(cents)}'
                : tr('Arithmetic works too: 120+35, 3×45, {example}', {'example': lang.example()}),
            helperMaxLines: 2,
          )),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final op in ['+', '−', '×', '÷', '(', ')'])
            ActionChip(label: Text(op, style: text.titleMedium), onPressed: () => _insert(op)),
        ]),
        const SizedBox(height: 20),
        Text(tr('Category'), style: text.labelLarge?.copyWith(color: secondaryText(context))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in _categories)
            ChoiceChip(
              avatar: Icon(categoryIcon(c.icon), size: 18),
              label: Text(c.name),
              selected: c.id == categoryId,
              showCheckmark: false,
              onSelected: (_) => setState(() {
                categoryId = c.id;
                chosen = true;
              }),
            ),
        ]),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(switch (mode) {
            EntryMode.series => tr('Starts##before the first date of a repeating entry'),
            EntryMode.later => tr('From##before the date a change starts on'),
            _ => tr('Date'),
          }),
          trailing: Text(fmtLong(day), style: text.bodyLarge),
          onTap: _pickDay,
        ),
        RawAutocomplete<String>(
          textEditingController: note,
          focusNode: noteFocus,
          optionsBuilder: (value) {
            final q = value.text.trim().toLowerCase();
            if (q.isEmpty) return const [];
            return notes.keys.where((n) => n.toLowerCase().contains(q) && n != value.text).take(8);
          },
          fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
            controller: controller,
            focusNode: focus,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: tr('Note##what an entry was'),
                hintText: tr('What was it? (optional)'),
                border: const OutlineInputBorder()),
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
                child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                  for (final o in options) ListTile(dense: true, title: Text(o), onTap: () => onSelected(o)),
                ]),
              ),
            ),
          ),
        ),
        if (mode != EntryMode.date) ...[
          const SizedBox(height: 20),
          DropdownButtonFormField<String?>(
            initialValue: freq,
            decoration: InputDecoration(
                labelText: tr('Repeats##how often an entry comes back'), border: const OutlineInputBorder()),
            items: [for (final e in repeats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => freq = v),
          ),
          if (freq != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Text(_each(freq!, every)),
              IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: tr('Closer together##button that lowers the number in every 2 weeks'),
                  onPressed: every > 1 ? () => setState(() => every--) : null),
              Text(lang.number(every), style: text.titleMedium),
              IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: tr('More apart##button that raises the number in every 2 weeks'),
                  onPressed: every < 99 ? () => setState(() => every++) : null),
              Flexible(child: Text(_unit(freq!, every))),
            ]),
            const SizedBox(height: 4),
            Text(tr('Ends##when a repeating entry ends'),
                style: text.labelLarge?.copyWith(color: secondaryText(context))),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'never', label: Text(tr('Never##when a repeating entry ends'))),
                ButtonSegment(value: 'date', label: Text(tr('On a date##when a repeating entry ends'))),
                ButtonSegment(
                    value: 'times',
                    label: Text(
                        tr('After##when a repeating entry ends: before a number box, as in after 12 times'))),
              ],
              selected: {ends},
              onSelectionChanged: (s) => setState(() {
                ends = s.first;
                if (ends == 'date' && !until.isAfter(day)) until = addMonths(day, 12);
              }),
            ),
            if (ends == 'date')
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy_outlined),
                title: Text(tr('Last date##of a repeating entry')),
                trailing: Text(fmtLong(until), style: text.bodyLarge),
                onTap: _pickUntil,
              ),
            if (ends == 'times')
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(children: [
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: times,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(trn(_times ?? 2, 'time##after the number box, as in after 12 times',
                        'times##after the number box, as in after 12 times')),
                  ),
                ]),
              ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(hint,
                  style: text.bodySmall?.copyWith(color: _repeatOk ? tertiaryText(context) : critical(context))),
            ],
          ],
        ],
      ]),
    );
  }
}
