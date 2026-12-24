// The screens in other languages, and what happens to them when the language changes.
import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/app_state.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/lang.dart' as lang;
import 'package:kaiji/src/store.dart';
import 'package:kaiji/src/translations.g.dart';
import 'package:kaiji/src/ui/estimator_page.dart';
import 'package:kaiji/src/ui/home.dart';
import 'package:kaiji/src/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample.dart';

/// A made-up language that says every text in brackets: one without them wasn't given to tr.
class Brackets extends MapBase<String, Object> {
  @override
  Object? operator [](Object? key) => '⟦${(key! as String).split('##').first}⟧';
  @override
  void operator []=(String key, Object value) {}
  @override
  void clear() {}
  @override
  Iterable<String> get keys => const [];
  @override
  Object? remove(Object? key) => null;
}

/// Letters as wide as a phone's: a test's own font has squares, half as wide again, and German
/// or French words that fit on a phone don't fit with those.
Future<void> loadRoboto() async {
  final folder = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final weight in ['regular', 'medium', 'bold']) {
    roboto.addFont(File('$folder/roboto-$weight.ttf').readAsBytes().then((bytes) => ByteData.view(bytes.buffer)));
  }
  await roboto.load();
}

void main() {
  sqfliteFfiInit();
  setUpAll(loadRoboto);
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('kaiji_language_'));
  tearDown(() {
    dir.deleteSync(recursive: true);
    lang.use('en');
  });

  Future<KaijiState> start(WidgetTester tester, {bool sample = true, double height = 914, Map<String, Object> prefs = const {}}) async {
    tester.view.physicalSize = Size(1080, height * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferences.setMockInitialValues({'welcomed': true, ...prefs});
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

  Finder nav(IconData icon) => find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon));
  String said(String code, String text) => translations[code]![text]! as String;

  testWidgets('a language picked in Settings is there at once, and Settings stays open', (tester) async {
    final state = await start(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    Future<void> pick(String wanted) async {
      final tile = find.widgetWithIcon(ListTile, Icons.translate);
      await tester.scrollUntilVisible(tile, 200,
          scrollable: find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text(wanted).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await pick('Deutsch');
    expect((state.language, lang.code), ('de', 'de'));
    expect(state.prefs.getString('language'), 'de');
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text(said('de', 'Settings##page')), findsWidgets); // large, and small for when it scrolls
    expect(find.text('Settings'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Deutsch'), findsOneWidget);

    await pick('日本語');
    expect(find.text(said('ja', 'Settings##page')), findsWidgets);
    // the page under it, which was built in English
    await tester.tap(find.byType(BackButton)); // pageBack looks for the word Back
    await tester.pumpAndSettle();
    for (final page in ['Today', 'Calendar', 'Statistics', 'Repeating', 'Estimator']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(said('ja', '$page##page'))),
          findsOneWidget);
    }
    expect(find.text('Coming up · next 30 days'), findsNothing);
  });

  testWidgets("the phone's own language is followed, until one is picked", (tester) async {
    final state = await start(tester);
    expect(lang.code, 'en');
    tester.platformDispatcher.localesTestValue = const [Locale('it', 'IT'), Locale('fr', 'FR')];
    await tester.pumpAndSettle();
    expect(lang.code, 'fr'); // the first that there is
    expect(find.text(said('fr', 'Balance now')), findsOneWidget);
    expect(find.textContaining('\u00a0NT\$'), findsWidgets); // and its amounts
    await tester.runAsync(() => state.setLanguage('ko'));
    await tester.pumpAndSettle();
    expect(find.text(said('ko', 'Balance now')), findsOneWidget);
    tester.platformDispatcher.localesTestValue = const [Locale('es', 'MX')];
    await tester.pumpAndSettle();
    expect(lang.code, 'ko');
    await tester.runAsync(() => state.setLanguage(''));
    await tester.pumpAndSettle();
    expect(find.text(said('es', 'Balance now')), findsOneWidget);
    expect(find.textContaining('NT\$63,'), findsNothing);
    expect(find.textContaining('NT\$'), findsWidgets); // in Mexico the symbol stays in front
  });

  testWidgets('every text on the pages is one that can be translated', (tester) async {
    todayIs = ymd(2026, 10, 30);
    addTearDown(() => todayIs = null);
    final state = await start(tester, height: 5000);
    lang.useTexts(Brackets());
    await tester.runAsync(() => state.changed(local: false)); // the categories' names are kept with the data
    await tester.pumpWidget(KaijiApp(key: UniqueKey(), state: state));
    await tester.pumpAndSettle();
    // what the household typed, names, and what is only figures and signs
    final own = RegExp(
        r'Rent|Salary|Phone bill|Netflix|Insurance|Laptop|Lunch|Coffee|MRT|Groceries|Uniqlo|Dinner with friends|'
        r'Shoe refund|Train to Tainan|KaiJi|NT\$|English|Deutsch|Español|Français|'
        r'Back'); // the arrow of an app bar: Flutter's own, in its own translation
    final bare = <String>{};
    void look(Element element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      final text = switch (widget) {
        RichText() => widget.text.toPlainText(),
        Tooltip() => widget.message ?? '',
        _ => '',
      };
      var rest = text.replaceAll(own, '');
      while (rest.contains(RegExp('⟦[^⟦⟧]*⟧'))) {
        rest = rest.replaceAll(RegExp('⟦[^⟦⟧]*⟧'), '');
      }
      if (RegExp('[A-Za-z]{2}').hasMatch(rest)) bare.add(text);
      element.visitChildren(look);
    }

    void check() {
      tester.element(find.byType(HomeShell)).visitChildren(look);
      expect(bare, isEmpty);
    }

    for (final icon in [
      Icons.today, Icons.calendar_month_outlined, Icons.insert_chart_outlined, Icons.event_repeat_outlined, //
      Icons.calculate_outlined,
    ]) {
      await tester.tap(nav(icon));
      await tester.pumpAndSettle();
      check();
    }
    await tester.tap(find.byIcon(Icons.settings_outlined).first);
    await tester.pumpAndSettle();
    tester.element(find.byType(SettingsPage)).visitChildren(look);
    expect(bare, isEmpty);
  });

  testWidgets('every page lays out in every language', (tester) async {
    todayIs = ymd(2026, 10, 30);
    addTearDown(() => todayIs = null);
    final state = await start(tester);
    for (final code in lang.languages.keys) {
      await tester.runAsync(() => state.setLanguage(code));
      await tester.pumpAndSettle();
      for (final icon in [
        Icons.calendar_month_outlined, Icons.insert_chart_outlined, Icons.event_repeat_outlined, //
        Icons.calculate_outlined, Icons.today_outlined,
      ]) {
        await tester.tap(nav(icon));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: code);
      }
    }
  });

  testWidgets('the amounts in the Estimator stay the same amounts in another language', (tester) async {
    final state = await start(tester, height: 3000);
    await tester.tap(nav(Icons.calculate_outlined));
    await tester.pumpAndSettle();
    final boxes = find.descendant(of: find.byType(EstimatorPage), matching: find.byType(TextField));
    String text(int i) => tester.widget<TextField>(boxes.at(i)).controller!.text;
    InputDecoration look(int i) => tester.widget<TextField>(boxes.at(i)).decoration!;
    Future<void> speak(String code, String region) async {
      tester.platformDispatcher.localesTestValue = [Locale(code.split('-').first, region)];
      await tester.runAsync(() => state.setLanguage(code));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    expect(text(0), '300,000');
    expect(look(0).prefixText, 'NT\$ ');
    await tester.enterText(boxes.at(1), '1,234.5'); // everyday spending
    await tester.enterText(boxes.at(2), '1,234'); // the price: with a decimal comma it would be 1.23
    await tester.enterText(boxes.at(3), '200.25');
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await speak('de', 'DE');
    expect([for (var i = 0; i < 4; i++) text(i)], ['300.000', '1.234,50', '1.234', '200,25']);
    expect((look(0).prefixText, look(0).suffixText), (null, 'NT\$'));
    expect((state.estimate.$1, state.estimate.$2), (30000000, 123450));
    await speak('fr', 'FR');
    expect((text(0), text(2)), ('300\u202f000', '1\u202f234'));
    await speak('de', 'CH');
    expect(text(2), '1’234');
    await speak('ja', 'JP');
    expect([for (var i = 0; i < 4; i++) text(i)], ['300,000', '1,234.50', '1,234', '200.25']);
    // half-typed: left as it is, and nothing is kept by misreading it
    await tester.enterText(boxes.at(2), '99+');
    await tester.pumpAndSettle();
    await speak('en', 'US');
    expect(text(2), '99+');
    expect(state.estimate.$1, 30000000);
  });

  testWidgets('a built-in category keeps its English name in the data until it is renamed', (tester) async {
    final state = await start(tester, sample: false, prefs: {'language': 'zh-TW'});
    String saved(int id) => state.data.categories.firstWhere((c) => c.id == id).name;
    final food = state.kindCategories('expense').first;
    expect(food.name, said('zh-TW', 'Food##category'));
    expect(saved(food.id), 'Food');
    await tester.runAsync(() => state.updateCategory(food.id, food.name, 'CALORIES')); // only its icon
    expect(saved(food.id), 'Food');
    await tester.runAsync(() => state.updateCategory(food.id, '宵夜', 'CALORIES'));
    expect((saved(food.id), state.category(food.id).name), ('宵夜', '宵夜'));
    await tester.runAsync(() => state.setLanguage('en'));
    expect(state.category(food.id).name, '宵夜');
  });
}
