---
name: readme-pictures
description: "When and how to retake the README's pictures of KaiJi (the screenshots in .asset/ of the PC app and of the phone app), check them before keeping them, and add a new one. Use after any change to what either app looks like on a page the pictures show, or to the made-up household in them, and when asked to retake, add or fix a screenshot."
---

# The README's pictures

Every screenshot in the README is made by code, from the real app: none is taken by hand, and none is edited afterwards. So a picture is never fixed in an image editor: the app or the scene is changed, and the picture taken again.

| Picture | Made by | Shows |
| --- | --- | --- |
| `.asset/screenshot-today.png` | `Kaiji.Windows/tools/make_screenshots.py`, scene `today` | the PC's Today page: left to spend, the four balance cards, what's coming up, the balance chart |
| `.asset/screenshot-calendar.png` | scene `calendar` | October 2026 with the 28th selected: the laptop's installment ("5 of 12") and three entries |
| `.asset/screenshot-statistics.png` | scene `statistics` | This month: the eight cards, and the money flow from Salary and Refunds to eight categories and Saved |
| `.asset/screenshot-repeating.png` | scene `repeating` | the three cards and the six repeating entries |
| `.asset/screenshot-estimator.png` | scene `estimator` | the Estimator: when NT$300,000 is reached, the four cards, the balance chart with the target line |
| `.asset/screenshot-phone-today.png` | `Kaiji.Mobile/tools/screenshots.dart`, page `Today` | Today on the phone |
| `.asset/screenshot-phone-calendar.png` | page `Calendar` | October 2026 with today, the 30th, selected |
| `.asset/screenshot-phone-statistics.png` | page `Statistics` | This month: the six cards and the top of the money flow |
| `.asset/banner.png` | `Kaiji.Windows/tools/make_banner.py` | the icon, the name in full ("KaiJi 開吉") and the tagline |

All eight screenshots show one made-up household on one day, 2026-10-30, in dark mode and in KaiJi's own green. The household is written twice, line for line: `Kaiji.Mobile/test/sample.dart` (the phone's pictures, and the widget tests) and `sample()` in `make_screenshots.py`.

Neither tool needs a phone or an emulator, opens a window, or reads the KaiJi data of the PC it runs on. The top of each file says how it does that. The PC's tool needs PySide6 and PySide6-Fluent-Widgets, as the app does; the phone's needs Flutter.

README.zh-TW.md shows the same eight in Traditional Chinese: `.asset/zh-TW/`, under the same names, by the same two tools with a language. The household's notes are in Chinese there; what they say is in both tools (`NOTES`, `notes`), and has to be the same in both.

The banner is drawn from the app's own icon (`Kaiji.Windows/kaiji_app/icons.py`) and name (`name.py`, next to it); the tagline is in `make_banner.py`. It needs the fonts of Windows, and opens no window.

The name in the pictures is the one in full, "KaiJi 開吉", which the app shows where Chinese is read: `make_screenshots.py` holds it there, whatever languages the PC has. The phone's pictures show no name.

## When

- **A change to what a picture shows**: a page's layout, a card, a chart, a calendar tile, the navigation, an icon, a color, or a piece of text, on Today, Calendar, Statistics, Repeating or Estimator on the PC, or on Today, Calendar or Statistics on the phone. Retake the pictures of the pages the change is on, in the same piece of work as the change.
- **A change to a translation** that a picture in that language shows: the pictures in it.
- **A change to how the money is worked out**, when it changes a number the pictures show.
- **A change to the household**: both copies of it, and then all eight pictures.
- **A change to the icon** (`icons.py`): the banner, and the PC's five screenshots, which have it in the title bar. The phone's launcher icons and its logo are made from it too, by `python Kaiji.Mobile\tools\make_icons.py`; they are not README pictures, but belong to the same piece of work.
- **A change to the name or the tagline**: the banner; and for the name, the PC's five screenshots.
- **A change to a tool**: retake all of that tool's, to see that they come out as before.

A change that no picture shows (Settings, a dialog, sync, a test) needs none. Nor does a release: no picture shows the version.

## How

Into a scratch folder first, never straight into `.asset/`. From the repository's root, in PowerShell, with the full path of `<scratch>`:

```powershell
python Kaiji.Windows\tools\make_screenshots.py --out <scratch>\pc
Push-Location Kaiji.Mobile; flutter test tools/screenshots.dart --dart-define=out=<scratch>\phone; Pop-Location
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\phone
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\pc
```

And the ones in Traditional Chinese, whenever the English ones of the same page are retaken:

