/// The app's language, like the PC's lang.py. Every text a user reads goes through [tr], or
/// [trn] when it counts something, with the English text as its key; the others are in
/// translations.g.dart, made from the PC's kaiji_app/translations/ (so both apps say the same) by
/// Kaiji.Windows/tools/translations.py. How a language writes numbers is here too, and how it
/// writes dates is in dates.dart.
///
///     tr('Balance now')
///     tr('Your balance is {amount} today.', {'amount': money.fmt(cents)})
///     trn(count, '{n} entry', '{n} entries')
///     tr('Over##ring')   a text that needs to be told apart, or explained: the part from ## on
///                        is for the translator, and isn't shown
///
/// Sentences are whole: one put together from pieces can't be put in another language's order.
library;

import 'package:flutter/widgets.dart' show Locale, visibleForTesting;

import 'name.dart' as name;
import 'translations.g.dart';

const _nbsp = '\u00a0', _thin = '\u202f'; // spaces a line doesn't break at; _thin is narrow

/// In the order the settings list them, each by its own name.
const languages = {
  'en': 'English', 'de': 'Deutsch', 'es': 'Español', 'fr': 'Français', //
  'zh-TW': '繁體中文', 'zh-CN': '简体中文', 'ja': '日本語', 'ko': '한국어',
};

/// The kinds of Chinese that are mostly written in traditional characters when nothing says which.
const _traditional = {'yue', 'hak', 'nan', 'lzh'};

/// How amounts are written: NT$1,234.56, or 1.234,56 € with a comma, after and a gap.
class Numbers {
  const Numbers({
    this.group = ',',
    this.point = '.',
    this.after = false,
    this.gap = '',
    this.units = const [(1e9, 'B'), (1e6, 'M'), (1e3, 'K')],
  });
  final String group, point;
  final bool after; // the currency symbol comes after the amount
  final String gap; // between the symbol and the amount
  final List<(double, String)> units; // what large amounts are counted in on a chart's axis
}

const _german = [(1e9, '${_nbsp}Mrd.'), (1e6, '${_nbsp}Mio.'), (1e3, '${_nbsp}Tsd.')];
const _spanish = [(1e6, '${_nbsp}M'), (1e3, '${_nbsp}mil')];
const _numbersOf = {
  'en': Numbers(),
  'de': Numbers(group: '.', point: ',', after: true, gap: _nbsp, units: _german),
  'es': Numbers(group: '.', point: ',', after: true, gap: _nbsp, units: _spanish),
  'fr': Numbers(
      group: _thin, point: ',', after: true, gap: _nbsp, units: [(1e9, '${_nbsp}Md'), (1e6, '${_nbsp}M'), (1e3, '${_nbsp}k')]),
  'zh-TW': Numbers(units: [(1e8, '億'), (1e4, '萬')]),
  'zh-CN': Numbers(units: [(1e8, '亿'), (1e4, '万')]),
  'ja': Numbers(units: [(1e8, '億'), (1e4, '万')]),
  'ko': Numbers(units: [(1e8, '억'), (1e4, '만')]),
};

/// Where a language is written with other numbers than those above.
Numbers? _regional(String code, String region) => switch ((code, region)) {
      ('de', 'CH' || 'LI') => const Numbers(group: '’', gap: _nbsp, units: _german),
      ('de', 'AT') => const Numbers(group: '.', point: ',', gap: _nbsp, units: _german),
      ('es', '419' || 'DO' || 'GT' || 'HN' || 'MX' || 'NI' || 'PA' || 'PE' || 'PR' || 'SV' || 'US') =>
        const Numbers(units: _spanish),
      ('es', 'AR' || 'BO' || 'CL' || 'CO' || 'CR' || 'EC' || 'PY' || 'UY' || 'VE') =>
        const Numbers(group: '.', point: ',', gap: _nbsp, units: _spanish),
      _ => null,
    };

