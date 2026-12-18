# M0 自评报告 — 工程骨架与设计令牌

- 分支：`feat/m0-skeleton`（未 push、未开 PR、未碰 GitHub）
- 环境：macOS 27.3 / Xcode 27.3 (27C47) / Swift 6.4.4 / iOS 27.3 SDK
- 验证用模拟器：`std` = iPhone 18 Pro，UDID `FFD01FF8-2717-4A8B-966B-54A687CC6B2B`
- 说明：本报告所有「通过」都有对应命令的真实输出；没做到的写在 §5。图例：✅ 做到　⚠️ 有偏差　❌ 没做到

---

## 1. AGENT-GUIDE §5「M0」验收项逐条回答

### [1] `xcodebuild build` 模拟器构建成功（App 和 Widget 两个 target 都成功）

✅ **做到。**

```
$ xcodebuild clean build -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-…' -derivedDataPath <scratch> \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'
** CLEAN SUCCEEDED **
** BUILD SUCCEEDED **
```

- Debug 与 Release 各做了一次全量构建，均 `** BUILD SUCCEEDED **`，exit 0。
- 编译 0 error、0 warning（日志里唯一的 warning 来自工具链 `appintentsmetadataprocessor`：「Metadata extraction skipped, no AppIntents.framework dependency found」，不是源码警告）。
- Widget 产物确认嵌入：
  ```
  $ ls Build/Products/Debug-iphonesimulator/Mornix.app/PlugIns/
  MornixWidgets.appex
  $ plutil -extract NSExtension.NSExtensionPointIdentifier raw …/MornixWidgets.appex/Info.plist
  com.apple.widgetkit-extension
  ```
- ⚠️ **构建命令比简报多了一个参数 `OTHER_SWIFT_FLAGS='-disable-sandbox'`**，原因见 §4 偏差 1。这是本机环境的限制，不是工程或代码问题；在没有该限制的机器上不需要它。

### [2] 模拟器上能运行，四个 Tab 可切换

✅ **做到。**

UI 测试 `testFourTabsSwitchAndShowTheirTitle` 依次点按四个 Tab，每次断言 `mx.pageTitle` 的文字与该 Tab 对应：

```
Test Case '-[MornixUITests.MornixUITests testFourTabsSwitchAndShowTheirTitle]' passed (19.743 seconds).
```

截图矩阵另在三台模拟器上各渲染了四个 Tab（`-mxTab` 启动参数），并做了像素级校验：三台设备的 4 个 Tab 标题区域各不相同（`se/std/max: 4 distinct title bands`），不是同一画面重复。

⚠️ **Tab 按钮的定位方式与简报 §5.6 有偏差**，见 §4 偏差 3。

### [3] 每个 `--mx-*` 令牌都有对应 color set，且浅/深色值与 DESIGN.md 逐一比对一致（不目测）

✅ **做到。** 用两种独立方式比对，均通过。

**(a) 脚本 `scripts/check-tokens.py`**：解析 DESIGN.md §2 的四张表格，与 `Assets.xcassets` 里的 color set 逐通道比对（容差 1/255），并检查「没有多出来的资产」「没有漏掉的资产」。完整输出见 §2，结论 `ALL PASS`：24 个令牌 × 2 外观 + AccentColor × 2，0 多余、0 缺失，退出码 0。

脚本做了变异测试，确认它真的能发现错误（在临时副本上改坏资产，跑完即删）：

| 人为破坏 | 脚本结果 |
|---|---|
| 深色值改错 | 仅 dark 行 FAIL ✓ |
| 浅色值改错 | 仅 light 行 FAIL ✓ |
| 浅深同值令牌改错 | 两行都 FAIL ✓ |
| `MxTabBg` 的 alpha `.92 → .9` | FAIL ✓ |
| AccentColor 改得不等于 MxAccent | FAIL ✓ |
| 多加一个 color set | FAIL（not in DESIGN.md §2）✓ |
| 删掉一个 color set | FAIL（missing）✓ |
| 偏差恰好 1/255（容差边界） | PASS ✓ |

**(b) 单元测试 `MornixTests/DesignTokenTests.swift`**：用 `UIColor(named:in:compatibleWith:)` + `resolvedColor(with:)` 取运行时实际分量比对，期望值手抄并注明 DESIGN.md 行号。

