# M4 自评报告 — 分享（Share）

> 分支 `feat/m4-share`（从 `main` = `4da9204` 出）。**只本地提交，未 push、未开 PR、未合并。**
> 本报告由实施 agent 撰写。设备：iPhone 18 Pro 模拟器（402pt，3×）。所有数字均为实跑实测。

## 0. 结论先行

| 项 | 结果 | 证据 |
|---|---|---|
| 单元测试 | **245 个 / 23 套件：244 通过，1 个失败**。失败的是 **M3 既有测试** `the page margin is 16 at 375pt and 20 at 402pt`，与 M4 无关：**`main` 在同一台 18 Pro 上同样失败、同样数值**（对照见下） | §Acceptance、§3.1 |
| UI 测试 | **25 通过 / 0 失败**（M1–M3 的 22 + M4 的 3） | §3.1 |
| 编译警告 | **0**（两种 grep 模式，Debug 与 Release 各一次） | §3.1、§3.2 |
| Release 构建 | 成功（App + Widget），Debug 代码已编掉（含 M4 新增的 `-mxAppearance`） | §3.2 |
| 截图 | **10 张**，像素校验 **10 / 10 通过**，重拍 0 次 | §4 |
| 分享产出 | `DataRepresentation` 出的是 **PNG 图像**——系统「预览」把分享出去的 item 解码成完整卡片 | Decisions |

**最重要的一句话**：卡片只由 `ShareCardKind`（城市行 / 秒表成绩）构造，分享路径上没有广告、追踪或闹钟标签的任何代码入口；
品牌行、对比度、30 行上限都是纯函数或令牌，用单元测试钉住；像素层面由 10 张截图校验。

---

## Acceptance

AGENT-GUIDE §5「M4」的验收，逐条：

| 验收项 | 结果 | 如何验证 |
|---|---|---|
| 三种卡片在 zh/en × 浅/深下渲染完整，无截断、对比度 ≥ 4.5:1 | **通过**（见注 1） | 两张卡片 × zh/en × 浅/深 = 8 张截图，`check-m4-screenshots.py` 逐张校验：品牌行在位、**无省略号**（检测「三个等距孤立点」）、卡片未被裁切；两处像素对比度抽查 ≥ 4.5。对比度数值见下节。卡片上的文字全部 `lineLimit(2)` + 可换行或单行等宽，**没有省略号** |
| 30 圈计次的成绩卡可滚动、不溢出 | **通过** | 30 圈卡全宽 354.7pt、可见高 286.3pt，在 `ScrollView` 内滚动；像素校验：卡片底边距按钮顶 **12.0pt**（≥ 4），卡片两侧各留 23.7pt 的 sheet。UI 测试打开预览确认 `mx.share.preview` 存在 |
| 卡片内无广告、无追踪、不含私人闹钟标签 | **通过** | 结构上：`Mornix/Features/Share/` 只 `import SwiftUI / UIKit / CoreTransferable / Foundation`；`ShareCardKind` 的两个 case 的载荷只有 `[WorldClockLogic.Row]` 与 `(Duration, [Stopwatch.Lap])`——没有通往 `AlarmStore` 或广告的类型路径。`grep -rniE 'adbanner\|tracking\|analytics\|alarm' Mornix/Features/Share/` 只命中品牌行的字距注释。没有「分享成功」回调 |
| 品牌字「MORNIX」用 `MxAccentInk`，字距 2 | **通过** | `ShareCardBrand`：`.font(.system(size: 11, weight: .semibold)).kerning(2).foregroundStyle(Color.mxAccentInk)`。像素校验在 10 张截图的卡片顶部内边距带内都找到 `MxAccentInk`，距卡片左缘 22.3pt（全宽）/ 19.3pt（缩放后，= 24 × 304/390），距顶 24.0 / 20.7pt |
| `docs/reports/m4-report.md` | 通过 | 本文件 |

