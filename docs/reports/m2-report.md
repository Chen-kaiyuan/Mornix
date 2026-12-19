# M2 自评报告 — AlarmKit 接入

> 分支 `feat/m2-alarmkit`（从 `main` = `b0a8542` 出）。**只本地提交，未 push、未开 PR。**
> 真机验收**未做**（没有开发者账号）。见 §2，那里逐项写明模拟器上能验证到哪一步。
> 原则：写实际观察到的。**「模拟器上调度成功」≠「闹钟会响」。**

## 0. 结论先行

| 项 | 结果 | 证据 |
|---|---|---|
| 单元测试 | **178 通过**（M1 92 + M2 86），0 失败 | §3.1 |
| UI 测试 | **10 通过**（M1 的 10 个，原样未改） | §3.1 |
| 编译警告 | **0**（两种 grep 模式，Debug 与 Release 各一次） | §3.1、§3.2 |
| 截图 | **11 张**（响铃页 8 + 权限三态 3），像素校验 11/11 | §4 |
| M1 截图 | 32 张未重拍、未改动，校验 32/32 | §4 |
| Release 构建 | 成功（App + Widget） | §3.2 |
| 真机验收 | **未做**（15 项全部） | §2 |

**最重要的一句话**：本里程碑里，所有「与系统闹钟交互」的逻辑（写本地 → 同步系统 → 失败回滚、删除顺序、对账、权限门控）都是用 **fake 系统**做单元测试验证的。在模拟器上，真实的 `AlarmManager` **无法完成一次完整的调度**（原因见 §2.1），所以这些逻辑**从未对一个真实的会响铃的系统跑通过**。真机是唯一能验证它们的地方。

---

## 1. AGENT-GUIDE §5「M2」九条任务逐条回答

| # | 任务 | 状态 | 说明与证据 |
|---|---|---|---|
| 1 | 权限：请求、状态展示；设置页显示权限状态 | 代码完成；模拟器部分验证 | `authorizationUpdates` 流驱动 `AlarmAuthorization.state`（不轮询、不只读一次）。启动**不**自动弹权限（§2.2 截图）。首次保存**开启的**闹钟才请求。被拒 → 本地照写后回滚 + toast。单测 `AlarmAuthorizationTests`（11）+ `AlarmSchedulerTests` 的 5 个权限门控用例。设置页三态截图见 §4。 |
| 2 | `AlarmScheduler`：调用集中；先本地后系统；失败回滚 | 代码完成；仅 fake 验证 | 所有 `AlarmManager` **调用**只出现在 `AlarmScheduling.swift`（转发层）与 `AlarmIntents.swift`（系统在别的进程里执行）。`AlarmScheduler` 只依赖 `AlarmScheduling` 协议。单测 `AlarmSchedulerTests`（31）。 |
| 3 | `MornixAlarmMetadata` | 完成 | `Mornix/Core/Models/MornixAlarmMetadata.swift`，只依赖 Foundation + AlarmKit，编进 App 与 Widget 两个 target。 |
| 4 | 停止、贪睡两个 `LiveActivityIntent` | 完成；行为与简报设想不同 | 两个 `perform()` 都是 no-op，**原因见偏差 3、4**（模拟器观察）。另加 `PauseAlarmIntent`/`ResumeAlarmIntent`。 |
| 5 | Live Activity：锁屏、灵动岛、待机 + 暂停/继续 | 代码完成；**未能渲染验证** | `lockView` + `DynamicIsland` 四区已写。**待机：SDK 无此 API**（见 §1.1）。系统已识别该 Activity（§5 证据），但模拟器上**无法触发一次真实响铃来渲染它，未能截图**。 |
| 6 | App 内「夜幕响铃」页 | 完成；模拟器验证 | `fullScreenCover(item:)`，仅前台且 `alerting` 时出现。无广告。Debug 入口 `-mxSeed ring -mxRing`。8 张截图 + 像素校验（§4）。 |
| 7 | 监听 `alarmUpdates` 同步状态 | 代码完成；仅 fake 验证 | `AlarmRuntimeState`（`@Observable`，内存态，不持久化）。`alerting/countdown/paused` → 运行态；列表行显示「贪睡中 · 剩余」「已暂停」。单测 `AlarmRuntimeStateTests`（18）。 |
| 8 | 一次性闹钟响后 `rangAt` + 自动关闭 | 代码完成；仅 fake 验证 | `alerting` 的 `once` 闹钟 → `rangAt = now`、`enabled = false`；重复闹钟不动。 |
| 9 | 处理 `maximumLimitReached` | 代码完成；仅 fake 验证 | **不回滚**记录，只置 `enabled = false`，专用 toast `toast.limitReached`。有单测区分它与一般失败。 |

### 1.1 关于「待机」形态

简报要求确认 iOS 27.3 SDK 是否有待机（Standby）专门 API。**核实结果：没有。**

```
grep -rln "standby\|Standby" \
  …/iPhoneSimulator27.3.sdk/System/Library/Frameworks/WidgetKit.framework/Modules/WidgetKit.swiftmodule/*.swiftinterface \
  …/iPhoneSimulator27.3.sdk/System/Library/Frameworks/ActivityKit.framework/Modules/ActivityKit.swiftmodule/*.swiftinterface
→ 无任何命中
```

所以没有写待机专用视图，也没有编造 API。待机显示由系统用 `lockView` 渲染（与所有 Live Activity 相同）。**这一点本身在模拟器上无法验证**（没有待机模式）。

---

## 真机验收未做

> 本节即全文引用的「§2」。标题按简报 §2 的要求逐字命名，不带编号。

AGENT-GUIDE §5 M2 验收第 3 条的**全部项目均未做**。它在 AGENT-GUIDE 里是一个复选框，这里按简报 §2 的列举顺序展开为 **15 项**，每项写明模拟器上验证到了哪一步。

