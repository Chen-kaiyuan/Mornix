# M1 自评报告 — 闹钟列表与编辑器

> **本里程碑由两位 agent 接力完成。** 前一位 M1 agent 完成了全部功能实现（模型、计算器、存储、列表、编辑器、设置页、测试与截图工具），在收尾阶段被中断，产出留在工作区未提交。第二位（收尾 agent）在其基础上完成：基线复核、三类代码问题修复、完整截图矩阵、排查一个真实布局缺陷、Release 语义确认、本报告与提交。文中凡「收尾 agent」均指第二位。

- 分支：`feat/m1-alarms`（未 push、未开 PR、未碰 GitHub）
- 环境：macOS 27.3 / Xcode 27.3 / iOS 27.3 SDK
- 验证用模拟器：se `2605EAC5-…`（375×667）、std `FFD01FF8-…`（402×874）、max `077EA617-…`（440×956）
- 说明：本报告所有「通过」都有对应命令的真实输出；没做到的写在 §5。图例：✅ 做到　⚠️ 有偏差　❌ 没做到

---

## 1. AGENT-GUIDE §5「M1」验收项逐条回答

### [1] `nextOccurrence`、`repeatText`、一次性日期确认、`rangAt` 语义全部有单元测试覆盖

✅ **做到。** 92 个单元测试（Swift Testing，10 个 suite）全部通过：

```
✔ Test run with 92 tests in 10 suites passed after 0.844 seconds.
```

简报 §6.1 的 `nextOccurrence` 必测表逐行对应（`MornixTests/NextOccurrenceCalculatorTests.swift`，16 个测试）：

| 简报场景 | 测试名 |
|---|---|
| 关闭的闹钟 | `a switched-off alarm has no next occurrence` |
| 一次性、已响、名义时间在未来 | `a one-time alarm that already rang has no next occurrence, even if its time is still ahead` |
| 一次性、今天、时间在未来 | `one-time alarm with today's target date and a future time rings today` |
| 一次性、今天、时间已过 | `one-time alarm with today's target date and a passed time has no next occurrence` |
| 一次性、`targetDate` 是明天 | `one-time alarm with tomorrow's target date rings tomorrow at that time` |
| 一次性、无 `targetDate`、已过 | `one-time alarm without a target date and a passed time today has no next occurrence` |
| 每天、今天已过 | `a daily alarm whose time passed today rings tomorrow` |
| 工作日、周五 18:00、07:00 | `weekdays alarm at 07:00 on Friday 18:00 rings next Monday` |
| 周末、周一 | `weekends alarm on a Monday rings the coming Saturday` |
| 自定义只选周三、周四 | `custom alarm with only Wednesday, on a Thursday, rings next Wednesday (crosses the week)` |
| 自定义没选星期 | `custom alarm with no weekday selected has no next occurrence` |
| 夏令时伦敦春季 | `DST spring-forward day in London: a daily 07:00 alarm is 07:00 local, not shifted by an hour` |
| 夏令时纽约秋季 | `DST fall-back eve in New York: a daily alarm rings at the right local time the day after` |

`repeatText` / 胶囊（`AlarmPresentationTests.swift`，15 个）覆盖简报点名的全部情形，包括最关键的一条——**关闭且已过期必须读作「仅一次 · 已过期」**：

```
"switched-off AND expired one-time alarm still reads 'Once · Expired', never a bare 'Once'"
"a one-time alarm at 07:00 is already expired at 10:00 the same day (moment, not date)"
"metaText repeats 'Expired' nowhere when the pill already carries it"
"custom repeat lists the picked weekdays with '、' in zh and ', ' in en, in each locale's order"
```

一次性日期确认（`OneTimeDateResolutionTests.swift`，8 个）：

```
"new alarm in the morning, time still ahead today → .today"
"new alarm in the afternoon, time already passed → .needsConfirmation for TOMORROW"
"editing a one-time alarm already confirmed for tomorrow, time unchanged → .keepExisting, no second prompt"
"editing an expired one-time alarm, time unchanged → .needsConfirmation (must be re-confirmed)"
"editing and changing the time is judged by the NEW time"
```

`rangAt` 与存储（`AlarmStoreTests.swift`，17 个）：

```
"saving clears rangAt (a save is a fresh schedule)"
"a one-time alarm that already rang cannot be switched on"
"deleting an alarm removes its row and moves the summary to the next alarm"
"a corrupt alarms.json falls back to an empty list and does not crash"
```

所有涉及「现在」的测试都显式传入固定 `now` 和带夏令时的 `Calendar`（`Europe/London` / `America/New_York`），见各测试的 `now` / `cal` 常量。

### [2] zh/en × 12/24h × 浅/深 × 三种宽度，闹钟页和编辑器无截断、无溢出、触控目标 ≥ 44×44

