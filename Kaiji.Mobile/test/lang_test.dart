// The app's language: a port of the PC's test_lang.py, so both write amounts and dates alike.
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/estimate.dart';
import 'package:kaiji/src/lang.dart' as lang;
import 'package:kaiji/src/ledger.dart';
import 'package:kaiji/src/models.dart';
import 'package:kaiji/src/money.dart' as money;
import 'package:kaiji/src/store.dart';
import 'package:kaiji/src/translations.g.dart';

/// A language and the region its numbers are written in.
const every = [
  ('en', 'US'), ('de', 'DE'), ('de', 'CH'), ('de', 'AT'), ('es', 'ES'), ('es', 'MX'), //
  ('es', 'AR'), ('fr', 'FR'), ('zh-TW', 'TW'), ('zh-CN', 'CN'), ('ja', 'JP'), ('ko', 'KR'),
];

String spaced(String text) => text.replaceAll(RegExp('[\u00a0\u202f]'), ' ');

void main() {
  tearDown(() {
    money.configure('\$', 2);
    lang.use('en');
  });

  test('the first language there is', () {
    for (final (tags, code) in [
      (['de-AT'], 'de'), (['pt-BR', 'es_419'], 'es'), (['it-IT', 'nl'], 'en'), (<String>[], 'en'), //
      (['', 'FR'], 'fr'), (['ja'], 'ja'), (['ko-KR'], 'ko'), (['en-US', 'zh-Hant-TW'], 'en'),
      (['zh-Hant-TW', 'en-US'], 'zh-TW'),
    ]) {
      expect(lang.match(tags), code, reason: '$tags');
    }
  });

  test('traditional or simplified', () {
    for (final tag in ['zh-TW', 'zh-HK', 'zh_MO', 'zh-Hant', 'zh-Hant-CN', 'yue', 'yue-HK', 'nan-TW']) {
      expect(lang.match([tag]), 'zh-TW', reason: tag);
    }
    for (final tag in ['zh', 'zh-CN', 'zh_SG', 'zh-Hans', 'zh-Hans-HK', 'yue-Hans-CN', 'yue-CN', 'cmn']) {
      expect(lang.match([tag]), 'zh-CN', reason: tag);
    }
  });

  test("a language that is asked for, or the phone's own", () {
    lang.use('', tags: ['fr-CA']);
    expect(lang.code, 'fr');
    lang.use('ko', tags: ['fr-CA']);
    expect(lang.code, 'ko');
    lang.use('xx', tags: ['fr-CA']); // a setting from another version
    expect(lang.code, 'fr');
  });

  test('values go where the translation wants them', () {
    lang.useTexts({
      '{a} of {b}##which': '{b}/{a}',
      '{n} days': {'one': 'ein Tag', 'other': '{n} Tage'},
      '{n} weeks': '{n}週',
    });
    expect(lang.tr('{a} of {b}##which', {'a': 1, 'b': 2}), '2/1');
    expect(lang.tr('Not there {a}##a note', {'a': '{b}'}), 'Not there {b}');
    expect([for (final n in [0, 1, 2, 1234]) lang.trn(n, '{n} day', '{n} days')],
        ['0 Tage', 'ein Tag', '2 Tage', '1,234 Tage']);
    expect([for (final n in [1, 2]) lang.trn(n, '{n} week', '{n} weeks')], ['1週', '2週']);
    expect([for (final n in [0, 1, 2]) lang.trn(n, 'One##x', '{n} of them##x')], ['0 of them', 'One', '2 of them']);
  });

  test('French counts none as one', () {
    lang.use('fr', region: 'FR');
    lang.useTexts({
      '{n} days': {'one': '{n} jour', 'other': '{n} jours'},
    });
    expect([for (final n in [0, 1, 2]) lang.trn(n, '{n} day', '{n} days')], ['0 jour', '1 jour', '2 jours']);
  });

  test('amounts', () {
    final said = <(String, String), List<String>>{};
    for (final (code, region) in every) {
      lang.use(code, region: region);
      money.configure('€', 2);
      said[(code, region)] = [
        for (final text in [
          money.fmt(-123456789),
          money.editText(123450),
          money.compact(20000000),
          money.compact(-1234500, symbol: true),
          money.compact(500000),
        ])
          spaced(text),
      ];
    }
    expect(said[('en', 'US')], ['−€1,234,567.89', '1,234.50', '200K', '−€12.3K', '5K']);
    expect(said[('de', 'DE')], ['−1.234.567,89 €', '1.234,50', '200 Tsd.', '−12,3 Tsd. €', '5 Tsd.']);
    expect(said[('de', 'CH')], ['−€ 1’234’567.89', '1’234.50', '200 Tsd.', '−€ 12.3 Tsd.', '5 Tsd.']);
    expect(said[('de', 'AT')], ['−€ 1.234.567,89', '1.234,50', '200 Tsd.', '−€ 12,3 Tsd.', '5 Tsd.']);
    expect(said[('es', 'ES')], ['−1.234.567,89 €', '1.234,50', '200 mil', '−12,3 mil €', '5 mil']);
    expect(said[('es', 'MX')], ['−€1,234,567.89', '1,234.50', '200 mil', '−€12.3 mil', '5 mil']);
    expect(said[('es', 'AR')], ['−€ 1.234.567,89', '1.234,50', '200 mil', '−€ 12,3 mil', '5 mil']);
    expect(said[('fr', 'FR')], ['−1 234 567,89 €', '1 234,50', '200 k', '−12,3 k €', '5 k']);
    expect(said[('zh-TW', 'TW')], ['−€1,234,567.89', '1,234.50', '20萬', '−€1.23萬', '5,000']);
    expect(said[('zh-CN', 'CN')], ['−€1,234,567.89', '1,234.50', '20万', '−€1.23万', '5,000']);
    expect(said[('ja', 'JP')], ['−€1,234,567.89', '1,234.50', '20万', '−€1.23万', '5,000']);
    expect(said[('ko', 'KR')], ['−€1,234,567.89', '1,234.50', '20만', '−€1.23만', '5,000']);
  });

  test("a calendar's tile has the whole amount where that is shorter", () {
    String tight(String code, int cents) {
      lang.use(code);
      return spaced(money.tight(cents, sign: true));
    }

    expect([for (final code in ['en', 'de', 'es', 'fr', 'zh-TW']) tight(code, -1627900)],
        ['−16.3K', '−16.279', '−16.279', '−16 279', '−1.63萬']);
    expect([for (final code in ['en', 'de', 'zh-TW']) tight(code, 123456789)], ['+1.23M', '+1.234.568', '+123萬']);
    expect([for (final code in ['en', 'de']) tight(code, 1234)], ['+12.34', '+12,34']);
  });

  test('what a field shows is read back as the same amount', () {
    const cents = [1, 5, 10, 99, 100, 1250, 12345, 100000, 123400, 1234567, 99999999, 123456789, 99999999999];
    for (final (code, region) in every) {
      lang.use(code, region: region);
      for (final (symbol, decimals) in [('NT\$', 0), ('€', 2), ('Fr.', 2)]) {
        money.configure(symbol, decimals);
        for (final c in [...cents, for (final c in cents) -c]) {
          expect(money.parse(money.editText(c), allowNegative: true), c, reason: '$code $region $c');
          if (decimals != 0) expect(money.parse(money.fmt(c), allowNegative: true), c, reason: '$code $region $c');
        }
      }
    }
  });

  test('a decimal comma', () {
    lang.use('de', region: 'DE');
    money.configure('€', 2);
    for (final (text, cents) in [
      ('12,50', 1250), ('12.50', 1250), ('1.234', 123400), ('1.234,5', 123450), ('1234,56', 123456), //
      ('1,234.50', 123450), ('1.234.567', 123456700), ('1,234,567', 123456700), ('0,5', 50), ('0.125', 13),
      ('1,5k', 150000), ('1.5k', 150000), ('120,50+35', 15550), ('3*1.200', 360000), ('(1.000+2,5)*2', 200500),
      ('1.234 €', 123400), ('1 234,56', 123456), ('3萬', 3000000), ('−', null), ('1.234.5', null),
      ('1,2,3', null), ('12,50,', null), (',', null), ('1..2', null),
    ]) {
      expect(money.tryParse(text), cents, reason: text);
    }
    lang.use('en'); // where the comma only separates
    expect([for (final t in ['1,234.5', '1,00,000', '12,50']) money.parse(t)], [123450, 10000000, 125000]);
  });

  test('units of every language can be typed', () {
    for (final (text, cents) in [
      ('3萬', 3000000), ('3万', 3000000), ('3만', 3000000), ('2천', 200000), ('2千', 200000), //
      ('1.5億', 15000000000), ('0.1억', 1000000000), ('500円', 50000), ('3,000원', 300000),
    ]) {
      expect(money.parse(text), cents, reason: text);
    }
  });

  test('dates', () {
    final day = ymd(2026, 10, 5), said = <String, List<String>>{};
    for (final code in lang.languages.keys) {
      lang.use(code);
      said[code] = [fmtDate(day), fmtMonth(2026, 10)];
    }
    lang.use('en');
    expect([fmtDate(day), fmtShort(day), fmtDay(day), fmtLong(day), fmtMonth(2026, 10)],
        ['2026/10/05', 'Oct 5', 'Mon, Oct 5', 'Monday, 2026/10/05', 'October 2026']);
    expect([for (final n in [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31]) ordinal(n)],
        ['1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '23rd', '31st']);
    expect(said['de'], ['05.10.2026', 'Oktober 2026']);
    expect(said['fr'], ['05/10/2026', 'Octobre 2026']); // a heading: with a capital
    expect(said['es'], ['05/10/2026', 'Octubre de 2026']);
    expect(said['zh-TW'], ['2026/10/05', '2026年10月']);
    expect(said['ja'], ['2026/10/05', '2026年10月']);
  });

  test('a length of time after "in"', () {
    lang.use('de');
    final a = ymd(2026, 10, 30), b = ymd(2028, 6, 30);
    expect(spanText(a, b), '1 Jahr und 8 Monate');
    expect(spanText(a, b, afterIn: true), '1 Jahr und 8 Monaten');
  });

  test('a repeating entry in every language', () {
    for (final code in lang.languages.keys) {
      lang.use(code);
      for (final freq in ['day', 'week', 'month', 'year']) {
        for (final every in [1, 2]) {
          final text = describeRule(Rule(1, 'expense', 100, null, '', freq, every, ymd(2026, 10, 5)));
          expect(text, isNot(contains('{')), reason: '$code: $text');
          expect(text.contains('2'), every == 2, reason: '$code: $text');
        }
      }
    }
  });

  test('built-in categories are translated until they are renamed', () {
    lang.use('zh-TW');
    expect(categoryName('expense', 'Food'), isNot('Food'));
    expect(categoryName('expense', 'Groceries'), 'Groceries'); // the user's own
    expect(categoryName('income', 'Food'), 'Food'); // not a built-in one
    lang.use('en');
    expect(categoryName('expense', 'Food'), 'Food');
    final said = lang.everywhere(salary);
    for (final code in lang.languages.keys) {
      lang.use(code);
      expect(said, contains(lang.tr(salary))); // known again from any language
    }
  });

  test('every language is there', () {
    expect({'en', ...translations.keys}, lang.languages.keys.toSet());
    final first = translations.values.first.keys.toSet();
    expect(first, isNotEmpty);
    for (final texts in translations.values) {
      expect(texts.keys.toSet(), first);
    }
  });
}