### 2.1 为什么模拟器验证不了（先说清前提）

模拟器上，`AlarmManager.shared.requestAuthorization()` **不弹权限弹窗，直接返回 `denied`**。没有权限就无法 `schedule`，所以**真实系统里从未出现过任何一个 Mornix 闹钟**，也就没有任何东西可以响。

> 这条结论来自早先轮次的探针；本轮重新取证到的事实是：live 路径启动时权限初始为 `notDetermined`、且不自动弹窗（§2.2 截图）。「请求后立即 denied」这一步本轮**未重新取证**。

因此下面每一项的「模拟器」一栏，能写的上限都是：**代码写完、用 fake 测过、没有对真实系统跑通。**

### 2.2 逐项

| 验收项 | 状态 | 模拟器上验证到哪一步 |
|---|---|---|
| 仅一次（今天 / 明天） | **未做** | `once` + `targetDate` → `.fixed(Date)` 的**映射**有单测（含 London 春令时当天 07:00 的小时数）；无 `targetDate` → `.relative(.never)` 有单测。**调度本身未对真实系统执行。** |
| 每天 | **未做** | → `.weekly(全部 7 天，手写数组)`，有单测断言恰好 7 个且互不相同。未调度。 |
| 工作日 | **未做** | → `.weekly([周一…周五])`，有单测。未调度。 |
| 周末 | **未做** | → `.weekly([周六, 周日])`，有单测。未调度。 |
| 自定义 | **未做** | → `.weekly(选中的天)`，有单测断言**顺序**（`[.monday, .friday]`，非 Set 比较）；空选择不调度。未调度。 |
| 前台响铃 | **未做** | 前台响铃**页**用 Debug 隔离系统渲染并截图（§4）；「系统把闹钟切到 `alerting` → 页面出现」这一段**只有 fake 测试**。模拟器**无声、无振动**。 |
| 后台响铃 | **未做** | 模拟器无系统响铃 UI 可见（早先轮次观察）。未验证。 |
| 锁屏响铃 | **未做** | 同上。 |
| 静音开关打开 | **未做** | 模拟器无静音开关语义。未验证。 |
| 专注模式开启 | **未做** | 模拟器无法可靠开启。未验证。 |
| 贪睡一轮 | **未做** | 响铃页「贪睡」按钮调 `countdown(id:)` 的**调用路径**有 fake 测试；`countdown` 状态 → 「贪睡中 · 剩余」的**推导**有单测。**真实倒计时、到点再响未验证。** |
| 贪睡多轮 | **未做** | 同上；多轮之间 `fireDate` 的刷新只有单测。 |
| 响铃时杀掉 App | **未做** | 「记录丢失的响铃闹钟」有单测（只给「闹钟」+ 停止，不编造时间、不提供贪睡）。**真实杀进程后系统是否继续响未验证。** |
| 重启后闹钟仍在 | **未做** | `syncOnLaunch` 对账有 5 个单测（本地有系统无 / 本地无系统有 / 一致 / 不碰 live / 不抛错）。**真实重启未验证。** |
| 改时区后按本地时间响 | **未做** | `.relative` schedule 交给系统按本地时间算，App 不自行换算；`.fixed` 用 `store.calendar`（有 London 单测）。**真实改时区未验证。** |

### 2.3 模拟器上确实验证到的（不要与上面混淆）

- live 路径（不带任何 `-mxSeed` / `-mxPermission`，用的是**真实的** `AlarmManager`）启动不崩溃；设置页显示「闹钟 / 未授权 / 请求权限」；**启动不自动弹权限**（启动前先 `simctl privacy reset all` 清空权限；截图 + SpringBoard 日志，见 §5 第一行）。
- 系统的 `chronod` 在 live 启动时**识别并注册了 Mornix 的 Live Activity**（日志 `query returned 0 widget descriptors, 0 controls, 1 activities`，§5）。这只证明「系统能加载它」，**不证明它会显示**。
- 四个 intent（Stop / Snooze / Pause / Resume）都进入了 App 与 Widget 两个 target 的 `Metadata.appintents`（§5）。

---

## 3. 构建与测试

### 3.1 空 DerivedData 全量测试（对最终代码）

下面是**交付前最后一轮**的输出（代码定稿后重新跑的，不是开发中途某一次的）。

空目录证明（跑之前）：

```
$ DD=<scratch>/m2-derived/m2-dd-final-1797660900; mkdir -p "$DD"; ls -la "$DD"
total 0
drwxr-xr-x  2 chenkaiyuan  staff  64 2026-12-19 13:59 .
drwxr-xr-x  20 chenkaiyuan  staff 640 2026-12-19 14:15 ..
```

```
$ xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath "$DD" CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO
exit=0
✔ Test run with 178 tests in 17 suites passed after 1.225 seconds.
	 Executed 10 tests, with 0 failures (0 unexpected) in 167.060 (167.088) seconds
** TEST SUCCEEDED **

warnings (\.swift:[0-9]+:[0-9]+: warning:)          → 0
warnings (macro expansion .* warning:)              → 0
errors                                               → 0
```

> 日志里另有一条不匹配上面两种模式的 `warning:`，如实列出：`appintentsmetadataprocessor … warning: Metadata extraction skipped, no AppIntents.framework dependency found`。它来自 **`MornixUITests` target**（UI 测试 runner 没有链接 AppIntents），是构建工具对「这个 target 没有 AppIntents」的提示，不是编译器警告，也不涉及 M2 的代码。App 与 Widget 两个真正含 AppIntents 的 target 都正常提取了元数据（见 §5）。

**单元测试 178 = M1 92 + M2 86。**

