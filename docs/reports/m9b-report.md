# M9-B — the app's name follows the app's language; the Settings ads note is removed (report)

Branch `feat/m9-b-strings`, based on `main` @ `5034f14`. Executor `m9-b-strings`. Tested commit **`f2c5ac3`** (the source
tree; this report and the screenshots are committed on top of it and change no compiled file). Logs `/tmp/m9b-*.log`, results
`/tmp/m9b-*.xcresult`. Simulator: **SE only** (`2605EAC5-D586-46F7-B730-F7172AA397E5`); the 18 Pro was not touched — no
`xcodebuild`, no install, no launch. Every number below is read with `xcrun xcresulttool get test-results summary` from the
bundle named next to it.

## 1. Summary — SE full run (the delivered tree)

`pgrep -x xcodebuild` empty before the run; fresh DerivedData (`rm -rf /tmp/m9b-dd-full && mkdir /tmp/m9b-dd-full && ls -la` →
`total 0`); 03:31:23 → 04:07:45 (36m22s), `exit=0`, `** TEST SUCCEEDED **`. `/tmp/m9b-se.log`, `/tmp/m9b-se.xcresult`.

The tree it ran is the commit: md5 of each of the ten edited files on disk before the run equals `git show f2c5ac3:<file> | md5`
for each (§7 has the list). The report and screenshots were added after the run; they are not compiled.

```
$ xcrun xcresulttool get test-results summary --path /tmp/m9b-se.xcresult
totalTestCount: 423   passedTests: 421   failedTests: 0   expectedFailures: 2   skippedTests: 0   result: Passed
```

| | Baseline (M9-A, `5034f14`) | This run | Δ | Where the Δ comes from |
|---|---|---|---|---|
| Unit — Swift Testing (`MornixTests`) | 320 | **323** | **+3** | `MornixTests/ShareTests.swift` (3 new tests) |
| UI — XCTest (`MornixUITests`) | 98 | **100** | **+2** | `MornixUITests/ShareUITests.swift` (2 new tests) |
| Passed | 416 | **421** | | |
| Failed | 0 | **0** | | |
| Expected failures | 2 | **2** | 0 | the same two as the baseline (below) |
| **Total** | **418** | **423** | **+5** | |

- Unit: `✔ Test run with 323 tests in 27 suites passed after 5.840 seconds.`
- UI: `Executed 100 tests, with 0 failures (0 unexpected) in 2123.751 (2123.940) seconds`; in the log `Test Case … started`
  100, `… passed` 100, `… failed` 0.
- `expectedFailures: 2`, read one by one from the bundle's test tree (`xcresulttool get test-results tests`):
  - `DynamicTypeUITests` / `testLongCityNameWrapsInsteadOfTruncating()` — M7's existing gate
  - `LiveAlarmKitUITests` / `testGrantScheduleEditAndDeleteThroughRealAlarmKit()` — M9-A's simulator gate
- The five new tests, from the same tree: all `Passed` (§3).
- Warnings, with the required pattern — **empty**:
  `grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:" /tmp/m9b-se.log | grep -v '| ' | grep -v 'M8C1ZHTests.swift:152'`
  → no output, grep exit 1. Listed separately, pre-existing on `main` from PR #12 and not touched:
  `MornixUITests/M8C1ZHTests.swift:152:9: warning: result of call to 'openLanguageMenu' is unused`.
- Restarts: `grep -c "Restarting after unexpected exit" /tmp/m9b-se.log` → **0**.
- The known flake `ShareUITests.testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed` passed first time; no rerun.

UI by class (`Test Case '-[MornixUITests.<Class>` in the log, ÷2 for the started/passed pair): Accessibility 24, AdBanner 3,
AlarmFlow 8, BlockedToggle 4, DynamicType 17, LiveAlarmKit 1 (expected failure), M8C1ZH 5, MornixUITests 2, Orientation 4,
PermissionDialog 6, RingButtonGeometry 3, **Share 7** (5 + 2), Stopwatch 5, VoiceOverFocus 4, WorldClock 7 = 100.