```
✔ Test "all 24 color sets resolve to the designed LIGHT values" passed
✔ Test "all 24 color sets resolve to the designed DARK values" passed
✔ Test "AccentColor is identical to MxAccent in light and dark" passed
✔ Test "tokens that must differ between light and dark actually do" passed
✔ Test "every Color.mx* property resolves to its same-named asset" passed
```

### [4] `MxFont` 的每个字阶字号、字重与 DESIGN.md §3 一致

✅ **做到。**

```
✔ Test "the scale has exactly the 15 DESIGN.md rows, in table order" passed
✔ Test "size, weight and tracking match DESIGN.md §3" passed
✔ Test "weight maps to the SwiftUI weight of the same name" passed
✔ Test "each Font.mx* property is built from its own row" passed
✔ Test "negative tracking tightens and zero tracking changes nothing" passed
```

字距不是只比对「用了哪个数字」，而是实际渲染后测量宽度：`.kerning(t)` 下宽度差 = `t × 字形数`（断言容差 2 × 1/8pt，是 `ImageRenderer` 在 scale=8 下的测量分辨率，不是放宽标准）。

⚠️ **字距的实现位置与简报 §4.7 的描述不同**，见 §4 偏差 2。

### [5] iPhone SE（320）/ 标准（393）/ Pro Max（440）三种宽度下，标签栏和广告位占位的位置一致、不重叠

✅ **位置一致、不重叠——做到。** ⚠️ **但三种宽度本身与清单写的不一样**，见 §4 偏差 4。

从截图直接量出的几何（`scripts/check-screenshots.py` 及配套测量，单位 pt）：

| 设备 | 屏高 | 宽度 | 广告条高 | 广告条底 → 标签栏顶 | 重叠 |
|---|---|---|---|---|---|
| se | 667 | 375 | 60.0 | 7.5 | 否 |
| std | 874 | 402 | 60.0 | 7.3 | 否 |
| max | 956 | 440 | 60.0 | 7.3 | 否 |

- 广告条高度三台设备完全一致（60.0pt）。
- 广告条到标签栏的距离三台设备一致（最大差 0.2pt）。
- 交叉验证：有广告条的页面量到的标签栏顶边，与**从无广告条的设置页**量到的完全相同（三台设备 diff 均为 0.0pt）→ 广告条没有把标签栏挤动，符合 DESIGN.md §5「标签栏位置不变（标签栏始终贴底）」。
- 像素校验的测量对象是标签栏浮动胶囊的视觉顶边（7.3~7.5pt）；设计值「距标签栏 8」指的是标签栏布局容器顶边，这个边在截图里不可见，由单元测试覆盖：
  ```
  ✔ Test "reserving the banner removes exactly 68pt of content height" passed
  ```
  （68 = 60 + 8，在 320×568 / 393×852 / 440×956 三个尺寸下断言。）

截图矩阵 28 张的像素校验：`28 screenshots, 28 PASS, 0 FAIL`。

### [6] `ENABLE_ADS` 关闭时占位条消失且布局不留空洞

✅ **做到。** ⚠️ **关闭用的命令与简报 §3.5 规定的不同**，见 §4 偏差 5。

**编译层面**（从真实的 swiftc 命令行抓取 `-D` 标志）：

| 配置 | Mornix | MornixWidgets |
|---|---|---|
| Debug 默认 | `-DDEBUG -DENABLE_ADS` | `-DDEBUG -DENABLE_ADS` |
| Debug `MX_ADS=0` | `-DDEBUG` | `-DDEBUG` |
| Release 默认 | `-DENABLE_ADS` | `-DENABLE_ADS` |
| Release `MX_ADS=0` | （无） | （无） |

**二进制层面**（Debug 产物查 `Mornix.debug.dylib`；同一 grep 在默认构建上作为对照）：

```
                            默认 Debug    MX_ADS=0
AdBannerView symbols:           48     →     0
ad.label strings:                1     →     0
DebugLaunchOptions symbols:     10     →    10   （#if DEBUG，与广告开关无关）
-mxTab / -mxTheme strings:       2     →     2
```

**布局层面**（4 张 `-adsoff` 截图的像素校验）：关广告后页面背景连续延伸到 790.0pt（std），与设置页的 790.0pt **完全相同**——设置页本来就没有广告位，所以这就是「没有空洞」的基准。见 `m0-std-*-light-adsoff.png`。

---

## 2. `check-tokens.py` 完整输出

