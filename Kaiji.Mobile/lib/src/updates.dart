/// Is there a newer Kaiji? Asks GitHub for the repository's latest release (drafts and
/// pre-releases don't count), like the PC's updates.py.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The version this is; pubspec.yaml's `version` without the build number.
const appVersion = '1.1.0';
const repo = 'EnderDragonEP/KaiJi';
final releasesPage = Uri.parse('https://github.com/$repo/releases');
final sourcePage = Uri.parse('https://github.com/$repo');
// GPL-3.0 for the app, plus the bundled components and their licenses
final licensesPage = Uri.parse('https://github.com/$repo/blob/main/THIRD_PARTY_NOTICES.md');

class Release {
  const Release(this.version, this.page);
  final String version;
  final Uri page;
}

/// [1, 2, 0] for "v1.2.0", "1.2" or "1.2.0+3".
List<int> versionKey(String text) {
  final numbers = [
    for (final m in RegExp(r'\d+').allMatches(text.split('+').first.split('-').first).take(3)) int.parse(m[0]!),
  ];
  return [...numbers, ...List.filled(3 - numbers.length, 0)];
}

bool isNewer(String found, [String current = appVersion]) {
  final (a, b) = (versionKey(found), versionKey(current));
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// The newest release, or null if there isn't one yet. Throws when GitHub can't be reached.
Future<Release?> latestRelease({Duration timeout = const Duration(seconds: 10)}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final request = await client.getUrl(Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
    request.headers
      ..set('Accept', 'application/vnd.github+json')
      ..set('User-Agent', 'Kaiji/$appVersion');
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join().timeout(timeout);
    if (response.statusCode == 404) return null; // no release yet (or the repository isn't public)
    if (response.statusCode != 200) throw HttpException('GitHub answered ${response.statusCode}');
    final data = jsonDecode(body) as Map<String, dynamic>;
    final tag = (data['tag_name'] as String).replaceFirst(RegExp('^[vV]'), '');
    return Release(tag, Uri.tryParse(data['html_url'] as String? ?? '') ?? releasesPage);
  } finally {
    client.close();
  }
}
