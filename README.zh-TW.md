# KaiJi 開吉

[English](README.md) · **繁體中文**

![KaiJi 開吉橫幅](.asset/banner.png)

KaiJi 是 Windows 10/11 和 Android 都能用的記帳 App，幫你掌握每個月的收支。把收入和支出記在月曆上，連發薪日、房租這些還沒到的也一起放進去，KaiJi 就能告訴你每一天的餘額會是多少，以及這個月還可以花多少。
不用註冊帳號，也沒有雲端：資料只留在自己的裝置上；想在裝置之間同步的話，也可以用自己的 PostgreSQL 伺服器。

![KaiJi 的「今天」頁面：這個月還可以花多少、目前餘額、接下來的預定收支，以及餘額走勢圖](.asset/zh-TW/screenshot-today.png)

> 💡 **冷知識**：「KaiJi」這個名字取自台語「開錢」（khai-tsînn）的發音，意思就是「花錢」。這也正是這個 App 在做的事：做好預算，知道自己還可以花多少。只要裝置的語言裡有中文，或地區是台灣、中國、香港、澳門或新加坡，App 的標題就會顯示 **KaiJi 開吉**；其他地方則是 **KaiJi**，除非你把 App 本身設成中文。

## 功能

- 💰 **還可以花**：這個月和每一天還能花多少，未來的帳單和要存的錢都先扣掉了。
- 📅 **看得到未來的月曆**：每天的收入、支出和預估餘額，低於最低餘額時會標示出來。
- 🔁 **固定收支**：每天、每週、每月或每年重複的收入和支出，可以設定結束日期或次數。
- 📊 **統計**：依類別和日期範圍查看收入、支出和餘額，還有金錢流向圖（桑基圖）；也能瀏覽每筆紀錄、匯出 CSV。
- 🎯 **試算**：看看餘額什麼時候會到某個金額；想分期買東西，也可以先用自己的餘額試算，再決定要不要買。
- 🧮 **快速計算**：金額可以直接輸入 `120+35`、`3*45`、`1.5k` 或 `3萬`。
- 🌐 **八種語言**：English、Deutsch、Español、Français、繁體中文、简体中文、日本語和 한국어，日期和金額也照各語言的習慣書寫。
- 📱 **Android 版**：頁面和資料庫都和電腦版一樣，備份在兩邊都能用。
- 🔄 **裝置同步（選用）**：透過區域網路裡的 PostgreSQL 伺服器同步，每台裝置離線也能用。
- 💾 **備份**：在「設定」裡備份和還原；電腦版每天第一次開啟時也會自動備份，保留最近 10 份。

## 螢幕截圖

月曆上看得到每天的支出和當日餘額，還沒到的日子則是預估值（≈）：

![「月曆」頁面：10月每一天的支出和餘額，右邊是選取那天的紀錄](.asset/zh-TW/screenshot-calendar.png)

| 📊 統計 | 🔁 固定收支 |
| --- | --- |
| ![「統計」頁面：這個月的各項合計，以及從收入流向各類別支出、最後存下多少的金錢流向圖](.asset/zh-TW/screenshot-statistics.png) | ![「固定收支」頁面：房租、薪水、訂閱、帳單，還有分 12 期付款的筆電](.asset/zh-TW/screenshot-repeating.png) |

「試算」會照固定收支和平常的花費，告訴你什麼時候能存到想要的金額：

![「試算」頁面：會在 2028/04/05 存到 NT$300,000，下面是目前餘額、每月固定收支和日常支出，以及未來兩年的餘額走勢圖和目標線](.asset/zh-TW/screenshot-estimator.png)

手機版：

| 💰 今天 | 📅 月曆 | 📊 統計 |
| --- | --- | --- |
| <img src=".asset/zh-TW/screenshot-phone-today.png" alt="手機上的「今天」：還可以花多少、目前餘額和接下來的預定收支" width="260"> | <img src=".asset/zh-TW/screenshot-phone-calendar.png" alt="手機上的「月曆」，下面是選取那天的紀錄" width="260"> | <img src=".asset/zh-TW/screenshot-phone-statistics.png" alt="手機上的「統計」：各項合計和金錢流向圖" width="260"> |