## 2. What changed — each change → file:line → test → evidence

Line numbers are those of `f2c5ac3`.

| # | Change | Where | Test that pins it | Evidence |
|---|---|---|---|---|
| B1 | New key `app.name` = `Mornix` / `简醒` / `簡醒`, placed the line before `ring.brand`, with the brief's comment | `scripts/gen-strings.py:146-147` | `ShareTests` "app.name is Mornix / 简醒 / 簡醒" (`ShareTests.swift:386`); "every key the share feature uses exists…"` (`:362`, `app.name` added to `keys` at `:359`); `LocalizationTests.everyKeyInThreeLanguagesPresenceAndPlaceholders` | all three `Passed` in `/tmp/m9b-se.xcresult`; mutation N2 |
| B2 | `ShareCardBrand` reads `app.name` through `@Environment(\.mx.language)`, upper-case only in English | `Mornix/Features/Share/ShareCards.swift:7` (env), `:13-14` (name, `uppercased()` only when `language == .en`); header comment `:3-5` | the brand word is `accessibilityHidden(true)` and inside a rendered image, so no test reads it — **screenshots** `m9b-se-sharecard-{en,zh,zh-Hant}.png` (§6) | §6, each one looked at |
| B3 | `ShareCardText.header` builds the line from `app.name` (not upper-cased: the English stays `Mornix · World Clock`) | `Mornix/Features/Share/ShareCardText.swift:52-53`; doc comment `:49-51` | `ShareTests` "the brand line carries the app's name in the app's language" (`ShareTests.swift:96`); the six adjusted Chinese assertions (§4) | `Passed`; mutation N1 |
| B4 | `share.app.subject` / `share.app.message` / `settings.share` carry `%@` for the name; `shareMornixRow` fills it from `app.name` | `scripts/gen-strings.py:204-206`; `Mornix/Features/Settings/SettingsView.swift:134-140` (`let name`, three `String(format:)`; `@ViewBuilder` dropped for an explicit `return`); doc comment `:125-132` | `ShareTests` "the Settings share row's three strings carry exactly one %@ and name the app" (`:403`); `ShareUITests.testSettingsShareRowNamesTheAppInEachLanguage` (`ShareUITests.swift:82`); `LocalizationTests` placeholder agreement | all `Passed`; mutation N3 |
| B5 | `ring.brand` = `MORNIX` / `简醒` / `簡醒` (key kept, not merged with `app.name`) | `scripts/gen-strings.py:148`; doc comment only at `Mornix/Features/Ringing/AlarmRingingView.swift:114-116` (code `:118` unchanged) | the brand word is `accessibilityHidden(true)` — **screenshots** `m9b-se-ring-{zh,zh-Hant}.png` (§6) | §6 |
| B6 | The "no ads on Settings" closing note removed; its key deleted | `SettingsView.swift` (the five lines that were `:36-40` on `5034f14` — `appearanceRow` at `:34` is now followed directly by the ICP comment); `settings.note` line deleted from `gen-strings.py` | `ShareUITests.testSettingsPageHasNoAdsNote` (`ShareUITests.swift:93`) | `Passed`; mutation N4; §6 (no note on any of the three Settings screenshots) |
| — | `LocalizationTests` key-count comment made truthful | `MornixTests/LocalizationTests.swift:417` (count `:418` stays **143** — −1 `settings.note`, +1 `app.name`) | `everyKeyInThreeLanguagesPresenceAndPlaceholders` | `Passed`; `gen-strings.py` prints `143 strings x 3 languages` |

The two brief notes that were checked and held:
- `everyKeyInThreeLanguagesPresenceAndPlaceholders` was triggered as the brief said and passed: the three re-formatted keys
  carry exactly one `%@` in each language, so the placeholders agree.
- `ring.noAds` is untouched (`gen-strings.py:152`), and the line is still on the ringing page in both screenshots (§6).

## 3. The new tests (5)

