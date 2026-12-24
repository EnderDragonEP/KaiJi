/// Repeating entries: pay, rent, bills and subscriptions that come back on their own, with what
/// they add up to per month.
library;

import 'package:flutter/material.dart';

import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../ledger.dart';
import '../models.dart';
import '../money.dart' as money;
import 'actions.dart';
import 'look.dart';
import 'settings_page.dart';
import 'widgets.dart';

class RepeatingPage extends StatelessWidget {
  const RepeatingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = KaijiScope.of(context);
    final now = today();
    final text = Theme.of(context).textTheme;
    final rules = [...state.data.rules];
    bool active(Rule r) => (lastDate(r) ?? now).compareTo(now) >= 0;
    final live = rules.where(active).toList();
    final income = live.where((r) => r.kind == 'income').fold(0, (s, r) => s + perMonth(r));
    final expense = live.where((r) => r.kind == 'expense').fold(0, (s, r) => s + perMonth(r));
    final countIn = live.where((r) => r.kind == 'income').length;
    final next = {for (final r in rules) r.id: nextDate(r, now)};
    rules.sort((a, b) {
      final na = next[a.id], nb = next[b.id];
      if ((na == null) != (nb == null)) return na == null ? 1 : -1;
      return (na ?? lastDate(a) ?? a.start).compareTo(nb ?? lastDate(b) ?? b.start);
    });

    Widget tile(Rule r) {
      final category = state.category(r.categoryId);
      final name = r.note.isNotEmpty ? r.note : category.name;
      final n = next[r.id], last = lastDate(r);
      final when = n == null
          ? tr('Ended {date}##a repeating entry; the date is its last one', {'date': fmtDate(last!)})
          : [
              tr('Next {date}##the next date of a repeating entry', {'date': fmtShort(n)}),
              if (r.times != null)
                tr('{n} of {total}##which time of a repeating entry, as in 5 of 12',
                    {'n': lang.number(dateNumber(r, n)), 'total': lang.number(r.times!)}),
              if (last != null) tr('last {date}##the last date of a repeating entry', {'date': fmtDate(last)}),
            ].join(' · ');
      return ListTile(
        leading: IconBubble(category.icon, r.kind),
        // the amount beside the name, so the two lines under it have the whole width
        title: Row(children: [
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(money.fmt(r.signed, sign: true), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        ]),
        subtitle: Text('${describeRule(r)}\n$when'),
        isThreeLine: true,
        onTap: () => editRule(context, r.id),
        onLongPress: () async {
          if (await confirm(context, tr('Delete {name}?', {'name': name}),
                  tr('Every date it falls on goes, past ones too.')) &&
              context.mounted) {
            await deleteRule(context, r.id);
          }
        },
      );
    }

    return CustomScrollView(slivers: [
      SliverAppBar.large(
          title: Text(tr('Repeating##page')), actions: const [SettingsButton(), SizedBox(width: 4)]),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        sliver: SliverList.list(children: [
          Text(
              tr('Add pay, rent, bills and subscriptions once: they appear on every date they fall on, so the '
                  'calendar can look ahead.'),
              style: text.bodyMedium?.copyWith(color: secondaryText(context))),
          const SizedBox(height: 12),
          TileGrid([
            StatTile(
                caption: tr('Income per month'),
                value: money.fmt(income),
                note: trn(countIn, '{n} entry', '{n} entries')),
            StatTile(
                caption: tr('Expenses per month'),
                value: money.fmt(expense),
                note: trn(live.length - countIn, '{n} entry', '{n} entries')),
            StatTile(
              caption: tr('Left over per month'),
              value: money.fmt(income - expense, sign: true),
              note: tr('Before day-to-day spending; weekly and yearly ones are averaged'),
              noteLines: 3,
              color: income < expense ? critical(context) : null,
            ),
          ]),
          const SizedBox(height: 12),
          if (rules.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(tr('No repeating entries yet. Your pay and rent are good ones to start with.'),
                  style: TextStyle(color: secondaryText(context))),
            )
          else
            Card.outlined(child: Column(children: [for (final r in rules) tile(r)])),
        ]),
      ),
    ]);
  }
}