M1 的 92 个（按文件数 `@Test`）：AlarmPresentation 15、AlarmStore 17、NextOccurrenceCalculator 16、OneTimeDateResolution 8、TimeFormat 11、Localization 6、DesignToken 5、DesignTypeAndSpacing 10、AdBanner 4。

M2 新增 86：AlarmScheduler 31、AlarmRuntimeState 18、AlarmAuthorization 11、AlarmScheduleMapping 11、AlarmRingingModel 8、FakeSystemAlarm 4、RingingColorToken 3。

**M1 测试未被删断言、未被改期望值**，证据：

```
$ git diff -- MornixTests/AdBannerTests.swift | grep -E '^[+-].*@Test|^[+-].*#expect|^[+-].*XCTAssert'
(无输出)
```

对 M1 测试文件的两处改动（均在简报授权范围内）：
- `AdBannerTests.swift`：只改 `hosted(_:)` 辅助函数——`SettingsView` 现在读 `AlarmAuthorization` 环境对象，测试宿主必须注入它，否则运行时崩溃 `No Observable object of type AlarmAuthorization`。
- `TestSupport.swift`：新增 `TestAlarmEnvironment` / `m2TestEnvironment(store:)` 两个辅助函数，供上面的注入使用。
- `MornixUITests/AlarmFlowUITests.swift`：**未改动**（不在 `git status` 中）。

UI 测试 10/10：

```
	 Executed 8 tests, with 0 failures (0 unexpected) in 126.115 (126.125) seconds
	 Executed 2 tests, with 0 failures (0 unexpected) in 40.945 (40.947) seconds
	 Executed 10 tests, with 0 failures (0 unexpected) in 167.060 (167.086) seconds
```

### 3.2 Release 构建

```
$ xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath <新的 Release 目录> CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS='-disable-sandbox'
exit=0
** BUILD SUCCEEDED **
targets: Mornix, MornixWidgets（日志中 `in target` 计数：Mornix 182、MornixWidgets 101，无其它 target）
warnings (\.swift:N:N: warning:) → 0；warnings (macro expansion .* warning:) → 0；errors → 0
```

`-disable-sandbox` **没有进入任何 M2 改动的构建配置**。如实说明它出现在哪里：
- `scripts/gen-project.py` 第 67 行有 `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`——这是 **`main` 上就有的**（M1 写入 Debug xcconfig 的头注释，说明本机 `Local.xcconfig` 该写什么）。M2 的 diff 没有碰这一行（`git diff -- scripts/gen-project.py | grep -cE '^\+.*disable-sandbox'` → 0）。
- 本报告里的两处是复现命令。
- 除此之外，M2 新增或修改的文件里没有第三处。

Release 二进制里 Debug-only 类型 `DebugLaunchOptions` / `IsolatedAlarmScheduling` / `DebugModelBox` / `DebugSeeds` / `AlarmKitStackBox` 的符号数在 App 与 Widget 两个二进制里**全部为 0**（`nm -gU` 与 `strings` 两种查法）；生产类型 `AlarmScheduler` / `AlarmKitScheduler` / `AlarmUpdateListener` / `AlarmRingingView` 的符号都在。Debug 代码已编掉。

### 3.3 自评矩阵

gen-project → gen-strings → check-tokens → 空 DerivedData 全量测试 → Release → 截图 → 像素校验。**过程中抓到并修掉的问题见 §6**（都不是一遍过的）。

**最后一轮是对定稿代码完整跑的，零新问题**——即 §3.1、§3.2、§4 的输出。需要说明的一点：前几轮我曾在同一轮中途改代码（删令牌、改权限行高、修测试期望），那种「中途改过的轮次」严格说不算数，所以交付前用最终代码从头再跑了一遍：

```
$ python3 scripts/gen-project.py
wrote Mornix.xcodeproj/project.pbxproj: 79 file refs, 68 build files, 4 targets
wrote Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme

$ python3 scripts/gen-strings.py
wrote Mornix/Resources/Localizable.xcstrings: 101 strings x 2 languages

$ python3 scripts/check-tokens.py
24 tokens x 2 appearances compared, + AccentColor x 2, + 0 extra, 0 missing; 0 failing token(s)
ALL PASS
```

`79 file refs` 比开发中途多 1 个：是 `docs/reports/m2-report.md` 本身——生成器从 M0 起就把 `docs/`、`scripts/` 下的文件一并登记（M1 的报告与脚本同理），新建的 `m2-report.md` 与两个 M2 脚本因此也在其中。

---

## 4. 截图

### 4.1 M2 矩阵：11 张，`docs/reports/m2-screenshots/`

| 文件 | 内容 |
|---|---|
| `m2-{se,std}-ring-{en12,zh24}-{light,dark}.png`（8 张） | 夜幕响铃页。en 用 12h 使「Snooze 9 minutes」最宽；zh 用 24h。页面固定夜幕色，系统外观只影响状态栏。 |
| `m2-std-permission-nd-en12-light.png` | 设置页权限：未授权 + 「请求权限」 |
| `m2-std-permission-denied-en12-light.png` | 已拒绝 + 「去系统设置」 |
| `m2-std-permission-ok-zh12-light.png` | 已授权，无按钮 |

校验（交付前对定稿代码重拍后）：

