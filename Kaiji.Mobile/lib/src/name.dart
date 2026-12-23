/// The app's name as its titles show it, like the PC's name.py: "KaiJi 開吉" where Chinese is
/// read, and "KaiJi" alone everywhere else. Sentences say KaiJi everywhere.
library;

const appName = 'KaiJi';
const chineseName = 'KaiJi 開吉';

/// Chinese, and the kinds of it that have a language code of their own.
const chineseLanguages = {'zh', 'yue', 'wuu', 'hak', 'nan', 'gan', 'hsn', 'cmn', 'lzh'};

/// Where Chinese is an official language.
const chineseRegions = {'CN', 'TW', 'HK', 'MO', 'SG'};

/// [chineseName] when one of [languages] ("zh-Hant-TW", "en_SG"...) is Chinese or belongs to a
/// Chinese-speaking region, or when [region] ("TW") is one; [appName] otherwise. A phone's
/// languages carry its region, so only the PC has one to give.
String appTitle(Iterable<String> languages, [String region = '']) {
  for (final tag in languages) {
    final parts = tag.replaceAll('_', '-').split('-');
    if (chineseLanguages.contains(parts.first.toLowerCase()) ||
        parts.skip(1).any((part) => chineseRegions.contains(part.toUpperCase()))) {
      return chineseName;
    }
  }
  return chineseRegions.contains(region.toUpperCase()) ? chineseName : appName;
}