**注 1**：「三种卡片」按简报是**两张卡片**（世界时钟、秒表）加**一个 App 链接**（无卡片，设置页的 `ShareLink`）。8 张卡片截图 + 2 张「浅色屏幕上的深色卡」共 10 张，与简报 §5 一致。

### 对照：那 1 个失败的单元测试不是 M4 引入的

`DesignSpacingTests.pageMarginFollowsTheWidth`（`MornixTests/DesignTypeAndSpacingTests.swift:210`，M3 加入）在 18 Pro 上实测标题墨迹起点 **15.5pt / 19.5pt**，断言要 16…17 / 20…21。

把 `main`（`4da9204`）的源码 `git archive` 到 scratch，在**同一台 18 Pro** 上只跑这个套件：

```
✘ Test "the page margin is 16 at 375pt and 20 at 402pt" recorded an issue at DesignTypeAndSpacingTests.swift:215:13
↳ at 375pt the title's ink starts 15.5pt from the edge, expected 16pt
↳ at 402pt the title's ink starts 19.5pt from the edge, expected 20pt
✘ Test run with 3 tests in 1 suite failed after 1.364 seconds with 2 issues.
```

同样的失败、同样的数值。M3 报告写的「measured: 16.5 and 20.5」是在 **SE（2×）** 上量的；18 Pro 是 **3×**，测试里 `UIGraphicsImageRendererFormat.scale = 2` 的离屏位图与 3× 屏幕合成后，字形左 bearing 落到了 0.5pt 的另一侧。页面边距本身是对的（纯值测试 `pageMargins` 同轮通过，断言 16 / 20）。**范围外的既有缺陷，按简报只记录、不修改。** 修法建议：断言放宽到 `margin − 0.5 … margin + 1`，或改成不依赖字形 bearing 的量法。

另一个 M2 既有测试 `AlarmAuthorizationTests.streamUpdates` 在**第一次**冷跑时失败（`waitUntil` 用 `Task.yield()` 轮询 2 秒，全套件并行负载下推送没及时送达），**第二次冷跑通过**，单独跑 0.005 秒通过。是负载抖动，不是回归。

---

## Contrast

WCAG 2.x 对比度，复用 M3 的 `TestColor.rgba` / `TestColor.contrast`（令牌值，`M4-CONTRAST` 打印于冷跑日志）。右侧是 10 张截图上**像素实测**的抽查值（`check-m4-screenshots.py` 的 `contrast_spots`：卡面上离背景最远、且更接近该令牌的那个像素）。

| 前景 / 背景 | 用在哪 | 浅色 | 深色 | 像素抽查（浅 / 深） |
|---|---|---|---|---|
| `MxInk` / `MxBackground` | 城市名、时间、秒表总时长、计次单元格 | **13.57** | **15.49** | 13.57 / 15.50 |
| `MxInk3` / `MxBackground` | 国家·天、时区偏移、表头、`… +N more` | **4.55** | **5.51** | —（见注） |
| `MxAccentInk` / `MxBackground` | 品牌行 `MORNIX`、秒表百分秒 | **5.41** | **9.14** | 5.42 / 9.14 |
| `MxOnAccent` / `MxAccent` | 预览 sheet 的 Share 按钮标题 | **4.51** | **7.42** | — |

全部 ≥ 4.5:1。**最低的两对只有 4.55 与 4.51，余量 0.05 / 0.01**——令牌本身如此，不是 M4 可调的。

注：像素抽查只取两处（简报要求 two pixels）：墨色（城市名/总时长）与品牌色。`MxInk3` 的 11pt 文字在 3× 下抗锯齿后没有一个像素达到令牌的纯色，像素法量不到它的真值，故只给令牌值。`… +N more` 行只在 31 圈以上出现，30 圈截图里没有。

「浅色屏幕上的深色卡片」两张（`-mismatch`）：像素抽查读数是 **15.50 / 9.14**，即深色数值，而 sheet 与页面是浅色——证明卡片跟随的是 **app 外观设置**而不是系统配色。

---

## Decisions