```powershell
python Kaiji.Windows\tools\make_screenshots.py --out <scratch>\pc-zh-TW --language zh-TW
Push-Location Kaiji.Mobile; flutter test tools/screenshots.dart --dart-define=out=<scratch>\phone-zh-TW --dart-define=language=zh-TW; Pop-Location
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\phone-zh-TW --language zh-TW
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\pc-zh-TW --language zh-TW
```

(Of these, the phone's need Noto Sans TC in `C:\Windows\Fonts`, which Windows 11 has.)

The first takes a quarter of a minute, the second half a minute. `--only today calendar` takes some of the PC's; the phone's are always all three.

The banner goes the same way: `python Kaiji.Windows\tools\make_banner.py <scratch>\banner`, then `compare.py <scratch>\banner`, and `--copy` once it has been looked at. It is one of the PC's, so it compares as they do.

`compare.py` says of each picture whether it is the same as the README's, differs by noise (a few steps of 255 at most), or changed, and where. A picture of a page the change is not on must come out the same. Keep the old picture when it is: a commit of pictures that look alike is no use.

**The phone's pictures are the same on every PC**: Flutter draws them itself, with its own fonts. What `compare.py` says of them can be taken as it is.

**The PC's are the same only on one PC.** Windows draws their text, and a PC with another PySide6, or with other text settings of its own, draws it a hair differently: a pixel wider here, an edge lighter there. Compared with pictures from another PC, all five then come out "changed", all over (in a box like `(5, 19, 1284, 880)`), whatever the change was. When that is what `compare.py` says, compare instead with what this PC makes of the commit before the change:

```powershell
git worktree add <scratch>\base HEAD          # or the commit before the change, once it is committed
python -B <scratch>\base\Kaiji.Windows\tools\make_screenshots.py --out <scratch>\pc-before
git worktree remove --force <scratch>\base
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\pc --with <scratch>\pc-before
```

Now only the pictures the change touched are "changed", each with the box it changed in.

Once they have been looked at (the next part), `--copy` on the same command copies the changed and the new ones into `.asset/`, and no others:

```powershell
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\phone --copy
python .claude\skills\readme-pictures\scripts\compare.py <scratch>\pc --with <scratch>\pc-before --copy
```

## Look at every picture before keeping it

Read each changed picture, the whole of it. A picture goes into a public repository, and stays in its history.

- **The made-up household, and no other.** Rent NT$16,000, Salary NT$48,000, Friday 2026/10/30, and NT$300,000 to reach in the Estimator (on 2028/04/05). Any other name, amount or date means the app read something else, and the only other thing on this PC is somebody's real money: stop, and do not keep the picture.
- **The same household in both apps.** Today says NT$7,526 left to spend on the PC and on the phone, and Statistics the same totals. If they differ, the two copies of the household have drifted apart, or the two apps work something out differently, which is a bug to tell the user about.
- **The right scene**: what the README's alt text says is in the picture is there, and nothing was mid-way (a page still sliding in, a chart not drawn yet, a notice across the top).
- **In a Chinese picture, nothing in English** but names (KaiJi, NT$, Netflix, Uniqlo): an English word there is a text that was not translated, or a note that `NOTES` lacks.
- **Text is text.** On the phone, letters and icons, not boxes: a box is a font that did not load. On the PC, "KaiJi 開吉" in the title bar, 開吉 in a plain sans-serif like the rest, and letters with gray edges, not colored ones. The icon next to it, and in the banner, is a white calendar on green, with a gold dot on its page.
- **KaiJi green** on the PC's buttons and navigation, not this PC's accent color.

When something is wrong, fix the scene or the app and take it again. Say in the report what was looked at.

## Alt texts and the README

Each picture's `alt` in README.md says what is in it, in words, for someone who cannot see it. Change it with the picture when what is in the picture changes (another card, another page). The sentence under the pictures says they are in dark mode and that the household is made up: it has to stay true.

## Adding a picture

1. **The scene.**
   - On the PC: a line in `SCENES` in `make_screenshots.py`, with the file and the page's key in `MainWindow.pages`. What the page needs before its picture (a day selected, a range chosen, a row clicked) is done in the loop in `main()`, where the calendar's day is selected.
   - On the phone: a line in `scenes` in `screenshots.dart`, with the page's name in the navigation bar and the file. What goes beyond opening a page is done with `tester`, as `test/app_test.dart` does it.
2. **The README**: the picture in "Screenshots", with its alt text. The phone's go in a table, `width="260"`, three in a row at most.
3. **This skill's table.**
4. Take all of them, and compare: the pictures that were there must come out the same, which shows that the new scene leaves the app as the others expect it.

A picture of Settings would show the version: the `release` skill would then have to retake it at each release, and say so.