| Test | File:line | What it asserts | Result in `/tmp/m9b-se.xcresult` |
|---|---|---|---|
| "the brand line carries the app's name in the app's language" | `MornixTests/ShareTests.swift:96-104` | for `.en` / `.zhHans` / `.zhHant`, `ShareCardText.worldClock(rows: [], language:)` has prefix `Mornix · ` / `简醒 · ` / `簡醒 · ` — the three names written out, not read from the table | Passed |
| "app.name is Mornix / 简醒 / 簡醒" | `ShareTests.swift:386-396` | the three compiled tables' `app.name` equal the three written-out values | Passed |
| "the Settings share row's three strings carry exactly one %@ and name the app" | `ShareTests.swift:403-424` | in each language the three formats contain exactly one `%@`, `String(format:…, "X")` contains `X` once, and `settings.share` formatted with the table's own `app.name` is `Share Mornix` / `分享简醒` / `分享簡醒` | Passed |
| `testSettingsShareRowNamesTheAppInEachLanguage` | `MornixUITests/ShareUITests.swift:82-88` | three launches (en / zh / zh-Hant); `mx.settings.share`'s label is `Share Mornix` / `分享简醒` / `分享簡醒` | Passed |
| `testSettingsPageHasNoAdsNote` | `ShareUITests.swift:93-97` | `mx.settings.note` does not exist; `mx.settings.share` does (the page is intact) | Passed |

To launch zh-Hant the private `launch(tab:seed:lang:)` helper was widened (`ShareUITests.swift:18-28`): it now maps `zh-Hant` to
`-AppleLanguages (zh-Hant)` / `-AppleLocale zh_HK`, the way `RingButtonGeometryUITests.swift:48-49` does; `en` and `zh` map
exactly as before, so the three existing callers are unaffected (`testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable` and
`testWorldClockShareOpensThePreviewAndCopyTextShowsTheToast` still pass).

## 4. Existing tests changed