### 1. 秒表「分享成绩」按钮的位置：标题行 trailing（方案二）

简报给二选一：按钮行下方全宽次按钮，或标题行 trailing。**选了标题行 trailing**，原因是一处实测：

- 方案一（按钮行下方加一行）：秒表的三个按钮夹在两个 `Spacer` 之间垂直居中，下方多出一行会把 Lap / 主按钮 / Reset **整体上移**——正是「按钮位置不跳动」禁止的，也会破坏 M3 的 `testStartPauseResumeReset`（0.5pt 断言）。实测确认会移。
- 方案二（标题行 trailing）：按钮在 `MxPageScaffold` 的标题行里，不在垂直居中布局里，三个按钮不动。

方案二有一个坑并已修掉：标题文字高 40.7pt，而按钮 44pt，按钮出现/消失时标题行在 40.7 ↔ 44 之间变化，**下方内容整体移 3.33pt**（实测）。修法是在槽里恒定放一个 44×44 的透明占位，标题行恒为 44pt。UI 测试断言 `lap.frame.origin.y` 在按钮出现前后相等（accuracy 0.5），通过。

按钮 44×44、`mxSurface2` 圆形、`square.and.arrow.up` 17pt medium、`MxAccent`，id `mx.stopwatch.share`，显示条件 `!isRunning && elapsed > 0`。

### 2. 31 圈的文本：全部列出，不截断

卡片图像有 30 行上限（前 29 圈 + `… +N more`），**纯文本列出全部圈**。文本没有高度可溢出，用户粘贴到消息里应当是完整成绩；上限只为图像存在。`ShareCardLaps.rows(for:)` 是纯函数，`ShareCardText.stopwatch` 不经它。单元测试：31 圈 → 卡片 30 行（29 + `.more(2)`），文本 33 行，末行是第 31 圈，全文不含 "more"。

### 3. `DataRepresentation`，不换 `FileRepresentation`

按简报「先试 `DataRepresentation`，分享出去不是 PNG 再换」。**验证了产出是 PNG，不换。**

验证方法（一次性探测，不入库；仓库副本在 scratch，临时 UI 测试）：打开预览 → 点 Share → 系统 sheet 出现，头部是**卡片缩略图 + 标题 "Time Comparison"**；activity 行有 **预览**、Print、Copy；点「预览」，系统的 QuickLook 把 item 解码并显示为**完整卡片图片**（`MORNIX` 品牌行、四个城市行、背景色均正确）。系统把它当 `public.png` 图像数据，不是文本。

一个取舍，如实记录：QuickLook 头部显示的文件名是系统临时名（`.com.apple.Foundation.N…`），不是友好名。`DataRepresentation` 不携带文件名；要「Mornix.png」这样的名字得用 `FileRepresentation`。简报的判据只是「是不是 PNG」，故保持 `DataRepresentation`（更简单，不产生中间文件）。

### 4. 预览框：能缩到可读就整张显示，否则全宽滚动（简报未规定分界）

简报要求「aspect-fit 最大高 ~440」且「30 圈可滚动不溢出」，两者对同一张卡不可能同时成立，但没给分界线。选定 `minReadableWidth = 240`：

- 整张缩放后宽度 ≥ 240pt → **整张 aspect-fit 显示，不裁切**（4 城市卡缩到 304pt 宽，完整）。
- 否则 → **全宽、在框内滚动**（30 圈卡全宽 354.7pt，框高 286.3pt）。

240 的依据：卡片最小字号 11pt，缩到 240/390 = 0.62 倍后是 6.8pt，再小就不可读。这是本 agent 自选的阈值。

---

## Deviations from the brief