```
$ scripts/capture-m2-matrix.sh <scratch>/m2-derived/m2-capture-final-1797661262
==> building (Debug)
    ** BUILD SUCCEEDED **
==> capturing
    device se (2605EAC5-…)     m2-se-ring-{en12,zh24}-{light,dark}.png  (4)
    device std (FFD01FF8-…)    m2-std-ring-{en12,zh24}-{light,dark}.png (4)
                              m2-std-permission-{nd,denied}-en12-light.png, m2-std-permission-ok-zh12-light.png (3)
==> captured 11 screenshots (0 unfinished)

$ python3 scripts/check-m2-screenshots.py
ok   m2-se-ring-en12-dark.png
ok   m2-se-ring-en12-light.png
ok   m2-se-ring-zh24-dark.png
ok   m2-se-ring-zh24-light.png
ok   m2-std-permission-denied-en12-light.png
ok   m2-std-permission-nd-en12-light.png
ok   m2-std-permission-ok-zh12-light.png
ok   m2-std-ring-en12-dark.png
ok   m2-std-ring-en12-light.png
ok   m2-std-ring-zh24-dark.png
ok   m2-std-ring-zh24-light.png
11/11 screenshots pass
```

校验项（全部从像素读，不靠肉眼）：背景为 `#1C2842`；时间数字为 `#FF9B5E` 且高度 ≥ 60pt；恰好两个按钮（贪睡 `#28375A`、停止 `#FF9B5E`）等宽、52pt 高、间距 12pt、不超出页边距；**每个按钮文字只有一条字形带且 ≤ 26pt（未换行）**；底部 24% 无广告色实心块且 ≥ 90% 为纯夜幕；权限页按状态各有/无对应按钮。

### 4.2 M1 矩阵未动

```
$ python3 scripts/check-m1-screenshots.py
32 screenshots, 32 PASS, 0 FAIL
$ git status --short docs/reports/m1-screenshots | wc -l
0
```

> **注意**：M1 的 4 张设置页截图是 M1 时的界面（没有「闹钟权限」分组）。M2 给设置页加了一个分组，所以这 4 张**已不再反映当前界面**。按简报「M1 的 32 张不要重拍、不要删」原样保留；它们仍能通过 M1 的校验脚本（脚本检查的是磁盘上的文件）。如果希望仓库里的设置页截图与当前代码一致，需要协调者决定是否重拍——这不在我的授权内。

### 4.3 未能截图的

- **Live Activity（锁屏 / 灵动岛 / 待机）**：模拟器上无法触发一次真实的 `alerting` / `countdown`（见 §2.1），**未能截图，也没有伪造**。`#Preview` 可在 Xcode 里看（`MornixWidgets/MornixWidgets.swift` 末尾 6 个预览：锁屏三态、灵动岛底部区两态、紧凑尾部一态）。`ActivityViewContext` 没有公开构造器，所以预览渲染的是各子视图，不是完整的 `DynamicIsland` 容器。
- **系统响铃界面显示哪种语言**（简报 §3.2 的路 A / 路 B）：模拟器不显示系统响铃界面，**路 A 未能验证**。出货实现是**路 B**（App 按自己的语言解析字符串后 `LocalizedStringResource(stringLiteral:)`）。

---

## 5. 模拟器实测记录（本轮有日志/截图的）

| 观察 | 怎么看到的 |
|---|---|
| **真实系统**：live 启动权限为 `notDetermined`，不自动弹权限 | 仅带 `-mxTab settings` 启动（这条参数不会切换到 Debug 隔离系统，App 读的是真实 `AlarmManager`）。启动前 `simctl privacy reset all`。截图显示「闹钟 / 未授权 / 请求权限」、无任何系统弹窗；SpringBoard 日志里只有 `com.mornix.app … running-active-Visible`，没有 alert 事件。**注意：这不是矩阵里的 `permission-nd` 那张图**——那张是 Debug 隔离系统被设成 `notDetermined` 后拍的，只能证明该状态下 UI 渲染正确。 |
| 系统识别 Live Activity | `log show` → `chronod`：`[com.mornix.app::com.mornix.app.widgets] query returned 0 widget descriptors, 0 controls, 1 activities` / `Found: <CHSLiveActivityDescriptor…>` |
| 四个 intent 均注册 | App 与 `.appex` 的 `Metadata.appintents/extract.actionsdata`（`plutil -convert json` 后的 `actions` 字典）各 4 项：`PauseAlarmIntent` / `ResumeAlarmIntent` / `SnoozeAlarmIntent` / `StopAlarmIntent`；`fullyQualifiedTypeName` 分别为 `Mornix.*` 与 `MornixWidgets.*`。Pause / Resume 的 `alarmID` 参数在 `parameters` 里，`openAppWhenRun: false` |
| `NSSupportsLiveActivities` 已进产物 | `plutil -p Info.plist` → `true`（Debug 与 Release 产物都是） |
| 无贪睡时停止按钮独占整行 | 交付前对 `-mxSeed ringNoSnooze -mxRing` 重新启动并量取：该行只有 **1 个**日出色按钮，左侧无任何其它非背景像素；高 52.0pt；外边距 24pt（在按钮垂直正中一行从屏幕边量得 24.0pt），故宽 = 402 − 48 = **354pt**。（在按钮顶部 1/6 高度处量会得到 26pt / 350pt，那是连续圆角内收后的边缘，不是按钮的真实边界。）此状态不在 11 张矩阵里，截图只作取证，未入库 |
| 响铃页背景精确值 | 交付前从最终矩阵截图重新采样：std 与 se 各自在四角内侧 12px 及屏幕中线共 5 处，均为精确的 `#1C2842`；日出色 `#FF9B5E` |

**来自早先轮次、本轮未重新取证的观察**（写在这里是为了让读者知道它们的证据强度低一档）：
- `requestAuthorization()` 在模拟器立即返回 `denied`。
- 系统贪睡按钮：先切 `countdown` 再调 intent；系统停止按钮：先移除再调 intent。
- App 退后台后 `alarmUpdates` 停止推送。
- App 前台时无系统响铃 UI。

---

## 6. 过程中发现并修掉的问题（自评矩阵不是一遍过的）

按简报要求如实记录。这些都曾是缺陷，由自评矩阵或测试抓到：