```
DESIGN.md: /Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/DESIGN.md
Assets:    /Users/chenkaiyuan/code/github/Mornix/Mornix/Resources/Assets.xcassets
Tolerance: 0.003922 per channel (1/255)

token            mode  expected (DESIGN.md)         actual (Assets.xcassets)     result
--------------------------------------------------------------------------------------------
MxAccent         light rgba(201,80,31,1)            rgba(201,80,31,1)            PASS
MxAccent         dark  rgba(240,138,75,1)           rgba(240,138,75,1)           PASS
MxAccentInk      light rgba(169,67,26,1)            rgba(169,67,26,1)            PASS
MxAccentInk      dark  rgba(246,166,113,1)          rgba(246,166,113,1)          PASS
MxAccentSoft     light rgba(251,234,223,1)          rgba(251,234,223,1)          PASS
MxAccentSoft     dark  rgba(58,42,31,1)             rgba(58,42,31,1)             PASS
MxAd             light rgba(241,236,226,1)          rgba(241,236,226,1)          PASS
MxAd             dark  rgba(38,35,28,1)             rgba(38,35,28,1)             PASS
MxAdBadge        light rgba(227,222,212,1)          rgba(227,222,212,1)          PASS
MxAdBadge        dark  rgba(53,50,44,1)             rgba(53,50,44,1)             PASS
MxAdInk          light rgba(74,68,59,1)             rgba(74,68,59,1)             PASS
MxAdInk          dark  rgba(228,220,203,1)          rgba(228,220,203,1)          PASS
MxBackground     light rgba(247,243,236,1)          rgba(247,243,236,1)          PASS
MxBackground     dark  rgba(18,22,32,1)             rgba(18,22,32,1)             PASS
MxDawn           light rgba(255,155,94,1)           rgba(255,155,94,1)           PASS
MxDawn           dark  rgba(255,155,94,1)           rgba(255,155,94,1)           PASS
MxGreen          light rgba(39,107,67,1)            rgba(39,107,67,1)            PASS
MxGreen          dark  rgba(123,203,154,1)          rgba(123,203,154,1)          PASS
MxGreenSoft      light rgba(230,242,234,1)          rgba(230,242,234,1)          PASS
MxGreenSoft      dark  rgba(30,50,38,1)             rgba(30,50,38,1)             PASS
MxInk            light rgba(42,38,34,1)             rgba(42,38,34,1)             PASS
MxInk            dark  rgba(241,237,230,1)          rgba(241,237,230,1)          PASS
MxInk2           light rgba(102,96,90,1)            rgba(102,96,90,1)            PASS
MxInk2           dark  rgba(171,165,154,1)          rgba(171,165,154,1)          PASS
MxInk3           light rgba(117,110,102,1)          rgba(117,110,102,1)          PASS
MxInk3           dark  rgba(148,141,131,1)          rgba(148,141,131,1)          PASS
MxLine           light rgba(230,222,210,1)          rgba(230,222,210,1)          PASS
MxLine           dark  rgba(50,58,76,1)             rgba(50,58,76,1)             PASS
MxNight          light rgba(28,40,66,1)             rgba(28,40,66,1)             PASS
MxNight          dark  rgba(15,20,32,1)             rgba(15,20,32,1)             PASS
MxNight2         light rgba(40,55,90,1)             rgba(40,55,90,1)             PASS
MxNight2         dark  rgba(27,39,64,1)             rgba(27,39,64,1)             PASS
MxNight3         light rgba(56,74,120,1)            rgba(56,74,120,1)            PASS
MxNight3         dark  rgba(42,58,90,1)             rgba(42,58,90,1)             PASS
MxNightInk       light rgba(243,239,232,1)          rgba(243,239,232,1)          PASS
MxNightInk       dark  rgba(243,239,232,1)          rgba(243,239,232,1)          PASS
MxOnAccent       light rgba(255,255,255,1)          rgba(255,255,255,1)          PASS
MxOnAccent       dark  rgba(26,18,12,1)             rgba(26,18,12,1)             PASS
MxRed            light rgba(179,54,43,1)            rgba(179,54,43,1)            PASS
MxRed            dark  rgba(240,133,120,1)          rgba(240,133,120,1)          PASS
MxRedSoft        light rgba(251,233,229,1)          rgba(251,233,229,1)          PASS
MxRedSoft        dark  rgba(58,35,32,1)             rgba(58,35,32,1)             PASS
MxSurface        light rgba(255,253,250,1)          rgba(255,253,250,1)          PASS
MxSurface        dark  rgba(27,33,48,1)             rgba(27,33,48,1)             PASS
MxSurface2       light rgba(240,234,224,1)          rgba(240,234,224,1)          PASS
MxSurface2       dark  rgba(37,44,62,1)             rgba(37,44,62,1)             PASS
MxTabBg          light rgba(247,243,236,0.92)       rgba(247,243,236,0.92)       PASS
MxTabBg          dark  rgba(18,22,32,0.92)          rgba(18,22,32,0.92)          PASS
AccentColor      light = MxAccent rgba(201,80,31,1) rgba(201,80,31,1)            PASS
AccentColor      dark  = MxAccent rgba(240,138,75,1) rgba(240,138,75,1)           PASS
--------------------------------------------------------------------------------------------
24 tokens x 2 appearances compared, + AccentColor x 2, + 0 extra, 0 missing; 0 failing token(s)
ALL PASS
```

