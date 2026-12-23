# Changelog

All notable changes to KaiJi are listed here, newest first. KaiJi for Android joined in 1.1.0; since then, it and KaiJi for Windows share one version number. Up to 1.1.0 the name was written Kaiji 花錢, as the entries of those versions still do.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version numbers follow [Semantic Versioning](https://semver.org/).

## [1.1.0] - 2026-10-31

### Added

- **Kaiji for Android**, for Android 7.0 and later. It has the same Today, Calendar, Statistics, Repeating and Settings pages as the PC, the same money logic, and the same database file, so a backup made on either one opens on the other. Long-press an entry (or tap **⋯**) for what the PC has on right-click, and swipe the calendar sideways for another month. Colors follow your wallpaper on Android 12 and later. It asks for the Internet permission, used only to sync and to check for updates. Not on the phone yet: the entries table in Statistics, and the PC's automatic daily backups.
- **Sync between your PC and phone.** **Settings → Sync with PostgreSQL** connects Kaiji to a PostgreSQL server on your network, and the two apps share their changes through it: when Kaiji starts, a couple of seconds after each change, every minute while it's open, and as you close or leave it. Each device keeps its own data and keeps working when the server can't be reached; changes made meanwhile wait and go up later. When the same entry is changed on two devices before they sync, the last change to reach the server wins.
- **A choice on the first connect.** The first device to connect puts its data on the server. A device with no entries of its own takes the server's data; one that has entries asks which to keep, the server's or its own, instead of merging them into doubles. Taking the server's data keeps a copy of your own first: in the backups folder on the PC, and as **Undo** on the phone.
- **Sync now.** On the PC, a **Sync now** button at the bottom of the navigation pane (or F5) syncs right away; on the phone, pull any page down. Both appear only while sync is on.
- **The sync password stays safe.** It's kept in Windows Credential Manager on the PC and in the Android Keystore on the phone, never in Kaiji's database, its settings or a backup. Android's own backup leaves it out too.
- **Check for updates.** Kaiji asks GitHub for the latest release each time it starts and says so when there's a newer one, with a **Download** button that opens its page. **Settings → About → Check for updates** checks right away and also tells you when you're up to date or GitHub can't be reached. **Check for updates when Kaiji starts**, in the same place, turns the start-up check off.
- **View source and Licenses** in Settings → About open Kaiji's code on GitHub and its third-party notices: Kaiji's license (GPL-3.0) and every open-source component in the exe and the APK, with its version and license. The exe folder now has `LICENSE` and `THIRD_PARTY_NOTICES.md` next to `Kaiji.exe`.
- **Setup help for the server** in the README, including the Postgres 17 app on Home Assistant.

### Changed

- **Restoring a backup while syncing replaces the server's data too**, so the backup becomes everyone's data. The restore question says so when sync is on.
- **The exe is much smaller** (about 135 MB): the build no longer picks up packages Kaiji never uses, such as SciPy and an installed PyTorch.
- **`build.ps1` replaces `build.bat`.** `.\build.ps1` builds the exe as before; `.\build.ps1 android` builds the APK, and `.\build.ps1 all` both.
- The repository is split into `Kaiji.Windows` and `Kaiji.Mobile`, and the README is rewritten, with screenshots.

### Removed

- `build.bat`: use `build.ps1`.

## [1.0.0] - 2026-10-12

The first version, for Windows 10 and 11.

### Added

- **Today:** how much is left to spend this month and about how much a day, today's balance, the month-end balance, the lowest balance in the next 60 days, what's coming up, and a chart of the balance over the last 30 and next 90 days.
- **Calendar:** each day's income, spending and end-of-day balance, projected (≈) for the days ahead and red when it would drop below your minimum.
- **Statistics:** spending and income by category, per day and per month, and the balance, for any range, with CSV export.
- **Repeating entries:** daily, weekly, monthly or yearly, every N of those, ending never, on a date or after a number of times. Any date can be edited on its own, changed from then on, skipped or made the last one, with undo.
- **Your plan:** a starting balance, a savings goal, a minimum balance, and whether left to spend comes from this month's income or everything you have.
- **Amounts that do the math:** `120+35`, `3*45`, `1.5k`, `3萬`.
- **Backup and restore**, plus a copy Kaiji keeps for each of the last 10 days it was used.
- Categories to add, rename, reorder and delete; a currency of your choice; light and dark mode; and your Windows accent color.

[1.1.0]: https://github.com/EnderDragonEP/KaiJi/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/EnderDragonEP/KaiJi/releases/tag/v1.0.0
