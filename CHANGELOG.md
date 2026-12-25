# Changelog

All notable changes to KaiJi are listed here, newest first. KaiJi for Android joined in 1.1.0; since then, it and KaiJi for Windows share one version number. Up to 1.1.0 the name was written Kaiji 花錢, as the entries of those versions still do.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version numbers follow [Semantic Versioning](https://semver.org/).

## [1.3.0] - 2026-12-25

### Added

- **KaiJi in eight languages**, on the PC and the phone: German, Spanish, French, Traditional and Simplified Chinese, Japanese and Korean, next to English. It starts in the first of your device's languages that it has, so after the update it may come up in another language than before. **Settings → Language** picks another one, and the app changes at once, without a restart. On Android 13 and later, the system's own settings for the app can pick it too. The choice is each device's own: two devices that sync can each have theirs.
- **Amounts and dates the way your language writes them**: `1.234,50 NT$` and `30.10.2026` in German, `20萬` along a Chinese chart. Typing follows it too. In German, Spanish or French, `12,50` is twelve and a half, and `12.50` from a number pad still works. Next to `千` and `萬`, amounts now take the Korean `천` and `만`, and `億`, `亿` or `억` for a hundred million.
- **Built-in categories are translated** for as long as you don't rename them. Your own categories and your notes stay as you wrote them, and so does your data: devices in different languages sync as before.
- The README in Traditional Chinese, with pictures of the app in Chinese.

The translations were written by an AI, and nobody who grew up with the languages has checked them yet. If something reads oddly, please [say so](https://github.com/EnderDragonEP/KaiJi/issues).

### Changed

- **A new app icon**, on the PC and the phone: a calendar on KaiJi's green, with your balance as a line that runs up to today and goes on in dots for the days ahead. It stays clear in small sizes, and the one in the PC's title bar is no longer blurred. With themed icons on Android, it is drawn as an outline.
- CSV files have their headings and words in the app's language. Their dates and numbers are the same in every language.
- **`.\build.ps1` builds both apps.** `.\build.ps1 windows` and `.\build.ps1 android` build one of them.

### Fixed

- On the PC, the Repeating page's table cut off "Every month on the 5th".
- On narrow phones, a day in the calendar with both income and spending could run over its edge.
- When your balance is already too low today, the warning on Today says what it is. It used to say that it "drops to" that amount, on today's date.
- The hint on changing a repeating entry from one date on said to right-click (on the phone, long-press) that date in the calendar, which does nothing. It now says to do that on the entry there.
- Small mistakes in the English texts, such as "1 monthly payments" in the Estimator and "over 1 days" in Statistics.

## [1.2.0] - 2026-12-24

### Added

- **Estimator**, a new page on the PC and the phone. Type an amount, and KaiJi says on which day your balance reaches it. It carries your repeating and future-dated entries forward, up to 40 years, and takes off what you usually spend from day to day: your average over the last 1, 3, 6 or 12 months, or a figure you type instead. When the balance drops below the amount again between pay day and the rent, it also says from which day it stays above. Four cards show the balance now, what the repeating entries leave per month, the everyday spending and the balance in a year, and a chart draws the balance ahead with the amount as a line across it. The amount is kept with your data, so it syncs and is in your backups.
- **Installments**, on the same page, tries a purchase before you make it. The price, a down payment, the number of monthly payments and the yearly interest (0 for interest-free) give each payment, the total and the interest. KaiJi then holds the purchase against your own balance: the lowest it gets while you're paying, with a warning when that is below your minimum, and how much later you reach your amount. **Add as repeating entry…** opens the entry form filled in.
- **Money flow** on Statistics, on the PC and the phone: a diagram of where the money of the chosen range went, from each income category to each spending category and to **Saved**, or out of **From your balance** when more went out than came in. Point at a band on the PC, or tap one on the phone, for its amount and share.

### Changed

- **The name is KaiJi**, where it was Kaiji 花錢. Where Chinese is read, the titles say **KaiJi 開吉**: on a device that has Chinese among its languages, or whose region is Taiwan, China, Hong Kong, Macao or Singapore. Under the phone's icon, Android goes by the phone's first language alone. The icon's character is now 開. Nothing about your data changes, and `Kaiji.exe`, its folder and `%APPDATA%\Kaiji` keep their names; a backup you make is now called "KaiJi backup".
- **On the phone, Settings opens from the gear** at the top of Today, Statistics, Repeating and the Estimator. The Estimator has its place in the navigation bar.
- **The balance charts** no longer leave room below zero when the balance never goes there, so the lowest point ahead gets its label more often, and the dates along the bottom show the year on ranges longer than a year.

### Fixed

- The PC and the phone could round a per-month average differently by one, and list categories with the same total in a different order. They now agree.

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

[1.3.0]: https://github.com/EnderDragonEP/KaiJi/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/EnderDragonEP/KaiJi/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/EnderDragonEP/KaiJi/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/EnderDragonEP/KaiJi/releases/tag/v1.0.0