---

## 3. 构建与测试结果摘要

### 3.1 构建

| 配置 | 命令 | 结果 |
|---|---|---|
| Debug | `xcodebuild clean build … -configuration Debug` | `** BUILD SUCCEEDED **` |
| Release | `xcodebuild clean build … -configuration Release` | `** BUILD SUCCEEDED **` |

Release 产物另行确认调试专用代码已被编译剔除（Release 主二进制即全部代码，无 debug dylib；同一 grep 在 `AdBannerView` 上返回 32 作为对照）：

```
AdBannerView symbols:         32   （对照，非零）
DebugLaunchOptions symbols:    0
'-mxTab' / '-mxTheme' strings: 0
```

### 3.2 测试

```
$ xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-…' -derivedDataPath <scratch> \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'

✔ Test run with 25 tests in 5 suites passed after 0.788 seconds.
Test Case '-[MornixUITests.MornixUITests testDebugLaunchArgumentSelectsTab]' passed (22.585 seconds).
Test Case '-[MornixUITests.MornixUITests testFourTabsSwitchAndShowTheirTitle]' passed (19.743 seconds).
** TEST SUCCEEDED **
```

从 `.xcresult` 读取的精确计数：

```
result         = Passed
totalTestCount = 27
passedTests    = 27
failedTests    = 0
skippedTests   = 0
```

- **单元测试 25 个，通过 25**（Swift Testing，5 个 suite：字阶 8 / 间距 2 / 颜色 5 / 广告位 4 / 本地化 6）
- **UI 测试 2 个，通过 2**（XCTest）
- 合计 **27 / 27 通过，0 失败，0 跳过**

---

## 4. 与简报 / AGENT-GUIDE 不一致的地方（⚠️ 偏差）

这些都不是「没做」，而是实际情况与文档描述不同。**需要协调者知晓并决定是否回写文档。**

### 偏差 1：构建必须额外加 `OTHER_SWIFT_FLAGS='-disable-sandbox'`（环境限制）

本机的嵌套 `sandbox-exec` 被禁用（`sandbox_apply: Operation not permitted`，exit 71）。Swift 编译器默认在沙箱里展开外部宏，所以所有 `@State` 等 SwiftUI 宏都会失败：

```
external macro implementation type 'SwiftUIMacros.StateMacro' could not be found … malformed response
```

参考工程 `XcodeSmokeTest` 能构建是因为它没有用到任何宏。`-disable-sandbox` 是 Swift 官方的前端标志，只影响编译器进程，**没有改动任何产品代码**。在没有这个限制的机器上不需要加。

### 偏差 2：字距不在 `Font` 上，而在 `View.mxType()` 修饰器上（简报 §4.7 技术上不可行）

简报写「字距用 `.kerning()` 落实」并把它归到 `MxFont`（`Font` 扩展）。但 SwiftUI 的 `Font` **没有** `kerning` 成员——`kerning` / `tracking` 是 `Text`/`View` 的修饰器，不是 `Font` 的属性。

实际实现：`Mornix/DesignSystem/MxFont.swift` 里，`Font.mx*` 15 个属性提供字号 + 字重 + `monospacedDigit()`；字距由同文件的 `View.mxType(_ token:)` 修饰器落实。页面通过 `Text(...).mxType("title-page")` 一次性拿到字号、字重、字距。字距的值仍逐条对照 DESIGN.md §3，并有渲染测量测试。