✅ **做到（在简报 §6.4 规定的覆盖范围内）。** ⚠️ **未做全笛卡尔积**——简报明确说「不必做全笛卡尔积」，见 §4 偏差 3。

**截图矩阵 32 张**（`docs/reports/m1-screenshots/`），像素校验：

```
32 screenshots, 32 PASS, 0 FAIL
```

完整输出见 §2。简报 §6.4 点名「每一张都要有」的四个组合：

| 组合 | 截图 |
|---|---|
| en + 12h × 三宽度 | `m1-{se,std,max}-list3-en12-light.png` |
| zh + 12h（含「上午/下午」） | `m1-std-list3-zh12-light.png`、`m1-std-list3-zh12-dark.png`、`m1-std-listneutral-zh12-dark.png`、`m1-std-empty-zh12-light.png`、`m1-std-settings-zh12-light.png` |
| se + en + 12h 编辑器 | `m1-se-editornew-en12-light.png`、`m1-se-editornew-en12-dark.png`、`m1-se-editorcustom-en12-light.png` |
| 深色下的摘要卡激活态与胶囊 | `m1-{se,std,max}-list3-en12-dark.png`、`m1-std-list3-zh12-dark.png` |

**触控目标**（XCUITest 实测 `frame`，不是「用了哪个样式名」）：

```
AlarmFlowUITests testInteractiveElementsMeetFortyFourPointMinimum passed (13.578 seconds).
AlarmFlowUITests testSettingsControlsMeetFortyFourPointMinimum passed (13.493 seconds).
```

覆盖：「+」、4 个 Tab、编辑器的取消/存储/重复/标签/铃声/贪睡、设置页的语言/制式/外观/贪睡步进器。另有一条专门验证开关的可点区域不小于其无障碍 frame：

```
AlarmFlowUITests testSwitchHitAreaExtendsBeyondItsAccessibilityFrame passed (9.230 seconds).
```

**截断**：

```
AlarmFlowUITests testEnglishTwelveHourTextIsNotTruncatedOnSmallPhone passed (10.261 seconds).
```

在 375pt 宽 + en + 12h 下向标签字段输入 `Morning stretch and coffee` 并读回，断言逐字相等。

⚠️ **关于「三宽度」的一个事实**：se 是 375pt，不是 AGENT-GUIDE 写的 320pt（M0 报告偏差 4 已说明，当前 SDK 无 320pt 机型）。矩阵里 se 只有 9 张、max 只有 3 张——最窄屏覆盖了关键状态，最宽屏只验证了列表页。

### [3] 新建默认时间是下一个整点（在上午和下午各测一次）

✅ **做到。** `MornixTests/TimeFormatTests.swift`：

```
"default time is the next whole hour: 08:59 → 09:00, 09:00 → 10:00, 23:30 → 00:00"
"next whole hour crosses a DST change at the right wall-clock hour"
```

简报 §6.2 规定的三个时刻（08:59 / 09:00 / 23:30 跨日）全部断言；08:59 是上午、23:30 是下午（夜间），满足「上午和下午各测一次」。另有跨夏令时的整点测试。

### [4] 三种不能开启的闹钟，开启时开关不翻转且有提示

✅ **不翻转——有单元测试。** ⚠️ **「有提示」只验证到逻辑层，未做 UI 级断言**，见 §5 第 3 条。

```
"an expired one-time alarm cannot be switched on; it stays off"
"a one-time alarm that already rang cannot be switched on"
"a custom repeat with no weekday cannot be switched on"
"an alarm with a next occurrence switches on and off normally"   （对照）
```

三种文案（已响过 / 已过期 / 没有可响铃的时间）在 `AlarmStore` 的开启路径上产生，`Localizable.xcstrings` 含对应键。UI 测试 `testCreateToggleEditDeleteAlarm` 覆盖了「正常闹钟开 → 关 → 开」，但没有针对三种拒绝情形各点一次开关并断言 toast 文案。

### [5] 删除一个闹钟后列表与摘要卡同步更新

✅ **做到。** 逻辑层：

```
"deleting an alarm removes its row and moves the summary to the next alarm"
"deleting an unknown id is a no-op"
"nextAlarm picks the soonest occurrence among all enabled alarms"
```

UI 层（新建 → 保存 → 列表出现 → 关 → 开 → 编辑 → 删除 → 回到空列表）：

```
AlarmFlowUITests testCreateToggleEditDeleteAlarm passed (16.765 seconds).
```

### [6] `docs/reports/m1-report.md`

✅ 本文件。

---

## 2. 构建与测试结果摘要

### 2.1 最终测试（空 DerivedData，对最终提交的代码）

```
$ xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-…' -derivedDataPath <fresh dir> \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO
** TEST SUCCEEDED **
```

注意：**没有传 `OTHER_SWIFT_FLAGS`**。Debug 的 `-disable-sandbox` 来自被 git 忽略的 `Mornix.xcodeproj/xcuserdata/Local.xcconfig`，见 §9。

