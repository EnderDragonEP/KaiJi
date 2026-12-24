/// Takes the README's pictures of Kaiji for Android, .asset/screenshot-phone-*.png. From
/// Kaiji.Mobile:
///
///     flutter test tools/screenshots.dart --dart-define=out=FOLDER
///     flutter test tools/screenshots.dart --dart-define=out=FOLDER --dart-define=language=zh-TW
///
/// With a language, they are the pictures of the README in that language, .asset/LANGUAGE/.
///
/// They are pictures of the app itself, as it is in the working tree, on a phone of
/// 1080 x 2400 pixels: Flutter draws it as it does in the widget tests, with the fonts a phone
/// has, so no phone or emulator is needed, and nothing of one is in the pictures (no status bar,
/// no clipboard, no notification). So that they come out the same another day and on another PC:
///
///   - the household in them is made up (test/sample.dart; the PC's pictures show the same one,
///     from Kaiji.Windows/tools/make_screenshots.py);
///   - today is 2026-10-30, whatever the day is;
///   - Kaiji is in dark mode, and in its own green: there is no wallpaper to take colors from.
///
/// (Chinese characters come from Noto Sans TC, an Android phone's font for them, which is
/// expected in C:\Windows\Fonts: Windows 11 has it.)
///
/// The pictures are saved 540 pixels wide. `flutter test` alone does not run this file: it is
/// not in test/.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaiji/src/app_state.dart';
import 'package:kaiji/src/dates.dart';
import 'package:kaiji/src/lang.dart';
import 'package:kaiji/src/store.dart';
import 'package:kaiji/src/ui/home.dart';
import 'package:kaiji/src/ui/look.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/sample.dart';

/// Where the pictures go: a folder to look at them in, before any of them replaces the README's.
const out = String.fromEnvironment('out');
const language = String.fromEnvironment('language', defaultValue: 'en');
const width = 540; // of the saved pictures
final day = ymd(2026, 10, 30);

/// The pictures, in the order they are taken: the page's name in the navigation bar, and the file.
const scenes = {
  'Today##page': 'screenshot-phone-today.png',
  'Calendar##page': 'screenshot-phone-calendar.png',
  'Statistics##page': 'screenshot-phone-statistics.png',
};

/// What the household writes in another language: the notes of the sample, by their English.
/// Kaiji.Windows/tools/make_screenshots.py has the same ones.
const notes = {
  'zh-TW': {
    'Salary': '薪水', 'Rent': '房租', 'Phone bill': '電話費', 'Insurance': '保險費', 'Laptop': '筆電', //
    'Lunch': '午餐', 'Coffee': '咖啡', 'MRT': '捷運', 'Groceries': '買菜', 'Dinner with friends': '朋友聚餐',
    'Shoe refund': '退鞋款', 'Train to Tainan': '台南車票',
  },
};

/// The fonts of an Android phone, from Flutter's own copies: a test has none of its own, and
/// draws every letter as a box.
Future<void> loadFonts() async {
  final folder = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String file) async => ByteData.view((await File('$folder/$file').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final weight in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
    roboto.addFont(font('roboto-$weight.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(font('materialicons-regular.otf'))).load();
  if (language == 'en') return;
  final noto = File(r'C:\Windows\Fonts\NotoSansTC-VF.ttf').readAsBytes();
  await (FontLoader('Noto Sans TC')..addFont(noto.then((bytes) => ByteData.view(bytes.buffer)))).load();
  fontFallback = ['Noto Sans TC'];
}

void main() {
  sqfliteFfiInit();

  testWidgets("the README's pictures of the phone", (tester) async {
    if (out.isEmpty) fail('Say where the pictures go: --dart-define=out=FOLDER');
    final data = Directory.systemTemp.createTempSync('kaiji_pictures_');
    addTearDown(() => data.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    todayIs = day;
    addTearDown(() => todayIs = null);
    debugDisableShadows = false; // a test draws shadows as plain borders otherwise
    // this is a test in all but its folder, which is what the analyzer goes by
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'welcomed': true, 'theme': 'dark', 'language': language});

    final state = (await tester.runAsync(() async {
      await loadFonts();
      final store = await Store.open(databaseFactoryFfiNoIsolate, '${data.path}/kaiji.db', currency: ('NT\$', 0));
      await fillSample(store);
      for (final MapEntry(key: english, value: own) in (notes[language] ?? const {}).entries) {
        for (final table in ['entries', 'rules']) {
          await store.db.update(table, {'note': own}, where: 'note = ?', whereArgs: [english]);
        }
      }
      return KaijiState.open(store);
    }))!;
    addTearDown(() => tester.runAsync(state.store.db.close));

    final screen = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: screen, child: KaijiApp(state: state)));
    Directory(out).createSync(recursive: true);
    for (final MapEntry(key: page, value: file) in scenes.entries) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tr(page))));
      await tester.pumpAndSettle();
      final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        // every pixel of the phone's screen, then halved: smoother than drawing it small
        final full = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
        final height = full.height * width ~/ full.width;
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawImageRect(
            full,
            Rect.fromLTWH(0, 0, full.width.toDouble(), full.height.toDouble()),
            Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
            ui.Paint()..filterQuality = ui.FilterQuality.medium);
        final image = await recorder.endRecording().toImage(width, height);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$file').writeAsBytesSync(png!.buffer.asUint8List());
        full.dispose();
        image.dispose();
      });
      // ignore: avoid_print
      print('Wrote $out/$file');
    }
    debugDisableShadows = true; // as the test must leave it
    fontFallback = null;
  });
}
