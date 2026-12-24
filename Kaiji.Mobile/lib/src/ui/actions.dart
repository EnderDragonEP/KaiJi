/// The entry actions every screen shares - add, edit, skip and delete, with undo - like the
/// desktop's main_window.py.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../dates.dart';
import '../lang.dart' show tr;
import '../ledger.dart';
import '../models.dart';
import '../money.dart' as money;
import 'entry_page.dart';
import 'widgets.dart';

Future<EntryResult?> _open(BuildContext context, EntryMode mode, EntryValues initial) =>
    Navigator.of(context).push<EntryResult>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => EntryPage(state: KaijiScope.read(context), mode: mode, initial: initial),
    ));

/// The form for a new entry, filled in with [from] if given. True if it was added.
Future<bool> addEntry(BuildContext context, {DateTime? day, String kind = 'expense', String? repeat, EntryValues? from}) async {
  final state = KaijiScope.read(context);
  final initial = from ??
      EntryValues(kind: kind, amount: 0, categoryId: null, day: day ?? today(), freq: repeat);
  final result = await _open(context, EntryMode.add, initial);
  if (result?.values == null) return false;
  await state.saveEntry(result!.values!);
  return true;
}

/// Tapping an entry edits it; a repeating date edits the whole repeating entry.
Future<void> editItem(BuildContext context, Item item) =>
    item.repeating ? editRule(context, item.ruleId!) : editEntry(context, item.entryId!);

Future<void> editEntry(BuildContext context, int entryId) async {
  final state = KaijiScope.read(context);
  final entry = state.data.entries.where((e) => e.id == entryId).firstOrNull;
  if (entry == null) return;
  final item = Item(entry.day, entry.kind, entry.amount, entry.categoryId, entry.note, entryId: entry.id);
  final result = await _open(context, EntryMode.entry, EntryValues.of(item));
  if (result == null || !context.mounted) return;
  if (result.deleted) {
    await deleteEntry(context, entryId);
  } else if (result.values != null) {
    await state.saveEntry(result.values!, entryId: entryId);
  }
}

/// mode: series (every date), later (from [day] on) or date (only [day]).
Future<void> editRule(BuildContext context, int ruleId, {EntryMode mode = EntryMode.series, DateTime? day}) async {
  final state = KaijiScope.read(context);
  final rule = state.rule(ruleId);
  if (rule == null) return;
  final from = mode == EntryMode.series ? rule.start : day!;
  // from the 5th of 12 times on, 8 are left
  final times = mode == EntryMode.later && rule.times != null ? (rule.times! - dateNumber(rule, from) + 1) : null;
  final result = await _open(context, mode, EntryValues.ofRule(rule, from, times: times));
  if (result == null || !context.mounted) return;
  if (result.deleted) {
    await deleteRule(context, ruleId, ask: true);
  } else if (result.values != null) {
    final v = result.values!;
    switch (mode) {
      case EntryMode.later:
        await state.changeFrom(ruleId, v);
      case EntryMode.date:
        await state.editDate(ruleId, from, v);
      default:
        await state.saveRule(ruleId, v);
    }
  }
}