从 `.xcresult` 读取的精确计数：

```
result         = Passed
totalTestCount = 102
passedTests    = 102
failedTests    = 0
skippedTests   = 0
```

- **单元测试 92 个，通过 92**（Swift Testing，10 个 suite）
- **UI 测试 10 个，通过 10**（XCTest，2 个文件）
- 合计 **102 / 102 通过，0 失败，0 跳过**

比收尾简报写的 101 多 1 个：收尾 agent 新增了 `testTitleRowStaysOnScreenWhenListOverflows`（见 §3 第 4 条）。

**源码 warning**：M1 新增与修改的 Swift 文件 **0 warning**。整次构建只有 1 条，来自 M0 已提交的 `MornixTests/DesignTypeAndSpacingTests.swift:162`（`immutable value 'tracking' was never used`），不属于 M1 范围，未改动，记在 §5。

### 2.2 Release 语义（收尾简报第 5 条）

**证据 1 —— `-disable-sandbox` 没有进入 Release 配置：**

```
$ xcodebuild -project Mornix.xcodeproj -scheme Mornix -configuration Release -showBuildSettings | grep OTHER_SWIFT_FLAGS
（无输出）

$ xcodebuild -project Mornix.xcodeproj -scheme Mornix -configuration Debug -showBuildSettings | grep OTHER_SWIFT_FLAGS
    2     OTHER_SWIFT_FLAGS =  -disable-sandbox
```

Release 下两个 target（App + Widget）都**没有 `OTHER_SWIFT_FLAGS` 这一行**；Debug 下两个 target 都有。`Config/Debug.xcconfig` 是项目 Debug 配置的 `baseConfigurationReference`，Release 没有 base configuration，所以可选引入的 `Local.xcconfig` 在结构上就到不了 Release。

**证据 2 —— Release 带命令行参数能构建成功：**

```
$ xcodebuild -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch>/release-flag \
    OTHER_SWIFT_FLAGS='-disable-sandbox' build
** BUILD SUCCEEDED **
```

0 error、源码 0 warning、50 个编译单元。产物为 Release 形态（主二进制 `Mornix.app/Mornix`，无 `Mornix.debug.dylib`），随附 `en.lproj` 与 `zh-Hans.lproj` 各 78 行本地化表。

**结论**：本机 Release 不带参数构建失败是**本机环境限制**（嵌套 `sandbox-exec` 被禁，SwiftUI 宏无法展开，见 m0-report.md 偏差 1），不是工程配置问题。在没有该限制的机器上 Release 无需任何参数。

### 2.3 `check-m1-screenshots.py` 完整输出

```
screenshot                                     result
----------------------------------------------------------------------------------------------------
m1-max-empty-en12-light.png                    ok  [PASS]
m1-max-list3-en12-dark.png                     ok  [PASS]
m1-max-list3-en12-light.png                    ok  [PASS]
m1-se-confirmdelete-en12-light.png             ok  [PASS]
m1-se-confirmtomorrow-en12-light.png           ok  [PASS]
m1-se-editorcustom-en12-light.png              ok  [PASS]
m1-se-editornew-en12-dark.png                  ok  [PASS]
m1-se-editornew-en12-light.png                 ok  [PASS]
m1-se-empty-en12-light.png                     ok  [PASS]
m1-se-list3-en12-dark.png                      ok  [PASS]
m1-se-list3-en12-light.png                     ok  [PASS]
m1-std-confirmdelete-zh24-dark.png             ok  [PASS]
m1-std-confirmtomorrow-zh24-light.png          ok  [PASS]
m1-std-editorcustom-zh24-light.png             ok  [PASS]
m1-std-editoredit-en12-light.png               ok  [PASS]
m1-std-editoredit-zh24-dark.png                ok  [PASS]
m1-std-editornew-zh24-light.png                ok  [PASS]
m1-std-empty-en12-light.png                    ok  [PASS]
m1-std-empty-zh12-light.png                    ok  [PASS]
m1-std-empty-zh24-dark.png                     ok  [PASS]
m1-std-list3-en12-dark.png                     ok  [PASS]
m1-std-list3-en12-light.png                    ok  [PASS]
m1-std-list3-en24-light.png                    ok  [PASS]
m1-std-list3-zh12-dark.png                     ok  [PASS]
m1-std-list3-zh12-light.png                    ok  [PASS]
m1-std-list3-zh24-light.png                    ok  [PASS]
m1-std-listneutral-en12-light.png              ok  [PASS]
m1-std-listneutral-zh12-dark.png               ok  [PASS]
m1-std-settings-en12-dark.png                  ok  [PASS]
m1-std-settings-en12-light.png                 ok  [PASS]
m1-std-settings-zh12-light.png                 ok  [PASS]
m1-std-settings-zh24-dark.png                  ok  [PASS]
----------------------------------------------------------------------------------------------------
32 screenshots, 32 PASS, 0 FAIL
```

