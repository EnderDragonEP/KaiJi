/// Today: how much you can spend, at a glance, and what's coming up.
library;

import 'package:flutter/material.dart';

import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../money.dart' as money;
import 'actions.dart';
import 'charts.dart';
import 'look.dart';
import 'settings_page.dart';
import 'widgets.dart';

const _upcomingDays = 30, _upcomingRows = 8, _lookahead = 60;
const _back = 30, _ahead = 90; // days on the chart

class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = KaijiScope.of(context);
    final ledger = state.ledger;
    final now = today();
    final floor = state.plan.minBalance;
    final plan = ledger.monthPlan(now.year, now.month, now);
    final month = monthName(now.month);
    final day = ledger.days(now, now).first;
    final (lowDay, low) = ledger.lowest(addDays(now, 1), addDays(now, _lookahead));
    final minimum = money.fmt(floor);
    final text = Theme.of(context).textTheme;

    Widget? notice;
    if (state.plan.startDate == null) {
      notice = NoticeCard(
        icon: Icons.account_balance_wallet_outlined,
        title: tr('Add your current balance'),
        text: tr("KaiJi works out every day's balance from it, so the calendar can show what you'll have on any day."),
        action: tr('Set up##button'),
        onAction: () => openWelcome(context),
      );
    } else if ((low < day.balance ? low : day.balance) < floor) {
      final (d, v) = low < day.balance ? (lowDay, low) : (now, day.balance);
      notice = NoticeCard(
        icon: Icons.warning_amber_rounded,
        warning: true,
        title: d == now
            ? tr('Your balance is {amount}##now, and it is too low', {'amount': money.fmt(v)})
            : tr('Your balance drops to {amount} on {date}', {'amount': money.fmt(v), 'date': fmtShort(d)}),
        text: floor != 0
            ? tr("That's below your minimum of {amount}.", {'amount': minimum})
            : tr("That's below zero."),
      );
    } else if (plan.basis == 'income' && plan.income == 0) {
      notice = NoticeCard(
        icon: Icons.info_outline,
        title: tr('No income in {month} yet', {'month': month}),
        text: tr("Left to spend comes from this month's income. Add your pay as a repeating entry, or plan by "
            'your balance in Settings.##“Left to spend” as on this page, “Settings” as the page is called'),
        action: tr('Add income'),
        onAction: () => addEntry(context, kind: 'income', repeat: 'month'),
      );
    }

    // the hero
    final left = plan.left;
    final pool = plan.expense + (left > 0 ? left : 0);
    final used = pool > 0 ? plan.expense / pool : 0.0;
    final ringColor = left < 0
        ? critical(context)
        : (used >= 0.9 ? series(context, 'caution') : Theme.of(context).colorScheme.primary);
    String eyebrow, big, sub;
    Color? bigColor;
    if (plan.income == 0 && plan.expense == 0 && left == 0) {
      eyebrow = tr('Left to spend in {month}', {'month': month});
      big = money.fmt(0);
      sub = tr('Add what comes in and goes out this month, and KaiJi works out what you can spend');
    } else if (left > 0) {
      eyebrow = tr('Left to spend in {month}', {'month': month});
      big = money.fmt(left);
      sub = plan.daysLeft > 1
          ? trn(plan.daysLeft, 'About {amount} a day for the {n} day left',
              'About {amount} a day for the {n} days left', {'amount': money.fmt(plan.perDay)})
          : tr('Today is the last day of the month');
    } else if (plan.basis == 'income' && plan.budgetRoom <= plan.cashRoom) {
      eyebrow = left < 0
          ? tr('Over budget in {month}', {'month': month})
          : tr('Nothing left to spend in {month}', {'month': month});
      big = money.fmt(left);
      bigColor = left < 0 ? critical(context) : null;
      final over = money.fmt(-left);
      if (left < 0 && plan.goal != 0) {
        sub = tr("Expenses are {amount} more than {month}'s income and your savings goal allow",
            {'amount': over, 'month': month});
      } else if (left < 0) {
        sub = tr("Expenses are {amount} more than {month}'s income allows", {'amount': over, 'month': month});
      } else if (plan.goal != 0) {
        sub = tr("Expenses and your savings goal use up {month}'s income", {'month': month});
      } else {
        sub = tr("Expenses use up {month}'s income", {'month': month});
      }
    } else {
      eyebrow = tr('Nothing left to spend in {month}', {'month': month});
      big = money.fmt(0);
      final lowest = money.fmt(plan.lowest), date = fmtShort(plan.lowestDay);
      sub = floor != 0
          ? tr('Your balance is heading for {amount} on {date}, below your minimum of {minimum}',
              {'amount': lowest, 'date': date, 'minimum': minimum})
          : tr('Your balance is heading for {amount} on {date}, below zero', {'amount': lowest, 'date': date});
    }
    final toPay = plan.plannedExpense, goal = plan.basis == 'income' ? plan.goal : 0;
    var detail = '';
    if (toPay != 0 && goal != 0) {
      detail = tr(
          'Already counts {amount} still to pay and {goal} for savings.##they are taken off what is left to spend',
          {'amount': money.fmt(toPay), 'goal': money.fmt(goal)});
    } else if (toPay != 0) {
      detail = tr('Already counts {amount} still to pay.##it is taken off what is left to spend',
          {'amount': money.fmt(toPay)});
    } else if (goal != 0) {
      detail = tr('Already counts {amount} for savings.##it is taken off what is left to spend',
          {'amount': money.fmt(goal)});
    }
    final limited = left > 0 && plan.limitedByBalance;
    if (limited) {
      final date = fmtShort(plan.lowestDay);
      final kept = floor != 0
          ? tr(
              'Kept down so your balance stays above your minimum of {amount} on {date}.'
              '##what is left to spend is kept down',
              {'amount': minimum, 'date': date})
          : tr('Kept down so your balance stays above zero on {date}.##what is left to spend is kept down',
              {'date': date});
      detail = lang.sentences([kept, detail]);
    }

    final upcoming = ledger.upcoming(now, _upcomingDays);
    final shown = upcoming.take(_upcomingRows).toList();
    final more = upcoming.length - shown.length;
    final spentCount = day.items.where((i) => i.kind == 'expense').length;
    final start = state.plan.startDate;
    final lowNote = [
      fmtDay(lowDay),
      if (low < floor) floor != 0 ? tr('below your minimum of {amount}', {'amount': minimum}) : tr('below zero'),
    ].join(' · ');

    return CustomScrollView(slivers: [
      SliverAppBar.large(
        title: Text(tr('Today##page')),
        actions: [
          Text(fmtToday(now),
              style: text.bodyMedium?.copyWith(color: secondaryText(context))),
          const SizedBox(width: 4),
          const SettingsButton(),
          const SizedBox(width: 4),
        ],
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        sliver: SliverList.list(children: [
          if (notice != null) ...[notice, const SizedBox(height: 12)],
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: left < 0 ? 1 : used.clamp(0, 1).toDouble(),
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        color: ringColor,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14), // a long word gets smaller, clear of the ring
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(
                              left < 0
                                  ? tr('Over##in the ring, when more was spent than planned')
                                  : lang.percent(used.clamp(0, 1).toDouble()),
                              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                          Text(
                              left < 0
                                  ? tr('budget##in the ring, under the word Over: over budget')
                                  : tr('used##in the ring, under a percentage: 83% used'),
                              style: text.labelSmall?.copyWith(color: secondaryText(context))),
                        ]),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(eyebrow, style: text.bodyMedium?.copyWith(color: secondaryText(context))),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(big,
                          style: text.displaySmall?.copyWith(fontWeight: FontWeight.w600, color: bigColor)),
                    ),
                    Text(sub, style: text.bodyMedium?.copyWith(color: secondaryText(context))),
                    if (detail.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(detail,
                          style: text.bodySmall
                              ?.copyWith(color: limited ? series(context, 'caution') : tertiaryText(context))),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          TileGrid([
            StatTile(
              caption: tr('Balance now'),
              value: money.fmt(day.balance),
              note: start != null
                  ? tr('Counting from {amount} on {date}##the balance that was entered for that day',
                      {'amount': money.fmt(state.plan.startBalance), 'date': fmtDate(start)})
                  : tr('No starting balance yet'),
              noteLines: noteLines,
              color: day.balance < floor ? critical(context) : null,
            ),
            StatTile(
              caption: tr('End of {month}', {'month': month}),
              value: '≈ ${money.fmt(plan.closing)}',
              note: tr('{amount} from today##how much the balance changes by then',
                  {'amount': money.fmt(plan.closing - day.balance, sign: true)}),
              noteLines: noteLines,
            ),
            StatTile(
              caption: trn(_lookahead, 'Lowest in the next {n} day', 'Lowest in the next {n} days'),
              value: money.fmt(low),
              note: lowNote,
              noteLines: noteLines,
              color: low < floor ? critical(context) : null,
            ),
            StatTile(
              caption: tr('Spent today'),
              value: money.fmt(day.expense),
              note: spentCount > 0 ? trn(spentCount, '{n} expense', '{n} expenses') : tr('Nothing spent yet'),
            ),
          ]),
          const SizedBox(height: 12),
          SectionCard(
            title: trn(_upcomingDays, 'Coming up · next {n} day', 'Coming up · next {n} days'),
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(right: 12, bottom: 8),
                    child: Text(
                        tr('Nothing planned. Add your pay, rent and bills as repeating entries and they show up '
                            'here before they happen.'),
                        style: TextStyle(color: secondaryText(context))),
                  )
                : Column(children: [
                    for (final (item, balance) in shown)
                      EntryTile(
                        item: item,
                        dated: true,
                        balance: balance,
                        onTap: () => editItem(context, item),
                        onMenu: () => itemMenu(context, item),
                      ),
                    if (more > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Text(trn(more, '…and {n} more in the calendar', '…and {n} more in the calendar'),
                            style: text.bodySmall?.copyWith(color: tertiaryText(context))),
                      ),
                  ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Balance · last {back} days and next {ahead}', {'back': _back, 'ahead': _ahead}),
            child: BalanceChart(
                days: ledger.days(addDays(now, -_back), addDays(now, _ahead)), today: now, floor: floor),
          ),
        ]),
      ),
    ]);
  }
}