1. **「4 城市 → 精确 6 行」是 5 行**（简报 §5.1 的算术错误）：品牌行 + 4 个城市 = 5。测试按实测断言 5 行，zh/en × 12/24 都有精确文本。
2. **30 行上限的两处表述不一致**：简报 §2 说「前 29 行 + `… +N more`」（共 30 行），§5.2 说「30 rows + `… +1 more`」（共 31 行）。按 §2 实现（上限 30 行**含** more 行），与验收「PNG 上限 30 行」一致。
3. **`ShareLink(item:preview:)` 在本 SDK 上存在**，简报 §3.2 说只有 `items:` 形式带 preview。实际用的是 `ShareLink(items: [card], preview:)`，与简报一致；记录此事实供后续参考。
4. **新增了一个 Debug 启动参数 `-mxAppearance`**（简报未列）：简报要求用「浅色模拟器下的深色卡片截图」验证卡片跟随 app 设置，而现有 `-mxTheme` 只强制系统配色，两者必须分开才能制造「屏幕浅、设置深」。`#if DEBUG` 内，Release 二进制 `strings` 查 `-mxAppearance` = 0。
5. **基线数字的设备前提**：简报的 229 / 21 是在 SE 上测的。18 Pro 上 `main` 自身就有 1 个单元测试失败（见 Acceptance 的对照）。M4 的 245 = 229 + 16（`ShareTests` 15 + `StopwatchTests` 的 `debugShareSeeds` 1）；套件 23 = 21 + 2。
6. **截图是 10 张而不是「8 + 2 张 30 圈卡」的字面理解**：简报说「两张预览 sheet × zh/en × 浅/深（8）加一张 30 圈卡（2）」。实际：世界时钟 4 张、秒表 30 圈 4 张（这 4 张同时就是「30 圈卡」）、再加简报 §2 要求的「浅色屏幕上的深色卡」2 张 = 10。每张都是预览 sheet 截图。

---

## What was not verified

| 未验证 | 原因 | 如何验证 |
|---|---|---|
| **真机**上的分享（AirDrop、微信/QQ 等第三方扩展、存储到照片） | 只有模拟器；模拟器的 share sheet 没有「存储图像」activity，也没有第三方分享扩展 | 真机上点 Share → 存储图像 / AirDrop，检查落地文件是 780px 宽的 PNG |
| 分享出去的文件**在接收端的文件名** | `DataRepresentation` 不带文件名；QuickLook 里看到的是系统临时名 | 真机 AirDrop 到 Mac，看文件名；若需要友好名，改 `FileRepresentation` |
| **12 小时制**的卡片截图 | 矩阵按简报固定 24h（`-mxHourCycle 24`）；12h 只有单元测试覆盖文本，卡片上的 `TimeFormat` 是 M3 已验证的同一代码路径 | 加 `-mxHourCycle 12` 重拍一组 |
| 秒表卡 **31 圈以上**时 `… +N more` 行的实际渲染 | 截图矩阵是 30 圈（恰好不上限）；`ShareCardLaps.rows` 的 31/45 圈是单元测试 | 用 `-mxSeed stopwatch-thirtyOneLaps` 拍一张（种子已就绪） |
| 预览 sheet 的 **large detent** 与**旋转/横屏** | 简报只规定 medium detent | UI 测试上滑到 large；横屏截图 |
| 卡片文字的**超长城市名换行**（`lineLimit(2)`） | 40 城里最长的是「布宜诺斯艾利斯」，342pt 内容宽下不换行 | 构造超长名渲染一次 |
| `UIPasteboard` 内容在**跨 app 粘贴**时的格式 | UI 测试只断言 toast 出现（简报要求）；没有断言剪贴板字符串（XCUITest 读不到宿主 app 的剪贴板） | 单元测试直接断言 `ShareCardText` 的输出（已做）；跨 app 粘贴需手动 |
| VoiceOver 朗读卡片预览 | 只设了 `accessibilityLabel`（卡片标题），没有听 | 真机开 VoiceOver |

---

## 3. 构建与测试

### 3.1 空 DerivedData 全量测试（Debug，18 Pro）

空目录证明（跑之前）：

```
$ mkdir "$S/dd-cold-final-2"; ls -la "$S/dd-cold-final-2"
total 0
drwxr-xr-x  2 chenkaiyuan  staff  64 2026-12-19 23:47 .
drwxr-xr-x  2 chenkaiyuan  staff   0 2026-12-19 23:47 ..
```

