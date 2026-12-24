/// Settings, the categories, and the first-run setup. Changes apply as soon as they're made.
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../dates.dart';
import '../lang.dart' as lang;
import '../lang.dart' show tr, trn;
import '../models.dart';
import '../money.dart' as money;
import '../store.dart' show salary;
import '../updates.dart';
import 'actions.dart';
import 'look.dart';
import 'sync_page.dart';
import 'widgets.dart';

Map<String, String> _bases() => {'income': tr("This month's income"), 'balance': tr('Everything I have')};
Map<ThemeMode, String> _themes() => {
      ThemeMode.system: tr('Use system setting'),
      ThemeMode.light: tr('Light##theme'),
      ThemeMode.dark: tr('Dark##theme'),
    };

/// Each by its own name, whatever the app's language is.
Map<String, String> _languages() => {'': tr('Use system setting'), ...lang.languages};

/// Monday (0) or Sunday (6), on its own: with a capital first, which some languages leave out
/// inside a sentence.
String _weekday(int day) {
  final name = tr(weekdays[day]);
  return name[0].toUpperCase() + name.substring(1);
}

/// Ask GitHub for the latest release. Asked (Settings → Check for updates), every outcome is
/// told; when Kaiji starts, only a newer version. [ask] is what asks GitHub (the tests answer
/// for it).
Future<void> checkForUpdates({bool asked = false, Future<Release?> Function() ask = latestRelease}) async {
  try {
    final release = await ask();
    if (release != null && isNewer(release.version)) {
      showAction(
          tr('KaiJi {version} is out (current: {current})', {'version': release.version, 'current': appVersion}),
          tr('Download##button'),
          () => launchUrl(release.page, mode: LaunchMode.externalApplication));
    } else if (asked) {
      showMessage(tr('KaiJi is up to date: {version} is the latest', {'version': appVersion}));
    }
  } catch (_) {
    if (asked) showMessage(tr("Couldn't check for updates: GitHub can't be reached right now"));
  }
}

Future<void> openWelcome(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const WelcomePage()));

/// Settings, over the page it was opened from: the navigation bar has room for five, and this is
/// the one that's needed least often. It can be pulled down to sync like the others.
Future<void> openSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => const Scaffold(body: SafeArea(top: false, child: SyncRefresh(child: SettingsPage())))));

/// The gear in a page's app bar.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
      icon: const Icon(Icons.settings_outlined),
      tooltip: tr('Settings##page'),
      onPressed: () => openSettings(context));
}

/// An amount from a dialog: null if cancelled, (true, null) if cleared.
Future<(bool, int?)?> askAmount(BuildContext context, String title,
    {int? initial, bool allowNegative = false, String? note}) {
  final field = TextEditingController(text: initial != null && initial != 0 ? money.editText(initial) : '');
  return showDialog<(bool, int?)>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final textValue = field.text.trim();
      final cents = money.tryParse(textValue, allowNegative: allowNegative);
      final valid = textValue.isEmpty || cents != null;
      return AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (note != null) ...[Text(note), const SizedBox(height: 12)],
          TextField(
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: true, signed: allowNegative),
            decoration: withSymbol(InputDecoration(
              border: const OutlineInputBorder(),
              errorText: valid ? null : tr("That isn't an amount."),
            )),
            onChanged: (_) => setState(() {}),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: valid ? () => Navigator.pop(context, (true, textValue.isEmpty ? null : cents)) : null,
            child: Text(tr('Save##button')),
          ),
        ],
      );
    }),
  );
}