### 偏差 3：UI 测试的 Tab 按钮**不能**用 `mx.tab.<name>` 定位（简报 §5.6）

简报要求「Tab 按钮用 `.accessibilityIdentifier("mx.tab.<name>")` 定位」。

App 里这个标识符**确实设置了**（`MxTab.accessibilityIdentifier`，用 `TabContent` 修饰器挂在每个 `Tab` 上）。但在 Xcode 27.3 / iOS 27.3 上，系统的 `TabBar` **不会把它转发到 XCUITest 的元素树**。我用四种写法各做了一次层级转储（`app.debugDescription`）验证：

| 写法 | 页面内标识符 | TabBar 按钮上的 `mx.tab.*` |
|---|---|---|
| 加在页面内容上 | 被覆盖，全部子元素丢失 | 无 |
| `TabContent.accessibilityIdentifier` | 正确 | **无** |
| `.tabItem { Label().accessibilityIdentifier }` | 正确 | **无** |
| `Tab(value:content:label:)` 的 label 闭包 | 正确 | **无** |

转储里 TabBar 按钮实际长这样（只有 label 和子 `Image` 的 SF Symbol 标识符）：

```
Button, 0x105c91900, {{25.0, 795.0}, {98.0, 54.0}}, label: '闹钟', Selected
  Image, 0x105c91b80, {{61.0, 800.0}, {26.0, 28.0}}, identifier: 'alarm.fill', label: '闹钟'
```

**采取的办法**：产品代码保留 `TabContent` 写法和 `mx.tab.*` 标识符（它对其它无障碍客户端可能有效，框架将来转发时也无需改代码）；UI 测试改为**按索引**定位 `app.tabBars.firstMatch.buttons.element(boundBy: index)`，索引顺序即 `MxTab.allCases` 的声明顺序（alarms、clock、stopwatch、settings），并断言 `buttons.count == 4`，这样一旦 Tab 顺序变了测试会立刻失败而不是悄悄通过。**全程没有用本地化文字定位**，符合简报这一条的本意。

### 偏差 4：320pt 宽不可达（AGENT-GUIDE §3.3、§5 写 320/393/440）

简报 §5.4 已预告。iOS 27.3 SDK 里没有 320pt 宽的机型，本机能建的最窄设备是 iPhone SE (3rd generation) = **375pt**。实际验证的三种宽度是 **375 / 402 / 440**，不是清单写的 320 / 393 / 440。

- 375pt 已覆盖，但 **320pt 没有验证**。
- 402pt 与清单的 393pt 也不是同一个宽度（可用设备里没有 393pt 的）。
- 单元测试里的几何断言另外覆盖了 320×568 和 393×852 两个尺寸（广告位 68pt 断言），所以这两个宽度下的布局计算是有测试的，只是没有真机/模拟器渲染截图。

### 偏差 5：关闭广告的命令是 `MX_ADS=0`，不是简报 §3.5 规定的 `SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)'`（原命令实测无效）

简报规定的关闭方式实测**是空操作**。用该命令全量重编，从真实 swiftc 命令行抓到：

```
swiftc -module-name MornixWidgets … -DDEBUG -DENABLE_ADS …
swiftc -module-name Mornix         … -DDEBUG -DENABLE_ADS …
```

原因：编译条件定义在工程级，已是继承链的顶端，`$(inherited)` 没有更低层级可继承，命令行的值替换掉工程定义后等于没改。`-showBuildSettings` 也确认两个 target 解析后仍是 `DEBUG ENABLE_ADS`。

**由实施 agent 判断**，改为通过构建设置 `MX_ADS` 间接控制（协调者审核时复核了这一机制，四种组合的 `-D` 标志与设计一致，予以确认）：

```
MX_ADS = 1                       （Debug 和 Release 都默认 1 → 默认开广告）
MX_ADS_0 = ""
MX_ADS_1 = ENABLE_ADS
SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(MX_ADS_$(MX_ADS))"    （Release 无 DEBUG）
```

关闭方式：

```
xcodebuild … MX_ADS=0
```

四种组合的实测结果见 §1 验收项 6 的表。`$(MX_ADS_$(MX_ADS))` 嵌套展开在本机 Xcode 27.3 上验证可用。

### 偏差 6：`DstPath = PlugIns` 会让扩展嵌套错位（简报 §3.3）

