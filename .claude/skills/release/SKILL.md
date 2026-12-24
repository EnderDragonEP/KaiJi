---
name: release
description: "Releases a new version of KaiJi on GitHub: version, changelog, third-party notices, the Windows zip and the Android APK, the checks on both, the tag and the release page. Use when asked to release, publish, ship or cut a version of KaiJi, to prepare a release, or to say what a release takes."
---

# Releasing KaiJi

A release is a commit that names the version, an annotated tag on it, and a page on GitHub Releases with two files: `Kaiji-<name>-windows.zip` and `Kaiji-<name>-android.apk`. KaiJi for Windows and KaiJi for Android share one version number and are released together. Every KaiJi asks GitHub for the latest release when it starts, so publishing is also what tells the people who have KaiJi that there is a new one.

1.0.0 and 1.1.0 were released before this was written down: their pages have the changelog and MD5 sums, and their tags are not annotated. Later releases look like step 9.

Steps 1 to 7 change only this computer and an emulator, and can be done as soon as a release is asked for. Steps 8 and 9 push and publish: do them when the user has asked for the release itself, not for a preparation or a question about it. If they gave no version or title, propose both (step 1 and step 9) before publishing.

The commands are PowerShell's, run from the repository's root. `<name>` is the new version, `<last>` the one before it, and `<try>` a scratch folder outside the repository.

## Before starting

Stop and say so if any of these fails:

- The working tree is clean, on `main`, and holds what the release is to have (`git status -sb`, `git log origin/main..HEAD`).
- `gh auth status` is logged in.
- This PC has the key that signed the last release. The APK is signed with the debug key of the PC that builds it (`Kaiji.Mobile/android/app/build.gradle.kts`), and Android installs an update only when it is signed with the key of the KaiJi it has. Not every PC that builds KaiJi has that key.

  ```powershell
  $env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
  & "$env:JAVA_HOME\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -storepass android | Select-String 'SHA256:'
  ```

  It must print the release certificate:

  ```text
  C6:4D:1B:7F:70:47:72:3B:5B:3F:E3:59:C9:0E:E0:99:24:1B:93:5E:DB:48:41:2D:1A:19:FA:24:88:F5:E0:B0
  ```

  With another digest, an APK built here installs on a new phone and fails as an update. The `debug.keystore` of the PC that made the last release has to be copied here first (README, "Updating"): that is the user's to do, and so is any change of key. Never commit a keystore.
- The Python that builds has every package KaiJi needs:

  ```powershell
  python .claude\skills\release\scripts\built_with.py
  ```

  Nothing in its list may be `MISSING`, psycopg above all. KaiJi loads psycopg only once sync is on, so without it the tests pass, the build succeeds, and the exe cannot sync. `pip install -r Kaiji.Windows\requirements.txt pyinstaller` installs what is missing, and what the script itself needs to run.

## 1. The version

One name, in three places:

| File | Line |
| --- | --- |
| `Kaiji.Mobile/pubspec.yaml` | `version: <name>+<code>` |
| `Kaiji.Mobile/lib/src/updates.dart` | `const appVersion = '<name>';` |
| `Kaiji.Windows/kaiji_app/config.py` | `APP_VERSION = "<name>"` |

- **Name**: Semantic Versioning, as CHANGELOG.md says. New features with nothing broken is a minor version; only fixes is a patch.
- **Code**: one more than the last release's, every time (1.1.0 has 2). Android only installs an APK as an update when its code is higher.

`flutter test` fails when `appVersion` and `pubspec.yaml` differ; nothing checks `config.py`. Each app compares its own version with the latest release's, so one left at `<last>` tells its user at every start that `<name>` is out.

## 2. The changelog

CHANGELOG.md gets a section for the version. Up to 1.1.0 it had no `[Unreleased]` section, written as the work goes, so the new section is written from the history. If there is one by now, it misses things: check it against the history all the same.

```powershell
git log --oneline v<last>..HEAD
```

Write what a user would notice, as the sections that are there are written: what you can do or what you see, not what the code does, and whether it is on the PC, the phone or both. Look for what is easy to miss: speed-ups (`perf:` commits), and fixes that rode along inside a `feat:` commit. If the history has nothing a user would notice, say so before going on: there may be nothing to release.

Then:

- Add `## [<name>] - <yyyy-mm-dd>` over the last version's section. If the file has `## [Unreleased]`, that heading stays, empty, and the new one goes over what was unreleased.
- At the bottom, add `[<name>]: https://github.com/EnderDragonEP/KaiJi/compare/v<last>...v<name>` over the other links, and point `[Unreleased]`, if it is there, at `compare/v<name>...HEAD`.
- What the README says changes in `README.zh-TW.md` too: it is the same document in Traditional Chinese, section by section.
- In README.md, tick what is done in "To do" and take out of "Limitations" what the version lifts. `Kaiji.Mobile/README.md` says what is not on the phone yet, too.
- If a page that the README's pictures show looks different than at `<last>` and its picture was not retaken, the `readme-pictures` skill says how.
- Look for the last version's number written out: `git grep -n "<last>" -- README.md Kaiji.Mobile/README.md .github`. The issue templates give the current version as their example. Leave CHANGELOG.md's `keepachangelog.com/en/1.1.0/` alone: that is the format's version, not KaiJi's.

## 3. The notices

THIRD_PARTY_NOTICES.md lists what is inside the exe and the APK, each with the version it was built with, and `build.ps1` puts the file into the zip. So it is brought up to date before the build, for this PC:

```powershell
python .claude\skills\release\scripts\built_with.py                        # KaiJi for Windows
flutter --version                                                          # Flutter and Dart
Push-Location Kaiji.Mobile; flutter pub deps --no-dev --style=compact; Pop-Location
git diff --stat v<last> -- Kaiji.Mobile/pubspec.lock Kaiji.Windows/requirements.txt
```

- **Windows**: the tables take the versions the first command prints. The Python packages are not pinned, so they are whatever this PC has, and may differ from the last release's with no change in the repository. A new minor version of Python also changes the link to its license (`docs.python.org/3.14/…`), and the copyright line under it, which is in Python's own `LICENSE.txt`.
- **One package the first command does not print**: `typing_extensions`. psycopg needs it only before Python 3.13, so on a later Python the script leaves it out, but PyInstaller packs it all the same when it is installed. After the build, `Select-String -Path build\Kaiji\PYZ-00.toc -Pattern "'typing_extensions'" -Quiet` says whether it is in the exe. If it is, it stays in the notices, with the version `python -m pip show typing_extensions` gives, and the notices are copied into `dist\Kaiji` again before the zip is made.
- **Android**: Flutter and Dart always; the packages only when `pubspec.lock` changed. `pub deps` lists more than the APK holds: the notices leave out the packages' parts for other platforms (`…_linux`, `…_web`, `…_windows`, `…_darwin`, `…_foundation`, `win32`, `web`) and what only the build uses (`hooks`, `code_assets`, `yaml` and the like).
- A package that is new needs its license and source in the notices; one that is gone is taken out.

## 4. Check

```powershell
python -m unittest discover Kaiji.Windows\tests
Push-Location Kaiji.Mobile; flutter analyze; flutter test; Pop-Location
```