| File:line (on `5034f14`) | Was | Now | Why |
|---|---|---|---|
| `ShareTests.swift:75` | `"Mornix · 世界时钟"` | `"简醒 · 世界时钟"` | zh-Hans |
| `ShareTests.swift:88` | `"Mornix · \(…share.kind.clock…)"` | `"\(…app.name…) · \(…share.kind.clock…)"` | right in both languages |
| `ShareTests.swift:101` | `"Mornix · 世界時鐘"` | `"簡醒 · 世界時鐘"` | zh-Hant |
| `ShareTests.swift:112` | `"Mornix · 世界时钟"` | `"简醒 · 世界时钟"` | zh-Hans |
| `ShareTests.swift:121` | `"Mornix · 秒錶\n總計 00:30.00"` | `"簡醒 · 秒錶\n總計 00:30.00"` | zh-Hant |
| `ShareTests.swift:155` | `"Mornix · 秒表\n累计 00:30.00"` | `"简醒 · 秒表\n累计 00:30.00"` | zh-Hans |
| **`ShareTests.swift:128`** (not in the brief's table) | `Mornix · 秒錶` inside the three-line literal | `簡醒 · 秒錶` | same fact as `:121`, zh-Hant — §8 erratum 1 |
| **`ShareTests.swift:174`** (not in the brief's table) | `Mornix · 秒表` inside the three-lap literal | `简醒 · 秒表` | same fact as `:155`, zh-Hans — §8 erratum 1 |
| `ShareTests.swift:346` | keys array | `+ "app.name"` | the new key is covered by "exists in three languages" |
| `ShareTests.swift:43`, `:153` | `"Mornix · World Clock"`, `"Mornix · Stopwatch\nTotal…"` | **unchanged** | English |
| `ShareUITests.swift:53` | `XCTAssertEqual(row.label, "Share Mornix")` | **unchanged** | English launch |
| `AccessibilityUITests.swift:255` | identifiers incl. `"mx.settings.note"` | element removed | the element no longer exists |
| `AccessibilityUITests.swift:296` | same | element removed | same |
| `LocalizationTests.swift:416-417` | `143 = 140 (M8) + the 3 permission-dialog keys (M9-A)` | `143 = 143 (M9-A) - settings.note + app.name (M9-B)`; `:418` `keys.count == 143` unchanged | the count happens to be the same; the comment must say why |

Nothing under `docs/` that mentions `mx.settings.note` was changed (historical reports are records).

## 5. Mutations — each one bites

Each mutation: applied by hand → `xcodebuild build-for-testing` + `test-without-building` of only the relevant class on the SE,
from `/tmp/m9b-dd` → the failing lines below → `git checkout --` → `git diff` on product files empty and the file's md5 back to
the pre-mutation value. The pre-mutation md5s (the commit `f2c5ac3`): `ShareCardText.swift` `bb49a00395e0ab3fd2b89510bad762e3`,
`gen-strings.py` `697c0be88a1541d9bd04afc5d3ea377b`, `Localizable.xcstrings` `89c2ec5f37e7ab6f8890c36d0c9556cf`,
`SettingsView.swift` `570353d68d827c7e8876562b5e1ffc14`, `ShareUITests.swift` `1c517aa7e35a02de108e8b77339a9149`.

| | Mutation | Ran | Result | Failing lines (from the log) | Reverted |
|---|---|---|---|---|---|
| **N1** | `ShareCardText.header` back to the hard-coded `"Mornix · \(…)"` | `-only-testing:MornixTests/ShareCardTextTests` → `/tmp/m9b-n1.log` | `totalTestCount: 13  failedTests: 7  passedTests: 6  Failed` | new test 1 **`ShareTests.swift:99:13`** — `↳ zh-Hans: Mornix · 世界时钟` … `name + " · " → "简醒 · "`, and `↳ zh-Hant: Mornix · 世界時鐘` … `"簡醒 · "`; plus the adjusted Chinese lines **`:75:13`**, **`:88:13`**, **`:113:13`**, **`:124:9`**, **`:132:9`**, **`:138:9`**, **`:166:9`**, **`:184:9`** | `git diff` empty; md5 `bb49a003…` ✓ |
| **N2** | `app.name` zh-Hans → `"簡醒"` (Traditional in the Simplified column), regenerated | `-only-testing:MornixTests/ShareCardTests` → `/tmp/m9b-n2.log` | `totalTestCount: 10  failedTests: 2  passedTests: 8  Failed` | new test 2 **`ShareTests.swift:394:9`** — `try table("zh-Hans")["app.name"] == "简醒" → false`; and new test 3 **`:421:13`** (the row formats to the wrong name) | `git diff` empty; md5 `697c0be8…` / `89c2ec5f…` ✓ |
| **N3** | `SettingsView`: `settings.share` shown raw, no `String(format:)` | `-only-testing:MornixUITests/ShareUITests/testSettingsShareRowNamesTheAppInEachLanguage` → `/tmp/m9b-n3.log` | `failedTests: 1  passedTests: 0  Failed` | **`ShareUITests.swift:86`** — `("Share %@") is not equal to ("Share Mornix")`. See the note below | `git diff` empty; md5 `570353d6…` ✓ |
| **N3 (b)** | same product mutation; the test's en launch temporarily removed so the zh launch is reached | same | `Failed` | **`ShareUITests.swift:86`** — `("分享%@") is not equal to ("分享简醒") - wrong title in` zh — the brief's stated zh failure | `git diff` empty; md5 `570353d6…`, `ShareUITests.swift` `1c517aa7…` ✓ |
| **N4** | the `settings.note` block put back into `SettingsView` | `-only-testing:MornixUITests/ShareUITests/testSettingsPageHasNoAdsNote` → `/tmp/m9b-n4.log` | `failedTests: 1  passedTests: 0  Failed` | **`ShareUITests.swift:96`** — `XCTAssertFalse failed - the ads note is still on the Settings page` | `git diff` empty; md5 `570353d6…` ✓ |

**Note on N3.** The brief says the zh / zh-Hant launches "must fail". They do — but the delivered test fails on its *first*
launch, which is en (`Share %@`), because `continueAfterFailure = false` and the loop runs en → zh → zh-Hant. N3 (b) is the
proof the brief asked for: with the en launch removed from the loop the zh launch fails on `分享%@`. The temporary edit to the
test was reverted with the mutation and is not in the commit. The brief's "label 会是 `分享 %@`" has a space the real label
does not have — see erratum 2.

## 6. Screenshots — SE, looked at one by one

Taken with `xcrun simctl` from the app the full run built (`/tmp/m9b-dd-full/Build/Products/Debug-iphonesimulator/Mornix.app`,
installed on the SE), at `.large`, light, 24h, `-mxNow 2026-12-19T02:00:00Z`, each after two identical frames. The script is
`/tmp/m9b-shots.sh` (not committed). Files in `docs/reports/m9b-screenshots/`.

| File | Launch | What I saw |
|---|---|---|
| `m9b-se-settings-en.png` | `-mxTab settings`, en | Title **Settings**. Card 1: Alarms / Granted, **Share Mornix** (orange, share icon on the right, whole — no ellipsis), Privacy Policy. Card 2: Default snooze 9 min. Card 3: Language English, Time format 24-hour, Appearance System. **No "No ads on Settings" line** under card 3 — the tab bar follows directly. |
| `m9b-se-settings-zh.png` | `-mxTab settings`, zh | Title **设置**. Card 1: 闹钟 / 已授权, **分享简醒** (no space between 分享 and 简醒, whole, not truncated at the SE's 375pt), 隐私政策. Card 2: 默认贪睡 9 分钟. Card 3: 语言 简体中文, 时间制式 24 小时制, 外观 跟随系统. **No 设置页不展示广告 line.** |
| `m9b-se-settings-zh-Hant.png` | `-mxTab settings`, zh-Hant | Title **設定**. Card 1: 鬧鐘 / 已授權, **分享簡醒** (no space, whole), 私隱政策. Card 2: 預設延遲響鬧 9 分鐘. Card 3: 語言 繁體中文, 時間格式 24 小時制, 外觀 跟隨系統. **No 設定頁不顯示廣告 line.** |
| `m9b-se-sharecard-en.png` | `-mxTab clock -mxSeed world-default -mxEditor shareCard`, en | Sheet: Cancel / **Share**. Card top-left brand word **`MORNIX`** (upper-case, letter-spaced, orange). Rows: London 02:00 UTC United Kingdom · Today; Beijing 10:00 +8h China · Today (the card scrolls — two of the four rows are in view). Buttons: **Copy text**, **Share**. |
| `m9b-se-sharecard-zh.png` | same, zh | Sheet: 取消 / **分享**. Card top-left brand word **`简醒`** (orange). Rows: 倫敦 02:00 UTC 英國 · 今天; 北京 10:00 GMT+8 中国 · 今天. Buttons: **复制文本**, **分享**. Page behind: 世界时钟, 悉尼. No Latin "MORNIX" anywhere on the card. |
| `m9b-se-sharecard-zh-Hant.png` | same, zh-Hant | Sheet: 取消 / **分享**. Card top-left brand word **`簡醒`** (orange). Rows: 倫敦 02:00 UTC 英國 · 今天; 北京 10:00 GMT+8 中国 · 今天. Buttons: **複製文字**, **分享**. Page behind: 世界時鐘, 雪梨. |
| `m9b-se-ring-zh.png` | `-mxTab alarms -mxSeed ring -mxRing`, zh | Night-blue page. Brand word above the time **`简醒`** (dawn orange, letter-spaced). Time **07:30**, label **Wake up**, note 周一至周五. Buttons **贪睡 9 分钟** / **停止**. Bottom line **响铃与停止 / 贪睡流程不展示广告** — `ring.noAds`, kept on purpose. |
| `m9b-se-ring-zh-Hant.png` | same, zh-Hant | Brand word **`簡醒`**. Time **07:30**, label **Wake up**, note 平日. Buttons **延遲響鬧 9 分鐘** / **停止**. Bottom line **響鬧、停止與延遲響鬧期間不顯示廣告**. |

None of the eight shows the English name in a Chinese UI, and the share row does not truncate on the SE. Observed, not a
defect: the ringing page's label reads "Wake up" in both Chinese screenshots — that is the `ring` seed's own label
(`DebugSeeds`, a fixed string), not a localised key, and it is the same on `main`.

## 7. Generators, project file, warnings

- `python3 scripts/gen-strings.py` twice → `wrote … 143 strings x 3 languages`, md5 of `Localizable.xcstrings`
  **`89c2ec5f37e7ab6f8890c36d0c9556cf`** after both runs. `settings.note` is gone from the catalog; `app.name` is in it.
- `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py`, run before the report existed (with the screenshot folder
  already on disk): md5 of `project.pbxproj` **`f23031e21cc9b28e7f6500bdfa7ddc5f`** before, after run 1 and after run 2 —
  the value the brief names. `scan_files` skips raster images (`gen-project.py:192`), so the eight PNGs register nothing:
  `grep -c "m9b-se-" project.pbxproj` → 0.
- After this report was written the generator was run again: `138 file refs` (was 137), and `git diff` on
  `project.pbxproj` is exactly **2 added lines, 0 removed** — the `PBXFileReference` for `m9b-report.md` and its entry in the
  `reports` group. Run a second time: md5 unchanged. (The new hash is not quoted here because the file names this report;
  `git diff 5034f14 -- Mornix.xcodeproj/project.pbxproj` shows the two lines.)
- `grep -cE "DEVELOPMENT_TEAM|__pycache__|\.pyc" Mornix.xcodeproj/project.pbxproj` → **0**.
- The Xcode GUI was never opened; the scheme file's md5 did not move (`1d20142590146f026a684934fb45e2a9`).
- Compiler warnings in the full run: see §1 — the required pattern prints nothing; the one pre-existing
  `M8C1ZHTests.swift:152:9` warning is listed there and was not touched.
- Tested tree = tested commit — md5 on disk before the run, equal to `git show f2c5ac3:<file> | md5`:
  `ShareCards.swift` `b8ca61ffcc775b620adb4ab665bcdf1b`, `ShareCardText.swift` `bb49a00395e0ab3fd2b89510bad762e3`,
  `SettingsView.swift` `570353d68d827c7e8876562b5e1ffc14`, `AlarmRingingView.swift` `0cace3759009edd30dbe4f94baa69798`,
  `gen-strings.py` `697c0be88a1541d9bd04afc5d3ea377b`, `Localizable.xcstrings` `89c2ec5f37e7ab6f8890c36d0c9556cf`,
  `ShareTests.swift` `81a22bc82c741d29fa3a8fd57e696379`, `ShareUITests.swift` `1c517aa7e35a02de108e8b77339a9149`,
  `AccessibilityUITests.swift` `c9ce827f20585af0da5c8be9b9c51f40`, `LocalizationTests.swift` `514970fd1bd4eb7c51146b57e8975df7`.

## 8. Brief errata — where the brief did not match

1. **`ShareTests.swift:128` and `:174` are missing from the brief's §3 table.** Both are multi-line string literals
   (`stopwatchTraditionalChinese`, `stopwatchThreeLaps`) whose first line was `Mornix · 秒錶` / `Mornix · 秒表`. They pin the
   same Chinese brand line as `:121` / `:155`; left alone they fail with N1's mutation — and with the real change. Changed to
   `簡醒 · 秒錶` / `简醒 · 秒表`. (The brief's `:121` and `:155` rows describe the one-line assertions right above them.)
2. **B4's table gives `settings.share` as `分享 %@` (zh-Hans and zh-Hant, a space before `%@`).** Formatted, that renders
   `分享 简醒` — with a space — which is not the `分享简醒` the same brief's §3 item 4 and the coordinator's message name as the
   string the row must show. Found by running the tests *before* touching the table: new test 3 failed on zh-Hans and zh-Hant
   and `testSettingsShareRowNamesTheAppInEachLanguage` failed `("分享 简醒") is not equal to ("分享简醒")`
   (`/tmp/m9b-green.log`). Implemented as `分享%@` / `分享%@` (`gen-strings.py:206`); English keeps `Share %@`. The
   `share.app.message` formats (`%@ — 闹钟…`) are correct as the brief gives them.
3. **§4 N3 says the label would be `分享 %@`; it is `分享%@`** (consequence of 2). And the mutation as described fails the
   test on the **en** launch first, not the zh ones — `continueAfterFailure = false` stops the loop at the first mismatch
   (`Share %@`). The zh failure was shown separately (§5, N3 (b)).
4. **§0 says "本任务不新增文件，pbxproj 预期零改动"; §5.7 and the coordinator's message ask for a report and a
   screenshots folder.** So the task does add files, and `docs/reports/m9b-report.md` is registered by `gen-project.py`
   (one file reference and one group entry — the only pbxproj change). The PNGs register nothing. The coordinator's message
   ("expect only the registration lines for the new report/screenshots") is the reading that was followed.
5. **§5.7 asks for the ringing page in zh only; the coordinator's message asks for zh and zh-Hant.** Both taken.
6. **Minor, no action needed:** §3's "现在" column for `ShareTests.swift:88` quotes the expected value rather than the code's
   literal (the code was `== "Mornix · \(language.string(…))"` on one line); the direction of the change is as described.
   The brief's `ring.brand` note says its English value is `MORNIX`, which is what the table says; `app.name`'s is `Mornix`.

## 9. Not verified

- **The 18 Pro.** Not run, not installed, not launched on. The coordinator's independent full run is the evidence for it.
- **A device.** Nothing here was verified on a physical iPhone. The four places are string-table lookups and the simulator
  renders them; a device cannot differ in what the table returns, but that is an argument, not a run.
- **The system share sheet's subject and message** (`share.app.subject` / `share.app.message` as handed to UIKit by
  `ShareLink`). What is verified: the table's three formats and their formatted results (`ShareTests` new test 3), and that
  tapping the row still opens the system sheet (`testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed`). What no test
  reads is the text the system sheet itself displays in its header — the sheet is another process and its subject/message
  text is not exposed to XCUITest. Checked by unit test on the strings, not seen on screen.
- **The copied text on the clipboard** in a real "Copy text" tap: `SharePreviewSheet` puts `kind.text(language:)` on the
  pasteboard, and `kind.text` is the function the unit tests pin, but the UI test only asserts the toast ("Copied"), not the
  pasteboard's content.
- **The stopwatch share card's brand word** was not screenshotted (only the world-clock card was). It is the same
  `ShareCardBrand` view in the same file (`ShareCards.swift:96`), with the language injected by the same `rendered`.
- **Dark appearance, 12h, enlarged text sizes** were not screenshotted for the four places; the brand word and the share
  row are the same views and the same font paths as on `main`, only the string changed. `DynamicTypeUITests` (17) and
  `AccessibilityUITests` (24) passed in the full run with the new strings.
- **VoiceOver** was not run over the changed rows. The share row's accessible label is what the two UI tests read
  (`Share Mornix` / `分享简醒` / `分享簡醒`); the two brand words are `accessibilityHidden(true)` and so are not spoken.
- **Live Activity / lock-screen ringing UI**: untouched by this PR (the widget carries strings resolved by the app; no brand
  word is in the metadata).

## 10. Coordinator review

The coordinator did not take §1–§9 on trust; each item below was re-done independently before the merge.

**What was re-read and re-run**

- `git status --porcelain` empty; `main..HEAD` = `f2c5ac3` (source) + `7ec4087` (this report, 8 PNGs, 2 registration lines
  in `project.pbxproj`). `git diff --name-only f2c5ac3 7ec4087` contains **no file under a compiled target, no `.xcstrings`,
  no scheme** — so the full run below on `7ec4087` tests the same compiled tree as `f2c5ac3`.
- The source diff (`main..f2c5ac3`, 10 files, +162 / −71) was read line by line against the brief. It matches B1–B6.
- `/tmp/m9b-se.xcresult` was re-read with `xcresulttool`, not copied from §1: **423 = 323 + 100, 421 / 0 / 2**; the five new
  tests each `Passed`; the two expected failures are the M7 long-city-name gate and the `LiveAlarmKitUITests` gate; warnings with the
  required pattern: none; `Restarting after unexpected exit`: 0. The log ends 04:07:45 and its DerivedData's `Build` directory was
  created 03:31.
- Generators, in two isolated `git archive` directories: `gen-strings.py` twice → `89c2ec5f37e7ab6f8890c36d0c9556cf` both times
  (= the committed catalog); `gen-project.py` twice on the `f2c5ac3` tree → `f23031e21cc9b28e7f6500bdfa7ddc5f` both times (**the
  `main` baseline** — the report did not exist yet), and twice on the `7ec4087` tree → `ee55c057710a41838163a169ca4c2429` both
  times (= the committed project file). `DEVELOPMENT_TEAM` / `__pycache__` / `.pyc` in the committed `project.pbxproj`: 0.
  The seven keys that matter were read out of the generated catalog: `app.name` = `Mornix` / `简醒` / `簡醒`, `ring.brand` =
  `MORNIX` / `简醒` / `簡醒`, `settings.share` = `Share %@` / `分享%@` / `分享%@`, `settings.note` absent, `ring.noAds` kept.
- All eight screenshots were opened and looked at. They show what §6 says: `Share Mornix` / `分享简醒` / `分享簡醒` whole on
  the SE with no closing note under the third card; the card's brand word `MORNIX` (upper-case) / `简醒` / `簡醒` with no Latin
  brand in a Chinese card; the ringing page's brand word `简醒` / `簡醒` with the `ring.noAds` line kept.

**Ruling on §8 erratum 2 (`分享%@`, no space).** Accepted as implemented; the brief's table was the coordinator's typo. The
brief's own §3 and the coordinator's message name `分享简醒` as the string the row must show, and the SE screenshot shows the
four characters fit on one line at 375 pt. Nothing to change.

**Coordinator's independent full run — 18 Pro** (`FFD01FF8-2717-4A8B-966B-54A687CC6B2B`, the device the SE run did not touch),
tree `7ec4087`, fresh DerivedData `/tmp/m9b-18pro-dd` (`mkdir`, then `ls -la` → `total 0`), `pgrep -x xcodebuild` empty before
the start; 04:15 → 04:51, `exit=0`, `** TEST SUCCEEDED **`, `/tmp/m9b-18pro.log`, `/tmp/m9b-18pro.xcresult`:

```
totalTestCount: 423   passedTests: 422   failedTests: 0   expectedFailures: 1   skippedTests: 0   result: Passed
✔ Test run with 323 tests in 27 suites passed after 5.509 seconds.
 Executed 100 tests, with 0 failures (0 unexpected) in 2133.358 (2133.570) seconds
```

- **423 = 323 unit + 100 UI, 422 passed / 0 failed / 1 expected failure**, 0 restarts. The one expected failure is the
  `LiveAlarmKitUITests` simulator gate; `DynamicTypeUITests.testLongCityNameWrapsInsteadOfTruncating()` is a hard assertion on the
  18 Pro (its gate is `app.frame.width <= 375`) and **passed** — which is why this device has one expected failure and the SE two.
- The five new tests were read from the bundle's test tree: each `Passed` on this device too.
  `ShareUITests.testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed` passed first time.
- Compiler warnings in that build, with the required pattern: **1 line — the pre-existing `M8C1ZHTests.swift:152:9` one
  (PR #12), nothing from this PR.**

**Result: both devices green on the same tree. SE 423 / 421 / 0 / 2, 18 Pro 423 / 422 / 0 / 1.**