简报写 `DstPath = PlugIns`。实测这样写产物会落到 `Mornix.app/PlugIns/PlugIns/MornixWidgets.appex`（多一层），系统识别不到。正确做法是 `DstPath` **留空**——Xcode 会自动把扩展产物路由到 `PlugIns/`。生成器里 `dstPath = ""`，并在文件头注释里写明了原因。`DstSubfolderSpec = 13` 和 CodeSignOnCopy 与简报一致。

### 偏差 7：`NSAlarmKitUsageDescription` 需要一份 `Info.plist` 提供默认值（简报 §3.7 未预见）

简报要求 `GENERATE_INFOPLIST_FILE = YES` 并由 `InfoPlist.xcstrings` 提供文案。`InfoPlist.xcstrings` 确实生效（见下），但 Info.plist 生成器对 `INFOPLIST_KEY_*` 有白名单，**不含** `NSAlarmKitUsageDescription`，所以无法用构建设置给出未本地化时的默认值。

实际做法：保留 `GENERATE_INFOPLIST_FILE = YES`，另加 `Mornix/Resources/Info.plist`（只含 `NSAlarmKitUsageDescription` 一个键的英文默认值），通过 `INFOPLIST_FILE` 引用。构建产物里确认：

```
$ plutil -extract NSAlarmKitUsageDescription raw Mornix.app/Info.plist
Mornix needs to schedule alarms so they can ring at the time you set.
$ plutil -extract CFBundleDisplayName raw Mornix.app/zh-Hans.lproj/InfoPlist.strings
简醒
$ plutil -extract NSAlarmKitUsageDescription raw Mornix.app/zh-Hans.lproj/InfoPlist.strings
Mornix 需要调度闹钟，才能在设定的时间响铃。
```

### 偏差 8：Widget 扩展需要自己的 `Info.plist`（简报未提）

WidgetKit 扩展的 Info.plist 必须含 `NSExtension.NSExtensionPointIdentifier = com.apple.widgetkit-extension`，Info.plist 生成器不会代劳。加了 `MornixWidgets/Info.plist`（仅此一个键），同样通过 `INFOPLIST_FILE` 引用，`GENERATE_INFOPLIST_FILE` 保持 YES。

---

## 5. 已知未做的事

1. **真机签名未配置。** 按简报 §3.6，只做了模拟器 ad-hoc 签名（`CODE_SIGN_IDENTITY="-"`、`CODE_SIGNING_REQUIRED=NO`、无 `DEVELOPMENT_TEAM`）。等开发者账号下来再配。
2. **320pt 宽未验证。** 当前 SDK 无此机型，见偏差 4。
3. **AppIcon 无图。** `AppIcon.appiconset` 的 `images` 是空数组，模拟器构建不需要。
4. **Widget 只是占位。** 一个静态 `StaticConfiguration`（kind `MornixPlaceholder`，`systemSmall`），没有真实内容，也没有在模拟器上验证过Widget 的展示效果（只验证了能编译、能正确嵌入）。
5. **Tab 按钮在 XCUITest 里无法用 `mx.tab.*` 定位。** 已用索引定位绕过，见偏差 3。若框架后续开始转发标识符，可改回简报原写法。
6. **Release 构建未运行 UI 测试。** Release 只做了构建和二进制检查；`xcodebuild test` 跑的是 Debug。
7. **对比度未重新校验。** M0 没有改动任何颜色值，未重跑 DESIGN.md 提到的对比度脚本；颜色是逐通道与 DESIGN.md 比对一致的（见 §2），对比度沿用 DESIGN.md 的结论。
8. **AGENT-GUIDE §3.3 的完整自评矩阵未执行。** 那个矩阵（页面 × 语言 × 时间制式 × 主题 × 宽度）是为有真实内容的页面准备的；M0 的页面只有标题和占位文字，没有时间制式维度。实际覆盖的是：4 页面 × 2 语言（单元测试）× 2 主题 × 3 宽度（截图）。

---

## 6. 本简报没规定、由我做的决定

