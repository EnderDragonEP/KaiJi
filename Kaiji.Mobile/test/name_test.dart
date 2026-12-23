import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/name.dart';

void main() {
  test('English alone where Chinese is not read', () {
    for (final (languages, region) in [
      (<String>[], ''),
      (['en-US'], 'US'),
      (['fr-FR', 'es-419', 'pt_BR'], 'FR'),
      (['ja-JP'], 'JP'),
      (['ko-KR'], ''),
      (['en-GB'], '001'),
      (['de-DE_phoneb'], 'DE'),
      ([''], ''),
    ]) {
      expect(appTitle(languages, region), 'KaiJi', reason: '$languages $region');
    }
  });

  test('Chinese too for a Chinese language', () {
    for (final tag in [
      ...['zh', 'zh-TW', 'zh_CN', 'zh-Hant-TW', 'zh-Hans', 'ZH-hk', 'zh-TW_pronun', 'zh-Hant-US'],
      ...['yue-Hant-HK', 'yue', 'nan-TW'],
    ]) {
      expect(appTitle([tag]), 'KaiJi 開吉', reason: tag);
    }
  });

  test('any of the languages is enough', () {
    // English on the screen, Chinese second
    expect(appTitle(['en-US', 'en', 'zh-Hant-TW'], 'US'), 'KaiJi 開吉');
  });

  test('Chinese too in a Chinese-speaking region', () {
    for (final tag in ['en-HK', 'en_SG', 'en-Latn-TW', 'pt-MO', 'en-CN']) {
      expect(appTitle([tag]), 'KaiJi 開吉', reason: tag);
    }
    for (final region in ['TW', 'tw', 'CN', 'HK', 'MO', 'SG']) {
      expect(appTitle(['en-US'], region), 'KaiJi 開吉', reason: region);
    }
  });

  test('a language is not taken for a region', () {
    // Twi, Sango and Moldavian are written tw, sg and mo
    for (final tag in ['tw-GH', 'sg-CF', 'mo-MD', 'za', 'hsb-DE']) {
      expect(appTitle([tag]), 'KaiJi', reason: tag);
    }
  });
}
