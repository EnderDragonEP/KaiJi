import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/updates.dart';

void main() {
  test('versions compare as numbers', () {
    expect(versionKey('v1.2'), [1, 2, 0]);
    expect(versionKey('1.10.0+3'), [1, 10, 0]);
    expect(isNewer('v1.10.0', '1.9.9'), isTrue);
    expect(isNewer('1.1.1', '1.1.0'), isTrue);
    expect(isNewer('v1.1.0', '1.1.0'), isFalse);
    expect(isNewer('1.0.9', '1.1.0'), isFalse);
  });

  test('appVersion is pubspec.yaml\'s version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*([\d.]+)', multiLine: true).firstMatch(pubspec)![1];
    expect(appVersion, version);
  });
}