```
$ xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath "$S/dd-cold-final-2"
exit=65   (** TEST FAILED ** — the one pre-existing test, see Acceptance)
✘ Test run with 245 tests in 23 suites failed after 5.057 seconds with 2 issues.   (244 passed, 1 failed)
	 Executed 25 tests, with 0 failures (0 unexpected) in 322.721 (322.758) seconds
warnings (\.swift:[0-9]+:[0-9]+: warning:)          → 0
warnings (macro expansion .* warning:)              → 0
errors                                               → 0
Restarting after unexpected exit                    → 0
```

> 日志里另有一条不匹配上面两种模式的 `warning:`，如实列出：`appintentsmetadataprocessor … warning: Metadata extraction skipped,
> no AppIntents.framework dependency found`。它来自 `MornixUITests` target，是构建工具的提示，不是编译器警告。与 M2/M3 报告相同。

**单元测试 245 = `main` 的 229 + M4 的 16。** M4 新增：`ShareTests` 15（`Share · text` 10、`Share · card` 5）、`StopwatchTests` +1（`debugShareSeeds`）。套件 23 = 21 + 2。

**UI 测试 25 = 22 + M4 的 3**（`ShareUITests`）。三个全部通过：
`testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed`、
`testWorldClockShareOpensThePreviewAndCopyTextShowsTheToast`、
`testStopwatchShareButtonIsAbsentWhileRunningAndPresentWhenPaused`。

**M1–M3 的测试没有被删断言、没有被改期望值**：`MornixTests/` 里唯一改动的既有文件是 `StopwatchTests.swift`，且只是在 `#if DEBUG` 内**新增**了一个测试。

### 3.2 Release 构建

与 M2/M3 相同的命令（含 `OTHER_SWIFT_FLAGS='-disable-sandbox'`，原因见 M3 报告 §3.2：`#Preview` 宏插件被本机沙箱拒绝，不是 M4 的代码）：

```
$ xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath <fresh> CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS='-disable-sandbox'
exit=0   ** BUILD SUCCEEDED **
warnings → 0 / 0；errors → 0
```

**Debug 代码已编掉**（App 与 Widget 两个二进制）：

```
$ strings <App bin> | grep -c -- <标记>
-mxSeed → 0   -mxNow → 0   mx-matrix- → 0        (简报要求的三个)
-mxAppearance → 0   -mxTheme → 0   -mxTab → 0   -mxEditor → 0   -mxLang → 0   -mxHourCycle → 0
stopwatch-thirtyLaps → 0   debugRestore → 0   DebugLaunchOptions → 0   DebugSeeds → 0
$ nm <App bin> | grep -c <类型名>
DebugLaunchOptions DebugSeeds IsolatedAlarmScheduling FrozenStopwatchClock DebugModelBox   → 全部 0
ShareCardKind 70 · SharePreviewSheet 72 · ShareCardText 8 · MxLinks 10        (M4 生产符号都在)
```

### 3.3 生成器确定性

```
$ python3 scripts/gen-strings.py  ×3  → Localizable.xcstrings md5 三次相同
$ python3 scripts/gen-project.py  ×2  → project.pbxproj md5 两次相同
```

`Localizable.xcstrings` 新增 **14 个键**，无删除（224 行插入），每个键 `en` 与 `zh-Hans` 都非空（`keysAreLocalised` 测试覆盖全部 14 个）。

---

## 4. 截图

`docs/reports/m4-screenshots/`，**10 张**，全部是 18 Pro 上的预览 sheet，文件名 `m4-std-<页面>-<语言>24-<主题>.png`：

