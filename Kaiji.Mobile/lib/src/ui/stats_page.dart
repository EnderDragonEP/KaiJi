/// Statistics: totals, the money's flow from its sources to where it went, both by category,
/// spending per day and month, and the balance over a date range.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../ledger.dart';
import '../models.dart';
import '../money.dart' as money;
import 'actions.dart';
import 'charts.dart';
import 'look.dart';
import 'settings_page.dart';
import 'widgets.dart';

List<String> _ranges() => [
      tr('This month'),
      tr('Last month##the calendar month before this one'),
      trn(3, '{n} month', '{n} months'),
      trn(6, '{n} month', '{n} months'),
      tr('This year'),
      trn(12, '{n} month', '{n} months'),
    ];
const _dailyLimit = 93; // longer ranges show months only
const _flowLimit = 6; // categories a side of the money flow shows before "Other"

(DateTime, DateTime) _preset(int index, DateTime now) {
  final first = ymd(now.year, now.month, 1);
  final monthEnd = monthBounds(now.year, now.month).$2;
  return switch (index) {
    0 => (first, monthEnd),
    1 => monthBounds(addMonths(first, -1).year, addMonths(first, -1).month),
    2 => (addMonths(first, -2), monthEnd),
    3 => (addMonths(first, -5), monthEnd),
    4 => (ymd(now.year, 1, 1), ymd(now.year, 12, 31)),
    _ => (addMonths(first, -11), monthEnd),
  };
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int range = 0; // an index into _ranges(), or -1 for a picked range
  late (DateTime, DateTime) dates = _preset(0, today());

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.utc(2000),
      lastDate: DateTime.utc(2100),
      initialDateRange: DateTimeRange(start: dates.$1, end: dates.$2),
    );
    if (picked != null) {
      setState(() {
        range = -1;
        dates = (dateOf(picked.start), dateOf(picked.end));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = KaijiScope.of(context);
    final now = today();
    final (start, end) = dates;
    final days = state.ledger.days(start, end);
    final items = [for (final d in days) ...d.items];
    final expenses = [for (final i in items) if (i.kind == 'expense') i];
    final incomes = [for (final i in items) if (i.kind == 'income') i];

    List<(String, String, int, int)> byCategory(String kind) => [
          for (final (id, total, count) in totalsByCategory(items, kind))
            (state.category(id).icon, state.category(id).name, total, count),
        ];

    // moneyFlow()'s (key, cents) as the chart's (name, cents, color key)
    List<(String, int, String)> flow(List<(Object?, int)> side, String kind) => [
          for (final (key, cents) in side)
            (
              switch (key) {
                'saved' => tr("Saved##the income that wasn't spent"),
                'balance' => tr('From your balance'),
                'other' => tr('Other categories'),
                _ => state.category(key as int?).name,
              },
              cents,
              key == 'saved' || key == 'balance' ? 'balance' : kind,
            ),
        ];
    final (sources, uses) = moneyFlow(items, _flowLimit);
    // the middle is the income, or the spending when the balance paid for a part of it
    final short = sources.any((s) => s.$1 == 'balance');

    final span = daysBetween(start, end) + 1;
    final ranges = _ranges(), monthsInRange = totalsByMonth(items, start, end);
    return CustomScrollView(slivers: [
      SliverAppBar.large(title: Text(tr('Statistics##page')), actions: [
        IconButton(
          icon: const Icon(Icons.ios_share),
          tooltip: tr('Export these dates as CSV'),
          onPressed: () => shareCsv(state, start, end, 'kaiji ${iso(start)}_${iso(end)}.csv'),
        ),
        const SettingsButton(),
        const SizedBox(width: 4),
      ]),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        sliver: SliverList.list(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < ranges.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(ranges[i]),
                    selected: range == i,
                    onSelected: (_) => setState(() {
                      range = i;
                      dates = _preset(i, now);
                    }),
                  ),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.date_range_outlined, size: 18),
                label: Text(tr('Custom##other dates than those of the list')),
                selected: range == -1,
                onSelected: (_) => _pickRange(),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text('${fmtDate(start)} – ${fmtDate(end)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: secondaryText(context))),
          const SizedBox(height: 12),
          TileGrid(_tiles(context, state, start, end, now, expenses, incomes)),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Money flow'),
            child: FlowChart(
              sources: flow(sources, 'income'),
              uses: flow(uses, 'expense'),
              total: short ? tr('Spending##all that was spent, a noun') : tr('Income'),
              empty: tr('Nothing in this period.'),
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Spending by category'),
            child:
                BarList(rows: byCategory('expense'), colorKey: 'expense', empty: tr('No expenses in this period.')),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Income by category'),
            child: BarList(rows: byCategory('income'), colorKey: 'income', empty: tr('No income in this period.')),
          ),
          if (span <= _dailyLimit) ...[
            const SizedBox(height: 12),
            SectionCard(title: tr('Spending per day##a chart with a column for each day'), child: _daily(days, now, span)),
          ],
          if (monthsInRange.length >= 2) ...[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('Income and expenses per month'),
              child: ColumnChart(
                labels: [
                  for (final (m, _, _) in monthsInRange)
                    monthsInRange.first.$1.year != monthsInRange.last.$1.year
                        ? tr('{month} ’{year}##month on a chart axis',
                            {'month': monthShort(m.month), 'year': (m.year % 100).toString().padLeft(2, '0')})
                        : monthShort(m.month),
                ],
                titles: [for (final (m, _, _) in monthsInRange) fmtMonth(m.year, m.month)],
                series: [
                  (tr('Income'), 'income', [for (final (_, i, _) in monthsInRange) i]),
                  (tr('Expenses'), 'expense', [for (final (_, _, e) in monthsInRange) e]),
                ],
                planned: [for (final (m, _, _) in monthsInRange) m.isAfter(now)],
                empty: tr('Nothing in this period.'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Balance##the money there is'),
            child: BalanceChart(days: days, today: now, floor: state.plan.minBalance),
          ),
        ]),
      ),
    ]);
  }

  Widget _daily(List<DayInfo> days, DateTime now, int span) {
    String label(DateTime d) {
      // a month: every day number that fits; longer: the 1st (as the month), 8th, 15th, 22nd
      if (d.day == 1) return span <= 31 ? fmtShort(d) : monthShort(d.month);
      return span <= 31 || const {8, 15, 22}.contains(d.day) ? '${d.day}' : '';
    }

    final past = [for (final d in days) if (!d.day.isAfter(now)) d];
    final average = past.isEmpty ? 0 : past.fold(0, (s, d) => s + d.expense) ~/ past.length;
    return ColumnChart(
      labels: [for (final d in days) label(d.day)],
      titles: [for (final d in days) dayTitle(d.day)],
      series: [(tr('Expenses'), 'expense', [for (final d in days) d.expense])],
      planned: [for (final d in days) d.day.isAfter(now)],
      reference: average > 0 ? (average, tr('Average {amount}##of a day', {'amount': money.fmt(average)})) : null,
      empty: tr('No expenses in this period.'),
    );
  }

  List<Widget> _tiles(BuildContext context, KaijiState state, DateTime start, DateTime end, DateTime now,
      List<Item> expenses, List<Item> incomes) {
    final income = incomes.fold(0, (s, i) => s + i.amount), expense = expenses.fold(0, (s, i) => s + i.amount);
    final plannedIn = incomes.where((i) => i.day.isAfter(now)).fold(0, (s, i) => s + i.amount);
    final plannedOut = expenses.where((i) => i.day.isAfter(now)).fold(0, (s, i) => s + i.amount);
    final net = income - expense;
    final last = end.isBefore(now) ? end : now;
    final elapsed = last.isBefore(start) ? 0 : daysBetween(start, last) + 1;
    final String average, averageNote;
    if (elapsed > 0) {
      final spent = expenses.where((i) => !i.day.isAfter(now)).fold(0, (s, i) => s + i.amount);
      average = money.fmt(spent ~/ elapsed);
      averageNote = end.isAfter(now)
          ? trn(elapsed, 'over {n} day so far##an average', 'over {n} days so far##an average')
          : trn(elapsed, 'over {n} day##an average', 'over {n} days##an average');
    } else {
      final span = daysBetween(start, end) + 1;
      average = money.fmt(expense ~/ span);
      averageNote = trn(span, 'planned, over {n} day##an average', 'planned, over {n} days##an average');
    }
    final top = totalsByCategory(expenses, 'expense');
    final largest = expenses.isEmpty
        ? null
        : expenses.reduce((a, b) => b.amount > a.amount || (b.amount == a.amount && b.day.isAfter(a.day)) ? b : a);
    String note(int planned, int count) => planned > 0
        ? tr('incl. {amount} planned##a part of the total is still ahead', {'amount': money.fmt(planned)})
        : trn(count, '{n} entry', '{n} entries');
    return [
      StatTile(
          caption: tr('Income'),
          value: money.fmt(income),
          note: note(plannedIn, incomes.length),
          noteLines: noteLines),
      StatTile(
          caption: tr('Expenses'),
          value: money.fmt(expense),
          note: note(plannedOut, expenses.length),
          noteLines: noteLines),
      StatTile(
        caption: tr('Net##income minus expenses'),
        value: money.fmt(net, sign: true),
        note: income == 0
            ? ''
            : (net >= 0
                ? tr('Saved {percent} of income', {'percent': lang.percent(net / income)})
                : tr('Spent {percent} more than came in', {'percent': lang.percent(-net / income)})),
        noteLines: noteLines,
        color: net < 0 ? critical(context) : null,
      ),
      StatTile(caption: tr('Spending per day##an average'), value: average, note: averageNote, noteLines: noteLines),
      StatTile(
        caption: tr('Biggest category'),
        value: top.isEmpty ? '–' : state.category(top.first.$1).name,
        note: top.isEmpty
            ? tr('No expenses')
            : '${money.fmt(top.first.$2)} · ${shareText('expense', lang.percent(top.first.$2 / expense))}',
        noteLines: noteLines,
      ),
      StatTile(
        caption: tr('Largest expense'),
        value: largest == null ? '–' : money.fmt(largest.amount),
        note: largest == null ? tr('No expenses') : '${describeItem(state, largest).$1} · ${fmtShort(largest.day)}',
      ),
    ];
  }
}