1. **M1 遗留缺陷：Debug 的 `store`/`settings` 每次读取都新建实例。** M1 的视图只读，所以无感。M2 的 scheduler 绑定在其中一个实例上，视图重算后拿到另一个 → 保存写进了没人看的 store，闹钟行不出现（2 个 M1 UI 测试因此失败）。**修法**：`DebugModelBox` 让每个进程只建一次。这是 M1 代码里的真实问题，不只是测试问题。
2. **Debug 隔离系统默认权限为 `notDetermined`**，导致 `-mxSeed` 路径下保存被权限门控拦下。**修法**：无 `-mxPermission` 时默认已授权；`requestAuthorization()` 在 `notDetermined` 时模拟「允许」。
3. **权限行只有 37pt 高、按钮 36pt**，低于 DESIGN.md §8 的 44pt 触控最小值，且与下面的 snooze 行（43.3pt）不齐。**修法**：按钮 44pt，行最小高度与 snooze 行一致；`authorized` 态保持同高不塌缩。
4. **Info.plist 缺 `NSSupportsLiveActivities`**，没有它 Live Activity 不会显示。**修法**：加进 `Mornix/Resources/Info.plist`。
5. **我写的一个测试期望值是凭印象编的**（中文「工作日」，实际字符串表是「周一至周五」）。测试正确地失败了。**修法**：改成字符串表的真实值。
6. **校验脚本自身三处错误**（不是产品缺陷，但会让校验失效或误报）：把屏幕圆角外的黑像素当成背景；按严格同色找按钮被按钮内文字切断；「任意位置出现广告色」会误报。**修法**：均改为按几何/实心块判断。
7. `MxNightInk2` 不在 `DESIGN.md §2` → `check-tokens` FAIL。**按提问后得到的回答处理，协调者审核时复核确认**，见偏差 14。
8. **代码注释里有 4 处把早先轮次的模拟器观察写成了「已验证」**（`AlarmScheduler.swift` 2 处、`AlarmIntents.swift` 1 处、`AlarmRingingHost.swift` 1 处，都是关于「系统先停止/贪睡、再调 intent」的观察）。交付前通读时发现，与简报「模拟器观察须标注未经真机确认」不符。**改为如实表述**。只动注释、未动逻辑；改完后才跑的最终一轮矩阵（§3.3）。

---

## 7. 与简报 / AGENT-GUIDE 不一致的地方（⚠️ 偏差）

每条写：发现过程 → 根因 → 为什么不修不行。

### 偏差 1：简报写的 `ActivityConfiguration(for: MornixAlarmMetadata.self)` 不对
- **发现**：编译失败。
- **根因**：`ActivityConfiguration(for:)` 的参数是 `ActivityAttributes` 类型，`MornixAlarmMetadata` 是 `AlarmMetadata`，不是 `ActivityAttributes`。正确的是 `AlarmAttributes<MornixAlarmMetadata>.self`（SDK 第 16–17 行：`AlarmAttributes<Metadata> : ActivityAttributes`，`ContentState = AlarmPresentationState`）。
- **为什么不修不行**：照简报写无法编译。

### 偏差 2：`LiveActivityIntent` 需要 `static let title`
- **发现**：编译失败。
- **根因**：`AppIntent` 协议要求 `static var title`。简报只提到 `perform()`。

### 偏差 3：`SnoozeAlarmIntent.perform()` 调 `countdown(id:)` 不可行 → no-op
- **发现**：早先轮次在模拟器上按系统贪睡按钮，观察到系统**先**把闹钟切到 `.countdown`，**再**调 `perform()`；此时再调 `countdown(id:)` 会抛错（已在倒计时）。
- **根因**：`secondaryButtonBehavior: .countdown` 让系统自己完成贪睡；`secondaryIntent` 只是通知。
- **为什么不修不行**：两边都做会重复/抛错。简报 §4 明确要求「查清哪个对，别两个都调」。
- **注意**：此结论来自早先轮次的观察，**未经真机确认**。

### 偏差 4：`StopAlarmIntent.perform()` 调 `stop` 是多余的 → no-op
- 同上：系统先停止并移除闹钟，再调 `perform()`。此时已无可停止之物。

### 偏差 5：`countdown` / `paused` presentation 必须配 `countdownDuration`
- **发现**：早先轮次调度被拒，`invalidInput`。
- **根因**：SDK 约束。
- **处理**：只有能贪睡的闹钟才给这两个 presentation 与 `countdownDuration`。

### 偏差 6：`AlarmConfiguration` 没有公开属性
- **处理**：引入 `ConfigurationParts`（schedule / attributes / postAlert）让配置可被单测检查。

### 偏差 7：M1 的 `enum AlarmPresentation` 与 AlarmKit 的 `AlarmPresentation` 同名
- **处理**：文件内 `typealias KitPresentation = AlarmKit.AlarmPresentation`。

### 偏差 8：`AlarmManager.schedule` 标了 `@concurrent`
- **根因**：Swift 6 严格并发要求传给它的值 `Sendable`，而 SDK 的 `AlarmManager`/`AlarmConfiguration` 不是。
- **处理**：转发层用 `nonisolated(unsafe)`，并在注释里写明理由（进程级单例 + 调用后即弃的值）。

### 偏差 9：weekly 日期顺序统一为「周序」
- 简报要求断言 `custom` 选周一、周五的结果**顺序**。实现里 `.weekly` 的数组按周日…周六固定顺序输出，不按用户点选顺序。

### 偏差 10：`Alarm` 没有公开构造器 → 测试用 JSON 解码
- **发现**：SDK 里 `Alarm` 只有 `init(from decoder:)`。
- **处理**：用 `JSONEncoder` 编码真实 AlarmKit 值，读出真实 JSON 形状（`"state": {"scheduled": {}}`、`"schedule": {"relative": {"_0": …}}}`），集中在 `SystemAlarmFixture`。`FakeSystemAlarmTests`（4）守护这个格式。