| # | 决定 | 理由 |
|---|---|---|
| 1 | **`MX_ADS` 开关机制** | 实施 agent 自行判断，见偏差 5；协调者审核时复核确认。 |
| 2 | **`MxColor.swift`、`MxFont.swift`、`MxSpacing.swift` 和 `Assets.xcassets` 同时编译进 App 和 Widget** | 扩展是独立 target，看不到 App 的源码；后续 Widget 要用同一套令牌。只共享这三个纯令牌文件，`AdBannerView`/`MxPageScaffold` 不共享。 |
| 3 | **`docs/`、`scripts/` 作为「仅导航」的文件引用出现在工程里，但不属于任何 target** | 简报只说不属于 target；放进来是为了在 Xcode 侧边栏能直接打开脚本。**图片文件被排除**，否则 28 张截图会撑大 pbxproj。 |
| 4 | **截图矩阵固定用 `zh-Hans`** | 简报未规定截图语言。用中文是为了方便对照 DESIGN.md（标题「闹钟/世界时钟/秒表/设置」、广告「广告」）。 |
| 5 | **另写了 `scripts/check-screenshots.py`** | 简报只要求「截图」，但只数文件个数无法证明内容正确。这个脚本从像素校验底色、广告条有无/颜色/高度/左右边距、「关广告不留空洞」，并被 `capture-matrix.sh` 用来丢弃启动淡入的中间帧（第一次跑时确实抓到一张整体偏亮的中间帧）。 |
| 6 | **`page.placeholder` 这条占位文案进入了 `Localizable.xcstrings`** | 简报只列了 Tab 标题和广告两条字符串，但页面需要一句占位文字，硬编码会破坏 en/zh-Hans 双语。文案是我拟的：「这里还什么都没有，后续里程碑会填上。」/「Nothing here yet — coming in a later milestone.」 |
| 7 | **页面标题加了 `.accessibilityAddTraits(.isHeader)`** | 标题语义上就该是 header；也让 UI 测试能用 `isHittable` 区分当前显示的是哪个 Tab 的标题。 |
| 8 | **`MxPageScaffold` 抽出了四个页面共用的骨架** | 四个 Tab 页面结构完全相同（标题 + 内容 + 可选广告条），避免重复四次同样的布局代码。 |
| 9 | **UI 测试比简报多一个方法** | 简报写「一个测试方法」。除 `testFourTabsSwitchAndShowTheirTitle` 外，另加 `testDebugLaunchArgumentSelectsTab` 验证 `-mxTab` 启动参数——因为截图矩阵依赖这个参数，它不生效的话 24 张截图就全是同一个页面。 |
| 10 | **Debug 构建产物是 debug-dylib 形态** | Xcode 27 的 Debug 构建里 `Mornix.app/Mornix` 只是一个加载 `Mornix.debug.dylib` 的桩。这不是我的选择，但会影响任何检查 Debug 二进制的方法，记在这里供后来者参考。 |

---

## 7. 截图清单

目录 `docs/reports/m0-screenshots/`，共 **28 张**。命名 `m0-<设备>-<tab>-<light|dark>[-adsoff].png`。

**24 张矩阵**（3 设备 × 4 Tab × 2 主题，默认构建，广告开）：

```
m0-se-alarms-light.png        m0-se-alarms-dark.png
m0-se-clock-light.png         m0-se-clock-dark.png
m0-se-stopwatch-light.png     m0-se-stopwatch-dark.png
m0-se-settings-light.png      m0-se-settings-dark.png
m0-std-alarms-light.png       m0-std-alarms-dark.png
m0-std-clock-light.png        m0-std-clock-dark.png
m0-std-stopwatch-light.png    m0-std-stopwatch-dark.png
m0-std-settings-light.png     m0-std-settings-dark.png
m0-max-alarms-light.png       m0-max-alarms-dark.png
m0-max-clock-light.png        m0-max-clock-dark.png
m0-max-stopwatch-light.png    m0-max-stopwatch-dark.png
m0-max-settings-light.png     m0-max-settings-dark.png
```

**4 张关广告证明**（std，浅色，`MX_ADS=0`）：

```
m0-std-alarms-light-adsoff.png
m0-std-clock-light-adsoff.png
m0-std-stopwatch-light-adsoff.png
m0-std-settings-light-adsoff.png
```

像素尺寸：se 750×1334（375pt @2x）、std 1206×2622（402pt @3x）、max 1320×2868（440pt @3x）。

`scripts/check-screenshots.py` 的输出：`28 screenshots, 28 PASS, 0 FAIL`。

---

## 8. 如何复现

