import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/app_state.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/store.dart';
import 'package:kaiji/src/ui/estimator_page.dart';
import 'package:kaiji/src/ui/home.dart';
import 'package:kaiji/src/ui/settings_page.dart';
import 'package:kaiji/src/updates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('kaiji_app_'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A 411 x 914 phone, and Kaiji on a fresh database (with the sample data if asked).
  Future<KaijiState> start(WidgetTester tester, {bool welcomed = true, bool sample = false, bool dark = false}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    // in English, whatever languages the PC that runs the tests has
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferences.setMockInitialValues({'welcomed': welcomed, if (dark) 'theme': 'dark'});
    final state = (await tester.runAsync(() async {
      final store = await Store.open(databaseFactoryFfiNoIsolate, '${dir.path}/kaiji.db', currency: ('NT\$', 0));
      if (sample) await fillSample(store);
      return KaijiState.open(store);
    }))!;
    addTearDown(() => tester.runAsync(state.store.db.close));
    await tester.pumpWidget(KaijiApp(state: state));
    await tester.pumpAndSettle();
    return state;
  }

  Finder nav(String page) => find.descendant(of: find.byType(NavigationBar), matching: find.text(page));

  /// Settings, from the gear in the app bar of the page on show.
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
  }

  Future<void> openEstimator(WidgetTester tester) async {
    await tester.tap(nav('Estimator'));
    await tester.pumpAndSettle();
  }

  Finder scrollOf(Type page) => find.descendant(of: find.byType(page), matching: find.byType(Scrollable)).first;

  testWidgets('the first run asks for the balance and the pay, then shows Today', (tester) async {
    final state = await start(tester, welcomed: false);
    expect(find.text('Welcome to KaiJi'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Money you have today'), '52,000');
    await tester.enterText(find.widgetWithText(TextField, 'Monthly pay'), '42000');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(find.text('Left to spend in ${months[today().month - 1]}'), findsOneWidget);
    expect(state.welcomed, isTrue);
    expect(state.ledger.days(today(), today()).single.balance, 5200000);
    final pay = state.data.rules.single;
    expect((pay.note, pay.amount, pay.freq), ('Salary', 4200000, 'month'));
  });

  testWidgets("the name has 開吉 when one of the phone's languages is Chinese", (tester) async {
    await start(tester, welcomed: false);
    String recentApps() => tester.widget<Title>(find.byType(Title)).title;
    expect(find.text('Welcome to KaiJi'), findsOneWidget);
    expect(recentApps(), 'KaiJi');

    // Chinese added as a second language while the app is open
    tester.platformDispatcher.localesTestValue = const [
      Locale('en', 'US'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
    ];
    await tester.pumpAndSettle();
    expect(find.text('Welcome to KaiJi 開吉'), findsOneWidget);
    expect(recentApps(), 'KaiJi 開吉');

    await tester.enterText(find.widgetWithText(TextField, 'Money you have today'), '52,000');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await openSettings(tester);
    final about = find.widgetWithText(ListTile, 'KaiJi 開吉');
    await tester.scrollUntilVisible(about, 300, scrollable: scrollOf(SettingsPage));
    expect(find.descendant(of: about, matching: find.textContaining('Version $appVersion')), findsOneWidget);

    // and taken away again, with Settings open: English in a country that isn't Chinese-speaking
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'KaiJi'), findsOneWidget);
    expect(about, findsNothing);
    expect(recentApps(), 'KaiJi');
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('every page lays out with a few months of data (${dark ? 'dark' : 'light'})', (tester) async {
      await start(tester, sample: true, dark: dark);
      await tester.tap(nav('Statistics'));
      await tester.pumpAndSettle();
      for (final range in ['Last month', '3 months', '12 months', 'This month']) {
        await tester.ensureVisible(find.text(range));
        await tester.pumpAndSettle();
        await tester.tap(find.text(range));
        await tester.pumpAndSettle();
        expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, range)).selected, isTrue);
      }
      for (final page in ['Today', 'Calendar', 'Statistics', 'Repeating', 'Estimator']) {
        await tester.tap(nav(page));
        await tester.pumpAndSettle();
        await tester.fling(find.byType(Scrollable).hitTestable().first, const Offset(0, -2000), 3000);
        await tester.pumpAndSettle();
      }
      await openSettings(tester);
      await tester.fling(find.byType(Scrollable).hitTestable().first, const Offset(0, -2000), 3000);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('+ adds an expense, arithmetic and all', (tester) async {
    final state = await start(tester);
    await tester.tap(find.byTooltip('Add an entry'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '120+35');
    await tester.pump();
    expect(find.text('= NT\$155'), findsOneWidget);
    await tester.tap(find.text('Transport'));
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    final e = state.data.entries.single;
    expect((e.amount, e.day, state.category(e.categoryId).name), (15500, today(), 'Transport'));
    expect(find.text('1 expense'), findsOneWidget); // under Spent today
  });

  testWidgets('a date of a repeating entry can be skipped, and the skip undone', (tester) async {
    final day = addDays(today(), 3);
    final state = await start(tester);
    await tester.runAsync(() => state.saveEntry(
        EntryValues(kind: 'expense', amount: 39000, categoryId: null, day: day, note: 'Netflix', freq: 'month')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Netflix'), 200);
    await tester.longPress(find.text('Netflix'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip this date'));
    await tester.pumpAndSettle();
    expect(state.data.rules.single.skips, {day});
    expect(find.text('Netflix'), findsNothing); // the next is more than 30 days away

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(state.data.rules.single.skips, isEmpty);
    expect(find.text('Netflix'), findsOneWidget);
  });

  testWidgets('the calendar adds on the day picked in it', (tester) async {
    final state = await start(tester);
    await tester.tap(nav('Calendar'));
    await tester.pumpAndSettle();
    final day = ymd(today().year, today().month, today().day == 15 ? 16 : 15);
    await tester.tap(find.text('${day.day}').first);
    await tester.pumpAndSettle();
    expect(find.text(fmtLong(day)), findsOneWidget);
    await tester.tap(find.byTooltip('Add an entry'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '80');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(state.data.entries.single.day, day);
  });

  testWidgets('categories can be added in Settings', (tester) async {
    final state = await start(tester);
    await openSettings(tester);
    await tester.ensureVisible(find.text('Expense categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Pets');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(state.kindCategories('expense').last.name, 'Pets');
    expect(find.text('Pets'), findsOneWidget);
  });

  testWidgets('sync is off until set up, and Connect waits for a server', (tester) async {
    final state = await start(tester);
    await openSettings(tester);
    await tester.scrollUntilVisible(find.text('Sync with PostgreSQL'), 300,
        scrollable: find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    expect(find.text('Off: your data is only on this phone'), findsOneWidget);
    await tester.tap(find.text('Sync with PostgreSQL'));
    await tester.pumpAndSettle();
    final connect = find.widgetWithText(FilledButton, 'Connect');
    expect(tester.widget<FilledButton>(connect).onPressed, isNull); // no server yet
    await tester.enterText(find.widgetWithText(TextField, 'Server'), '192.168.1.150');
    await tester.pump();
    expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
    expect(state.syncer.enabled, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an update check says what it found', (tester) async {
    await start(tester);
    Future<void> check(Future<Release?> Function() ask, {bool asked = true}) async {
      ScaffoldMessenger.of(tester.element(find.byType(HomeShell))).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await checkForUpdates(asked: asked, ask: ask);
      await tester.pumpAndSettle();
    }

    await check(() async => Release('9.0.0', releasesPage), asked: false);
    expect(find.text('KaiJi 9.0.0 is out (current: $appVersion)'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    await check(() async => null);
    expect(find.textContaining('up to date'), findsOneWidget);
    await check(() async => throw const SocketException('offline'));
    expect(find.textContaining("Couldn't check"), findsOneWidget);
    await check(() async => null, asked: false); // at start-up, nothing to say
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('About links to the source and the licenses', (tester) async {
    await start(tester);
    await openSettings(tester);
    final licenses = find.widgetWithText(ListTile, 'Licenses');
    await tester.scrollUntilVisible(licenses, 300,
        scrollable: find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'View source'), findsOneWidget);
    expect(licenses, findsOneWidget);
    expect(sourcePage.toString(), 'https://github.com/EnderDragonEP/KaiJi');
    expect(licensesPage.path, endsWith('/THIRD_PARTY_NOTICES.md'));
  });

  testWidgets('checking for updates at start-up can be turned off in Settings', (tester) async {
    final state = await start(tester);
    expect(state.checkUpdates, isTrue); // on unless turned off
    await openSettings(tester);
    final toggle = find.widgetWithText(SwitchListTile, 'Check for updates when KaiJi starts');
    await tester.scrollUntilVisible(toggle, 300,
        scrollable: find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(state.checkUpdates, isFalse);
    expect(state.prefs.getBool('check_updates'), isFalse);
  });

  testWidgets('the pages can be pulled down to sync only while sync is on', (tester) async {
    final state = await start(tester);
    expect(find.byType(RefreshIndicator), findsNothing);
    state.syncer.state = 'on'; // as after Syncer.start, without a server to reach
    await tester.pumpWidget(KaijiApp(state: state));
    await tester.tap(nav('Repeating'));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshIndicator), findsOneWidget); // the page on show
    await openSettings(tester);
    expect(find.byType(RefreshIndicator), findsOneWidget); // Settings, over it
    state.syncer.state = 'off';
  });

  testWidgets('Settings opens from the gear, and back returns to the page', (tester) async {
    await start(tester);
    expect(nav('Settings'), findsNothing); // not a tab
    await tester.tap(nav('Repeating'));
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.textContaining('No repeating entries yet'), findsOneWidget); // Repeating, as it was left
  });

  testWidgets('the Estimator says when a target is reached, and keeps what was typed', (tester) async {
    final state = await start(tester, sample: true);
    await openEstimator(tester);
    expect(find.text("You'll have NT\$300,000 on"), findsOneWidget); // the sample's target

    final box = find.widgetWithText(TextField, 'I want to have');
    await tester.enterText(box, '100k+150k');
    await tester.pump();
    expect(find.text("You'll have NT\$250,000 on"), findsOneWidget); // right away
    expect(find.text('= NT\$250,000'), findsOneWidget);
    expect(state.estimate.$1, 30000000); // kept once the box is left
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.estimate.$1, 25000000);
    expect(tester.widget<TextField>(box).controller!.text, '250,000'); // the calculation became its result

    // Kaiji opened again: the box has what was kept
    await tester.pumpWidget(const SizedBox());
    final again = (await tester.runAsync(() => KaijiState.open(state.store)))!;
    await tester.pumpWidget(KaijiApp(state: again));
    await tester.pumpAndSettle();
    await openEstimator(tester);
    expect(find.text("You'll have NT\$250,000 on"), findsOneWidget);
    expect(tester.widget<TextField>(box).controller!.text, '250,000');
    await tester.scrollUntilVisible(find.textContaining('Balance ahead · the next'), 300,
        scrollable: scrollOf(EstimatorPage));
  });

  testWidgets("the Estimator says when what's typed isn't an amount, and doesn't keep it", (tester) async {
    final state = await start(tester, sample: true);
    await openEstimator(tester);
    final box = find.widgetWithText(TextField, 'I want to have');
    await tester.enterText(box, '12 apples');
    await tester.pump();
    expect(find.text("That isn't an amount."), findsOneWidget);
    expect(find.text('Enter the amount you want to have.'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.estimate.$1, 30000000); // what was kept stays

    await tester.enterText(box, ''); // emptied: no target at all
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.estimate.$1, isNull);
    expect(find.text("That isn't an amount."), findsNothing);

    // the average can be typed over, and that is kept too
    final spending = find.widgetWithText(TextField, 'Everyday spending a month');
    expect(find.text('Your average'), findsOneWidget);
    await tester.enterText(spending, '12,000');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.estimate.$2, 1200000);
    expect(find.textContaining('Typed · your average is'), findsOneWidget);
  });

  testWidgets('the Estimator tries a purchase in installments, and makes a repeating entry of it', (tester) async {
    final state = await start(tester, sample: true);
    await openEstimator(tester);
    final page = scrollOf(EstimatorPage);
    final price = find.widgetWithText(TextField, 'Price');
    final button = find.ancestor(
        of: find.text('Add as repeating entry'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    await tester.scrollUntilVisible(find.text('Add as repeating entry'), 300, scrollable: page);
    await tester.pumpAndSettle();
    expect(find.text('Enter a price'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.enterText(price, '36,000');
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Camera');
    await tester.pump();
    expect(find.text('NT\$3,000'), findsOneWidget); // each of the 12 payments
    expect(find.textContaining('12 payments, the last on'), findsOneWidget);
    expect(find.text('No interest'), findsOneWidget);
    expect(find.textContaining(' later'), findsOneWidget); // the target, with the purchase
    expect(state.data.meta.keys.where((k) => k.startsWith('estimate_')), ['estimate_target']); // not kept

    await tester.enterText(find.widgetWithText(TextField, 'Down payment'), '40,000');
    await tester.pump();
    expect(find.text('The down payment is the whole price'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Down payment'), '-5');
    await tester.pump();
    expect(find.text("The down payment isn't an amount"), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Down payment'), '0'); // none
    await tester.pump();
    expect(find.text('NT\$3,000'), findsOneWidget);
    expect(find.text("That isn't an amount."), findsNothing);

    await tester.scrollUntilVisible(find.text('Add as repeating entry'), 200, scrollable: page);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add as repeating entry'));
    await tester.pumpAndSettle();
    expect(find.text('Add expense'), findsOneWidget);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Amount')).controller!.text, '3,000');
    // it ends "After" 12 times
    await tester.scrollUntilVisible(find.textContaining('12 times: the last is on'), 300,
        scrollable: find.byType(Scrollable).hitTestable().first);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final rule = state.data.rules.last;
    expect((rule.note, rule.amount, rule.freq, rule.times, rule.start), ('Camera', 300000, 'month', 12, today()));
    // it's in the forecast now, and the form is emptied: it isn't tried on top of itself
    expect(tester.widget<TextField>(price).controller!.text, isEmpty);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Name')).controller!.text, isEmpty);
    expect(find.text('Enter a price'), findsOneWidget);
  });

  testWidgets("the Estimator keeps what's typed when Kaiji is left, and shows a target from another device",
      (tester) async {
    final state = await start(tester, sample: true);
    await openEstimator(tester);
    final box = find.widgetWithText(TextField, 'I want to have');
    await tester.tap(box);
    await tester.pump();
    // the box has the cursor, but nothing was typed in it: a target that came by sync shows
    await tester.runAsync(() => state.setEstimate(50000000, null, 3));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, '500,000');
    expect(find.text("You'll have NT\$500,000 on"), findsOneWidget);

    // typed, and Kaiji left with the cursor still in the box
    await tester.enterText(box, '250000');
    await tester.pump();
    expect(state.estimate.$1, 50000000);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    expect(state.estimate.$1, 25000000);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    // a box that is being typed in is left alone
    await tester.enterText(box, '26');
    await tester.pump();
    await tester.runAsync(() => state.setEstimate(70000000, null, 3));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, '26');
  });
}