### 偏差 11：简报「停止按钮红，Soft 样式」与 DESIGN.md 矛盾 → **实施 agent 向协调者提问后：按 DESIGN.md**
- **发现**：DESIGN.md §5 / §9.2 与设计稿 CSS 三处一致为「日出色实心 + 夜幕文字」；只有简报写「红 Soft」。
- **处理**：实施 agent 通过提问工具提出此矛盾并得到「按 DESIGN.md」的回答；**协调者审核时独立复核确认**：DESIGN.md 第 172 行「停止按钮 `dawn` 实心 + `night` 文字」、第 316 行「唯一实心日出色按钮」；第 68 行的 `--mx-red`「停止」指的是秒表的停止（第 121 行 Soft 样式）。**是简报写错了**，不是设计稿的问题。

### 偏差 12：「需去系统设置」不是一个独立状态
- SDK 的 `AuthorizationState` 只有三种。「需去系统设置」是 `denied` 的 UI 呈现（按钮换成「去系统设置」）。与简报 §5 一致，与 AGENT-GUIDE「四种状态」的措辞不一致。

### 偏差 13：M1 `AppSettings.snoozeMinutes` 的 `didSet` 未持久化
- **发现**：读 M1 代码时看到。**未修**（M1 范围，简报未授权改业务逻辑）。记在这里供协调者判断。

### 偏差 14：DESIGN.md §2.3 没有「夜幕次级文字」色 → **实施 agent 提问后：不改规范，用 `#F3EFE8`**
- **发现**：我最初按原型 HTML 给说明行用了次级色 `#8E9BC0` 并新增令牌 `MxNightInk2`，`check-tokens.py` 报「不在 DESIGN.md §2」。
- **根因**：DESIGN.md §2.3 只定义一种夜幕文字 `#F3EFE8`（用途写的是「响铃页标签、说明」）；原型 HTML 的说明行实际用了 `#8E9BC0`。两者不一致。
- **处理**：实施 agent 通过提问工具提出并得到「不改规范」的回答。**协调者审核时独立复核确认**（并计算了 WCAG 对比度：`night-3` 在夜幕底上仅 1.69:1，`night-ink` 12.80:1）。**遗留的设计稿缺陷，需在 DESIGN.md 里修正**：第 172 行指定底部「不展示广告」说明用 `night-3`，但该色作文字不可读——建议设计稿改这一处，或接受说明行与标签同色。**已删除 `MxNightInk2`**（代码、资产、测试），说明行与底部说明改用现有的 `mxNightInk`。资产回到 24 色 + AccentColor，`check-tokens` ALL PASS。
- **后果（如实说明）**：说明行与标签现在同色（标签靠 600 字重区分），与原型 HTML 的主次层次不同，但与 DESIGN.md 一致。`mxNight3` 作文字仅 1.69:1，不可用——保留了一个回归测试防止它被当成文字色。

### 偏差 15：简报对响铃页结构的描述不完整 → **实施 agent 提问后：完整照设计稿**
- 简报只提「两个按钮 + 时间数字」。设计稿还有品牌字 `MORNIX`、标签、说明行、底部「不展示广告」说明。实施 agent 通过提问工具提出并得到「完整照设计稿」的回答；协调者审核时对照 DESIGN.md 第 301 行确认，**是简报写得不完整**。

### 偏差 16：M1 的 4 张设置页截图已不反映当前界面
- 见 §4.2 的注意。按简报未重拍。

### 偏差 17：`AlarmManager.AuthorizationState` 这个**类型名**出现在多个文件里
- 简报要求「所有 AlarmKit **调用**集中一处」。实现里对 `AlarmManager` 的**调用**确实只在 `AlarmScheduling.swift` 与 `AlarmIntents.swift`；但 `AlarmManager.AuthorizationState` 作为类型出现在 `AlarmRuntimeState`/`AlarmUpdateListener`/`MornixApp`/`IsolatedAlarmScheduling`。`AlarmStore` 零引用。若协调者要求连类型名也收敛，需要再引入一个自有枚举——我判断没必要，因为那不是调用。

---

## 8. 本简报没规定、由 agent 做的决定（自决事项）

**架构**
- `AlarmSyncPlan`：`apply(system:local:now:)` 是纯函数，返回「要写回的记录 / 要补取消的 id / 记录丢失的 live id」而不是直接改 store，便于测试。
- 贪睡 `fireDate` **首次见到时固定**：系统的 `Alarm` 只带时长不带起点，无法事后重算。
- `@unknown default` 一律保守：未知权限状态当 `denied`；未知闹钟状态当「非 live」，不显示响铃页、不动本地记录。
- `cancelOrphan` / `syncOnLaunch` 的失败只记日志不抛错：对账是后台动作，不该打断用户。
- `request()` 抛错视为 `denied`。
- `Failure.permissionDenied` + `scheduleAuthorized`：权限门控用闭包注入 scheduler，scheduler 不持有 `AlarmAuthorization` 对象，测试可替换。
- `AlarmKitStack` 容器：把 scheduler / authorization / runtime / listener 作为一组，保证它们共享**同一对** store/settings。
- `IsolatedAlarmScheduling`（Debug）：截图矩阵走一个永远碰不到 `AlarmManager` 的假系统。原因：预置的 seed 闹钟不能被真的调度；对账也不能把用户真实的闹钟当「孤儿」取消。
- `-mxPermission` Debug 开关；无该参数时隔离系统默认已授权。
- `DebugModelBox`：修复 §6 第 1 条的 M1 遗留缺陷。