截圖用的是深色模式；KaiJi 會跟著系統的淺色或深色設定，也可以在「設定」裡自己選。圖裡的帳目都是虛構的。

## 快速開始

1. 先把 KaiJi 跑起來：
   - **電腦**：從 [Releases](https://github.com/EnderDragonEP/KaiJi/releases/latest) 下載 `Kaiji-…-windows.zip`，解壓縮到任何地方，再開啟 `Kaiji` 資料夾裡的 `Kaiji.exe`。
   - **手機**：在手機上打開同一頁，下載 `Kaiji-…-android.apk` 後直接開啟（Android 會先問你要不要允許從這個來源安裝 App）。
   - 也可以[從原始碼執行](#從原始碼執行)，或自己[建置](#建置)。
2. 第一次開啟時，會有簡短的初始設定，要填的是：
   - 使用的**貨幣**；
   - **今天有多少錢**，所有帳戶加起來（KaiJi 會從這裡推算其他每一天的餘額）；
   - **月薪**和發薪日（選填）；
   - **每月儲蓄目標**（選填）。

   這些之後都可以在**設定**裡更改（手機上是頁面上方的齒輪）。想從頭再填一次，「設定」最下面有**再做一次初始設定**。
3. 在**固定收支**頁面加入會重複的項目：房租、帳單、訂閱、分期付款。之後每到那天就會出現，在月曆上也能先看到未來的餘額。
4. 花了錢就隨手記一筆：在「今天」按**新增支出**（電腦上在哪一頁都能按 **Ctrl+N**，手機上點 **+**）。
5. 打開**今天**，看看這個月還可以花多少。🎉

電腦上的月曆可以用鍵盤操作：方向鍵換日期，Page Up/Down 換月份，Home 回到今天，Enter（或按兩下）新增紀錄。其他操作都在紀錄的右鍵選單裡，按旁邊的 **⋯** 按鈕也可以；手機上則是長按紀錄，或點 **⋮**。

## 「還可以花」怎麼算

到**設定 → 你的計畫 → 「還可以花」怎麼算**選擇計算方式：

| 你想要 | 選這個 | 還可以花的金額 |
| --- | --- | --- |
| 照每個月的薪水做預算 | **用這個月的收入**（預設） | 這個月的收入 − 支出（已經花的和預定的）− 儲蓄目標。不過會有上限：就算全部花掉，到月底為止每一天的餘額都不會低於最低餘額。如果金額是因此壓低的，「今天」會說明。 |
| 手上有多少就能花多少 | **用我所有的錢** | 今天到月底之間的餘額低點 − 最低餘額。 |

每天花的錢只要和 KaiJi 算出的每日金額差不多，每日金額就會維持不變；哪天花多了，這個月剩下的日子每天能花的就會變少。

計畫的其他設定也在同一個地方。**起始餘額**是某一天開始時有多少錢，所有帳戶加起來；其他每一天的餘額都從這裡推算，沒有設定的話，餘額就從第一筆紀錄開始累計。**最低餘額**是你想守住的底線：餘額快要低於這個金額時，KaiJi 會提醒你；這筆錢也不會算進還可以花的錢。

## 固定收支

固定收支可以每天、每週、每月或每年重複，也可以每 N 天、N 週、N 個月或 N 年一次，每到那天就會出現在月曆上。設在 31 日的，遇到沒有這天的月份就算在月底。結束方式有三種：不結束、到指定日期，或重複指定次數（例如分 12 期，每月付一次）。跳過的那次一樣算在次數裡，所以期間不會因此拉長；每一次也都會標出是第幾次（「第 5/12 次」）。

在月曆上選一天，再到那天的紀錄上按右鍵，或按旁邊的 **⋯** 按鈕（手機上是長按紀錄，或點 **⋮**）：

- **只編輯這一次**：只有這一天會變。
- **編輯這次和後續**：像是加薪或房租調整。原本的在前一天結束，新的從這天接下去，原本跳過的日子也照樣跳過。
- **編輯整筆固定收支**、**跳過這一次**、**到這次為止**和**刪除整筆固定收支**。

刪除或跳過之後會出現通知，後悔的話可以從那裡復原。↩️

## 試算

**試算**頁面回答的是「什麼時候能存到 NT$300,000？」這種問題。輸入金額，KaiJi 就會一天一天往後推算，最遠到 40 年後：

- **預定的收支**和月曆上看到的一樣：固定收支照日期算，算到結束為止，再加上日期在未來的紀錄。
- **日常支出**沒辦法先排好，所以 KaiJi 會扣掉你的平均：取近 1、3、6 或 12 個月，算出固定收支以外平均每月花掉多少，再平均分攤到之後的每一天。固定收支以外的紀錄全都算在內；固定收支裡單獨改過或跳過的那幾次，只算和原本的差額。想知道省一點（或多花一點）會怎樣，直接填上別的數字取代平均就好。

答案是餘額第一次達到目標的那一天。發薪日達到了，繳完房租可能又掉下來；這時 KaiJi 也會告訴你從哪一天起才會一直高於目標，也就是最後一次低於目標的隔天，而且之後要整整一年都沒有再掉下來才算數。目標金額和自己填的日常支出都跟資料存在一起，所以備份裡有，其他裝置上也看得到。

同一頁的**分期付款**可以先試算，再決定要不要買。填入價格、頭期款、期數（每月一期）和年利率（零利率就填 0），就會算出每期金額、總共要付多少，以及其中的利息。KaiJi 接著會告訴你付款期間的餘額低點（低於最低餘額時會標成紅色），還有存到目標會晚多久。按**加入固定收支**，就會開啟已經填好的表單，期數付完就會自動結束。每期金額會無條件進位到貨幣的最小單位，所以總額可能會比價格多一點點。

## 語言

KaiJi 支援英文、德文、西班牙文、法文、繁體中文、簡體中文、日文和韓文，一開始會照裝置的語言清單，選用第一個有支援的語言。想換的話，到**設定 → 語言**選擇，只會影響那台裝置：兩台互相同步的裝置，也可以各用各的語言。

- **金額和日期**照各語言的習慣書寫：英文是 `NT$1,234.50` 和 `2026/10/30`，德文是 `1.234,50 NT$` 和 `30.10.2026`。西班牙文的金額還會看你所在的地區（墨西哥寫成 `$1,234.50`，阿根廷寫成 `$ 1.234,50`），瑞士和奧地利的德文也是。
- **輸入金額**同樣照各語言的習慣。在德文、西班牙文或法文裡，`12,50` 是十二點五，`1.234` 是一千兩百三十四；用數字鍵盤打的 `12.50` 還是可以用。
- **內建的類別**（飲食、交通、薪水…）只要沒改過名稱，就會跟著語言翻譯。改過名稱的、自己新增的，還有你寫的備註，都會保持原樣。
- **CSV 檔**的欄位名稱和文字會用 App 的語言；日期和數字的格式不管哪種語言都一樣，方便試算表讀取。

這些翻譯是由 AI 完成的，目前都還沒有母語人士檢查過。如果哪裡讀起來怪怪的，歡迎[告訴我](https://github.com/EnderDragonEP/KaiJi/issues)，或直接動手修正：所有文字都在 [translations/](Kaiji.Windows/kaiji_app/translations)，用英文原文就能找到。改完之後執行 `python Kaiji.Windows\tools\translations.py --write`，會檢查一遍，並更新手機版的那一份。

## 在電腦和手機之間同步

KaiJi 在每台裝置上都能獨立使用。如果區域網路裡有 PostgreSQL 伺服器（12 以上，用 17 測試過），電腦和手機也可以透過它共用資料。兩邊各有自己的資料庫，連不上伺服器時照樣能用；連得上時，改完過兩三秒就會同步，KaiJi 開著的時候也會每分鐘同步一次。

### 伺服器：只要設定一次

KaiJi 會有自己的登入帳號和資料庫，看不到也改不了伺服器上的其他東西。以伺服器管理員的身分（例如用 `psql -U postgres`）執行：

```sql
CREATE ROLE kaiji LOGIN;
\password kaiji
CREATE DATABASE kaiji OWNER kaiji;
REVOKE ALL ON DATABASE kaiji FROM PUBLIC;
```

`\password` 會請你輸入密碼，密碼就不會留在 psql 的歷史紀錄或伺服器的 log 裡。

接著要讓區域網路裡的裝置連得進來。很多伺服器本來就允許從任何地方用密碼登入（官方的 Docker 映像檔就是這樣，它的 `pg_hba.conf` 裡有 `host all all all scram-sha-256`）；如果你的伺服器不是這樣，就在 `pg_hba.conf` 加上一行，放在其他也符合這些裝置的規則前面，再重新載入伺服器的設定（`SELECT pg_reload_conf();`）：

```text
# TYPE   DATABASE  USER   ADDRESS          METHOD
hostssl  kaiji     kaiji  192.168.1.0/24   scram-sha-256
```

如果伺服器沒有設定 TLS，就把 `hostssl` 換成 `host`，並在 KaiJi 裡關閉**加密連線**。第一次連線時，KaiJi 會自己在 `kaiji` schema 裡建立資料表。

<details markdown="1">
<summary>在 Home Assistant 上用 Postgres 17 應用程式</summary>

[Postgres 17 應用程式](https://github.com/alexbelgium/hassio-addons/tree/master/postgres_17)會在名為 `app_db21ed7f_postgres_latest` 的容器裡執行官方的 PostgreSQL 映像檔。在容器裡開啟 `psql`，就能執行上面的 SQL：

- **Portainer**：Containers → `app_db21ed7f_postgres_latest` → **Console**，選 `/bin/bash`，使用者填 `root`，再執行 `psql -U postgres`。
- **可以用 `docker` 的終端機**（Advanced SSH & Web Terminal 應用程式，要關閉保護模式）：`docker exec -it app_db21ed7f_postgres_latest psql -U postgres`。

在容器裡，`psql` 不會問密碼。如果在應用程式的選項裡設定過 `POSTGRES_USER`，就把 `postgres` 換成那個名稱。

`pg_hba.conf` 不用再加一行：這個映像檔本來就允許從任何地方用密碼登入，你的其他應用程式多半也靠這個設定連線，所以檔案維持原樣就好。想親自確認的話，在容器的 console 執行 `grep -v '^#' /config/database/pg_hba.conf | grep .`。

這個應用程式沒有啟用 TLS，所以要在 KaiJi 裡關閉**加密連線**。如果想保留加密，就在容器的 console（以 `root` 身分）建立憑證，再重新啟動應用程式一次。其他應用程式會斷線一下，沒有用 TLS 的之後也照常運作。

```bash
cd /config/database
openssl req -new -x509 -days 3650 -nodes -subj "/CN=homeassistant" -out server.crt -keyout server.key
chown postgres:postgres server.crt server.key && chmod 600 server.key
echo "ssl = on" >> /config/postgresql.conf
```

這樣一來，KaiJi 的資料庫也會跟著這個應用程式的其他資料，一起進到 Home Assistant 的備份裡。

</details>

### 連線

在電腦和手機上，都是到**設定 → 用 PostgreSQL 同步**，填入伺服器的位址、連接埠（5432）、資料庫和使用者名稱（都是 `kaiji`），以及密碼。

- 第一台連線的裝置會把自己的資料放上伺服器，所以請從資料最新的那一台開始。
- 還沒有任何紀錄的裝置，會直接換成伺服器的資料。已經有紀錄的裝置，會問你要保留哪一份：選伺服器的（電腦會先把自己的資料存一份到備份資料夾，手機則可以按**復原**），或選這台裝置的（伺服器會換成這台裝置的資料，其他裝置下次同步時也會跟著換）。KaiJi 不會把兩份合併，因為它們通常是從同一份舊備份來的，合併的話紀錄會重複。
- 同步開啟時還原備份，伺服器的資料也會一起換掉，所有裝置都會變成備份的內容。
- 如果兩台裝置在同步之前改了同一筆紀錄，以最後傳到伺服器的為準。
- 手機會在 KaiJi 開著時同步，離開時再同步一次，不會在背景執行。連不上伺服器的時候（例如人在外面，又沒有 VPN），變更會先留著，等連得上再上傳。
- 想馬上同步的話，在電腦上按導覽窗格底部的**立即同步**（或按 F5），在手機上把任何一頁往下拉。
- 按**關閉**停止同步之後，裝置和伺服器上的資料都會維持原樣。

密碼在電腦上存放在 Windows 認證管理員，在手機上存放在 Android Keystore，不會出現在 KaiJi 的資料庫、設定檔或備份裡。Android 本身的備份也不含密碼，所以手機還原之後，會再問你一次。

<details markdown="1">
<summary>同步是怎麼運作的</summary>

每個類別、每筆紀錄和每筆固定收支，除了 App 其他地方用的本機 id，還有一個隨機產生的 `uid`，在每台裝置上都一樣。SQLite 的觸發器（trigger）會把每次變更記到 `sync_changes` 資料表。觸發器就存在資料庫檔案裡，而且兩個 App 的都一樣，所以修改資料的程式碼完全不必知道有同步這回事。

每一輪同步會先送出記下的變更，再取回其他裝置在上一輪之後送出的變更。伺服器上的每一列都記著最後一次寫入時的版本（全部來自同一個 sequence）和刪除標記，所以「上一輪之後」就是「版本 > 這台裝置上次看到的版本」。裝置會輪流寫入（用 advisory lock），版本因此會照順序 commit；讀取時，所有資料表都來自同一個快照（snapshot），所以不會漏掉還沒看過的資料列。同步途中又改到的資料會先維持原樣，等下一輪再上傳。

伺服器端的程式在 [sync.py](Kaiji.Windows/kaiji_app/sync.py) 和 [sync.dart](Kaiji.Mobile/lib/src/sync.dart)，觸發器在 `store.py` 和 `store.dart`。

</details>

## 目前的限制

- 一次只能用一種貨幣：其他貨幣的金額要自己換算。
- 紀錄要自己輸入，不能從銀行、信用卡或 CSV 檔匯入。
- 裝置第一次連線時，只能保留那台裝置或伺服器其中一邊的資料，不會合併。兩台裝置在同步之前改了同一筆紀錄時，以最後傳到伺服器的為準。
- 手機只有在 KaiJi 開著時才會同步（離開時再同步一次），而且要連得上伺服器。
- 手機版還沒有的：「統計」裡的紀錄表格，以及電腦版的每日自動備份（不過 Android 本身的備份會包含 KaiJi 的資料）。
- Windows 版需要 Windows 10 或 11，Android 版需要 Android 7.0 以上。沒有 iPhone 版。

## 待辦事項

- [x] Android 版 KaiJi
- [x] 透過 PostgreSQL 在裝置之間同步
- [ ] 手機版「統計」裡的紀錄表格
- [ ] 手機版的每日自動備份
- [ ] Windows 安裝程式，以及用正式金鑰簽章的 APK

## 資料放在哪裡

所有東西都只放在自己的裝置上；有開同步的話，自己的伺服器上也有一份。電腦和手機用的是同一種資料庫檔案，所以不管是哪一邊的備份，另一邊都能開啟。

| 內容 | 電腦 | 手機 |
| --- | --- | --- |
| 帳目：紀錄、固定收支、類別、計畫和貨幣 | `%APPDATA%\Kaiji\kaiji.db` | KaiJi 私有儲存空間裡的 `kaiji.db` |
| 自動備份 | `%APPDATA%\Kaiji\backups\`：最近 10 個有開 KaiJi 的日子各一份，每次還原之前、換成伺服器的資料之前也會各存一份 | –（Android 本身的備份會包含 KaiJi 的資料） |
| 設定：語言、主題、輔色、一週從哪天開始、要和哪裡同步 | `%APPDATA%\Kaiji\config.json` | KaiJi 的 App 偏好設定 |
| 同步的密碼 | Windows 認證管理員，名稱是 `Kaiji/PostgreSQL` | Android Keystore |

按**設定 → 你的資料 → 開啟資料夾**，就會打開電腦上的這個資料夾。語言、主題、顏色和一週從哪天開始是每台裝置各自的設定，不會放進備份。

**不用同步，也能搬資料：**

- **手機 → 電腦**：在手機上按**設定 → 備份**，把 `.db` 檔分享出去（雲端硬碟、電子郵件、快速分享…）。再到電腦上按**設定 → 還原**，選這個檔案。
- **電腦 → 手機**：在電腦上按**設定 → 備份**（或直接複製 `%APPDATA%\Kaiji\kaiji.db`）。把檔案傳到手機上，再按**設定 → 還原**。

還原會取代那台裝置上的所有資料。電腦會先把原本的資料存一份到備份資料夾；手機上則會出現通知，按**復原**就能換回來。

## 更新

資料、備份和設定都跟程式的檔案分開存放，更新之後都還在。🔄 每個版本改了什麼，請看 [CHANGELOG.md](CHANGELOG.md)；目前用的是哪一版，在「設定 → 關於」看得到。

**有新版本嗎？** KaiJi 每次開啟時都會查看 [Releases](https://github.com/EnderDragonEP/KaiJi/releases)，有新版才會通知你，按**下載**就會開啟那一版的頁面。想馬上檢查，按**設定 → 關於 → 檢查更新**；不想每次開啟都檢查，就把**開啟 KaiJi 時檢查更新**關掉。

- **電腦（exe）**：先關閉 KaiJi，再把 `Kaiji` 資料夾裡的 `Kaiji.exe` 和 `_internal\` 換成新下載（或新建置）的。舊的 `_internal\` 請先刪掉，不要直接覆蓋，才不會混進舊版的檔案。
- **電腦（從原始碼執行）**：執行 `git pull`，再執行一次 `pip install -r Kaiji.Windows\requirements.txt`，說不定有新的套件要裝。
- **手機**：把新的 APK 直接裝上去，蓋過舊的就好。Android 會保留 KaiJi 的資料。

APK 是用建置時那台電腦的 debug 金鑰簽章的（`%USERPROFILE%\.android\debug.keystore`），而 Android 只接受用同一把金鑰簽章的 APK 來更新 App。所以在別台電腦上建置的 APK 沒辦法拿來更新（Android 會顯示應用程式未安裝）。遇到這種情況，請先在手機上備份，解除安裝 KaiJi，裝上新的 APK，再還原備份，或是換成伺服器的資料。如果會在好幾台電腦上建置，就把那個 `debug.keystore` 複製過去共用。

## 解除安裝

- **電腦**：刪除 `Kaiji` 資料夾（建置好的 exe）或整個專案資料夾（從原始碼執行）。資料會留在 `%APPDATA%\Kaiji`，要把這個資料夾也刪掉才會消失。如果同步開著，請先關閉，儲存的密碼才會一起刪除；或是自己到 Windows 認證管理員移除 `Kaiji/PostgreSQL`。
- **手機**：在 Android 的設定裡解除安裝 KaiJi。資料和儲存的密碼都會一起刪除，想留著資料的話，請先備份。
- **伺服器**：以伺服器管理員的身分執行 `DROP DATABASE kaiji; DROP ROLE kaiji;`，KaiJi 就會從伺服器上移除。

## 離線與隱私

KaiJi 沒有帳號、沒有廣告，也沒有追蹤。只有兩件事會用到網路：

- **同步**：只連到你設定的伺服器，而且只在同步開啟時。同步關閉時，電腦版連 PostgreSQL 的驅動程式都不會載入。
- **檢查更新**：開啟 KaiJi 時（除非在「設定 → 關於」關掉了），以及按下**檢查更新**時，會向 GitHub 查詢 KaiJi 的最新版本。這個請求只會帶上 KaiJi 的版本，和你或你的資料有關的內容一概不送。

備份和匯出的 CSV 要送到哪裡，都由你決定。

## 從原始碼執行

### 電腦

需要 Python 3（64 位元；發行的 exe 是用 3.14 建置的）。

```powershell
git clone https://github.com/EnderDragonEP/KaiJi
cd KaiJi
pip install -r Kaiji.Windows\requirements.txt
pythonw Kaiji.Windows\Kaiji.pyw      # 或直接按兩下 Kaiji.pyw
```

<details markdown="1">
<summary>關於 requirements.txt</summary>

- **PySide6** 和 **PySide6-Fluent-Widgets** 是 App 的主體。KaiJi 只用 PySide6：PyQt6 和 PySide6 是同一套 Qt 的兩種 Python 繫結（binding），不能在同一個行程裡混用，而 PySide6-Fluent-Widgets 用的就是 PySide6。
- **psycopg**（自帶 libpq，也就是 `psycopg[binary]`）負責和 PostgreSQL 溝通，開啟同步之後才會載入。

</details>

### 手機

需要 Flutter 3.47 以上和 Android SDK（Android Studio 附的就可以）。

```powershell
cd Kaiji.Mobile
flutter pub get
flutter run       # 可以 hot reload 的 debug 版，在接上的手機或模擬器上執行
```

手機版的詳細說明在 [Kaiji.Mobile/README.md](Kaiji.Mobile/README.md)。

## 建置

```powershell
.\build.ps1             # dist\Kaiji\Kaiji.exe
.\build.ps1 android     # dist\Kaiji-release.apk
.\build.ps1 all         # 兩個都建置
```

| 指令 | 會產生 | 需要 |
| --- | --- | --- |
| `.\build.ps1 [args]` | 用 PyInstaller 產生 `dist\Kaiji\Kaiji.exe`（連同 `_internal\`，約 135 MB）。其他參數會傳給 PyInstaller，例如 `.\build.ps1 --clean`。 | `pip install pyinstaller` |
| `.\build.ps1 android [args]` | `dist\Kaiji-release.apk`，約 55 MB，裡面有各種手機的程式碼。其他參數會傳給 `flutter build apk`：`.\build.ps1 android --split-per-abi` 會改成每種手機各一個 APK，每個約 20 MB（大部分手機用 `arm64-v8a` 那個）。 | Flutter 和 Android SDK。Flutter 會從 PATH 找，或用 `%USERPROFILE%\flutter`。 |
| `.\build.ps1 all` | 兩個都產生。 | 兩邊的都要。 |

如果 PowerShell 因為執行原則不肯執行這個指令碼，就改用 `powershell -ExecutionPolicy Bypass -File .\build.ps1`。

exe 的圖示是 `Kaiji.Windows/kaiji_app/icons.py` 畫的，建置時由 `Kaiji.Windows/tools/make_ico.py` 寫成檔案。APK 用 Flutter 的 debug 金鑰簽章，裝在自己的手機上沒有問題（見[更新](#更新)）。要上架 Play 商店的話，請先設定上傳金鑰（Flutter 文件：*Build and release an Android app*）。

<details markdown="1">
<summary>建置時排除了什麼，為什麼</summary>

PyInstaller 會追蹤它找得到的每一個 import，選用的也不例外。介面元件庫有個選用的模糊效果，會 import SciPy、Pillow 和 NumPy，SciPy 又會牽連到已經安裝的 PyTorch，所以在裝了這些套件的電腦上，exe 的資料夾會有好幾 GB。這些 KaiJi 一個都用不到，所以 `build.ps1` 會把它們排除，tkinter、Qt WebEngine 和 Qt Quick 也一樣。另外，psycopg 自帶的 libpq（`psycopg_binary`）PyInstaller 自己找不到，所以這個指令碼會幫忙加進去。

</details>

## 測試

```powershell
python -m unittest discover Kaiji.Windows\tests     # Windows 版 KaiJi
cd Kaiji.Mobile; flutter test                        # Android 版 KaiJi
```

測試的範圍包括算錢的邏輯（重複的日期、餘額、還可以花多少、「試算」的推算和分期付款、金額）、語言（沒有漏翻的文字，以及各語言的金額和日期）、資料庫、手機版的畫面，還有兩台裝置之間的同步。同步的測試會用記憶體裡的替身代替伺服器；如果 `KAIJI_TEST_PG` 指定了測試專用的資料庫，也會用真正的 PostgreSQL 再測一次（那個資料庫的 `kaiji` schema 會整個清空）。例如用 Docker 開一個用完就丟的：

```powershell
docker run -d --rm --name kaiji-pg -e POSTGRES_PASSWORD=test -p 127.0.0.1:55432:5432 postgres:17
$env:KAIJI_TEST_PG = "host=127.0.0.1 port=55432 dbname=postgres user=postgres password=test"
```

## 運作方式

```text
Kaiji.Windows/            Windows 版 KaiJi（Python、PySide6-Fluent-Widgets）
  Kaiji.pyw               啟動程式
  kaiji_app/
    app.py                管理資料的控制器，以及 main()
    main_window.py        視窗、導覽，以及對紀錄的操作（編輯、跳過、可復原的刪除）
    page_*.py             各個頁面：今天、月曆、統計、固定收支、試算、設定
    ledger.py             算錢的邏輯：重複的日期、每天的餘額、每月計畫、合計
    estimate.py           看得更遠：往後推算、什麼時候存到某個金額、分期付款
    store.py              SQLite 資料庫
    sync.py               透過 PostgreSQL 同步（密碼由 credentials.py 保管）
    money.py              金額：解析（包括算式）和顯示格式
    updates.py            向 GitHub 查詢有沒有新版本
    lang.py               App 的語言：文字，以及數字的寫法
    translations/         其他七種語言的所有文字，手機版也用這一份
    name.py               App 的名稱：KaiJi，中文環境則是 KaiJi 開吉
    fluent.py             主題、輔色和其他顏色，以及 QFluentWidgets 沒有的東西
    charts.py             圖表；另外還有 entry_list.py、dialogs.py、config.py、icons.py
  tests/                  算錢的邏輯、語言和翻譯、同步、檢查更新的測試
  tools/                  translations.py（找出還沒翻譯的文字，並寫出手機版的那一份）、
                          make_ico.py（exe 的圖示）、make_screenshots.py 和 make_banner.py
                          （這份 README 裡電腦版的截圖和橫幅）
Kaiji.Mobile/             Android 版 KaiJi（Flutter）：用 Dart 寫的同一套邏輯，檔案一一對應
build.ps1                 建置 exe 和 APK
LICENSE                   GPL-3.0
THIRD_PARTY_NOTICES.md    exe 和 APK 裡的開放原始碼元件，以及各自的授權條款
CHANGELOG.md              每個版本改了什麼
.asset/                   這份 README 的圖片
```

<details markdown="1">
<summary>有趣的地方</summary>

- **重複的日期不會存起來**。一筆固定收支就是一條規則（從哪天開始，每 N 天、週、月或年一次，怎麼結束），畫面上要顯示哪段期間，ledger 就算出那段期間的日期。跳過的那次，就是規則裡排除掉的日期。「編輯這次和後續」會讓原本的規則在前一天結束，再開始一條新的，之後要跳過的日期也一併帶過去。
- **一個資料庫，兩個 App**。`store.py` 和 `store.dart` 建立的資料表一模一樣，所以不管是哪個 App 的 `kaiji.db`，另一個都能開啟。手機版算錢的邏輯是從 `ledger.py` 移植的，測試也是從 `test_ledger.py` 移植的。
- **英文就是 key**。程式碼裡的文字都寫英文，像是 `tr("Balance now")`，再拿這句英文去查翻譯；查不到就顯示英文。一個句子永遠是完整的一段文字，用 `{holes}` 留位置給金額和日期，不會用片段拼起來，因為換一種語言，順序就不一樣了。有一個測試會讀兩個 App 的程式碼，只要哪個語言少了一段文字就會失敗。
- **分得出來的顏色**。收入、支出和餘額在每個地方都是藍、橘、綠（月曆上的圓點、圖示、圖表）。這組顏色檢查過，在淺色和深色模式下，色覺異常的人也分得出來。金額也一定會帶著 + 或 −。
- **外觀**。電腦版是用 [PySide6-Fluent-Widgets](https://github.com/zhiyiYo/PyQt-Fluent-Widgets)（QFluentWidgets）做的：無邊框視窗（在 Windows 11 上有 Mica 效果）、導覽窗格、設定卡片、日期選擇器、對話方塊、選單和資訊列，全都來自這個元件庫。月曆和圖表則是自己畫的，字型和主題顏色也跟元件庫一致。

</details>

## 免責聲明

本軟體依「現狀」提供，不附帶任何形式的保證。使用風險請自行承擔；因使用本軟體而造成的任何損害或資料遺失，作者概不負責。

KaiJi 是幫忙規劃的工具，不是理財建議。顯示的數字都是從你輸入的內容算出來的，未來的餘額也只是預估。重要的資料，請記得備份。

KaiJi 一開始只是個人專案，和 Microsoft、Google 或 PostgreSQL Global Development Group 沒有任何關係，也沒有獲得這些公司或組織的認可。

本軟體在開發過程中使用了 Claude Code。

## 授權條款

[GPL-3.0](LICENSE) © 2026 Ender Yang。Windows 版 KaiJi 是以採用 GPLv3 的 PySide6-Fluent-Widgets 為基礎，所以 KaiJi 也採用 GPLv3。相依套件的資訊在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)，兩個 App 的**設定 → 關於 → 授權條款**也有連結。