```bash
DD="/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/.workbuddy-ai/scratch/m0-derived"
STD='platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B'
SIGN=(CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox')

python3 scripts/gen-project.py            # 重新生成工程（加文件后必须重跑）
python3 scripts/check-tokens.py           # 令牌比对，非零退出即失败

xcodebuild build -project Mornix.xcodeproj -scheme Mornix \
    -destination "$STD" -derivedDataPath "$DD" "${SIGN[@]}"

xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination "$STD" -derivedDataPath "$DD" "${SIGN[@]}"

# 关闭广告
xcodebuild build -project Mornix.xcodeproj -scheme Mornix \
    -destination "$STD" -derivedDataPath "$DD" "${SIGN[@]}" MX_ADS=0

scripts/capture-matrix.sh "$DD"           # 重新生成 28 张截图
python3 scripts/check-screenshots.py      # 像素校验
```

> 注意：`OTHER_SWIFT_FLAGS='-disable-sandbox'` 只在本机（嵌套沙箱被禁）需要，见偏差 1。

---

## 9. 协调者审核记录（2026-12-18，独立复核，不采信 agent 自述）

以下每一项都由协调者用自己的工具重新执行，使用全新的 DerivedData：

| 检查项 | 结果 |
|---|---|
| 边界：`main` 未动、单提交、远程无残留、参考文件 mtime 未变 | ✅ |
| 令牌：独立脚本（不经 agent 的 check-tokens.py）逐值比对 24 令牌 × 浅/深 | ✅ 48 值 0 不匹配，最大偏差 0.00049（三位小数舍入极限） |
| 字阶 15 行 / 间距 9 值 对照 DESIGN.md §3、§5 | ✅ 逐行一致，行号引用正确 |
| Debug 构建（从零） | ✅ `BUILD SUCCEEDED`，源码 0 warning |
| Release 构建 | ✅ `BUILD SUCCEEDED`；`mxTab`/`mxTheme`/`DebugLaunchOptions` 字符串均为 0（对照 `AdBannerView`=2） |
| 测试（`xcodebuild test`） | ✅ 27/27，0 失败 0 跳过 |
| 扩展嵌入 / AlarmKit 用途说明 / 中文名 / 部署目标 | ✅ `PlugIns/MornixWidgets.appex` 为 widgetkit-extension；26.0 |
| 截图目检（std 浅色闹钟、std 深色设置、se 浅色闹钟、std 关广告） | ✅ 无重叠、无截断、关广告无空洞、标签栏位置不变 |
| 偏差 1（`-disable-sandbox`）核实 | ✅ 去掉该参数构建确实失败（exit 65，`StateMacro could not be found`）；该参数未进入 pbxproj / scheme |

**审核发现并修复的问题（2 项）**

1. **`AdBannerView.swift` 注释与实际开关机制矛盾。** 注释仍写「用 `SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)'` 关闭」，而 agent 自己已在偏差 5 实测证明该命令无效并改为 `MX_ADS=0`。同一仓库里 `gen-project.py` 说 A、`AdBannerView.swift` 说 B。M5 的 agent 会照错注释操作。**已改为 `MX_ADS=0` 并说明原因。**
2. **提交的 pbxproj 与磁盘文件树不同步。** agent 先跑生成器、后写 `m0-report.md`，未再重跑，导致协调者一重跑就多出 22 行（`docs/reports` 导航组）。**已重跑生成器；连续两次重跑哈希一致，确认生成器本身是确定性的。**

**报告措辞纠正（1 项）**：偏差 5 与 §6 表第 1 行原文写「经协调者决定」，不实——协调者未与 agent 通信。已改为「实施 agent 判断，协调者审核复核确认」。

**审核确认合理的偏差（不需修改）**：偏差 2（`Font` 无 `kerning`，简报写错）、偏差 3（TabBar 不转发标识符，索引定位 + `count == 4` 守护是正确替代）、偏差 6/7/8（扩展嵌入与 Info.plist 的真实约束）。

**遗留到后续里程碑的事项**

- **Xcode GUI 直接「运行」会失败**：`-disable-sandbox` 目前只在命令行传入，GUI 构建不会带它。用户是新手，一定会用 Xcode 打开工程。**M1 必须解决**：用工程内的标准方式（如 xcconfig 或 target 级 `OTHER_SWIFT_FLAGS`，仅限本机 Debug 配置）让 GUI 构建也能通过，同时不能让该参数进入 Release 或提交到共享配置里影响其他机器。
- `.tint` 用了 `mxAccentInk`（文字色）而非 `mxAccent`。Tab tint 同时作用于图标与文字，取文字色是保守选择，M1 做真实页面时复核视觉。
