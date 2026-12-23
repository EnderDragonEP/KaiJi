import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/models.dart';
import 'package:kaiji/src/money.dart' as money;
import 'package:kaiji/src/ui/charts.dart';
import 'package:kaiji/src/ui/look.dart';

const income = 'income', expense = 'expense', balance = 'balance';

/// October of the sample household: the salary and a refund in, eight categories out, the rest
/// saved.
const sources = [('Salary', 4800000, income), ('Refunds', 128000, income)];
const uses = [
  ('Housing', 1600000, expense), ('Food', 1009000, expense), ('Shopping', 522900, expense),
  ('Social & gifts', 169300, expense), ('Travel', 168000, expense), ('Transport', 107300, expense),
  ('Bills', 59900, expense), ('Entertainment', 39000, expense), ('Saved', 1252600, balance),
];

void main() {
  setUp(() => money.configure('NT\$', 0));

  /// The chart in a card's width on a phone that wide, light or dark.
  Future<void> show(WidgetTester tester, Widget chart, {double width = 380, bool dark = false}) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: kaijiTheme(
          ColorScheme.fromSeed(seedColor: kaijiGreen, brightness: dark ? Brightness.dark : Brightness.light)),
      home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: chart))),
    ));
  }

  final canvas = find.descendant(of: find.byType(FlowChart), matching: find.byType(CustomPaint));

  /// Taps the flow chart at a point given in fractions of its width and height.
  Future<void> tapAt(WidgetTester tester, double x, double y) async {
    final box = tester.getRect(canvas);
    await tester.tapAt(box.topLeft + Offset(box.width * x, box.height * y));
    await tester.pump();
  }

  Finder says(String text) => find.textContaining(text, findRichText: true);

  for (final dark in [false, true]) {
    testWidgets('the money flow reads out what is tapped (${dark ? 'dark' : 'light'})', (tester) async {
      await show(tester, const FlowChart(sources: sources, uses: uses), dark: dark);
      expect(tester.takeException(), isNull);
      expect(says('Tap a flow for its share'), findsOneWidget);

      await tapAt(tester, 0.03, 0.45); // the first label on the left
      expect(says('Salary'), findsOneWidget);
      expect(says('97% of income'), findsOneWidget);
      await tapAt(tester, 0.97, 0.07); // the first on the right
      expect(says('Housing'), findsOneWidget);
      expect(says('44% of spending'), findsOneWidget);
      await tapAt(tester, 0.97, 0.95); // the last on the right: what wasn't spent
      expect(says('Saved'), findsOneWidget);
      expect(says('25% of income'), findsOneWidget);
      await tapAt(tester, 0.3, 0.45); // the salary's ribbon, between its node and the middle
      expect(says('Salary'), findsOneWidget);
      await tapAt(tester, 0.5, 0.5); // the middle node
      expect(says('Income'), findsOneWidget);
      expect(says(' out'), findsOneWidget);
      expect(says(' left'), findsOneWidget);
      await tapAt(tester, 0.5, 0.01); // nothing
      expect(says('Tap a flow for its share'), findsOneWidget);
    });
  }

  testWidgets('more going out than coming in: the balance is a source', (tester) async {
    await show(
        tester,
        const FlowChart(
          sources: [('Salary', 4800000, income), ('From your balance', 1930000, balance)],
          uses: [('Housing', 1600000, expense), ('Food', 5130000, expense)],
          total: 'Spending',
        ));
    await tapAt(tester, 0.03, 0.9);
    expect(says('From your balance'), findsOneWidget);
    expect(says('29% of spending'), findsOneWidget);
    await tapAt(tester, 0.5, 0.5);
    expect(says('Spending'), findsOneWidget);
    expect(says(' from your balance'), findsOneWidget);
  });

  testWidgets('the money flow fits a narrow card, long names and tiny amounts, and grows with its rows',
      (tester) async {
    await show(tester, const FlowChart(sources: [('Salary', 4800000, income)], uses: [('Saved', 4800000, balance)]));
    final short = tester.getSize(canvas).height;
    await show(
        tester,
        const FlowChart(sources: [
          ('Salary', 99000000, income),
        ], uses: [
          ('A category with a very long name indeed, longer than fits', 98000000, expense),
          ('Coffee', 100, expense), ('Gum', 5000, expense), ('Tea', 100, expense), ('Bus', 200, expense),
          ('Other categories', 994600, expense), ('Bills', 100, expense), ('Saved', 100, balance),
        ]),
        width: 320);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(canvas).height, greaterThan(short));
    await tapAt(tester, 0.97, 0.97); // the last of eight rows is still a row of its own
    expect(says('Saved'), findsOneWidget);
    await tapAt(tester, 0.97, 0.1);
    expect(says('A category with a very long name'), findsOneWidget);
    expect(says('99% of spending'), findsOneWidget);
  });

  testWidgets('nothing to show in the money flow', (tester) async {
    await show(tester, const FlowChart(sources: [], uses: [], empty: 'Nothing in this period.'));
    expect(find.text('Nothing in this period.'), findsOneWidget);
    // amounts of zero are left out, and one side alone is nothing to draw
    await show(tester, const FlowChart(sources: [('Salary', 0, income)], uses: [('Food', 100, expense)]));
    expect(find.text('Nothing to show yet.'), findsOneWidget);
  });

  testWidgets('the balance chart draws a target, over a month and over 40 years', (tester) async {
    final today = ymd(2026, 10, 30);
    // a salary on the 5th, rent on the 1st and a steady spending between: a line with teeth
    List<DayInfo> days(int count) => [
          for (var i = 0; i < count; i++)
            DayInfo(addDays(today, i - 30), const [], 0, 0,
                6359600 + (i ~/ 30) * 1232600 + (i % 30 >= 5 ? 4800000 : 0) - (i % 30) * 53000),
        ];
    for (final (count, target) in [(60, 9000000), (30 + 366, 15000000), (30 + 1096, 40000000), (30 + 14610, null)]) {
      for (final width in [380.0, 320.0]) {
        await show(tester,
            BalanceChart(days: days(count), today: today, floor: 1000000, target: target), width: width);
        expect(tester.takeException(), isNull);
        final box = tester.getRect(find.descendant(of: find.byType(BalanceChart), matching: find.byType(CustomPaint)));
        await tester.tapAt(box.center); // reads out a day
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(says('Drag across the line'), findsNothing);
      }
    }
    // a target near the minimum, and one the balance is already past
    for (final target in [1050000, 3000000, 6359600]) {
      await show(tester, BalanceChart(days: days(30 + 366), today: today, floor: 1000000, target: target));
      expect(tester.takeException(), isNull);
    }
  });
}