Future<T?> askChoice<T>(BuildContext context, String title, Map<T, String> choices, T current) =>
    showDialog<T>(
      context: context,
      builder: (context) => SimpleDialog(title: Text(title), children: [
        RadioGroup<T>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(children: [
            for (final e in choices.entries) RadioListTile<T>(value: e.key, title: Text(e.value)),
          ]),
        ),
      ]),
    );

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = KaijiScope.of(context);
    final plan = state.plan;
    final comesFrom =
        tr('Left to spend comes from##before a choice: “This month\'s income” or “Everything I have”');
    final keepAtLeast = tr('Keep at least##before an amount: the minimum balance');
    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(text,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
        );
    return CustomScrollView(slivers: [
      SliverAppBar.large(title: Text(tr('Settings##page'))),
      SliverList.list(children: [
        header(tr('Your plan')),
        ListTile(
          leading: const Icon(Icons.flag_outlined),
          title: Text(tr('Starting balance')),
          subtitle: Text(plan.startDate != null
              ? tr('{amount} at the start of {date}##the starting balance',
                  {'amount': money.fmt(plan.startBalance), 'date': fmtDate(plan.startDate!)})
              : tr('Not set: balances add up from your first entry')),
          onTap: () => _startBalance(context, state),
        ),
        ListTile(
          leading: const Icon(Icons.pie_chart_outline),
          title: Text(comesFrom),
          subtitle: Text(_bases()[plan.basis]!),
          onTap: () async {
            final basis = await askChoice(context, comesFrom, _bases(), plan.basis);
            if (basis != null) await state.setPlan(state.plan.copyWith(basis: basis));
          },
        ),
        ListTile(
          leading: const Icon(Icons.eco_outlined),
          title: Text(tr('Monthly savings goal')),
          subtitle: Text(plan.savingsGoal != 0
              ? tr("{amount} set aside from each month's income", {'amount': money.fmt(plan.savingsGoal)})
              : tr('None##no savings goal')),
          onTap: () async {
            final r = await askAmount(context, tr('Monthly savings goal'), initial: plan.savingsGoal,
                note: tr("Set aside from each month's income and not counted as money to spend."));
            if (r != null) await state.setPlan(state.plan.copyWith(savingsGoal: r.$2 ?? 0));
          },
        ),
        ListTile(
          leading: const Icon(Icons.shield_outlined),
          title: Text(keepAtLeast),
          subtitle: Text(plan.minBalance != 0 ? money.fmt(plan.minBalance) : tr('None##no minimum balance')),
          onTap: () async {
            final r = await askAmount(context, keepAtLeast, initial: plan.minBalance,
                note: tr('KaiJi warns you when your balance is heading below this, and never counts it as money '
                    'to spend.'));
            if (r != null) await state.setPlan(state.plan.copyWith(minBalance: r.$2 ?? 0));
          },
        ),
        header(tr('Currency')),
        ListTile(
          leading: const Icon(Icons.sell_outlined),
          title: Text(tr('Currency symbol')),
          subtitle: Text(state.data.currency),
          onTap: () async {
            final symbol = await _askSymbol(context, state.data.currency);
            if (symbol != null) await state.setCurrency(symbol, state.data.decimals);
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.straighten),
          title: Text(tr('Show cents')),
          subtitle: Text(tr('How amounts are shown; cents you enter are always kept')),
          value: state.data.decimals == 2,
          onChanged: (on) => state.setCurrency(state.data.currency, on ? 2 : 0),
        ),
        header(tr('Categories')),
        for (final (kind, icon, title) in [
          ('expense', Icons.shopping_cart_outlined, tr('Expense categories')),
          ('income', Icons.trending_up, tr('Income categories')),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(trn(state.kindCategories(kind).length, '{n} category', '{n} categories')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => CategoriesPage(kind: kind))),
          ),
        header(tr('Calendar and look')),
        ListTile(
          leading: const Icon(Icons.translate),
          title: Text(tr('Language')),
          subtitle: Text(_languages()[state.language] ?? tr('Use system setting')),
          onTap: () async {
            final code = await askChoice(context, tr('Language'), _languages(), state.language);
            if (code != null) await state.setLanguage(code);
          },
        ),
        ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(tr('First day of the week')),
          subtitle: Text(_weekday(state.weekStart == 6 ? 6 : 0)),
          onTap: () async {
            final day = await askChoice(
                context, tr('First day of the week'), {0: _weekday(0), 6: _weekday(6)}, state.weekStart);
            if (day != null) await state.setWeekStart(day);
          },
        ),
        ListTile(
          leading: const Icon(Icons.brightness_6_outlined),
          title: Text(tr('Theme##light or dark')),
          subtitle: Text(_themes()[state.themeMode]!),
          onTap: () async {
            final mode = await askChoice(context, tr('Theme##light or dark'), _themes(), state.themeMode);
            if (mode != null) await state.setThemeMode(mode);
          },
        ),
        if (state.wallpaper != null)
          SwitchListTile(
            secondary: const Icon(Icons.palette_outlined),
            title: Text(tr('Wallpaper colors')),
            subtitle: Text(tr("Use your phone's colors instead of KaiJi green")),
            value: state.wallpaperColors,
            onChanged: state.setWallpaperColors,
          ),
        header(tr('Your data')),
        ListTile(
          leading: const Icon(Icons.ios_share),
          title: Text(tr('Back up')),
          subtitle: Text(tr('Send a copy of all your data somewhere safe. It opens in KaiJi on your PC too.')),
          onTap: () => _backup(context, state),
        ),
        ListTile(
          leading: const Icon(Icons.table_view_outlined),
          title: Text(tr('Export CSV')),
          subtitle: Text(tr('Every entry, with repeating dates up to a year ahead, for a spreadsheet')),
          onTap: () {
            final now = today();
            final first = [for (final e in state.data.entries) e.day, for (final r in state.data.rules) r.start]
                .fold(now, (a, b) => b.isBefore(a) ? b : a);
            shareCsv(state, first, addDays(now, 366), 'kaiji ${iso(now)}.csv');
          },
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: Text(tr('Restore')),
          subtitle: Text(tr('Replace everything with a backup from this phone or from KaiJi on your PC')),
          onTap: () => _restore(context, state),
        ),
        ListenableBuilder(
          listenable: state.syncer,
          builder: (context, _) => ListTile(
            leading: const Icon(Icons.cloud_sync_outlined),
            title: Text(tr('Sync with PostgreSQL')),
            subtitle: Text(state.syncer.describe()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SyncPage())),
          ),
        ),
        header(tr('About##this app')),
        ListTile(
          leading: Image.asset('assets/kaiji.png', width: 24, height: 24),
          title: Text(AppTitle.of(context)),
          subtitle: Text('${tr('Version {version}', {'version': appVersion})} · '
              '${tr('A monthly spending tracker with a calendar that looks ahead')}'),
        ),
        ListTile(
          leading: const Icon(Icons.system_update_outlined),
          title: Text(tr('Check for updates')),
          onTap: () => checkForUpdates(asked: true),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.update),
          title: Text(tr('Check for updates when KaiJi starts')),
          subtitle: Text(tr("KaiJi asks GitHub for the latest release, and only says something when there's a "
              'newer one')),
          value: state.checkUpdates,
          onChanged: state.setCheckUpdates,
        ),
        ListTile(
          leading: const Icon(Icons.replay),
          title: Text(tr('Run setup again')),
          onTap: () => openWelcome(context),
        ),
        ListTile(
          leading: const Icon(Icons.code),
          title: Text(tr('View source##source code')),
          subtitle: Text(tr("KaiJi's code on GitHub")),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => launchUrl(sourcePage, mode: LaunchMode.externalApplication),
        ),
        ListTile(
          leading: const Icon(Icons.gavel_outlined),
          title: Text(tr('Licenses##of the app and its parts')),
          subtitle: Text(tr("KaiJi's license (GPL-3.0) and the open-source parts it's built on")),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => launchUrl(licensesPage, mode: LaunchMode.externalApplication),
        ),
        const SizedBox(height: 32),
      ]),
    ]);
  }

  Future<void> _startBalance(BuildContext context, KaijiState state) async {
    var day = state.plan.startDate ?? today();
    final field = TextEditingController(
        text: state.plan.startDate != null ? money.editText(state.plan.startBalance) : '');
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setState) {
        final value = money.tryParse(field.text, allowNegative: true);
        final valid = field.text.trim().isEmpty || value != null;
        return AlertDialog(
          title: Text(tr('Starting balance')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr("What you had at the start of a day, all accounts together. Every other day's balance is "
                'worked out from it.')),
            const SizedBox(height: 12),
            TextField(
              controller: field,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: withSymbol(InputDecoration(
                  border: const OutlineInputBorder(),
                  errorText: valid ? null : tr("That isn't an amount."))),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined),
              label: Text(tr('At the start of {date}##button to pick the day of the starting balance',
                  {'date': fmtDate(day)})),
              onPressed: () async {
                final picked = await showDatePicker(
                    context: context, initialDate: day, firstDate: DateTime.utc(2000), lastDate: DateTime.utc(2100));
                if (picked != null) setState(() => day = dateOf(picked));
              },
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, 'clear'),
                child: Text(tr('Clear##button: takes the starting balance away'))),
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
            FilledButton(
                onPressed: valid ? () => Navigator.pop(context, 'save') : null, child: Text(tr('Save##button'))),
          ],
        );
      }),
    );
    if (saved == 'clear') {
      await state.setPlan(state.plan.copyWith(startBalance: 0, clearStart: true));
    } else if (saved == 'save') {
      final value = money.tryParse(field.text, allowNegative: true);
      await state.setPlan(value == null
          ? state.plan.copyWith(startBalance: 0, clearStart: true)
          : state.plan.copyWith(startBalance: value, startDate: day));
    }
  }

  Future<String?> _askSymbol(BuildContext context, String current) {
    final custom = TextEditingController(text: money.currencies.contains(current) ? '' : current);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Currency symbol')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final s in money.currencies)
                ChoiceChip(label: Text(s), selected: s == current, onSelected: (_) => Navigator.pop(context, s)),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: custom,
              decoration: InputDecoration(labelText: tr('Another symbol'), border: const OutlineInputBorder()),
              onSubmitted: (v) => Navigator.pop(context, v.trim().isEmpty ? null : v.trim()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, custom.text.trim().isEmpty ? null : custom.text.trim()),
            child: Text(tr('Use##button: this currency symbol')),
          ),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context, KaijiState state) async {
    try {
      final dir = await getTemporaryDirectory();
      final path = p.join(dir.path, 'KaiJi backup ${iso(today())}.db');
      await state.store.backupTo(path);
      await SharePlus.instance.share(ShareParams(files: [XFile(path)], subject: tr('KaiJi backup')));
    } catch (e) {
      showMessage(tr("Couldn't make the backup: {error}##{error} is a message of the phone's", {'error': e}));
    }
  }

  Future<void> _restore(BuildContext context, KaijiState state) async {
    final picked = await FilePicker.pickFile(dialogTitle: tr('Choose a KaiJi backup'));
    if (picked == null || !context.mounted) return;
    final what = state.syncer.enabled
        ? tr('Everything in KaiJi now is replaced by the backup. Sync is on, so the server and your other devices '
            "get the backup's data too.")
        : tr('Everything in KaiJi now is replaced by the backup.');
    if (!await confirm(context, tr('Restore this backup?'), what, yes: tr('Restore'))) return;
    try {
      final temp = (await getTemporaryDirectory()).path;
      // a copy of our own: the picker may hand over a file that isn't on disk
      final copy = File(p.join(temp, 'restore.db'));
      await copy.writeAsBytes(await picked.readAsBytes(), flush: true);
      final before = p.join(temp, 'before restore.db'); // what Undo puts back
      await state.store.backupTo(before);
      await state.restore(copy.path);
      await copy.delete();
      showUndo(tr('Restored {file}##a backup', {'file': picked.name}), () => state.restore(before));
    } on FormatException catch (e) {
      showMessage(e.message);
    } catch (e) {
      showMessage(tr("Couldn't restore: {error}##{error} is a message of the phone's", {'error': e}));
    }
  }
}