**校验器的鉴别力（反向验证）。** 收尾 agent 改动了校验器的断言，因此重新做了一遍反向验证：取真实截图，人为涂入一种缺陷，校验器必须 FAIL 且报错说出真实原因。4 张原图 PASS，12 个变异体全部 FAIL：

| 变异 | 人为破坏 | 校验器报错 |
|---|---|---|
| M0 ×4 | 无（se/list3、std/list3、std/listneutral、se/empty 原图） | `ok` — PASS ✓ |
| M1 | se：卡片色盖住广告条 60pt 宽 | `the ad banner is covered by content (7320 px …)` ✓ |
| M2 | se：广告条下方 8pt 缝隙里出现卡片色 | `a card shows through the 576.0pt row below the banner` ✓ |
| M3 | se：第 3 张卡露出的顶带被抹掉 | `row 3 of 3 is not on screen at all` ✓ |
| M4 | se：广告条整条抹成背景色 | `the ad banner is not there (only 0% …)` ✓ |
| M5 | std：第 3 张完整行卡被抹掉 | `found 2 alarm row cards, expected 3` ✓ |
| M6 | std：卡片色盖住广告条 | `card fill shows on the ad banner (15834 px)` ✓ |
| M7 | std：缝隙里出现卡片色 | `a card shows through the 783.0pt row below the banner` ✓ |
| M8 | std/listneutral：卡片色盖住广告条 | `card fill shows on the ad banner (15834 px)` ✓ |
| M9 | std：广告条抹成背景色 | `the ad banner is not there (only 0% …)` ✓ |
| M10 | std/zh12/**深色**：广告条上 14×10pt 小块卡片色 | `card fill shows on the ad banner (660 px)` ✓ |
| M11 | max/en12/**深色**：卡片色盖住广告条 | `card fill shows on the ad banner (16198 px)` ✓ |
| M12 | **se/empty**：广告条整条抹成背景色 | `the ad banner is not there (only 0% …)` ✓ |

这次反向验证抓到了校验器自身的两个真实缺口，均已修复：
1. 原实现用**中心单列**找广告条。深色主题下「广告 / Ad」文字正压在中心线上，把 run 切断，导致所有深色闹钟页截图都走「广告条未找到」的兜底分支，穿透检测被**静默跳过**。
2. 空列表页（`empty`）在函数开头就 `return`，对广告条**没有任何断言**——整条抹掉也 PASS（M12）。

---

## 3. 收尾简报第 4 条：`m1-se-list3-en12-light.png` 标题不见了

**结论：真实布局缺陷，不是截图脚本滚动位置问题。已修复。**

### 证据链

**① 页面当时根本没有 `ScrollView`。** 修复前 `MxPageScaffold` 用外层 `VStack` + `.frame(maxHeight: .infinity, alignment: .topLeading)` 承载内容，没有任何滚动容器。既然不存在滚动，「脚本滚错了位置」这个假设不成立——`simctl` 截图取的就是窗口首帧。

**② XCUITest 实测 frame**（se 375×667，zh/en × 12/24 全部复现）：

| seed | 标题 | 「+」 | 摘要卡顶 |
|---|---|---|---|
| `empty` / `neutral` | y=29, h=41, 底=70 | 正常 | y=80 |
| `three` | **y=−38**, h=41, 底=**2** | **y=−39** | **y=12** |

内容上移 67~68pt，标题几乎整个在屏幕上方之外。

**③ 算术吻合。** se 上内容总高 615pt，可用高 552pt（667 − 47 状态栏 − 68 广告位），溢出 63pt。`VStack` 在内容超高时把子视图**居中**放置——`alignment: .topLeading` 只在有富余空间时生效——于是上下各溢出约 31.5pt，标题被顶出去。

**④ 修复后在 bug 状态下新测试确实失败**（鉴别力验证，修复前跑的）：

```
en/three: the title starts above the screen (y = -34.25)
```

### 修复

`Mornix/DesignSystem/MxPageScaffold.swift`：标题行与内容一起放进 `ScrollView`，广告条作为 `ScrollView` 的 **sibling** 固定在其下方。

```swift
VStack(alignment: .leading, spacing: 0) {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            HStack { title; Spacer; trailing() }.padding(.bottom, MxSpacing.sp2)
            content()
        }
        .padding(.horizontal, MxSpacing.pageMargin)
        .padding(.top, MxSpacing.sp2)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .scrollBounceBehavior(.basedOnSize)
    .defaultScrollAnchor(.top)
    if showsAd { AdBannerView().padding(.bottom, AdBannerView.spacingToTabBar) }
}
```

这与 DESIGN.md §5「列表区可滚动，**标题随滚动**」一致。标题在屏幕内、在顶部；列表超出时整页滚动。

**为什么不用 `safeAreaInset`**（收尾 agent 试过并放弃的方案）：把广告条作为 `safeAreaInset` 加在 `ScrollView` 上，只改变 scroll range / contentInset，**不裁切 ScrollView 的可视区**——ScrollView 的 frame 仍延伸到屏幕底，像素验证显示广告条**盖在第三张闹钟卡上**，且广告条下方缝隙里出现 `card=555` 个卡片色像素。这是真实缺陷，不是测试误报。

### 修复后的证据

**截图**（`docs/reports/m1-screenshots/m1-se-list3-en12-light.png`，已重拍）：

```
title ink rows: 4.0..61.5pt
summary card (MxAccentSoft): 80.0..185.0
row cards: 209.5..347.0 (h=138.0), 357.5..495.0 (h=138.0), 505.5..515.5 (h=10.5)
ad banner (MxAd): 516.0..575.5 (h=60.0)
```

标题回到顶部；两张完整行卡；第三张只露出 10.5pt 顶带，在 516.0 被**干净裁切**，紧接广告条。`empty` 状态下广告条位置相同（516.0），标题墨迹范围相同（4.0..61.5）——两种状态布局一致。

**XCUITest**：

```
AlarmFlowUITests testTitleRowStaysOnScreenWhenListOverflows passed (27.215 seconds).
```

zh/en × seed(empty/three)，断言标题与「+」在屏内、`isHittable`，且两种 seed 下位置一致（accuracy 0.5pt）。

**像素**：广告条下方缝隙 `card=0`（修复前 555）。

**单元测试**：`AdBannerTests` 的 `reservedHeight` 在 320×568 / 393×852 / 440×956 三个尺寸全部读到 `68.0pt`。

---

## 4. 与简报 / AGENT-GUIDE 不一致的地方（⚠️ 偏差）

### 偏差 1：收尾 agent 修改了 `scripts/gen-project.py` 的 target 依赖（简报未授权）

**这是本次唯一一处超出收尾简报第 2、4 条明确授权的代码改动**，需要协调者裁定是否保留。

**发现过程**：收尾 agent 在**空** DerivedData 目录上跑 `xcodebuild test`，2 秒后失败，一个测试都没跑：

```
MornixTests/AdBannerTests.swift:3:18: error: Unable to resolve module dependency: 'Mornix' (in target 'MornixTests' from project 'Mornix')
Testing cancelled because the build failed.
** TEST FAILED **
```

3 次全新目录复现 **3/3 失败**，是确定性的，不是竞态。

**根因**：`gen-project.py` 只给 `Mornix` 建了对 `MornixWidgets` 的依赖，两个测试 target 的依赖为空。xcodebuild 日志里的依赖图：

```
Target 'MornixUITests' in project 'Mornix' (no dependencies)
Target 'MornixTests' in project 'Mornix' (no dependencies)
```

测试 target 与主 target 并行调度，在 `Mornix.swiftmodule` 生成之前就开始编译。**这个缺陷从 M0 就存在**（`git show HEAD:Mornix.xcodeproj/project.pbxproj` 同样没有），之前能通过是因为 DerivedData 目录里已经有上一轮构建留下的 `.swiftmodule`。

**关于收尾简报的一处更正**：简报写「测试 101/101 通过，协调者用全新 DerivedData 跑过」。在**完全空**的 DerivedData 上这个结果不可复现（3/3 失败）。协调者的「全新」可能指复用了 `m1-derived` 目录；收尾 agent 自己 04:14 的基线也是复用该目录才通过的。此条如实报告，不做进一步推断。

**修复**：`gen-project.py` 新增 `DEPENDS_ON` 表，`MornixTests` 与 `MornixUITests` 各加一条对 `Mornix` 的显式 target 依赖（Xcode 新建测试 target 时的标准写法）。对象 ID 仍由名字哈希得出，连续两次生成哈希一致。修复后依赖图：

```
Target 'MornixUITests' in project 'Mornix'
    ➜ Explicit dependency on target 'Mornix' in project 'Mornix'
Target 'MornixTests' in project 'Mornix'
    ➜ Explicit dependency on target 'Mornix' in project 'Mornix'
```

同一场景（空 DerivedData）从 `** TEST FAILED **` 变为 `** TEST SUCCEEDED **`，102/102。

**不修的后果**：协调者若用真正的空目录复核，测试一个都跑不起来。收尾 agent 判断这直接卡住收尾简报第 1 条（「确认 101 个测试全绿」），故修复并在报告中单列。若协调者认为应另开提交，可 revert `scripts/gen-project.py` 的这一处（`git diff HEAD -- scripts/gen-project.py` 中 `DEPENDS_ON` 相关行）并重跑生成器。

### 偏差 2：`.gitignore` 被修改（简报授权，但与原始简报 §1 冲突）

原始 M1 简报 §1 写「`.gitignore` 不要改」；收尾简报第 2 条明确要求加 `__pycache__/`。收尾简报是后来的、更具体的指令，照做。实际加了 `__pycache__/` 与 `*.pyc` 两行：

```
$ git check-ignore -v scripts/__pycache__/x.pyc
.gitignore:34:__pycache__/	scripts/__pycache__/x.pyc
```

### 偏差 3：截图矩阵不是全笛卡尔积，且三台设备覆盖不均

简报 §6.4 明确允许「不必做全笛卡尔积」。实际分布：std 21 张、se 8 张、max 3 张。全部 9 种页面状态在 std 上都有；se 覆盖列表（空/三条）、编辑器（新建/自定义）、两个确认弹层；max 只有列表页（空/三条）。**未覆盖**：se 与 max 的设置页；se 的「编辑已有」与摘要卡中性态；max 的编辑器与两个确认弹层。

### 偏差 4：基线源码 warning 是 10 条，不是简报写的 3 条

收尾简报写「编译有 3 条 warning」。clean build 实测 **10 条**：`AlarmSummaryCard.swift` 8 条 + `Mornix/DesignSystem/MxEnvironment.swift:73/74` 2 条（后者简报未提）。全部为 iOS 26 弃用的 `Text + Text`。两处都改为 `Text` 插值，达到 M1 源码 0 warning。

### 偏差 5：`MxPageScaffold` 的结构变了（四个 Tab 共用）

第 4 条的修复改的是四个 Tab 共用的页面骨架，不只影响闹钟页。其他三个 Tab 目前只有标题，行为不变（标题仍在顶部、广告条仍在底部），32 张截图里没有它们的矩阵，但 `testFourTabsSwitchAndShowTheirTitle` 与 `testDebugLaunchArgumentSelectsTab` 通过。M3 做世界时钟/秒表时会直接受益于可滚动。

### 偏差 6：`MxEnvironment.swift` 也被修改（简报未点名）

为达到「源码 0 warning」，`MxTimeText` 里 2 条 `Text + Text` 同样改为插值。该处字号是动态的（22 或 17，不是单一设计令牌行），故**保留** `.system(size:weight:)`，只换拼接方式。

---

## 5. 已知未做的事

1. **「三种不能开启」的 toast 文案没有 UI 级断言。** 开关不翻转有单元测试；toast 的三种文案存在于本地化表且逻辑路径可达，但没有一个 UI 测试点开这三种闹钟的开关并断言 toast 出现与文字。验收项 4 的「有提示」部分因此标 ⚠️。
2. **截图矩阵未做全笛卡尔积**，三台设备覆盖不均，见偏差 3。
3. **`MornixTests/DesignTypeAndSpacingTests.swift:162` 有 1 条 warning**（`immutable value 'tracking' was never used`）。这是 M0 已提交到 `main` 的文件，不在 M1 范围，收尾 agent 未动。下个里程碑可顺手改为 `_`。
4. **Release 未跑测试。** Release 只做了构建与二进制形态检查；`xcodebuild test` 跑的是 Debug。
5. **真机未验证。** 全部在模拟器上完成。
6. **「上午/下午各测一次」是按测试里的时刻划分的**（08:59 与 23:30），不是两个分别标注 AM/PM 的测试方法。若协调者要求两个独立命名的测试，需补。
7. **收尾 agent 未逐行审阅前一位 agent 的 ~3800 行功能代码。** 收尾 agent 读取并修改了 `MxPageScaffold`、`AlarmSummaryCard`、`MxEnvironment`、`AdBannerTests`、`AlarmFlowUITests`、`gen-project.py`、`check-m1-screenshots.py`，其余文件依赖测试与截图矩阵作为正确性证据。前一位 agent 的设计决定见 §6 标注「前一位」的条目，部分为收尾 agent 从代码注释与实现推断。
8. **前一位 agent 的 transcript 收尾 agent 无法访问**，§6 中标注「推断」的决定如与实际不符，以代码为准。

---

## 6. 本简报没规定、由 agent 做的决定

| # | 决定 | 谁做的 | 理由 |
|---|---|---|---|
| 1 | **本地化字符串由 `scripts/gen-strings.py` 从 Python 表生成** | 前一位 | 手写大 `.xcstrings` JSON 易错（一个引号错位整表失效、所有文案静默回退到 key）。78 条 × 2 语言。 |
| 2 | **`AlarmStore` 是 `@Observable`，JSON 落盘** | 前一位 | 简报 §4.6 规定。 |
| 3 | **Debug 启动参数** `-mxTab` `-mxTheme` `-mxLang` `-mxHourCycle` `-mxNow` `-mxSeed three\|neutral\|empty` `-mxEditor new\|custom\|edit\|confirmTomorrow\|confirmDelete`，全部 `#if DEBUG` | 前一位 | `simctl` 不能点按，每个截图状态必须是冷启动直达。Release 二进制中这些字符串为 0。 |
| 4 | **`mxTab`/`mxTheme` 从 M0 的实现扩展而非替换** | 前一位 | 复用 M0 的 `DebugLaunchOptions`。 |
| 5 | **UI 测试 10 个，多于简报「至少覆盖」的 1 个流程** | 前一位 7 个 + 收尾 1 个 + M0 2 个 | 简报 §6.5 要求断言实际布局；每条 44pt、像素、截断各一个方法。 |
| 6 | **`testSwitchedOffRowTextIsMxInk3FromPixels` 用截图像素验证关闭态文字颜色** | 前一位 | 简报 §6.5 明确要求「用截图像素或 `UIScreen` 快照验证」，不接受「用了哪个样式名」。 |
| 7 | **`Config/Debug.xcconfig` + 可选 `#include?` 引入 `xcuserdata/Local.xcconfig`** | 前一位 | 原始简报 §5 指定的优先方案。见 §9。 |
| 8 | **`scripts/check-m1-screenshots.py` 是新脚本，未扩展 `check-screenshots.py`** | 前一位 | 简报 §6.4 允许二选一。M1 的页面状态与 M0 完全不同。 |
| 9 | **修复第 4 条时放弃 `safeAreaInset`，改用 sibling `VStack`** | 收尾 | `safeAreaInset` 不裁切 ScrollView 可视区，像素验证显示广告条盖在卡片上。见 §3。 |
| 10 | **标题随滚动，而不是固定在滚动区外** | 收尾 | DESIGN.md §5「列表区可滚动，标题随滚动」。固定标题会让 se 上可用高度更少。 |
| 11 | **`AdBannerTests` 的 `contentHeight` 探针重写**：在真实 `UIWindow` 中用确定尺寸的容器 `UIView` 托管 `UIHostingController`，从真实视图层级找 `UIScrollView` 读 frame | 收尾 | 原探针用 `GeometryReader` 读 content 高度——在 `ScrollView` 内 `GeometryReader` 取理想尺寸 10×10pt，恒读 10，是假阴性。 |
| 12 | **`AlarmFlowUITests.swift` 第 291–293 行的 doc comment 归位** | 收尾 | 前一位把 `testEnglishTwelveHourTextIsNotTruncatedOnSmallPhone` 的注释误贴到了 `testConfirmDialogButtons…` 上方，而前者没有注释。只动注释，不动行为。 |
| 13 | **`MxEnvironment.swift` 的 `Text + Text` 一并改掉** | 收尾 | 简报未点名，但不改达不到「源码 0 warning」。字号动态，保留 `.system(size:weight:)`。见偏差 6。 |
| 14 | **`gen-project.py` 加测试 target 依赖** | 收尾 | **简报未授权。** 空 DerivedData 上测试无法构建。见偏差 1。 |
| 15 | **校验器 `ad_banner` 改用 80% 条带法找广告条，并在找不到时退回到由屏幕底部推导的固定窗口** | 收尾 | 中心单列法在深色下被「广告 / Ad」文字切断。固定窗口让「被盖住」与「不存在」成为两种不同的报错。广告条底边距屏幕底恒为 91pt（8 + 49 标签栏 + 34 home indicator），从 17 张真图实测。 |
| 16 | **截图语言同时用 `-mxLang` 与 `-AppleLanguages`/`-AppleLocale`** | 前一位（推断） | 仅设环境 locale 不会切换 `Bundle` 的字符串表。 |

---

## 7. 截图清单

目录 `docs/reports/m1-screenshots/`，共 **32 张**，全部由收尾 agent 在修复第 4 条**之后**重拍（mtime 04:52–04:56），未与修复前的 6 张混用。命名 `m1-<设备>-<页面>-<语言><制式>-<主题>.png`。

**se（375×667 @2x，750×1334）— 8 张**

```
m1-se-empty-en12-light.png
m1-se-list3-en12-light.png          m1-se-list3-en12-dark.png
m1-se-editornew-en12-light.png      m1-se-editornew-en12-dark.png
m1-se-editorcustom-en12-light.png
m1-se-confirmtomorrow-en12-light.png
m1-se-confirmdelete-en12-light.png
```

**std（402×874 @3x，1206×2622）— 21 张**

```
m1-std-empty-en12-light.png         m1-std-empty-zh12-light.png        m1-std-empty-zh24-dark.png
m1-std-list3-en12-light.png         m1-std-list3-en12-dark.png
m1-std-list3-en24-light.png         m1-std-list3-zh12-light.png        m1-std-list3-zh12-dark.png
m1-std-list3-zh24-light.png
m1-std-listneutral-en12-light.png   m1-std-listneutral-zh12-dark.png
m1-std-editornew-zh24-light.png     m1-std-editorcustom-zh24-light.png
m1-std-editoredit-en12-light.png    m1-std-editoredit-zh24-dark.png
m1-std-confirmtomorrow-zh24-light.png
m1-std-confirmdelete-zh24-dark.png
m1-std-settings-en12-light.png      m1-std-settings-en12-dark.png
m1-std-settings-zh12-light.png      m1-std-settings-zh24-dark.png
```

**max（440×956 @3x，1320×2868）— 3 张**

```
m1-max-empty-en12-light.png
m1-max-list3-en12-light.png         m1-max-list3-en12-dark.png
```

`scripts/check-m1-screenshots.py` 的输出：`32 screenshots, 32 PASS, 0 FAIL`。

---

## 8. 如何复现

```bash
DD="/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/.workbuddy-ai/scratch/m1-derived"
STD='platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B'
SIGN=(CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO)

# 0. 仅首次：本机 Debug 构建需要的本地覆盖（见 §9）
cp Config/Local.xcconfig.example Mornix.xcodeproj/xcuserdata/Local.xcconfig

python3 scripts/gen-project.py            # 重新生成工程（加文件后必须重跑）
python3 scripts/check-tokens.py           # 令牌比对（M0）

# Debug 构建 + 全部测试，不带 OTHER_SWIFT_FLAGS。
# 用一个空目录，证明不依赖上一轮构建留下的产物。
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination "$STD" -derivedDataPath "$DD/verify-$(date +%s)" "${SIGN[@]}"

# Release：本机需要显式传标志；用 -showBuildSettings 确认它不在 Release 配置里
xcodebuild -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -showBuildSettings | grep OTHER_SWIFT_FLAGS          # （无输出）
xcodebuild -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DD/release" \
    OTHER_SWIFT_FLAGS='-disable-sandbox' build

# 截图矩阵（32 张）+ 像素校验
xcodebuild build -project Mornix.xcodeproj -scheme Mornix \
    -destination "$STD" -derivedDataPath "$DD" "${SIGN[@]}"
scripts/capture-m1-matrix.sh "$DD"
python3 scripts/check-m1-screenshots.py

# 改了本地化表之后
python3 scripts/gen-strings.py
```

> 注意：`OTHER_SWIFT_FLAGS='-disable-sandbox'` 在 Debug 下**不需要**传——`Local.xcconfig` 已提供。只有 Release 需要显式传，且仅限本机。

---

## 9. Xcode GUI

**用户在一台新机器上需要做的事：**

```bash
cp Config/Local.xcconfig.example Mornix.xcodeproj/xcuserdata/Local.xcconfig
```

就这一条。之后在 Xcode 里打开 `Mornix.xcodeproj`，选 `Mornix` scheme，直接 ⌘R 即可。

**如果新机器上没有沙箱限制，这一步也无害**——`-disable-sandbox` 是 Swift 前端的官方标志，只影响编译器进程的托管方式，不改任何产品代码。判断方法：不建 `Local.xcconfig` 直接构建；若报

```
external macro implementation type 'SwiftUIMacros.StateMacro' could not be found
```

就建这个文件。

**机制：**

- `Config/Debug.xcconfig` 是**项目 Debug 配置**的 `baseConfigurationReference`（由 `scripts/gen-project.py` 写入 pbxproj）。它只有一行有效内容：
  ```
  #include? "../Mornix.xcodeproj/xcuserdata/Local.xcconfig"
  ```
  `#include?`（带问号）在文件不存在时静默跳过，所以全新 checkout 构建行为与没有这个机制时完全相同。
- `Mornix.xcodeproj/xcuserdata/Local.xcconfig` 是本机文件，内容：
  ```
  OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox
  ```
  `xcuserdata/` 被 `.gitignore` 排除（`.gitignore:6`），永远不会被提交。
- **Release 配置没有 base configuration**，所以这条 include 在结构上到不了 Release。`-showBuildSettings` 已验证（§2.2）。

**为什么不是「什么都不用做」**：把 `-disable-sandbox` 提交进共享的 `Debug.xcconfig` 会让所有机器都带上它。虽然它无害，但简报 §5 要求「不能让该参数进入 Release 或提交到共享配置里影响其他机器」，所以选了本机文件方案。`Config/Local.xcconfig.example` 是模板，里面解释了何时需要这个标志。

**用 Xcode 的注意点：**

- 工程由 `scripts/gen-project.py` 生成。**在 Xcode 里新增文件后必须重跑它**，否则 pbxproj 与磁盘不一致（M0 审核记录里协调者抓到过一次）。不要用 Xcode 的「Add files」——它写入的格式会被下次生成覆盖。
- 测试：Product ▸ Test（⌘U）。UI 测试需要模拟器，首次会启动 std 模拟器。
- 本机若要用命令行跑 Release，仍需显式传 `OTHER_SWIFT_FLAGS='-disable-sandbox'`；Xcode GUI 的 Release 归档在本机同样会受此限制——**这是本机环境问题，不是工程问题**。