All clean, or no release. A text that some language lacks fails the first one (`test_translations.py`): `python Kaiji.Windows\tools\translations.py` lists what is missing. Translate it in `Kaiji.Windows\kaiji_app\translations\` for every language, run the tool with `--write` for the phone's copy, and look at the new texts in the app: a missing one shows in English, a badly translated one shows as it is.

The tests that the first one skips need a real PostgreSQL (`KAIJI_TEST_PG`): run them too when sync changed since `<last>`. The README's "Tests" has a throwaway server in Docker for it.

When `flutter` is not found, it is in `%USERPROFILE%\flutter\bin`.

## 5. Build

```powershell
.\build.ps1 all
```

It takes several minutes (the APK alone took seven on a first build), and makes `dist\Kaiji\` (`Kaiji.exe`, `_internal\`, `LICENSE` and `THIRD_PARTY_NOTICES.md`) and `dist\Kaiji-release.apk`, one APK for every kind of phone. If PowerShell refuses to run the script, see the README's "Build".

Then the two files under their release names, in `dist\release\`, which git ignores with the rest of `dist\`:

```powershell
New-Item -ItemType Directory -Force dist\release | Out-Null
Compress-Archive -Path dist\Kaiji -DestinationPath dist\release\Kaiji-<name>-windows.zip
Copy-Item dist\Kaiji-release.apk dist\release\Kaiji-<name>-android.apk
```

The zip holds the `Kaiji` folder itself, as the earlier ones do: the README tells people to replace what is in that folder.

## 6. Check what was built

`dist\` keeps what earlier builds left, so each file is asked what it is.

```powershell
$apk = "dist\release\Kaiji-<name>-android.apk"
$tools = (Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" | Sort-Object { [version]$_.Name } | Select-Object -Last 1).FullName
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"             # apksigner needs a Java
& "$tools\aapt2.exe" dump badging $apk | Select-Object -First 1             # versionCode and versionName
& "$tools\apksigner.bat" verify --print-certs $apk 2>$null | Select-String 'SHA-256'

python .claude\skills\release\scripts\exe_version.py dist\Kaiji\Kaiji.exe   # the version inside the exe
Test-Path dist\Kaiji\_internal\psycopg_binary.libs\libpq-*.dll              # True: the exe can sync
(Get-ChildItem dist\Kaiji\_internal\kaiji_app\translations\*.json).Count     # 7: every language but English

Get-FileHash dist\release\Kaiji-<name>-* -Algorithm SHA256 | ForEach-Object { "$($_.Hash.ToLower())  $(Split-Path $_.Path -Leaf)" }
```

The APK must have the new name and code, and the release certificate, which apksigner prints without the colons, in lower case:

```text
c64d1b7f7047723b5b3fe359c90ee099241b935edb48412d1a19fa2488f5e0b0
```

The exe must say `<name>`. Keep the two checksums for the release notes.

## 7. Try both

The tests run the source. This runs what people download.

### KaiJi for Windows

The exe out of the zip, on data of its own: first the last release's, which makes a database, then the new one, which has to open it.

```powershell
Expand-Archive dist\release\Kaiji-<name>-windows.zip <try>\new
gh release download v<last> -p "Kaiji-<last>-windows.zip" -D <try>
Expand-Archive <try>\Kaiji-<last>-windows.zip <try>\last
.claude\skills\release\scripts\try_exe.ps1 <try>\last\Kaiji\Kaiji.exe <try>\data
.claude\skills\release\scripts\try_exe.ps1 <try>\new\Kaiji\Kaiji.exe <try>\data -Shot <try>\kaiji.png
```

Each must end with "Kaiji started and closed as it should" (the script's own words), and the picture must show the Today page. The script never touches the user's own KaiJi data (its first lines say how). It does put KaiJi's window in front of whatever the user is doing, for some ten seconds each time: say so first if they are at the computer.

### KaiJi for Android

On an emulator, with the last release as it is on GitHub. `adb devices` lists a running one as `emulator-5554` or the like; if there is none, ask the user to start one (`& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -list-avds` names those this PC has). The user's phone may be in the list as well: every `adb` command names the emulator with `-s`, so that nothing lands on the phone.

```powershell
gh release download v<last> -p "Kaiji-<last>-android.apk" -D <try>
adb -s emulator-5554 install <try>\Kaiji-<last>-android.apk
adb -s emulator-5554 shell am start -n com.enderdragonep.kaiji/.MainActivity
```

Go through the first-run setup with a balance that will be recognized, then:

```powershell
adb -s emulator-5554 install -r dist\release\Kaiji-<name>-android.apk
adb -s emulator-5554 shell am start -n com.enderdragonep.kaiji/.MainActivity
```

It must install without uninstalling, Today must show that balance and not the setup again, and **Settings → About** must read `Version <name>`.

To see the screen and touch it:

```powershell
adb -s emulator-5554 shell screencap -p /sdcard/kaiji.png
adb -s emulator-5554 pull /sdcard/kaiji.png <try>\kaiji-phone.png
adb -s emulator-5554 shell input tap 540 1200          # in the picture's own pixels
adb -s emulator-5554 shell input text 12345
```

Take a picture after each step that changes the screen, and look at it before the next. Remove `/sdcard/kaiji.png` when done.

A KaiJi that is on the emulator already may refuse the last release, being newer or signed on another PC. Uninstalling it (`adb -s emulator-5554 uninstall com.enderdragonep.kaiji`) wipes what was set up in it, so tell the user that it was done, or ask first if they may care. Or have the user install the new APK over the KaiJi on their phone instead.

## 8. Commit, tag, push

```powershell
git add CHANGELOG.md README.md THIRD_PARTY_NOTICES.md Kaiji.Mobile/README.md Kaiji.Mobile/pubspec.yaml Kaiji.Mobile/lib/src/updates.dart Kaiji.Windows/kaiji_app/config.py .github/ISSUE_TEMPLATE
git commit -m "chore: release <name>"        # with a body of what changed in these files
git tag -a v<name> -m "KaiJi <name>: <a few words on what it brings>"
git push origin main
git push origin v<name>
```

The tag is annotated, on the release commit. The two files were built before the commit, from what is in it: that holds as long as nothing that goes into a build (the version's three files and THIRD_PARTY_NOTICES.md, among these) changed after step 5. If one did, build and check again.

## 9. Publish

The notes follow one layout, so that a user finds the same things in the same place each time. Fill it in and save it to a scratch file:

```markdown
<Two or three sentences on what the version brings, for someone who uses KaiJi.>

## Install

| Download | For |
| --- | --- |
| **Kaiji-<name>-windows.zip** | Windows 10 and 11. Unzip it anywhere and start `Kaiji.exe` in its `Kaiji` folder. |
| **Kaiji-<name>-android.apk** | Android 7.0 and later. Download it on the phone and open it. |

**Updating from <last>?** Your data isn't in the program's files, so it stays.

- **PC:** close KaiJi, then replace `Kaiji.exe` and `_internal\` in your `Kaiji` folder with the new ones. Delete the old `_internal\` instead of copying over it.
- **Phone:** install the APK over the KaiJi you have. A KaiJi you built yourself is signed with a different key, so this one won't install over it: **Settings → Back up**, uninstall it, install this one, then **Settings → Restore**.

## What's new

<The version's section of CHANGELOG.md, as it is, headings and all.>

## Checking the download

| File | SHA-256 |
| --- | --- |
| Kaiji-<name>-windows.zip | `<checksum>` |
| Kaiji-<name>-android.apk | `<checksum>` |

The APK is signed with the same certificate as <last>, SHA-256 `<the release certificate, with its colons>`.

**Full changelog**: [CHANGELOG.md](https://github.com/EnderDragonEP/KaiJi/blob/v<name>/CHANGELOG.md) · [v<last>...v<name>](https://github.com/EnderDragonEP/KaiJi/compare/v<last>...v<name>)
```

The title is `v<name> — <headline> <emoji>`, playful, as the user likes them: "v1.0.0 — First release 🎉", "v1.1.0 — Feature Update 🪄".

```powershell
gh release create v<name> --verify-tag --title "<title>" --notes-file <try>\notes.md `
  dist\release\Kaiji-<name>-windows.zip dist\release\Kaiji-<name>-android.apk
```

`--verify-tag` refuses to make a tag of its own, should the push of step 8 not have gone through.

Then check what is there:

```powershell
gh release view v<name> --json isDraft,assets -q '.isDraft, (.assets[] | [.name, .digest] | @tsv)'
gh api repos/EnderDragonEP/KaiJi/releases/latest -q .tag_name
.claude\skills\release\scripts\try_exe.ps1 <try>\last\Kaiji\Kaiji.exe <try>\notice -Updates -Shot <try>\notice.png
```

Two files, their digests the checksums of step 6, not a draft, and the latest release. The last command starts the last release's exe with its check for updates on: the picture must show "KaiJi `<name>` is out" ("Kaiji `<name>` is out" from an exe of 1.1.0 or earlier, from before the name was written KaiJi), which is what everyone who has KaiJi sees from now on. If it does not, give GitHub longer to answer (`-Settle 15`) before doubting the release.

## Afterwards

Tell the user where the release is, what was checked and how, and what is left on the emulator (step 7: the new KaiJi, with what was set up in it).

The key that signs KaiJi is a debug keystore, `%USERPROFILE%\.android\debug.keystore`, which Android Studio makes anew, and different, when it is gone. If it has no copy elsewhere, remind them: without it, no later version can install over this one.

## Mistakes to avoid

- A release with the version code of the last one: it installs on a new phone and fails as an update.
- The version changed in two of its three places.
- An APK from a PC with another debug key, or an exe from a Python without psycopg. Both build without a word and fail in the user's hands: "Before starting" is there to find them.
- A changelog written without step 2's look at the history.
- THIRD_PARTY_NOTICES.md changed after the build: the zip has the old one.
- Building or zipping again after the checksums were taken. The checksums in the notes are of the files that are uploaded: build once, zip once, then only copy.
- `adb` without `-s` while a phone is attached: with no emulator running, the command goes to the phone.
- These commands in Git Bash instead of PowerShell: `/sdcard/…` is rewritten to a Windows path unless `MSYS_NO_PATHCONV=1` is set.