// ---------------------------------------------------------------- categories

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key, required this.kind});
  final String kind;

  @override
  Widget build(BuildContext context) {
    final state = KaijiScope.of(context);
    final cats = state.kindCategories(kind);
    return Scaffold(
      appBar: AppBar(title: BarTitle(kind == 'expense' ? tr('Expense categories') : tr('Income categories'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(tr('Category')),
        onPressed: () async {
          final r = await _editCategory(
              context, kind == 'expense' ? tr('New expense category') : tr('New income category'));
          if (r != null) await state.addCategory(kind, r.$1, r.$2);
        },
      ),
      body: ReorderableListView(
        padding: const EdgeInsets.only(bottom: 96),
        onReorderItem: (from, to) {
          final ids = [for (final c in cats) c.id];
          ids.insert(to, ids.removeAt(from));
          state.reorderCategories(ids);
        },
        children: [
          for (final (i, c) in cats.indexed)
            ListTile(
              key: ValueKey(c.id),
              leading: IconBubble(c.icon, kind),
              title: Text(c.name),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: tr('Delete'),
                  onPressed: () => _delete(context, state, c),
                ),
                // drags right away; a long press anywhere on the row does too
                ReorderableDragStartListener(
                  index: i,
                  child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle)),
                ),
              ]),
              onTap: () async {
                final r = await _editCategory(context, tr('Edit category'), name: c.name, icon: c.icon);
                if (r != null) await state.updateCategory(c.id, r.$1, r.$2);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, KaijiState state, Category c) async {
    final uses = await state.store.categoryUses(c.id);
    if (!context.mounted) return;
    final others = [for (final o in state.kindCategories(c.kind)) if (o.id != c.id) o];
    if (uses == 0) {
      if (await confirm(context, tr('Delete “{name}”?', {'name': c.name}), tr('No entries use it.##a category'))) {
        await state.deleteCategory(c.id, null);
      }
      return;
    }
    if (others.isEmpty) {
      showMessage(tr("Can't delete the last category: add another one first, so its entries have somewhere to go."));
      return;
    }
    var target = others.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(tr('Delete “{name}”?', {'name': c.name})),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(trn(uses, '{n} entry uses this category. Move it to:',
                '{n} entries use this category. Move them to:')),
            const SizedBox(height: 8),
            DropdownButton<int>(
              value: target,
              isExpanded: true,
              items: [for (final o in others) DropdownMenuItem(value: o.id, child: Text(o.name))],
              onChanged: (v) => setState(() => target = v!),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Delete'))),
          ],
        ),
      ),
    );
    if (ok == true) await state.deleteCategory(c.id, target);
  }

  /// (name, icon) from a dialog, or null.
  Future<(String, String)?> _editCategory(BuildContext context, String title, {String name = '', String icon = 'TAG'}) {
    final field = TextEditingController(text: name);
    var picked = icon;
    return showDialog<(String, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(
                controller: field,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: tr('Name'), border: const OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 4, runSpacing: 4, children: [
                for (final key in iconChoices.contains(icon) ? iconChoices : [icon, ...iconChoices])
                  IconButton(
                    isSelected: key == picked,
                    icon: Icon(categoryIcon(key)),
                    style: IconButton.styleFrom(
                      backgroundColor: key == picked ? Theme.of(context).colorScheme.primaryContainer : null,
                    ),
                    onPressed: () => setState(() => picked = key),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
            FilledButton(
              onPressed: field.text.trim().isEmpty ? null : () => Navigator.pop(context, (field.text.trim(), picked)),
              child: Text(tr('Save##button')),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- first run

/// First run: the currency, what you have today, and optionally your pay and savings goal.
/// Run again from Settings, it starts from what's set now.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  late final KaijiState state;
  late String symbol;
  late bool cents;
  late final Rule? payRule; // the monthly pay set up here before
  late final DayInfo now;
  late final TextEditingController balance, pay, goal;
  late int payDay;
  late final (int?, int?, int) initial; // what the fields start with: only what changes is saved

  @override
  void initState() {
    super.initState();
    state = KaijiScope.read(context);
    symbol = state.data.currency;
    cents = state.data.decimals == 2;
    final notes = lang.everywhere(salary); // the app may have been in another language then
    payRule = state.data.rules
        .where((r) =>
            r.kind == 'income' && r.freq == 'month' && notes.contains(r.note) && r.until == null && r.times == null)
        .firstOrNull;
    now = state.ledger.days(today(), today()).first;
    balance = TextEditingController(text: state.plan.startDate != null ? money.editText(now.balance) : '');
    pay = TextEditingController(text: payRule != null ? money.editText(payRule!.amount) : '');
    payDay = payRule?.start.day ?? 5;
    goal = TextEditingController(text: state.plan.savingsGoal != 0 ? money.editText(state.plan.savingsGoal) : '');
    initial = (money.tryParse(balance.text, allowNegative: true), money.tryParse(pay.text), payDay);
  }

  @override
  void dispose() {
    balance.dispose();
    pay.dispose();
    goal.dispose();
    super.dispose();
  }

  bool _valid(TextEditingController c, {bool negative = false}) =>
      c.text.trim().isEmpty || money.tryParse(c.text, allowNegative: negative) != null;

  Future<void> _finish(bool apply) async {
    if (apply) {
      final day = today();
      await state.setCurrency(symbol, cents ? 2 : 0);
      var plan = state.plan;
      final value = money.tryParse(balance.text, allowNegative: true);
      if (value != null && value != initial.$1) {
        // what you have now, today's entries included
        plan = plan.copyWith(startBalance: value - (now.income - now.expense), startDate: day);
      }
      plan = plan.copyWith(savingsGoal: money.tryParse(goal.text) ?? 0);
      await state.setPlan(plan);
      final amount = money.tryParse(pay.text);
      if (amount != null && (amount, payDay) != (initial.$2, initial.$3)) {
        // from this month, or the last month that has the day (pay on the 31st starts in a long month)
        var month = ymd(day.year, day.month, 1);
        while (monthBounds(month.year, month.month).$2.day < payDay) {
          month = addMonths(month, -1);
        }
        // by its name in the data: the one the pages show is in the app's language
        final category = payRule?.categoryId ??
            state.data.categories.where((c) => c.kind == 'income' && c.name == 'Salary').firstOrNull?.id;
        final v = EntryValues(
            kind: 'income', amount: amount, categoryId: category, day: ymd(month.year, month.month, payDay),
            note: payRule?.note ?? tr(salary), freq: 'month');
        if (payRule != null) {
          await state.changeFrom(payRule!.id, v); // the new pay from this month on
        } else {
          await state.saveEntry(v);
        }
      }
    }
    await state.setWelcomed();
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ok = _valid(balance, negative: true) && _valid(pay) && _valid(goal);
    InputDecoration field(String label, {String? hint, bool error = false}) => withSymbol(
        InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            errorText: error ? tr("That isn't an amount.") : null),
        symbol: symbol);
    return Scaffold(
      appBar: AppBar(
          title: BarTitle(tr('Welcome to {app}', {'app': AppTitle.of(context)})),
          automaticallyImplyLeading: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Text(
            tr('A few numbers so KaiJi can tell you how much you can spend. All of them can be changed later in '
                "Settings.##Settings is the page's name"),
            style: text.bodyLarge),
        const SizedBox(height: 20),
        Text(tr('Currency'), style: text.labelLarge?.copyWith(color: secondaryText(context))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in {...money.currencies, symbol})
            ChoiceChip(
              label: Text(s),
              selected: s == symbol,
              onSelected: (_) => setState(() {
                symbol = s;
                final code = money.symbols.entries.where((e) => e.value == s).firstOrNull?.key ?? '';
                cents = !money.noDecimals.contains(code);
              }),
            ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Show cents')),
          value: cents,
          onChanged: (v) => setState(() => cents = v),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: balance,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: field(tr('Money you have today'),
              hint: tr('e.g. {amount}', {'amount': lang.localize('52,000')}),
              error: !_valid(balance, negative: true)),
          onChanged: (_) => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text(tr('All your accounts together; KaiJi works out the balance of every day from here.'),
              style: text.bodySmall?.copyWith(color: tertiaryText(context))),
        ),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: pay,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: field(tr('Monthly pay'), hint: tr('optional'), error: !_valid(pay)),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: DropdownButtonFormField<int>(
              initialValue: payDay,
              decoration: InputDecoration(
                  labelText: tr('On day##a short label: the day of the month the pay comes'),
                  border: const OutlineInputBorder()),
              items: [for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('$d'))],
              onChanged: (v) => setState(() => payDay = v!),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: goal,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: field(tr('Savings goal per month'), hint: tr('optional'), error: !_valid(goal)),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: ok ? () => _finish(true) : null, child: Text(tr('Get started'))),
        const SizedBox(height: 8),
        TextButton(onPressed: () => _finish(false), child: Text(tr('Skip##button, the setup'))),
      ]),
    );
  }
}