String _code = 'en';
Numbers _numbers = const Numbers();
Map<String, Object> _texts = const {};

/// The first of these languages ("zh-Hant-TW", "de_AT"...) that KaiJi has; "en" if none.
String match(Iterable<String> tags) {
  for (final tag in tags) {
    final parts = tag.replaceAll('_', '-').split('-');
    final language = parts.first.toLowerCase(), rest = {for (final p in parts.skip(1)) p.toUpperCase()};
    if (name.chineseLanguages.contains(language)) {
      final traditional = rest.contains('HANT') ||
          !rest.contains('HANS') &&
              (rest.any(const {'TW', 'HK', 'MO'}.contains) ||
                  _traditional.contains(language) && !rest.any(const {'CN', 'SG'}.contains));
      return traditional ? 'zh-TW' : 'zh-CN';
    }
    if (languages.containsKey(language)) return language;
  }
  return 'en';
}

/// Speak this language from now on: one of [languages], or '' for the first of the phone's that
/// KaiJi has ([tags]). [region] ('MX') is where its numbers are written.
void use(String code, {Iterable<String> tags = const [], String region = ''}) {
  _code = languages.containsKey(code) ? code : match(tags);
  _numbers = _regional(_code, region.toUpperCase()) ?? _numbersOf[_code]!;
  _texts = translations[_code] ?? const {};
}

/// Texts of a test's own, in place of the language's.
@visibleForTesting
void useTexts(Map<String, Object> texts) => _texts = texts;

String get code => _code;
Numbers get numbers => _numbers;

/// The language for Flutter's own texts (a date picker's), and for the shapes of the characters.
Locale get locale => localeOf(_code);

Locale localeOf(String code) => switch (code) {
      'zh-TW' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
      'zh-CN' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'CN'),
      _ => Locale(code),
    };

String _shown(String text) => text.split('##').first;

String _fill(String text, Map<String, Object> values) =>
    text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${values[m[1]] ?? m[0]}');

/// The text in the app's language, with {name} replaced by the value of that name.
String tr(String text, [Map<String, Object> values = const {}]) {
  final found = _texts[text];
  return _fill(found is String && found.isNotEmpty ? found : _shown(text), values);
}

/// The text for [n] of something, in the app's language; {n} is n with its separators.
String trn(int n, String one, String other, [Map<String, Object> values = const {}]) {
  final found = _texts[other];
  final text = switch (found) {
    final String s when s.isNotEmpty => s,
    final Map<String, String> forms => forms[n == 1 || (n == 0 && _code == 'fr') ? 'one' : 'other']!,
    _ => _shown(n == 1 ? one : other),
  };
  return _fill(text, {'n': number(n), ...values});
}

/// Whole sentences one after the other; Chinese and Japanese have no space between them.
String sentences(Iterable<String> texts) =>
    texts.where((t) => t.isNotEmpty).join(const {'zh-TW', 'zh-CN', 'ja'}.contains(_code) ? '' : ' ');

/// The text in every language: to know one again that was saved in another.
Set<String> everywhere(String text) => {
      _shown(text),
      for (final texts in translations.values)
        if (texts[text] case final String s) s,
    };

/// "1,234.56" with this language's separators.
String localize(String digits) => digits
    .split('')
    .map((c) => c == ',' ? _numbers.group : (c == '.' ? _numbers.point : c))
    .join();

/// 1,234 with commas, whatever the language: [localize] puts the language's own in.
String group(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// A whole number: 1,234.
String number(int n) => localize(group(n));

/// A short way to type an amount: 1.5k, or 1.5萬 where that is what large amounts are counted in.
String example() {
  final unit = _numbers.units.last.$2;
  return localize('1.5') + (const {'萬', '万', '만'}.contains(unit) ? unit : 'k');
}

/// 83%, or 83 % where it's written with a space.
String percent(double fraction) => tr('{n}%', {'n': number((fraction * 100).round())});