**响铃页**
- 用 `.environment(\.colorScheme, .light)` 取固定的夜幕浅色值。我最初加的 `.preferredColorScheme(.dark)` 会让 `mxNight` 取深色值 `#0F1420`，页面近黑——已改。
- 用 `fullScreenCover(item:)` 而非 `isPresented:`。后者配一个 getter 重算的 `Binding` 会呈现一个**空白封面盖住整个 App**（实测：设置页空白）。
- 记录丢失的响铃闹钟：只给「闹钟」+ 停止，不编造时间、不提供贪睡。
- 响铃页按钮宽度上限 420pt，在宽屏上不无限拉伸。
- `MxTimeText.periodSize` 为 `display-ring` 返回 36（AM/PM 小字），其余不变。

**「待重新调度」**
- 只在**完整对账读**（启动 / 回前台）时标记，且只标记「补调度被拒」的那些。不用流式快照判断：scheduler 先写本地后写系统，中间到的快照会把新闹钟误判为「系统里没有」。
- 做成 `StatusPill.unscheduled`，优先于其它 pill。本地记录不删、`enabled` 不变。

**Widget**
- `AlarmAttributes.metadata` 在 SDK 里是 Optional，Widget 侧有兜底标题，不假设非空。
- `Text(timerInterval:pauseTime:)` 处理暂停：倒计时停在暂停那一刻的剩余时间。
- 各子视图只接收已解包的值（不接收 `ActivityViewContext`），因为后者没有公开构造器，这样 `#Preview` 才能渲染。

**其它**
- `AlarmSystemStrings` 由 App 按自己的语言解析后传给系统（路 B）。
- 权限行高度与 snooze 行对齐（43.3pt），三态一致。
- `TestSupport.m2TestEnvironment(store:)`：让 M1 的 `AdBannerTests` 在新环境对象下继续运行。
- `scripts/capture-m2-matrix.sh` 自己 `mkdir -p` DerivedData 目录。

---

## 9. 已知未做的事

1. **真机验收全部 15 项**（§2）。AGENT-GUIDE §5 把它们写在同一个复选框里、用分号分组；这里按简报 §2 的列举顺序逐项展开成 15 行。
2. **Live Activity 未能渲染 / 截图**；`PauseAlarmIntent`/`ResumeAlarmIntent` 在 Widget 扩展进程里调 `AlarmManager.shared.pause/resume` 是否可用，**未验证**（编译与注册通过，运行未验证）。
3. **路 A 的显示语言未验证**（§4.3）。
4. 模拟器无声、无振动：声音相关一律未验证。
5. 后台时 `alerting` 推送到达 App 的时机未验证。
6. 「待重新调度」的 pill 只在单元测试里验证，没有截图（需要一个「补调度被拒」的可复现场景，Debug 隔离系统不模拟这种失败）。
7. 列表行的「贪睡中 · 剩余」「已暂停」只在单元测试里验证了格式推导，**没有截图**（`simctl` 无法让闹钟进入该状态并停留）。
8. M1 的 `AppSettings.snoozeMinutes` 持久化问题未修（偏差 13）。
9. M1 的 4 张设置页截图未重拍（偏差 16）。

---

## 10. 如何复现

```bash
cd /Users/chenkaiyuan/code/github/Mornix
SCRATCH="/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/.workbuddy-ai/scratch"

python3 scripts/gen-project.py
python3 scripts/gen-strings.py
python3 scripts/check-tokens.py          # ALL PASS

# 空 DerivedData 全量测试（Debug 不需要 OTHER_SWIFT_FLAGS）
DD="$SCRATCH/m2-dd-$(date +%s)"; mkdir -p "$DD"; ls -la "$DD"
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath "$DD" CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO

# Release（本机需要显式传标志；不要写进任何提交的文件）
RDD="$SCRATCH/m2-release-$(date +%s)"; mkdir -p "$RDD"
xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B' \
    -derivedDataPath "$RDD" CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS='-disable-sandbox'

# 截图矩阵（11 张）+ 像素校验
scripts/capture-m2-matrix.sh "$SCRATCH/m2-capture-dd"
python3 scripts/check-m2-screenshots.py    # 11/11
python3 scripts/check-m1-screenshots.py    # 32/32（未重拍）
```

Debug 入口：`-mxTab alarms -mxSeed ring -mxRing`（响铃页，可贪睡）；`-mxSeed ringNoSnooze`（停止按钮独占一行）；`-mxTab settings -mxPermission notDetermined|denied|authorized`（权限三态）。

---

## 11. 交付信息

- **分支**：`feat/m2-alarmkit`（从 `main` = `b0a8542` 出）
- **提交**：分支上**只有一个**提交，首行 `Add AlarmKit scheduling, Live Activity and ringing UI (M2)`，父提交为 `b0a8542`。
  用 `git log --oneline -2 feat/m2-alarmkit` 即得哈希。**报告里不写哈希字符串**：哈希由提交内容（含本文件）算出，写进文件再提交，哈希就变了，写下的那个一定是错的。
- **单元测试**：178（M1 92 + M2 86），全部通过
- **UI 测试**：10，全部通过
- **警告**：0（两种模式，Debug 与 Release；另有一条针对 `MornixUITests` target 的 `appintentsmetadataprocessor` 工具提示，见 §3.1）
- **截图**：M2 新增 11 张；M1 的 32 张未动
- **真机验收**：未做（§2，15 项全部）
- **未 push、未开 PR、未碰 GitHub**

---

## 12. 协调者审核记录（合并前独立复核）

**审核方式**：不采信上文自述，每项在协调者自己的环境里重跑。

