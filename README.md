# KaiJi 開吉

**English** · [繁體中文](README.zh-TW.md)

![Banner](.asset/banner.png)

A monthly spending tracker for Windows 10/11 and Android. Put your income and spending on a calendar, including what's still to come like pay day and rent, and KaiJi shows what your balance will be on any day and how much you can still spend this month.
No account and no cloud: your data stays on your own devices, and they can sync through your own PostgreSQL server if you like.

![KaiJi's Today page: what's left to spend this month, the balance, what's coming up and the balance chart](.asset/screenshot-today.png)

> 💡 **Fun fact:** the name "KaiJi" comes from the Taiwanese Hokkien sound for 'spending money', which is just what the app is about: budgeting, and knowing what you can still spend. Where Chinese is read, the app's title is **KaiJi 開吉**: on a device that has Chinese among its languages, or whose region is Taiwan, China, Hong Kong, Macao or Singapore. Everywhere else it is **KaiJi**, unless you set the app itself to Chinese.

## Features

- 💰 **Left to spend** — Monthly and daily spending room after upcoming bills and savings.
- 📅 **Look-ahead calendar** — Daily income, spending, and projected balances, flagged if below your minimum.
- 🔁 **Repeating entries** — Schedule income or expenses daily, weekly, monthly, or yearly, with end dates or limits.
- 📊 **Statistics** — Explore income, spending, and balances by category and date range, with a money-flow (Sankey) diagram; view entries and export CSV.
- 🎯 **Estimator** — See when your balance will reach an amount, and try a purchase in installments against it before you make it.
- 🧮 **Quick calculations** — Enter expressions like `120+35`, `3*45`, `1.5k`, or `3萬`.
- 🌐 **Eight languages** — English, Deutsch, Español, Français, 繁體中文, 简体中文, 日本語 and 한국어, each with its own way of writing dates and amounts.
- 📱 **Android companion** — Use the same pages and database; backups work across PC and Android.
- 🔄 **Optional device sync** — Sync through your network’s PostgreSQL server; each device works offline.
- 💾 **Backups** — Back up and restore in Settings; PC keeps daily copies for the last 10 days you use it.

## Screenshots

The calendar shows each day's spending and the balance at its end, projected (≈) for the days ahead:

![The Calendar page: October with each day's spending and balance, and the selected day's entries on the right](.asset/screenshot-calendar.png)

| 📊 Statistics | 🔁 Repeating |
| --- | --- |
| ![The Statistics page: totals for the month, and the money-flow diagram from income to spending by category and what was saved](.asset/screenshot-statistics.png) | ![The Repeating page: rent, salary, subscriptions and a laptop paid in 12 installments](.asset/screenshot-repeating.png) |

The Estimator says when you'll have an amount, from what repeats and what you usually spend:

![The Estimator page: NT$300,000 is reached on 2028/04/05, with the balance now, what repeats and what's spent each month, and a chart of the balance over the next two years with the target line](.asset/screenshot-estimator.png)

On the phone:

| 💰 Today | 📅 Calendar | 📊 Statistics |
| --- | --- | --- |
| <img src=".asset/screenshot-phone-today.png" alt="Today on the phone: left to spend, the balance and what's coming up" width="260"> | <img src=".asset/screenshot-phone-calendar.png" alt="The calendar on the phone, with the selected day's entries" width="260"> | <img src=".asset/screenshot-phone-statistics.png" alt="Statistics on the phone: totals and the money-flow diagram" width="260"> |

The screenshots are in dark mode; KaiJi follows your light or dark setting, or you can pick one in Settings. The household in them is made up.

## Quick start

1. Get KaiJi running:
   - **PC:** download `Kaiji-…-windows.zip` from [Releases](https://github.com/EnderDragonEP/KaiJi/releases/latest), unzip it anywhere and start `Kaiji.exe` in its `Kaiji` folder.
   - **Phone:** download `Kaiji-…-android.apk` from the same page on your phone and open it (Android asks you to allow installing apps from where you opened it).
   - Or [run it from source](#run-from-source), or [build it](#build) yourself.
2. The first time, a short setup asks for:
   - your **currency**;
   - the **money you have today**, all your accounts together (KaiJi works out the balance of all the other days from it);
   - your **monthly pay** and its day (optional);
   - a **savings goal** per month (optional).

   Everything can be changed later in **Settings** (on the phone, the gear at the top of a page), and **Run setup again** at the bottom of Settings opens the setup again.
3. Add what repeats on the **Repeating** page: rent, bills, subscriptions, installments. They appear on every date they fall on, so the calendar can look ahead.
4. Add your spending as it happens: **Add expense** on Today (**Ctrl+N** anywhere on the PC, **+** on the phone).
5. Check **Today** for what's left to spend this month. 🎉

On the PC, the calendar takes the keyboard: the arrow keys move between days, Page Up/Down between months, Home goes to today and Enter (or a double-click) adds an entry. Right-click an entry, or click its **⋯** button, for everything else you can do with it. On the phone, long-press it or tap **⋮**.

## Left to spend

**Settings → Your plan → Left to spend comes from** picks how it's worked out:

| You want | Choose | Left to spend is |
| --- | --- | --- |
| A monthly budget from your pay | **This month's income** (the default) | the month's income − its expenses (recorded and still to come) − your savings goal. It's never more than would take your balance below your minimum on any day until the month ends; when that's what limits it, Today says so. |
| To spend from everything you have | **Everything I have** | the lowest balance between today and the month's end − your minimum. |

Spend about the daily amount and the daily amount stays the same; spend more and it drops for the rest of the month.

The rest of the plan is in the same place. The **starting balance** is what you had at the start of a day, all accounts together; the balance of all the other days is worked out from it, and without one balances simply add up from your first entry. **Keep at least** is your minimum: KaiJi warns you when your balance is heading below it and never counts it as money to spend.

## Repeating entries

A repeating entry falls on every date it repeats: daily, weekly, monthly or yearly, every N of those. One on the 31st falls on the last day of shorter months. It ends never, on a date, or after a number of times (12 monthly installments, say). A skipped date still counts toward that number, so the plan doesn't grow, and each date shows where it is ("5 of 12").

Pick a date in the calendar, then right-click the entry there, or click its **⋯** button (on the phone, long-press it or tap **⋮**):

- **Edit this date only** – only that date changes.
- **Edit this and later dates** – a raise or new rent: the old one ends the day before and the new one carries on, with the dates the old one skipped.
- **Edit all dates**, **Skip this date**, **Stop after this date** and **Delete all dates**.

Deletes and skips can be undone from the notice that appears. ↩️

## Estimator

The **Estimator** page answers "when will I have NT$300,000?". Type the amount, and KaiJi looks ahead day by day, up to 40 years:

- **What's planned** counts as the calendar shows it: repeating entries on their dates, until they end, and entries dated ahead.
- **Everyday spending** isn't planned, so KaiJi takes off your average: what went out beyond your repeating entries per month over the last 1, 3, 6 or 12 months, spread evenly over the days ahead. That's your other entries; a date of a repeating entry that you changed on its own, or skipped, counts for the difference only. Type your own figure over the average to see what spending less, or more, would do.

The answer is the first day your balance reaches the amount. Between pay day and the rent it can drop below again; KaiJi then also says from which day it stays above, which is the day after the last dip, once a whole year passes without another. The amount and the figure you typed are kept with your data, so they're in your backups and on your other devices.

**Installments**, on the same page, tries a purchase before you make it. The price, a down payment, the number of monthly payments and the yearly interest (0 for interest-free installments) give each payment, the total and the interest. KaiJi then shows the lowest your balance gets while you're paying, in red when that's below your minimum, and how much later you'd reach your amount. **Add as repeating entry** opens the entry form filled in, ending after that many times. A payment is rounded up to the smallest unit your currency is shown with, so the total can come to a little more than the price.

## Languages

KaiJi speaks English, German, Spanish, French, Traditional and Simplified Chinese, Japanese and Korean. It starts in the first of your device's languages that it has. **Settings → Language** picks another one, for that device only: two devices that sync can each have their own.

- **Amounts and dates** are written the way the language writes them: `NT$1,234.50` and `2026/10/30` in English, `1.234,50 NT$` and `30.10.2026` in German. In Spanish, amounts also follow your region (Mexico writes `$1,234.50`, Argentina `$ 1.234,50`), and so they do in German in Switzerland and Austria.
- **Typing amounts** follows the language too. In German, Spanish or French, `12,50` is twelve and a half and `1.234` is one thousand two hundred and thirty-four; `12.50` from a number pad still works.
- **The built-in categories** (Food, Transport, Salary…) are translated for as long as you don't rename them. Those you rename or add, and your notes, stay as you wrote them.
- **CSV files** have their headings and words in the app's language; their dates and numbers are the same in every language, for a spreadsheet to read.

The translations were written by an AI, and nobody who grew up with the languages has checked them yet. If something reads oddly, please [say so](https://github.com/EnderDragonEP/KaiJi/issues) or fix it: every text is in [translations/](Kaiji.Windows/kaiji_app/translations), by its English one. After a change there, `python Kaiji.Windows\tools\translations.py --write` checks it and brings the phone's copy up to date.

## Sync between your PC and phone

KaiJi works on its own on each device. If you have a PostgreSQL server on your network (12 or later; tested with 17), the PC and the phone can also share their data through it. Each keeps its own database and keeps working when the server can't be reached; changes go across when it can, a couple of seconds after you make them and every minute while KaiJi is open.

### The server, once

KaiJi gets a login and a database of its own, so it can't see or change anything else on the server. As the server's admin (in `psql -U postgres`, say):

```sql
CREATE ROLE kaiji LOGIN;
\password kaiji
CREATE DATABASE kaiji OWNER kaiji;
REVOKE ALL ON DATABASE kaiji FROM PUBLIC;
```

`\password` asks for the password, so it doesn't end up in psql's history or the server's log.

Then the devices on your network need to be let in. Many servers already let password logins in from anywhere (the official Docker image does, with `host all all all scram-sha-256` in `pg_hba.conf`); if yours doesn't, add a line to `pg_hba.conf`, above any line that would match them first, and reload the server (`SELECT pg_reload_conf();`):

```text
# TYPE   DATABASE  USER   ADDRESS          METHOD
hostssl  kaiji     kaiji  192.168.1.0/24   scram-sha-256
```

If the server has no TLS set up, use `host` instead of `hostssl`, and turn off **Encrypted connection** in KaiJi. KaiJi makes its tables itself, in a `kaiji` schema, the first time it connects.

<details markdown="1">
<summary>On Home Assistant, with the Postgres 17 app</summary>

The [Postgres 17 app](https://github.com/alexbelgium/hassio-addons/tree/master/postgres_17) runs the official PostgreSQL image in a container called `app_db21ed7f_postgres_latest`. Open `psql` inside it to run the SQL above:

- **Portainer:** Containers → `app_db21ed7f_postgres_latest` → **Console**, with `/bin/bash` as `root`, then `psql -U postgres`.
- **A terminal that has `docker`** (the Advanced SSH & Web Terminal app, with Protection mode off): `docker exec -it app_db21ed7f_postgres_latest psql -U postgres`.

Inside the container, `psql` doesn't ask for a password. If you set `POSTGRES_USER` in the app's options, use that name instead of `postgres`.

`pg_hba.conf` needs no new line: the image already lets password logins in from anywhere, and your other apps likely rely on that, so leave the file as it is. To see for yourself, run `grep -v '^#' /config/database/pg_hba.conf | grep .` in the container's console.

The app runs without TLS, so turn off **Encrypted connection** in KaiJi. To keep it on instead, make a certificate in the container's console (as `root`), then restart the app once. Your other apps lose their connection for a moment, and those that don't use TLS carry on as before.

```bash
cd /config/database
openssl req -new -x509 -days 3650 -nodes -subj "/CN=homeassistant" -out server.crt -keyout server.key
chown postgres:postgres server.crt server.key && chmod 600 server.key
echo "ssl = on" >> /config/postgresql.conf
```

KaiJi's database then goes into your Home Assistant backups along with the app's other data.

</details>

### Connecting

**Settings → Sync with PostgreSQL**, on the PC and on the phone: the server's address, the port (5432), the database and user (`kaiji`) and the password.

- The first device to connect puts its data on the server, so connect the one with your up-to-date data first.
- A device with no entries of its own takes the server's data. One that has entries asks which to keep: the server's (the PC keeps a copy of its own in the backups folder; the phone offers **Undo**) or its own (the server's data is replaced, and your other devices get it when they next sync). KaiJi doesn't merge the two: they're usually copies of each other from earlier backups, and would double up.
- Restoring a backup while syncing replaces the server's data too: the backup becomes everyone's data.
- When the same entry is changed on two devices before they sync, the change that reaches the server last wins.
- The phone syncs while KaiJi is open and once more as you leave it; nothing runs in the background. Where the server can't be reached (away from home, unless you have a VPN), changes wait and go up when it can.
- To sync right away, click **Sync now** at the bottom of the navigation pane (or press F5) on the PC, or pull any page down on the phone.
- **Turn off** leaves the data on the device and on the server as it is.

The password is kept in Windows Credential Manager on the PC and in the Android Keystore on the phone, never in KaiJi's database, its settings file or a backup. Android's own backup leaves it out too, so a restored phone asks for it again.

<details markdown="1">
<summary>How sync works</summary>

Every category, entry and repeating entry has a random `uid` that's the same on every device, next to the local id the rest of the app uses. SQLite triggers note each change in a `sync_changes` table. The triggers live in the database file and are the same in both apps, so none of the code that changes your data had to know about sync.

A round sends what's noted, then fetches what other devices sent since the last round. On the server, each row keeps the version it was last written at (from one sequence) and a deleted flag, so "since the last round" is "version > the last version this device saw". Devices take turns writing (an advisory lock), so versions are committed in order, and a device reads all tables from one snapshot, so it can't skip past a row it didn't see. Something you change while a round is under way is left alone, and goes up in the next round.

The server's side is in [sync.py](Kaiji.Windows/kaiji_app/sync.py) and [sync.dart](Kaiji.Mobile/lib/src/sync.dart); the triggers are in `store.py` and `store.dart`.

</details>

## Limitations

- One currency at a time: amounts in other currencies have to be converted by hand.
- Entries are typed in. There's no import from banks, cards or CSV files.
- Sync keeps one device's data or the server's when a device first connects, never a merge of both. When two devices change the same entry before they sync, the last one to reach the server wins.
- The phone only syncs while KaiJi is open (and once as you leave it), and only where it can reach the server.
- Not on the phone yet: the entries table in Statistics, and the PC's automatic daily backups (Android's own backup includes KaiJi's data instead).
- KaiJi for Windows needs Windows 10 or 11, and KaiJi for Android needs Android 7.0 or later. There's no iPhone version.

## To do

- [x] KaiJi for Android
- [x] Sync between devices through PostgreSQL
- [ ] The entries table in Statistics on the phone
- [ ] Automatic daily backups on the phone
- [ ] An installer for Windows, and an APK signed with a release key

## Where your stuff lives

Everything stays on your own devices, and on your server if you sync. The PC and the phone keep the same database file, so a backup from either opens on the other.

| What | PC | Phone |
| --- | --- | --- |
| Your money: entries, repeating entries, categories, plan and currency | `%APPDATA%\Kaiji\kaiji.db` | `kaiji.db` in KaiJi's private storage |
| Automatic backups | `%APPDATA%\Kaiji\backups\`: one for each of the last 10 days KaiJi ran, and one before every restore or before taking the server's data | – (Android's own backup includes KaiJi's data) |
| Settings: language, theme, accent color, first day of the week, where to sync | `%APPDATA%\Kaiji\config.json` | KaiJi's app preferences |
| The sync password | Windows Credential Manager, as `Kaiji/PostgreSQL` | the Android Keystore |

**Settings → Your data → Open folder** opens the PC's folder. Language, theme, colors and first day of the week belong to each device and aren't part of a backup.

**Moving your data without sync:**

- **Phone → PC:** on the phone, **Settings → Back up** shares a `.db` file (Drive, email, Quick Share…). On the PC, **Settings → Restore** and pick it.
- **PC → phone:** on the PC, **Settings → Back up** (or copy `%APPDATA%\Kaiji\kaiji.db`). Get the file onto the phone, then **Settings → Restore**.

A restore replaces everything on that device. The PC keeps a copy of what was there in the backups folder first; on the phone, **Undo** on the notice that follows puts it back.

## Updating

Your data, backups and settings aren't in the program's files, so an update keeps them. 🔄 See [CHANGELOG.md](CHANGELOG.md) for what changed in each version; Settings → About shows the version you have.

**Is there a new version?** KaiJi checks [Releases](https://github.com/EnderDragonEP/KaiJi/releases) each time it starts, and says so only when there's a newer one, with a **Download** button that opens its page. **Settings → About → Check for updates** checks right away, and **Check for updates when KaiJi starts** turns the start-up check off.

- **PC, the exe:** close KaiJi, then replace the `Kaiji` folder's `Kaiji.exe` and `_internal\` with those of the new download (or build). Delete the old `_internal\` instead of copying over it, so no files from the old version stay mixed in.
- **PC, from source:** `git pull`, then run `pip install -r Kaiji.Windows\requirements.txt` again in case something new is needed.
- **Phone:** install the new APK over the old one. Android keeps KaiJi's data.

The APK is signed with the debug key of the PC that built it (`%USERPROFILE%\.android\debug.keystore`), and Android only updates an app with an APK signed with the same key. An APK built on another PC can't update it (Android says the app wasn't installed). Back up on the phone first, uninstall KaiJi, install the new APK and restore the backup, or let it take the server's data. To build on more than one PC, copy that `debug.keystore` between them.

## Uninstalling

- **PC:** delete the `Kaiji` folder (the built exe) or the repository (running from source). Your data stays in `%APPDATA%\Kaiji` until you delete that folder too. If sync is on, turn it off first so the saved password goes as well, or remove `Kaiji/PostgreSQL` from Windows Credential Manager.
- **Phone:** uninstall KaiJi in Android's settings. That deletes its data and the saved password, so back up first if you want to keep the data.
- **Server:** `DROP DATABASE kaiji; DROP ROLE kaiji;` as the server's admin removes KaiJi from it.

## Offline and privacy

KaiJi has no account, no ads and no tracking. It goes online for two things only:

- **Sync**, with the server you set up, and only while sync is on. With sync off, the PC doesn't even load the PostgreSQL driver.
- **Checking for updates**: when KaiJi starts (unless you turn that off in Settings → About), and when you press **Check for updates**, it asks GitHub for the latest release of KaiJi. That request carries KaiJi's version and nothing about you or your data.

Backups and CSV exports go only where you send them.

## Run from source

### PC

You need Python 3 (64-bit; the released exe is built with 3.14).

```powershell
git clone https://github.com/EnderDragonEP/KaiJi
cd KaiJi
pip install -r Kaiji.Windows\requirements.txt
pythonw Kaiji.Windows\Kaiji.pyw      # or double-click Kaiji.pyw
```

<details markdown="1">
<summary>About requirements.txt</summary>

- **PySide6** and **PySide6-Fluent-Widgets** are the app. KaiJi uses PySide6 only: PyQt6 and PySide6 are two separate bindings of the same Qt and one process can't mix them, and PySide6-Fluent-Widgets is built on PySide6.
- **psycopg** (with its own libpq, `psycopg[binary]`) talks to PostgreSQL. It's only loaded once sync is on.

</details>

### Phone

You need Flutter 3.47 or later and the Android SDK (Android Studio's works).

```powershell
cd Kaiji.Mobile
flutter pub get
flutter run       # a debug build with hot reload, on a plugged-in phone or an emulator
```

[Kaiji.Mobile/README.md](Kaiji.Mobile/README.md) has more about the phone app.

## Build

```powershell
.\build.ps1             # dist\Kaiji\Kaiji.exe
.\build.ps1 android     # dist\Kaiji-release.apk
.\build.ps1 all         # both
```

| Command | Builds | Needs |
| --- | --- | --- |
| `.\build.ps1 [args]` | `dist\Kaiji\Kaiji.exe` with PyInstaller (with `_internal\`, about 135 MB). Extra arguments go to PyInstaller, e.g. `.\build.ps1 --clean`. | `pip install pyinstaller` |
| `.\build.ps1 android [args]` | `dist\Kaiji-release.apk`, about 55 MB with the code for every kind of phone. Extra arguments go to `flutter build apk`: `.\build.ps1 android --split-per-abi` makes one APK per kind instead, about 20 MB each (most phones take the `arm64-v8a` one). | Flutter and the Android SDK. Flutter from PATH, or from `%USERPROFILE%\flutter`. |
| `.\build.ps1 all` | Both. | Both. |

If PowerShell refuses to run the script because of the execution policy, run `powershell -ExecutionPolicy Bypass -File .\build.ps1` instead.

The exe's icon is drawn by `Kaiji.Windows/kaiji_app/icons.py` and written by `Kaiji.Windows/tools/make_ico.py` during the build. The APK is signed with Flutter's debug key, which is fine for your own phone (see [Updating](#updating)). For the Play Store, set up an upload key first (Flutter docs: *Build and release an Android app*).

<details markdown="1">
<summary>What the build leaves out, and why</summary>

PyInstaller follows every import it can find, optional ones included. The widget library has an optional blur effect that imports SciPy, Pillow and NumPy, and SciPy in turn reaches an installed PyTorch, so on a PC that has those packages the exe folder would be several gigabytes. KaiJi uses none of them, so `build.ps1` leaves them out, along with tkinter, Qt WebEngine and Qt Quick. It does add psycopg's own libpq (`psycopg_binary`), which PyInstaller doesn't find by itself.

</details>

## Tests

```powershell
python -m unittest discover Kaiji.Windows\tests     # KaiJi for Windows
cd Kaiji.Mobile; flutter test                        # KaiJi for Android
```

They cover the money logic (repeating dates, balances, left to spend, the Estimator's forecast and installments, amounts), the languages (no text missing, amounts and dates in each), the database, the screens of the phone app, and sync between two devices. The sync tests run against an in-memory stand-in for the server, and against a real PostgreSQL too when `KAIJI_TEST_PG` names a database made for testing (everything in its `kaiji` schema is deleted). For example, a throwaway one in Docker:

```powershell
docker run -d --rm --name kaiji-pg -e POSTGRES_PASSWORD=test -p 127.0.0.1:55432:5432 postgres:17
$env:KAIJI_TEST_PG = "host=127.0.0.1 port=55432 dbname=postgres user=postgres password=test"
```

## How it works

```text
Kaiji.Windows/            KaiJi for Windows (Python, PySide6-Fluent-Widgets)
  Kaiji.pyw               starts it
  kaiji_app/
    app.py                the controller that owns the data, and main()
    main_window.py        the window, navigation, and the entry actions (edit, skip, delete with undo)
    page_*.py             the pages: Today, Calendar, Statistics, Repeating, Estimator, Settings
    ledger.py             the money logic: repeating dates, daily balances, the month plan, totals
    estimate.py           looking further ahead: the forecast, when an amount is reached, installments
    store.py              the SQLite database
    sync.py               sync through PostgreSQL (credentials.py keeps the password)
    money.py              amounts: parsing (with arithmetic) and formatting
    updates.py            asks GitHub whether there is a newer version
    lang.py               the app's language: its texts, and how it writes numbers
    translations/         every text in the other seven languages, for the phone too
    name.py               the app's name: KaiJi, or KaiJi 開吉 where Chinese is read
    fluent.py             theme, accent and colors, and what QFluentWidgets doesn't have
    charts.py             the charts; also entry_list.py, dialogs.py, config.py, icons.py
  tests/                  the money logic, the languages and translations, sync, the update check
  tools/                  translations.py (finds what isn't translated, and writes the phone's copy),
                          make_ico.py (the exe icon), make_screenshots.py and make_banner.py (the PC's
                          pictures and the banner in this README)
Kaiji.Mobile/             KaiJi for Android (Flutter): the same logic in Dart, file for file
build.ps1                 builds the exe and the APK
LICENSE                   GPL-3.0
THIRD_PARTY_NOTICES.md    the open-source components in the exe and the APK, and their licenses
CHANGELOG.md              what changed in each version
.asset/                   the pictures in this README
```

<details markdown="1">
<summary>The interesting parts</summary>

- **Repeating dates aren't stored.** A repeating entry is a rule (a start, every N days, weeks, months or years, and an end), and the ledger works out its dates for whatever range is on screen. A skipped date is one the rule leaves out. "This and later dates" ends the rule the day before and starts a new one that keeps the skips from then on.
- **One database, two apps.** `store.py` and `store.dart` make the same tables, so a `kaiji.db` from either app opens in the other. The phone's money logic is a port of `ledger.py`, and its tests are ports of `test_ledger.py`.
- **English is the key.** A text is written in the code in English, as `tr("Balance now")`, and looked up under that in the translations; one that isn't there shows in English. A sentence is always one text with `{holes}` for its amounts and dates, never put together from pieces, because another language puts them in another order. A test reads the code of both apps and fails when a language lacks a text.
- **Colors that tell apart.** Income, expenses and the balance are blue, orange and green everywhere (calendar dots, icons, charts), a set checked to stay distinguishable with color-vision deficiency in light and dark mode. Amounts always carry their + or − as well.
- **The look.** The PC app is built with [PySide6-Fluent-Widgets](https://github.com/zhiyiYo/PyQt-Fluent-Widgets) (QFluentWidgets): the frameless window with Mica on Windows 11, the navigation pane, setting cards, date pickers, dialogs, menus and info bars all come from the library. The calendar and the charts are painted with its fonts and theme colors.

</details>

## Disclaimer

This software is provided "as is", without warranty of any kind. Use it at your own risk; the author is not responsible for any damage or data loss resulting from its use.

KaiJi is a planning aid, not financial advice. What it shows is worked out from what you enter, and balances for the days ahead are estimates. Keep a backup of data you care about.

KaiJi started as a personal project. It is not affiliated with or endorsed by Microsoft, Google or the PostgreSQL Global Development Group.

Claude Code was used in the development of this software.

## License

[GPL-3.0](LICENSE) © 2026 Ender Yang. KaiJi for Windows is built on PySide6-Fluent-Widgets, which is GPLv3, so KaiJi is GPLv3 as well. Dependency information is in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), also linked from **Settings → About → Licenses** in both apps.