Future<void> deleteEntry(BuildContext context, int entryId) async {
  final state = KaijiScope.read(context);
  final entry = state.data.entries.firstWhere((e) => e.id == entryId);
  final undo = await state.deleteEntry(entryId);
  final name = entry.note.isNotEmpty ? entry.note : state.category(entry.categoryId).name;
  showUndo('${tr('Deleted {name}##an entry or a repeating entry', {'name': name})} · ${money.fmt(entry.amount)}', undo);
}

Future<void> deleteRule(BuildContext context, int ruleId, {bool ask = false}) async {
  final state = KaijiScope.read(context);
  final rule = state.rule(ruleId);
  if (rule == null) return;
  if (ask &&
      !await confirm(
          context,
          tr('Delete this repeating entry?'),
          tr('Every date it falls on goes, past ones too. To keep the past, use “Stop after this date” on a date '
              'in the calendar instead.##“Stop after this date” is in the menu of a date'))) {
    return;
  }
  final undo = await state.deleteRule(ruleId);
  final name = rule.note.isNotEmpty ? rule.note : state.category(rule.categoryId).name;
  showUndo(tr('Deleted {name}##an entry or a repeating entry', {'name': name}), undo);
}

/// Everything dated [start] to [end], repeating dates included, as CSV with the desktop's
/// columns.
String entriesCsv(KaijiState state, DateTime start, DateTime end) {
  final now = today();
  String cell(String s) => s.contains(RegExp('[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  final rows = [
    [
      tr('Date'), tr('Type##of an entry: expense or income'), tr('Category'), tr('Amount'), //
      tr('Note##what an entry was'), tr('Repeats##how often an entry comes back'),
      tr('Planned##above a column that says yes for dates to come'),
    ],
    for (final item in state.ledger.items(start, end))
      [
        iso(item.day),
        item.kind == 'income' ? tr('Income##one entry') : tr('Expense##one entry'),
        state.category(item.categoryId).name,
        money.plain(item.signed),
        item.note,
        switch (state.rule(item.ruleId)) { final r? => describeRule(r), null => '' },
        item.day.isAfter(now) ? tr('yes##in the column Planned') : '',
      ],
  ];
  return [for (final r in rows) '${r.map(cell).join(',')}\r\n'].join();
}

/// [entriesCsv] as a file to share, UTF-8 with a BOM so Excel reads 花錢 right.
Future<void> shareCsv(KaijiState state, DateTime start, DateTime end, String name) async {
  try {
    final file = File(p.join((await getTemporaryDirectory()).path, name));
    await file.writeAsString('﻿${entriesCsv(state, start, end)}');
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], subject: name));
  } catch (e) {
    showMessage(tr("Couldn't export: {error}##{error} is a message of the phone's", {'error': e}));
  }
}

/// The long-press menu of an entry, or of one date of a repeating entry.
Future<void> itemMenu(BuildContext context, Item item) async {
  final state = KaijiScope.read(context);
  final (title, _) = describeItem(state, item);
  Widget option(IconData icon, String text, Future<void> Function() run) => ListTile(
        leading: Icon(icon),
        title: Text(text),
        onTap: () async {
          Navigator.pop(context);
          await run();
        },
      );
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(title, style: Theme.of(sheet).textTheme.titleMedium), subtitle: Text(fmtLong(item.day))),
        const Divider(height: 1),
        if (item.repeating) ...[
          option(Icons.edit_outlined, tr('Edit this date only'),
              () => editRule(context, item.ruleId!, mode: EntryMode.date, day: item.day)),
          option(Icons.edit_calendar_outlined, tr('Edit this and later dates'),
              () => editRule(context, item.ruleId!, mode: EntryMode.later, day: item.day)),
          option(Icons.sync, tr('Edit all dates'), () => editRule(context, item.ruleId!)),
          option(Icons.remove_circle_outline, tr('Skip this date'), () async {
            showUndo(
                tr('Skipped {date}##a date of a repeating entry, left out from now on', {'date': fmtDate(item.day)}),
                await state.skip(item.ruleId!, item.day));
          }),
          option(Icons.pause_circle_outline, tr('Stop after this date'), () async {
            showUndo(tr('The last date is now {date}##of a repeating entry', {'date': fmtDate(item.day)}),
                await state.stopAfter(item.ruleId!, item.day));
          }),
          option(Icons.delete_outline, tr('Delete all dates'), () => deleteRule(context, item.ruleId!, ask: true)),
        ] else ...[
          option(Icons.edit_outlined, tr('Edit'), () => editEntry(context, item.entryId!)),
          option(Icons.content_copy, tr('Duplicate##a menu entry, a verb'),
              () => addEntry(context, from: EntryValues.of(item))),
          option(Icons.delete_outline, tr('Delete'), () => deleteEntry(context, item.entryId!)),
        ],
      ]),
    ),
  );
}