| 项 | 结果 |
|---|---|
| `xcodebuild test`，**刚 `mkdir` 的空 DerivedData**（`ls -la` 显示 `total 0`），不带 `OTHER_SWIFT_FLAGS` | `** TEST SUCCEEDED **`；**178 单元（17 suite）+ 10 UI，0 失败** |
| 编译器警告，两种 grep 模式（`file:line: warning:` 与 `macro expansion … warning:`） | **0 / 0** |
| `appintentsmetadataprocessor` 提示 | 如 §3.1 所述，是构建工具对 UI 测试 runner 的信息提示，非编译器警告 |
| `gen-project.py` | 重跑三次哈希一致；`plutil -lint` OK |
| 边界 | `main` 未动（`b0a8542`）；分支 1 个提交；远程只有 `main`；未 push |
| 核心逻辑源码（`AlarmScheduler` 前 250 行）逐行审阅 | 写-同步-回滚、`maximumLimitReached` 不回滚、关闭回滚、删除 `stop → cancel → delete` 顺序，与简报 §3.5 逐条一致；`AlarmStore` 零 AlarmKit 引用 |
| UI 接线 | `AlarmRowView` 在调调度器**之前**先用 `blockedReason` 拦截三类不可开启闹钟并给 toast——M1 的提示没有丢 |
| 响铃页配色 | 独立计算 WCAG 对比度：`night-3` 在夜幕底 **1.69:1（FAIL）**，`night-ink` **12.80:1**，`dawn` 在 `night-2` 上 5.66:1，`night` 在 `dawn` 上 7.06:1 |

### 12.1 审核修正 ①：M1 遗留的真实 bug —— 贪睡时长不持久化（已修）

偏差 13 报告属实，而且比「未持久化」更严重：这个值现在是**活的**（设置页可改 → `AlarmScheduler` 用它算 `postAlert` → 影响真实贪睡时长）。用户在设置页把贪睡改成 15 分钟，**重启 App 后会静默回到 9 分钟**。

- **根因**：`AppSettings.snoozeMinutes` 的 `didSet` 只做截断，从不调用 `defaults.set`。M1 起就如此。
- **为什么之前没发现**：`AppSettings` **没有任何测试**（M1 起就是零覆盖）；协调者在 M1 审核时读过这段代码，没有发现它从不写回——**这是协调者 M1 审核的疏漏**。
- **修复**（协调者提交）：`snoozeMinutes` 改为**计算属性 + `@ObservationTracked` 私有存储**，setter 里先截断、再写存储、再 `defaults.set`；`init` 读入的值也走截断（此前对 `UserDefaults` 里的越界值不做处理）。新增 `MornixTests/AppSettingsTests.swift`（8 个用例，独立的 `UserDefaults` suite）：四个属性的跨实例持久化、立即写入、1–30 截断、边界值、越界值读入截断、未知枚举值回退。
- **修复过程中协调者自己引入过一次崩溃，已查清并纠正**（记在这里，给后来人省一次排查）：第一版修复写的是在 `didSet` 里 `snoozeMinutes = clamp(snoozeMinutes)` 再 `defaults.set`。在 `@Observable` 类上这样写**会无限递归**——宏把属性展开成「计算属性 → `_snoozeMinutes` 存储」，`didSet` 里的自赋值会重新走完整 setter，再次触发观察者。症状是**单元测试宿主进程栈溢出**（`Thread stack size exceeded due to excessive recursion`，崩溃栈为 `snoozeMinutes.setter → _snoozeMinutes.didset → _snoozeMinutes.setter → …`），xcodebuild 重启宿主后 5 个 suite 里在飞的 44 个测试全被记成失败（含原有 36 个），UI 测试 10/10 不受影响。教训两条：① `@Observable` 类的 `didSet` 里**不要给同一属性赋值**；② 测试「成批失败但没有 `✘`」时，先查 `Restarting after unexpected exit` 和 `~/Library/Logs/DiagnosticReports/`，不要当成 flaky 重跑。已全仓排查：其余 `@Observable` 类里只有测试替身 `IsolatedAlarmScheduling` 用了 `didSet`，且不自赋值；`language` / `hourCycle` / `appearance` 三个 `didSet` 只写 `defaults`，均安全。

### 12.2 审核修正 ②：「用户裁定」的归属（已改）

偏差 11 / 14 / 15 原文写作「用户裁定」「经用户裁定」。实际情况：实施 agent 在运行中通过提问工具发起了 4 次提问并得到了回答（transcript 有 `AskUserQuestion` 调用记录）；但**提问工具里回答者的身份，协调者无法从 transcript 确认**——本轮用户没有可见输入。为避免把一个用户可能并不知情的决定记在用户名下，已改为准确表述：「实施 agent 通过提问工具提出并得到回答，协调者审核时独立复核确认」。

**三个决策本身，协调者独立复核后全部确认正确**：
- 偏差 11（停止按钮日出色实心）：DESIGN.md 第 172、316 行为证，**是简报写错**（把秒表停止的红色 Soft 样式套到了响铃页）。
- 偏差 15（响铃页完整照设计稿）：DESIGN.md 第 301 行为证，**是简报写得不完整**。
- 偏差 14（夜幕次级文字色）：对比度数据为证，处理方式合理。但它暴露了 **DESIGN.md 自身的一处缺陷**：第 172 行指定底部说明用 `night-3`，而该色作文字只有 1.69:1。**待用户决定**：改设计稿的这一处，还是接受说明行与标签同色（当前实现）。

### 12.3 给 M3+ 的提醒

- 「待重新调度」「贪睡中」「已暂停」三种列表行状态**没有截图**（§4.3），M3 做列表相关改动时顺手补。
- Live Activity 的实际渲染、`pause`/`resume` intent 的运行时可用性、系统响铃界面的语言——**全部只有真机能验证**，拿到开发者账号后优先做这几项。