| 文件 | 数量 | 说明 |
|---|---|---|
| `m4-std-share-{clock,sw30}-{zh,en}24-{light,dark}.png` | 8 | 两张卡片 × zh/en × 浅/深，屏幕配色 = app 外观设置 |
| `m4-std-share-{clock,sw30}-mismatch-en24-light.png` | 2 | **浅色屏幕 + 浅色 sheet + 深色卡片**：卡片跟随 app 设置而非系统（简报 §2 要求） |

像素校验（`python3 scripts/check-m4-screenshots.py`）：

```
10/10 screenshots pass        exit=0
==> captured 10 screenshots (0 unfinished)      (capture-m4-matrix.sh，重拍 0 次)
```

校验规则，每张：sheet 已升起（顶边在屏高 30%–60%，上方变暗）；Share 按钮（`MxAccent` 填充）44pt 高；Copy text（`MxLine` 描边）在 Share 左侧、同宽、同排、间距约 12pt；卡片是卡面背景的整块，两侧留 ≥ 24pt、居中 ≤ 2pt、**底边距按钮 ≥ 4pt**；30 圈卡必须全宽（354.7 ± 3）且可见 ≥ 200pt，4 城市卡必须**窄于**全宽（被缩放）；`-mismatch` 卡必须是深色背景；**品牌行**在顶部内边距带内（距顶 ≈ 24 × 缩放，距左 ≤ 24 × 缩放）；**无省略号**；30 圈卡 ≥ 4 条表格分隔线；**两处对比度** ≥ 4.5。

实测几何（18 Pro，3×，1206×2622px）：

| | 4 城市卡（缩放显示） | 30 圈卡（滚动） |
|---|---|---|
| sheet 顶边 | 415.0pt | 415.0pt |
| 卡片宽 | 304.0pt（距两侧各 49.0pt） | 354.7pt（距两侧各 23.7pt，= 全宽） |
| 可见高 | 286.7pt（整张） | 286.3pt（裁切于框底） |
| 卡片底边 → 按钮顶 | 11.7pt | 12.0pt |
| 品牌行距顶 / 距左 | 20.7 / 19.3pt（= 24 × 0.78） | 24.0 / 22.3pt |

**渲染出的 PNG**（单元测试 `M4-RENDER` 实测）：世界时钟 4 城市卡 `size=(390.0, 367.0)`pt，`scale = 2` → **780 × 734 px**，PNG **55,993 bytes**。

---

## 5. 过程中发现并修掉的问题

| 问题 | 怎么发现 | 修法 |
|---|---|---|
| 卡片渲染出 **438pt** 宽（应 390）：`.frame(width: 390).padding(24)` 把内边距加在了外面 | 单元测试 `size.width == 390` 失败 | 内边距移进 frame 内（`ShareCardFrame`）：390 **含**内边距，内容 342 |
| 秒表分享按钮让 **Lap 下移 3.33pt** | UI 测试 0.5pt 断言失败 | 标题行槽里恒定 44×44 透明占位 |
| 30 圈卡**溢出到按钮后面** | 截图 | `ScrollView` 高度取 `min(卡片高, 可用高)` |
| 4 城市卡在 medium detent 下**被裁切**（New York 行切半） | 截图 | aspect-fit（`minReadableWidth` 分界，见 Decisions 4） |
| `WorldClockView` 的 Debug 入口在**空列表**时会吞掉后续的 `citySearch:` 调试状态 | 代码复查 | 只在确实拿到卡片时才 `return` |
| 校验器把小数点当成省略号、把 sheet 像素当成墨色、在圆角带内量卡片宽度 | 首次全量运行 10/10 FAIL | 分别改为「三个等距孤立点」、按令牌就近分类 + 排除四角、在距顶 16–22pt 的带内取边 |

---

## 6. 如何复现

```bash
# 空 DerivedData 全量测试（18 Pro）
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' -derivedDataPath <fresh>

# Release（-disable-sandbox 的原因见 M3 报告 §3.2）
xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
  -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
  -derivedDataPath <fresh> CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'

# 截图矩阵 + 像素校验
scripts/capture-m4-matrix.sh <derived-data-dir>
python3 scripts/check-m4-screenshots.py
```
