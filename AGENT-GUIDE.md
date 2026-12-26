# Mornix（简醒）开发指南 — Agent 必读

> 本文件是所有开发 agent 的唯一任务来源。每个 agent 开始工作前必须完整读本文件，以及第 4 节指向的参考文件。
> 最后更新：2026-12-18（M0 开工前）。产品决策已由项目负责人逐条确认，**不要重新讨论或更改第 2 节的任何决定**。

## 1. 项目是什么

Mornix（中文名「简醒」）是一款 iOS 闹钟 App。原生 SwiftUI，无后端，本地优先。

- **模块**：闹钟（核心）、世界时钟、秒表、设置
- **系统**：iOS 26.0 及以上，使用 AlarmKit 调度系统级闹钟
- **语言**：简体中文、繁體中文（香港用词，2026-12-21 M8-C1 新增）、英文（英文为默认回退）。设置页的语言菜单共四项：跟隨系統 / 简体中文 / 繁體中文 / English（菜单项随当前语言显示，这里以繁体为例）。
- **商业模式**：底部固定横幅广告（**首版只做占位，不接广告 SDK**）
- **首发地区**：美国、英国、加拿大、澳大利亚、新西兰、新加坡；中国大陆在备案资料确认后开启

## 2. 已确认的产品决策（不可更改）

| # | 决策 | 结论 |
|---|---|---|
| 1 | 响铃界面 | 锁屏/后台用 iOS 系统响铃界面；App 在前台时显示设计稿的「夜幕响铃」页。系统的响铃页只能配置标题、两个按钮的文字/颜色/图标、主题色 |
| 2 | 贪睡 | 要贪睡。实现方式是 `Alarm.CountdownDuration.postAlert`，**必须**附带一个 Widget Extension 提供 Live Activity（苹果文档：没有它系统可能丢弃闹铃） |
| 3 | 铃声 | 首版用系统默认铃声（`AlertSound.default`）。自定义铃声放二期。**二期已做（M9-C2）**：自带 6 段合成铃声（`Resources/Sounds/*.caf`，见 `SOUNDS-LICENSE.md`），`AlarmSound.named(_:)` 交给系统播。**闹钟响时的音量 / 震动 / 渐强 App 一律控制不了**（2026-12-24 核实：`AlertConfiguration` 只有 `title / body / sound`，`AlertSound` 只有 `.default` / `.named`，无 volume / haptic / fade；`AVAudioSession.outputVolume` 只读；响铃那一刻 App 代码不执行）。渐强唯一可行路径是做进音频文件，前置条件是真机验「系统循环不循环」，**用户暂不装机，搁置**。触感**用户裁定先忽略**。编辑页的**试听**见 §2.1「铃声选择与试听」 |
| 4 | 最低系统 | iOS 26.0 |
| 5 | 广告 | ~~首版不接 AdMob。只做广告位占位 + 编译开关 `ENABLE_ADS`~~ **2026-12-24 用户裁定改掉，M11 接入 Google Mobile Ads SDK**（见 §5 M11）。仍保留：只做底部横幅、只在闹钟 / 世界时钟 / 秒表三页、编译开关 `ENABLE_ADS`（`MX_ADS=0` 时 SDK 类型完全不编译）。M11 新增三条：**没有广告时横幅不占空间**（加载前 / 失败后都隐藏，不留洞）；**没有用户同意不请求广告**（UMP，设置页按 Google 要求显示「隐私选项」）；**广告单元 ID 只放一张表** `MxAdUnit`。**2026-12-26 M12 再加三条**（见 §5 M12）：**广告内容分级 = 家长指引（PG）**，一行、只此一处；**横幅右上有 App 自己的 ⓘ**，打开 App 内的广告信息面板（苹果 2.5.18，SDK 对横幅什么都不提供）；**用户举报一条广告后，那一页的横幅隐藏到 App 重新启动为止**——不是永久屏蔽，SDK 没有「屏蔽这条创意」的接口，而一次误点不该让用户从此没广告 |
| 6 | 原型 | 不再修改 HTML 原型。原型第五轮评审的 8 个遗留问题在 SwiftUI 实现里解决（见 §2.2） |
| 7 | 城市目录 | 从原型的 8 个扩充到约 40 个常用城市，清单由开发方决定 |
| 8 | 真机验证 | 开发者账号尚在注册。M2 的真机验收**不阻塞开发**，代码照常写、PR 照常合并，但 PR 必须标注「真机验收未做」 |

### 2.1 从原型继承的业务规则（必须逐条实现）

这些规则来自五轮原型评审的结论，每一条背后都修过至少一次 bug。移植到 Swift 时**不要简化**。

**闹钟模型**：`id`、`time`（时:分）、`label`、`repeat`（`once`/`daily`/`weekdays`/`weekend`/`custom`）、`weekdays`（仅 `custom` 使用）、`targetDate`（仅 `once`，`yyyy-MM-dd`）、`enabled`、`snooze`（布尔）、`sound`、`rangAt`（一次性闹钟响过的时间戳，0 表示未响）。

**下一次响铃（`nextOccurrence`）**：
- 闹钟关闭 → 无下一次
- 一次性且 `rangAt > 0` → 无下一次（已响过，即使名义时间仍在未来）
- 一次性且有 `targetDate` → 该日期的 `time`；若已过去 → 无下一次
- 一次性且无 `targetDate` → 今天该时间，已过则无
- 每天 → 今天或明天该时间
- 其它重复 → 从今天起 8 天内第一个匹配星期的该时间

**一次性闹钟选了已过的时间（方案 D）**：保存前弹确认「设为明天 / 重新选」，**不直接拦住**（拦住会堵死「白天设明早闹钟」）。例外：编辑一个已确认过明天日期的一次性闹钟、且没改时间、且该日期仍在未来 → 不重复追问。日期已过期则必须重新确认。

**列表行内说明（`repeatText`）**：一次性闹钟——已响过显示「仅一次 · 今天/明天/具体日期」；日期已过且从未响显示「仅一次 · 已过期」；关闭且未过期显示「仅一次」；否则「仅一次 · 日期」。判断顺序不能调换（v5 自评抓到过：关闭态先返回导致「已过期」永远显示不出来）。

**不能开启的闹钟**（开启时给 toast 引导编辑，不翻转开关）：已过期的一次性、已响过的一次性、`custom` 但没选任何星期的。

**响铃后（`markAlarmRung`）**：一次性闹钟自动关闭、保留在列表、记录 `rangAt`。重复闹钟保持开启。

**编辑不改写用户未碰的字段**：开关状态、已确认的日期。新建默认开启。重新保存一次性闹钟时 `rangAt` 归零（重新调度）。

**唯一的例外（M10-A，用户 2026-12-24 裁定）**：**用户亲手打不开的关着的闹钟**，被编辑并再次保存时，**开关随之打开**。共两种形状：① 一次性闹钟**响过而被自动关闭**（`rangAt != nil`——这个形状只能来自响铃），不论再存成一次性还是**改成重复**；② 一次性闹钟**过期未响**（那一刻已过、`rangAt == nil`），确认「设为明天」后。原因：「不能开启的闹钟」规则不让用户手动打开这两种，编辑是唯一的出路；而关着的闹钟不会被排程——此前这条路径是「toast 说已保存、编辑页关闭、但没有排程」的静默失败（真机探针 2026-12-23 坐实）。原型 `saveAlarm` 有同样的缺陷（`enabled: existing.enabled`）。实现：`AlarmStore.enabledAfterSave(existing:now:calendar:)`，整个判断只看**记录现状**、不看草稿——问的是和 `blockedReason`、`setEnabled(true)` 同一个问题（把开关打开后还有没有下一次响铃），保证三处说的是同一批闹钟。**仍然保持关的**：用户手动关掉、且那一刻还没到的一次性闹钟（`rangAt == nil`），以及所有关着的重复闹钟。**已知并接受的代价**：用户手动关掉的一次性闹钟，放着不管直到那一刻过了，再去编辑保存——它也会自动打开（和形状②分不开）。

**新建闹钟默认值**：时间为**下一个整点**（不是固定的 07:00——下午保存会撞确认弹层）；标签**留空**（显示时取当前语言的「闹钟 / Alarm」，M10-A；此前是预填默认译文并存成那几个字，闹钟名从此固定在一种语言里）；重复「仅一次」；铃声与贪睡取设置页的默认值。

**铃声选择与试听（M10-B，用户 2026-12-24 裁定「就地改造、不开新页」）**：编辑页的铃声是字段内的**列表**（7 行，默认 + 6 段），不是下拉菜单。点一行 = 选中 + **从头试听一遍**（`AVAudioPlayer`，`numberOfLoops = 0`，不循环——循环是闹钟真正响时系统的事）；点「默认」只选中、不播（系统音，App 没有文件）。列表下方一根**试听音量**滑块（0–1 夹取，默认 0.8，`UserDefaults` 键 `settings.previewVolume` 跨启动保留，拖动时正在播的实时跟着变）。**三个不许混淆的点**：① 试听音量 ≠ 闹钟音量——闹钟响时是系统在播、音量由系统决定，滑块下必须有那句说明（用户曾把它当成闹钟音量）；② 试听**不配置音频会话**——`AVAudioSession` 的默认类别就是 `.ambient`（不打断用户正在听的歌、随静音键静音），`AVAudioPlayer.play()` 会自己激活会话。**不要加任何显式会话调用**（`setActive` / `setCategory`）：12-24 实测（SE 模拟器，一个点铃声行的 UI 测试）——只 `play()` 时系统记 **1 条** `[AVAudioSession Hang Risk]`（`play()` 内部的激活是阻塞调用，异步替代品 `activateWithOptions` 是 iOS 27+，我们最低 26，**这 1 条消不掉**）；显式 `setActive` **每次多加 1 条**；显式 `setCategory` **变 2 条**；`prepareToPlay()` 不减少。所以**最少调用就是修法**。闹钟的真正响铃两者都不受影响；③ 试听只在编辑页内存在——关闭编辑页或 App 退到后台必须停。实现：`SoundPreviewPlayer`（`Features/AlarmEditor/`，播放器与文件查找都注入，`MornixTests/SoundPreviewPlayerTests` 用假播放器跑遍每条分支，10 个突变全杀）。**模拟器上能自测的**：`isPlaying`、播完回调、行的「正在播放」值、滑块值跨启动（`AlarmSoundUITests` U5/U6，12-24 探针实测）；**只能真机验的**：喇叭里真出声。

**SwiftUI 无障碍标识符的一条实测（12-24，SE 模拟器 XCUITest 树）**：容器要同时带自己的标识符和子元素各自的标识符，**`.accessibilityElement(children: .contain)` 必须写在 `.accessibilityIdentifier` 之前**。反过来的话，容器的标识符会落到每一行上、行自己的标识符全部消失（第一次探针实测：7 行全读成 `mx.editor.sound`）。`AlarmEditorView.soundField` 的注释记了这件事。

**闹钟名文件格式（`AlarmFile`，M10-A，用户 2026-12-24 裁定「闹钟也需要当做起名了」）**：`alarms.json` 写成带版本号的对象 `{"version": 2, "alarms": […]}`。**用户亲手打的「闹钟 / 鬧鐘 / Alarm」是名字，照原样存、照原样显示、不跟界面语言变**。只有此前的纯数组 `[…]` 是旧文件：里面的默认译文是 App 预填的，读的时候一次性当成没起名（`""`）。版本号比当前构建新的文件直接拒读（不猜，免得丢字段后被下一次写盘固化）。

**空列表**：不预置任何闹钟。空列表显示引导，此时「下一次响铃」摘要卡**隐藏**。

**状态胶囊（设计稿新增）**：「已过期」（一次性、日期已过、未响）、「已响」（一次性、已响）、「无重复」（custom 无星期）。胶囊承载终态时，行内说明只写「仅一次」，不重复「已过期」。

**秒表**：计次记录**单圈用时**（相邻两次计次之差），不是累计时间。总时长 ≥ 60 分钟进位到小时格式 `h:mm:ss.cc`。暂停态「计次」按钮禁用但保留占位（布局不跳动）。

**世界时钟**：时区偏移用系统 API 实时计算，**不许写死 GMT**（伦敦夏令时是 GMT+1）。偏移为零显示 `UTC`。英文偏移写成 `+8h`，中文显示 `GMT+8`。

**删除闹钟**：用红色危险样式的确认弹层，不用 `window.confirm` 风格。

### 2.2 原型第五轮评审的 8 个遗留问题在 SwiftUI 里的处理

| 编号 | 问题 | 处理方式 |
|---|---|---|
| V5-1 | 响铃屏关闭后焦点丢失、响铃期间底层未隔离 | 用 SwiftUI `fullScreenCover` / `sheet`，自带焦点隔离与归还。M6 用 VoiceOver 实机验证 |
| V5-2 | 英文「Snooze 9 minutes」按钮折两行 | 用 `minimumScaleFactor(0.8)` 保持单行（DESIGN.md §8） |
| V5-3 | 强调色（填充用）被当作文字色，对比度不达标 | **`MxAccent` 只用于填充/图标；所有橙色文字用 `MxAccentInk`。** 两者不可互换 |
| V5-4 | 「今天已响」与「今天待响」行内文字相同 | 落地状态胶囊（§2.1） |
| V5-5 | 提前模拟响铃的一次性闹钟状态矛盾 | 原型「长按模拟响铃」是测试入口，真实 App 没有。不处理 |
| V5-6 | 停止按钮的蓝色键盘焦点环套在红色按钮上 | SwiftUI 无浏览器默认焦点环。键盘焦点样式单独定义 |
| V5-7 | 删除正在响铃的闹钟后状态悬空 | 先 `stop(id)`，再 `cancel(id)`，最后删本地记录。任何顺序下都不能出现悬空 |
| V5-8 | 贪睡后无后续状态 | 系统倒计时接管，监听 `alarmUpdates` 的 `countdown` 状态，列表显示「贪睡中 · 剩余时间」 |

## 3. 工作方式（必须遵守）

### 3.1 分支与 PR

- 仓库：`git@github.com:Chen-kaiyuan/Mornix.git`，默认分支 `main`
- **每个里程碑一个分支**，命名 `feat/m0-skeleton`、`feat/m1-alarms` … `feat/m6-accessibility`
- **绝对不要直接在 `main` 上提交**
- agent 完成后：提交到自己的分支、推送到远程、**不要自行合并**。合并由协调者审核后执行
- 提交信息用英文，祈使句，一行摘要 + 必要时正文说明

### 3.2 每个里程碑的交付标准

1. 代码在**模拟器**上能运行（`xcodebuild build` 对 `iphonesimulator` 成功）
2. 所有单元测试通过（`xcodebuild test`）
3. 写一份 `docs/reports/m<N>-report.md`，包含：做了什么、自评结果、**已知未做的事**、截图路径
4. **自评不能只验证「改的点」**。要按下面的矩阵做全量扫描，循环到一轮没有新问题才算完成
5. **报告里的任何一格数字，在对应的日志文件存在之前只允许写占位符或「未跑」——Summary 表也不例外。** 每个数字都要能指向一份日志；没跑的设备写「未跑」，不预填、不照抄另一台设备的行。「将要做的」不写成「Done」。（2026-12-20 M7：一份报告的 Summary 预填了未跑设备的通过数字，证据表却还是占位符，两处出自同一人。）
6. **报告与仓库状态对读**：写了「已提交」就要有 sha；协调者审核时先看 `git status` 与最后一次日志，再读报告。

### 3.3 自评矩阵（负责人定下的硬规矩）

这个规矩来自原型阶段：每轮修复都因为「只验证改动的点」而引出新问题，前后五轮。App 阶段必须避免重演。

- **维度**：页面 × 语言（zh-Hans / zh-Hant / en）× 时间制式（12h/24h）× 主题（浅/深）× 宽度（iPhone SE 320 / 标准 393 / Pro Max 440）
- **必须覆盖的已知高风险组合**：英文 + 12 小时制（最宽）；长城市名（San Francisco）；中文 12 小时制（含「上午/下午」字符）
- **断言要查计算后的实际布局**（是否截断、是否溢出、触控目标 ≥ 44×44、对比度），不能只查「用了哪个样式名」
- 发现的问题**一轮全修**，修完重跑整个矩阵。不允许「修一个、漏一个」
- 测试脚本自身产生的误报要逐条分类说明（测试数据选错 / 选择器错 / 断言逻辑反），**不允许为了让测试通过而改产品代码**
- **量的正好是最小值时，比较要留舍入余量**（12-24 M10-B，断言逻辑错的一例）：XCUITest 报的 frame 是浮点。一个正好 44pt 的行，在 18 Pro（3× 屏）上读回来是 `43.99999999999994`，在 SE（2× 屏）上读回来是 `44.0`；`>= 44` 在 SE 三轮全过、在 18 Pro 第一轮就倒。真实缩水会是整点级（少 1pt 以上），所以写成 `>= 44 - 0.5`——放掉舍入噪声，不放掉缩水。远大于阈值的元素（宽 311pt 的行比 44）不受影响，不必都加。**SE 过了不代表 18 Pro 会过**：两台从零全量都要跑，这正是原因之一。

### 3.4 设计规范的权威来源

**`DESIGN.md` 是唯一视觉依据。** 路径见第 4 节。要点：

- 颜色令牌 `--mx-*` 与 Asset Catalog 的 `Mx*` color set 一一对应，每个都要有浅色和深色两套
- 时间数字：**Light（300）字重 + 等宽数字 + 负字距**
- 卡片：**零描边、零阴影**，靠表面色比底色更白来分层
- 触控目标 ≥ 44×44
- 所有文字对比度 ≥ 4.5:1
- 间距基数 4；页面左右边距 20（窄屏 16）；卡片圆角 20；按钮圆角 14
- 改任何颜色或字号后必须重跑对比度校验

### 3.5 技术约束

- 本机：macOS 27.3、Xcode 27.3、Swift 6.4.4、iOS 27.3 SDK 与模拟器
- **没有** Homebrew、xcodegen、Tuist。工程文件（`.xcodeproj/project.pbxproj`）是纯文本，可以手写或用脚本生成，生成后必须用 `xcodebuild` 验证能构建
- 已有的可运行参考工程：`/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/XcodeSmokeTest/XcodeSmokeTest.xcodeproj`（单 target 的最小 SwiftUI 工程，可参考它的 pbxproj 结构）
- 模拟器：`xcrun simctl list devices` 查看。构建用 `-destination 'platform=iOS Simulator,name=<设备名>'`
- 模拟器 SDK 里有 AlarmKit，可以编译。但响铃、锁屏、静音突破**只能在真机验证**
- 不要引入第三方依赖（首版零第三方包）

## 4. 参考文件位置

全部在负责人的工作区，**只读，不要修改**：

| 文件 | 路径 | 用途 |
|---|---|---|
| **DESIGN.md**（视觉唯一依据） | `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/DESIGN.md` | 颜色令牌、字阶、组件样式、布局、Do's/Don'ts |
| 设计稿（可交互） | `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/Mornix-Design-v1.html` | 每个页面的视觉参照；含状态胶囊、时间滚轮、秒表百分秒的实现 |
| 原型 v5（行为基线） | `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/Mornix-Prototype-v5.html` | 业务逻辑的权威来源：`nextOccurrence`、`repeatText`、`saveAlarm`、`toggleAlarm` 等函数 |
| 开发方案 | `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/Mornix-开发方案.md` | 完整方案、风险清单、决策依据 |
| 设计稿截图 | `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/design-v1-shots/` | 各页面各状态的静态截图，可对照 |

设计稿里的函数名与行号（`Mornix-Design-v1.html`）：`nextOccurrence` 450、`newOneTimeTargetDate` 470、`markAlarmRung` 486、`renderRing` 499、`repeatText` 525、`renderNextAlarmSummary` 550、`toggleAlarm` 572、`saveAlarm` 603、`offsetLabel` 646、`alarmMetaText` 816、`alarmPill` 822、`stopwatchHTML` 832。城市目录 `catalog` 在 402 行。

## 5. 里程碑：M0 ～ M12

每个里程碑的「验收标准」就是 PR 描述里要逐条回答的清单。M9、M10 没有独立小节：它们的规则写在了别处——**M10** 在 §2.1（搜 `M10-A` / `M10-B`），**M9** 在 §2 的决策表里（搜 `M9-`）；取舍经过写在各自合并的 PR 里。

### M0 — 工程骨架与设计令牌（分支 `feat/m0-skeleton`）

**任务**
1. 在仓库根目录创建 `Mornix.xcodeproj`，含两个 target：`Mornix`（App）和 `MornixWidgets`（Widget Extension，先放最小实现）
2. 部署目标 iOS 26.0；App 的 `Info.plist` 含 `NSAlarmKitUsageDescription`（中英文案）；Bundle ID 是 `xyz.mornix.app` 与 `xyz.mornix.app.widgets`（2026-12-25 定，不再是占位；来自开发者自己的域名 `mornix.xyz` 的反写，末段 `app` 留给同域名下的其它产品；App Store Connect 的记录按它建，事后改不了）
3. 新建 `Mornix/DesignSystem/`：把 `DESIGN.md` §2 的每个 `--mx-*` 令牌做成 Asset Catalog 里的 color set（浅色 + 深色），把 §3 的字阶做成 `MxFont`（SwiftUI `Font` 扩展），把 §5 的间距做成 `MxSpacing`
4. App 入口 + 四个 Tab（闹钟 / 世界时钟 / 秒表 / 设置），每页只有页面标题和空内容
5. 底部广告位占位条（高 60，左右 16，距标签栏 8），受编译开关 `ENABLE_ADS` 控制；设置页不放
6. 工程结构按下面的目录划分建好空文件夹

**目录结构**（M0 建好，后续里程碑往里填）
```
Mornix/
  App/            入口、Tab 容器、全局环境
  DesignSystem/   令牌
  Features/
    Alarms/  AlarmEditor/  Ringing/  WorldClock/  Stopwatch/  Settings/
  Core/
    Models/  Scheduling/  AlarmKit/  Persistence/
  Intents/       停止、贪睡的 LiveActivityIntent
  Resources/     本地化字符串、Assets、城市目录
MornixWidgets/   Widget Extension
MornixTests/     单元测试
docs/reports/    每个里程碑的自评报告
```

**验收**
- [ ] `xcodebuild build` 模拟器构建成功（App 和 Widget 两个 target 都成功）
- [ ] 模拟器上能运行，四个 Tab 可切换
- [ ] 每个 `--mx-*` 令牌都有对应 color set，且浅色/深色色值与 `DESIGN.md` **逐一比对一致**（写一个测试脚本或单元测试做比对，不要目测）
- [ ] `MxFont` 的每个字阶字号、字重与 `DESIGN.md` §3 一致
- [ ] iPhone SE（320）/ 标准（393）/ Pro Max（440）三种宽度下，标签栏和广告位占位的位置一致、不重叠
- [ ] `ENABLE_ADS` 关闭时占位条消失且布局不留空洞
- [ ] 浅色/深色切换时页面底色、卡片色、文字色正确
- [ ] 有 `docs/reports/m0-report.md`

### M1 — 闹钟列表与编辑器（分支 `feat/m1-alarms`）

**任务**
1. `AlarmRecord` 模型（字段见 §2.1）+ SwiftData 或 JSON 文件持久化
2. 闹钟页：空列表引导、摘要卡「下一次响铃」（时间 + 倒计时 + 标签）、列表行（时间、标签、状态胶囊、行内说明、开关）、行按时间排序
3. 编辑器（底部弹层）：三列时间滚轮（时/分/AM-PM；AM-PM 列不循环）、标签输入、重复选择（五种预设）、7 个星期胶囊（仅 `custom` 时显示）、贪睡开关、铃声选择、保存/取消
4. 删除闹钟（红色危险确认弹层）
5. 一次性闹钟「设为明天 / 重新选」确认
6. `NextOccurrenceCalculator`：把 §2.1 的全部规则移植成纯 Swift 函数
7. 设置页：语言（跟随系统/简体中文/繁體中文/English）、时间制式（跟随系统/12/24）、外观（跟随系统/浅/深）、默认贪睡时长

**验收**
- [ ] `nextOccurrence`、`repeatText`、一次性日期确认、`rangAt` 语义全部有单元测试覆盖，用例包括：已过期、已响、关闭、无星期、跨日、跨周、编辑不改写开关
- [ ] zh/en × 12/24h × 浅/深 × 三种宽度，闹钟页和编辑器无截断、无溢出、触控目标 ≥ 44×44
- [ ] 新建默认时间是下一个整点（在上午和下午各测一次）
- [ ] 三种不能开启的闹钟，开启时开关不翻转且有提示
- [ ] 删除一个闹钟后列表与摘要卡同步更新
- [ ] `docs/reports/m1-report.md`

**注意**：M1 阶段闹钟不会真的响，摘要卡的「下一次响铃」是纯计算值。这是预期的。

### M2 — AlarmKit 接入（分支 `feat/m2-alarmkit`）

**任务**
1. 权限：请求、四种状态展示（未决定/已拒绝/已授权/需去系统设置）。设置页显示权限状态
2. `AlarmScheduler`：所有 AlarmKit 调用集中在这一个文件。增删改闹钟 → 先写本地 → 再同步系统；失败回滚本地并提示
3. `MornixAlarmMetadata`（实现 `AlarmMetadata`）
4. 停止、贪睡两个 `LiveActivityIntent`
5. Widget Extension 的 Live Activity：倒计时界面（锁屏、灵动岛、待机三种形态）+ 暂停/继续
6. App 内「夜幕响铃」页（仅 App 在前台响铃时显示）
7. 监听 `alarmUpdates`，同步 `alerting` / `countdown` / `paused` 状态到本地
8. 一次性闹钟响后 `rangAt` + 自动关闭
9. 处理 `maximumLimitReached`

**AlarmKit 事实速查**（已从 SDK 接口文件和苹果文档核实）
- `AlarmManager.shared.schedule(id: UUID, configuration: AlarmConfiguration)`，`async throws`
- `AlarmManager.AlarmConfiguration(countdownDuration:schedule:attributes:stopIntent:secondaryIntent:sound:)`
- `Alarm.Schedule`：`.fixed(Date)` 或 `.relative(.init(time: .init(hour:minute:), repeats:))`；`repeats` 只有 `.never` 和 `.weekly([Locale.Weekday])`
  - 「仅一次」→ `.relative(..., repeats: .never)`；「每天/工作日/周末/自定义」→ `.weekly([...])`
- `Alarm.CountdownDuration(preAlert: TimeInterval?, postAlert: TimeInterval?)`；贪睡时长 = `postAlert`
- `AlarmPresentation.Alert(title:secondaryButton:secondaryButtonBehavior:)`（iOS 26.1+ 的新初始化方法；带 `stopButton` 的旧写法在 26.1 弃用）。`secondaryButtonBehavior: .countdown` = 贪睡
- `AlarmPresentation.Countdown(title:pauseButton:)`、`AlarmPresentation.Paused(title:resumeButton:)`
- `AlarmAttributes(presentation:metadata:tintColor:)`
- `AlarmManager.shared`：`cancel(id:)`、`stop(id:)`、`pause(id:)`、`resume(id:)`、`alarms`、`alarmUpdates`（`AsyncSequence<[Alarm], Never>`）、`authorizationState`、`requestAuthorization()`
- `Alarm.State`：`scheduled` / `countdown` / `paused` / `alerting`
- `AlarmManager.AlarmError.maximumLimitReached`
- 主题色用 `MxAccent`（浅色）/ 深色亮橙；系统响铃界面的按钮文字用 `LocalizedStringResource`，走本地化

**验收**
- [ ] 模拟器构建成功；权限流程（用模拟器能跑的部分）正确；调度代码对五种重复类型都生成正确的 `Alarm.Schedule`（单元测试）
- [ ] 删除/关闭闹钟时调用 `cancel`；删除响铃中闹钟先 `stop` 再 `cancel`
- [ ] **真机验收（待开发者账号，模拟器无法完成）**：仅一次（今天/明天）、每天、工作日、周末、自定义；前台/后台/锁屏响铃；静音开关打开；专注模式开启；贪睡一轮与多轮；响铃时杀掉 App；重启后闹钟仍在；改时区后重复闹钟按本地时间响。每项录屏留档
- [ ] `docs/reports/m2-report.md`，**必须写明「真机验收未做」**

### M3 — 世界时钟与秒表（分支 `feat/m3-clock-stopwatch`）

**任务**
1. 城市目录扩充到约 40 个：覆盖六个首发国家的主要城市 + 全球常用城市。每个城市含 `tz`（IANA 标识）、中文名、英文名、中英国家名、搜索别名。默认显示 4 个（北京、伦敦、纽约、悉尼）
2. 世界时钟页：城市行（城市名、国家 · 日期、时间、时区偏移）、按时间排序、添加城市（搜索、去重、空结果提示）、删除
3. 秒表页：`ContinuousClock` 驱动；启动/暂停/继续/重置；计次（单圈用时 + 累计）；≥ 60 分钟进位小时格式；百分秒用 `MxAccentInk` 着色（文字色，对比度 5.41/9.14）

**验收**
- [ ] 时区偏移用 `TimeZone` 实时计算；单元测试覆盖：伦敦冬季 GMT+0 → 显示 `UTC`、伦敦夏季 GMT+1；纽约夏/冬季不同偏移
- [ ] 每个城市 × zh/en × 12/24h × 浅/深 × 三种宽度，无截断、无溢出、行高一致。**San Francisco + 英文 + 12h 必须单独验证**
  - **行高一致的一处例外（用户 2026-12-20 决定）**：城市名允许换行到第二行，取代过去的单行截断。中文 12h 的「布宜诺斯艾利斯」是 800 个采样行里唯一一个名字宽于文字列的，换行后该行 84.5pt、单行行 79.5pt（两行 17pt 名字 + 2pt 间距 + 一行 13.5pt 描述 = 56.5pt，高于 51.5pt 的时间列）。`WorldClockTests.longNameWrapsOntoASecondLine` 断言这两个真实值。行高一致与允许换行在几何上不能同时成立，此处以「不截断」优先。
- [ ] 中文 12 小时制含「上午/下午」字符时行高与其它组合一致
- [ ] 秒表计次：0:30、0:45、1:40 处计次，单圈应为 30s / 15s / 55s
- [ ] 秒表总时长 ≥ 60 分钟显示小时格式
- [ ] 暂停态「计次」禁用但占位，按钮位置不跳动
- [ ] `docs/reports/m3-report.md`

### M4 — 分享（分支 `feat/m4-share`）

**任务**
1. 设置页「分享 Mornix」：`ShareLink` 分享 App Store 链接（首版用一个占位常量，上架后替换）
2. 世界时钟「分享时间对照」：`ImageRenderer` 生成 PNG 卡片
3. 秒表「分享成绩」：PNG 成绩卡（总时长 + 计次列表）
4. 卡片预览 + 复制文本

**验收**
- [ ] 三种卡片在 zh/en × 浅/深下渲染完整，无截断、对比度 ≥ 4.5:1
- [ ] 30 圈计次的成绩卡可滚动、不溢出
- [ ] 卡片内无广告、无追踪、不含私人闹钟标签
- [ ] 品牌字「MORNIX」用 `MxAccentInk`，字距 2
- [ ] `docs/reports/m4-report.md`

### M5 — 广告位（分支 `feat/m5-ad-placeholder`）

M0 已做占位条。本里程碑把它做完整。

**任务**
1. 广告位只出现在闹钟、世界时钟、秒表三页；设置页、编辑器、权限引导、响铃流程**都没有**
2. 广告位带「广告 / Ad」标识，底色用 `MxAd`（比卡片灰一档）
3. `ENABLE_ADS` 开关：关闭时占位条整体收起，标签栏位置不变（标签栏始终贴底）
4. 预留 `AdBannerView` 作为将来接 SDK 的唯一入口，接口注释写清

**验收**
- [ ] 开/关两种构建下，三页底部内容与标签栏坐标一致（标签栏贴底不变）
- [ ] 设置页、编辑器、响铃页在任何状态下都不出现广告位
- [ ] 广告标识文字对比度 ≥ 4.5:1
- [ ] `docs/reports/m5-report.md`

### M6 — 无障碍、双语、深色、Dynamic Type、横屏（分支 `feat/m6-accessibility`）

**任务**
1. 所有可交互元素有可访问名称与角色；开关的可访问标签是「开关 + 闹钟名」（中立表述，不是「启用 X」）
2. 弹层的 VoiceOver 焦点：打开时落在弹层内，关闭后回到触发元素
3. Reduce Motion：滚轮、弹层、数字跳动改为淡入淡出，时长减半
4. Dynamic Type：时间数字类（`display-*`）缩放上限 1.5×；`body` 及以下完全跟随；滚轮不缩放
5. 横屏：**仅响铃页**适配（时间左、按钮右横排）；其余页面锁竖屏
6. 全部字符串走本地化表；中英文案逐条校对（中文里数字/英文两侧留半角空格，如「贪睡 9 分钟」）

**验收**
- [ ] Accessibility Inspector 零警告（全部页面）
- [ ] VoiceOver 走完「新建闹钟 → 保存 → 开关 → 删除」流程，焦点顺序正确、无遗漏元素
- [ ] Dynamic Type 从默认到 1.5× 每一档，全部页面无截断；超过 1.5× 时间数字保持固定
- [ ] 开启 Reduce Motion 后无位移动画
- [ ] 响铃页横屏布局正确；其它页面横屏时不旋转
- [ ] 全部矩阵（页面 × zh/en × 12/24h × 浅/深 × 三宽度）扫描通过
- [ ] `docs/reports/m6-report.md`

### M7 — 隐私清单、城市描述分隔符、布局修复（分支 `feat/m7-foundation`、`feat/m7-layout`，合并于 PR #9）

**已合并，2026-12-21。** 本节是事后补记：M7 由协调者口头定义、两组 agent 并行完成，这里记录它实际交付了什么，
以便后续里程碑引用。被测提交 `31a182e`；细节在 `docs/reports/m7a-report.md`、`m7b-report.md`（末尾「Coordinator's merge note」）。

**任务（A 组，foundation）**
1. `PrivacyInfo.xcprivacy` 隐私清单（App 不收集数据；声明的 Required Reason API 按实际用到的填）
2. 世界时钟描述行的「·」与国家名用不换行空格相连，不能出现「·」单独起一行
3. `BlockedToggleUITests`：权限被拒时开关的行为（4 条）

**任务（B 组，layout）**
1. 城市名允许折成两行（`CityRowView.nameWraps(_:)`），不再用省略号截断七字中文城市名
2. 分享预览的操作按钮离开底部安全区（SE：647.51 → 614.96，安全区线 633）
3. 删除确认对话框：内容可滚动、按钮固定在底部、整体高度不超过屏幕 − 2×24pt；默认字号下像素不变
4. `DESIGN.md` 第 172 行 `night-3` → `night-ink`（1.69:1 不达标）
5. 编辑器 footer 离开底部安全区（SE：655.0 → 621.0）

**验收（全部已满足，证据见报告）**
- [x] 合并树两设备全量：SE / 18 Pro 各 262 单元 + 81 UI，0 源码警告，0 重启
- [x] `SAFE_AREA_EXEMPT` 删除 `editor` / `share` / `confirm`，两设备上实测无安全区墨迹；`city-picker` 保留（删掉则 20/20 失败）
- [x] 截图矩阵入库 `docs/reports/m7b-screenshots/`（160 张，两设备）
- [x] **已知问题（用户裁定：先不修，记录）**：SE + 中文 + 12h + `.accessibility1` + 七字城市名，时间列占卡片 64%，名字显示为「布…」。`DynamicTypeUITests.swift` 中该条宽度断言由 `XCTExpectFailure` 门控（条件 `app.frame.width <= 375 && size.name != "large"`）；修好后它会报「expected failure but none recorded」，届时删标记。长期修法 = 显式计算字号（测卡片宽、测时间固有宽，超 45% 时按比例缩字号）
- [x] `docs/reports/m7a-report.md`、`m7b-report.md`

**遗留到下一个里程碑的小缺陷（不阻塞）**
- `scripts/gen-project.py` 的 `scan_files` 不跳过 `__pycache__` / `.pyc`：在 `scripts/` 下跑过 Python 后重跑生成器，会把字节码塞进 `project.pbxproj`。临时对策 `PYTHONDONTWRITEBYTECODE=1`；修法 = `os.walk` 的 `dirs` 里剔除 `__pycache__`、文件过滤 `.pyc`

### M8 — 上架准备：签名、真机验收、图标、商店素材、提审（分支 `feat/m8-release`）

**状态：草稿 v2（2026-12-21 02:45）。用户已裁定：图标 = 方案 ⑤；隐私政策 = 独立仓库 `mornix-privacy`（Pages 方式 A）；供应地区 = 英国、美国、中国香港、中国台湾、中国澳门。** 联系邮箱与开发者姓名待用户提供。M8 里有几步**需要真实设备或 Apple ID 会话**（插线、在手机上点「信任」、App Store Connect 网页）；Xcode 图形界面里的操作由协调者用电脑操控工具完成（2026-12-21 已实测可用，见下）。每个任务都标了执行者。

**本机事实（2026-12-21 01:40 首查，02:40 实测更新；agent 不要重复探测）**
- Xcode 27.3（27C47）已登录一个**付费的个人开发者账号**（`teamType = Individual`，`isFreeProvisioningTeam = false`）
- **Team 已在 Xcode 的 Signing & Capabilities 里选好**（Mornix target，Debug 与 Release 都是）。选 Team 的同时 Xcode **已自动生成开发证书**：钥匙串里有 1 个有效签名身份 `Apple Development`。团队 ID 另写在 `Mornix.xcodeproj/xcuserdata/Local.xcconfig` 的 `DEVELOPMENT_TEAM`（被 `.gitignore` 排除、永不提交；只对 Debug 生效）。**2026-12-27 起 Release 也有团队 ID，但走另一个文件**：`Config/Release.xcconfig` → `#include? "../Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig"`（同样不入仓；模板 `Config/Local-Release.xcconfig.example`）。Release 不能 include `Local.xcconfig`，因为那个文件里还有 `OTHER_SWIFT_FLAGS = -disable-sandbox`，进商店包就是关沙箱编译。守卫 `scripts/check-release-config.py`：Release 必须解析出团队 ID、且 `OTHER_SWIFT_FLAGS` 里没有 `-disable-sandbox`，两条都过才 exit 0
- **`project.pbxproj` 里不许出现 `DEVELOPMENT_TEAM`**。Xcode 一打开工程就会把 `project.pbxproj` 与 `xcshareddata/xcschemes/Mornix.xcscheme` 整体重写（对象按字母序重排、`LastUpgradeCheck` 改成 2730，并把团队 ID 写进 pbxproj）。**这是 Xcode 的行为，不是谁改的；提交前一律 `git checkout -- Mornix.xcodeproj/project.pbxproj Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme`**。仓库里的 `project.pbxproj` 只能由 `scripts/gen-project.py` 产出
- **命令行签名（2026-12-24 更正）**：12-21 的首查记录说 `xcodebuild -allowProvisioningUpdates` 报 `No Accounts`——**现已不成立**。真机连上并信任后，同一个命令可以签名并装机（12-23 至 12-24 的 `main@509fea5` 打包、`feat/m10-fixes` 的真机 UI 测试都是命令行做的）。Archive / 上传 App Store Connect **2026-12-27 在 Xcode 图形界面里试过一次**（见下「首次 Archive 记录」）。注意：新 worktree 里必须拷 `Mornix.xcodeproj/xcuserdata/Local.xcconfig` **和 `Local-Release.xcconfig`**（团队 ID，未跟踪），否则签名报 `requires a development team`
- **首次 Archive 记录（2026-12-27，1.0 (1)，用户在 Xcode 里亲手点，协调者看截图指引）**——按发生顺序，观测与解释分开写：
  - **观测 ①**：Product → Archive 失败，`Signing for "Mornix" requires a development team`。**解释**：Release 配置没有 base configuration（设计如此，M8 报告 §2），所以 `Local.xcconfig` 里的团队 ID 在 Release 里不生效；Xcode 的 Signing & Capabilities 面板当时显示的 Release 也是「No Configurations Set」。**处理**：用户在 Signing & Capabilities（`All | Release` 切到 Release）里选了 Team → Archive 成功。但这一步会重写 pbxproj（见上一条），事后已 `git checkout --` 还原
  - **观测 ②**：Distribute App → App Store Connect → Upload 被拒：`The app extension has no CFBundleDisplayName`（`MornixWidgets.appex` 的 `Info.plist does not contain a CFBundleDisplayName`）。构建号 1 **没有被消耗**（ASC 没收到）。**解释**：`InfoPlist.xcstrings` 只在 App target 的 Resources 阶段，扩展 target 既没有它也没有 `INFOPLIST_KEY_CFBundleDisplayName`，产出的 appex `Info.plist` 里没有这个键、0 个 `.lproj`。**处理**：生成器把 `InfoPlist.xcstrings` 加进 `SHARED_WITH_WIDGET_FILES`，并给 `MornixWidgets` 设 `INFOPLIST_KEY_CFBundleDisplayName = Mornix`；扩展的名字 = App 的名字（简醒 / 簡醒 / Mornix）。新增单测 `LocalizationTests.widgetExtensionDisplayName` 读构建产物里的 appex（原始 `Info.plist` 里的键 + 三种语言的 `InfoPlist.strings`）
  - **观测 ③**：同一次 Archive 后，Xcode 把两张字符串表改了：`Localizable.xcstrings` 170 → 179 键、其中 169 个被标 `extractionState: stale`，新增的 9 个键是 `%@%@%@`、`%@%@%@%@%@`、`0`、`1`、`Alarm`、`Pause`、`Resume`、`Snooze`、`Stop`；`InfoPlist.xcstrings` 2 → 3 键（多了 `CFBundleName`）。**解释**：`SWIFT_EMIT_LOC_STRINGS = YES`（8 处）让构建时的字符串提取扫了这两张表，而这两张表是生成器管的、App 里 0 处 `String(localized:)` / `NSLocalizedString`。**处理**：生成器把它改成 `NO`；两张表已 `git checkout --` 还原
  - **观测 ④**：Archive 之后 Issue Navigator 里，GoogleMobileAds 13.13.0 / UserMessagingPlatform 3.1.0 报缺 dSYM。查了那份 archive：`dSYMs/` 里只有 `Mornix.app.dSYM` 和 `MornixWidgets.appex.dSYM`，两个 Google 框架的 dSYM 确实不在。**解释**：这两个是二进制 XCFramework，包里本来就不带 dSYM。**不处理，记一笔**；上传不依赖它
  - **上传入口**：Distribute App → **App Store Connect** → Upload。构建号仍用 **(1.0, 1)**
- **已连接过真机**（2026-12-24 更正）：iPhone 15 Pro `00008130-0011386A36F0001C`，iOS 26.6.1，12-23 起多次连接。真机 UI 测试用 `-destination 'platform=iOS,id=<UDID>' -allowProvisioningUpdates`。**取证模板**：`/usr/bin/log` 在沙箱被封，让 App 自己把过程写进 `NSTemporaryDirectory()/<name>.txt`（`MXProbe`，仅隔离副本，不入 PR），再 `devicectl device copy from --domain-type appDataContainer --domain-identifier xyz.mornix.app` 拉出；`copy to` 可写回（还原用户数据用）。**用户的 `alarms.json` 改动前必备份、改后必还原并核 sha256**

**任务**

*阶段 A — 工程准备（agent 做；不依赖真机，可先做）*
1. 修 `gen-project.py`：`scan_files` 跳过 `__pycache__` 与 `.pyc`（M7 遗留；跑生成器时加 `PYTHONDONTWRITEBYTECODE=1`）
2. `Config/Local.xcconfig.example` 的说法对齐实测：注释里写明「Xcode 里选 Team 会重写 pbxproj，提交前要还原」；~~若要 Release 也有团队 ID，评估 `Config/Release.xcconfig` + 同一个本地 include 是否可行，**结论写进报告，可行才做**~~ **已做（2026-12-27）**：不能是「同一个」include——`Local.xcconfig` 里还有 `-disable-sandbox`。做法是独立的 `Config/Release.xcconfig` + 只放团队 ID 的 `Local-Release.xcconfig` + 守卫脚本，见上面「本机事实」
3. App 内「设置 → 隐私政策」链接与备案编号展示位（App Store 审核要求 App 内可访问隐私政策；备案编号为大陆上架用，先留空字符串 + 本地化键，空则不显示该行）。位置：`SettingsView.swift` 权限组里「分享简醒」行之后，样式沿用现有行（`MxSettingsDivider` 分隔，accessibility identifier `mx.settings.privacy`）。URL 指向 `https://chen-kaiyuan.github.io/mornix-privacy/`，用 `MxLinks` 统一管理
4. ~~替换 `ShareCard.swift:9` 的 App Store 占位链接 `id000000000`~~ **已完成（2026-12-25）**：App Store Connect 记录已建（初始名称 `Mornix`、主要语言英语（美国）、SKU `xyz.mornix.app`、**Apple ID `6852063388`**），`MxLinks.appStore` = `https://apps.apple.com/app/id6852063388`；链接要等 App 上架后才能打开。阶段 A 时只把它收进 `MxLinks.appStore` 一处
5. 写一个 `scripts/capture-store-shots.sh`，只拍商店需要的组合（复用各矩阵脚本的启动参数）
6. **App 图标落到 `AppIcon.appiconset`**：**方案 ④「表盘 + 太阳」（用户 2026-12-21 改选，替换原方案 ⑤「珊瑚底 6:30」）**。深夜蓝底、白色表盘环、两根带橙色端头的指针、轴心白点、压在环底的橙色半圆太阳、盘内橙色光晕。**用户裁定「照概念图原样做」：图标像素 = 概念图像素，不重绘、不用 `DESIGN.md` 令牌色替代、不改底色。** 单尺寸 1024×1024 RGB PNG（无 alpha、无元数据；Xcode 27 自动生成其余尺寸）；按 `Contents.json` 现有格式登记。`scripts/gen-app-icon.py --source <concept-4.png>` 做的是「校验 + 剥离元数据 + 落盘」，并核对环 / 太阳 / 指针端头 / 轴心的位置与概念图测量值一致（容差 1%），拦错图、拦缩放图；产物逐字节可复现（md5 `9ce3a4e6e9ebde52b6f8d5bd1fc47c47`）

*阶段 B — 真机与签名（用户插线 + 协调者操作 Xcode）*
7. **用户**：数据线连接 iPhone → 手机上点「信任」并输锁屏密码 → 告诉协调者。之后协调者用电脑操控工具在 Xcode 里：把运行目标切到该设备 → 签名页点 Try Again → 两条黄色警告消失、Status 变绿。首次运行会在开发者账号里登记这台设备
8. **M2 真机验收 15 项**（清单见 §M2；每项录屏留档到 `docs/reports/m8-device-acceptance/`，文件名 `NN-<项目>.mov`）：仅一次（今天/明天）、每天、工作日、周末、自定义；前台/后台/锁屏响铃；静音开关；专注模式；贪睡一轮与多轮；响铃时杀掉 App；重启后闹钟仍在；改时区后重复闹钟按本地时间响。**需要人在手机旁操作**，由用户执行、协调者记录
9. 真机 VoiceOver：走完「新建闹钟 → 保存 → 开关 → 删除」，录屏（用户执行）
10. Accessibility Inspector 跑全部页面，零警告（截图）——协调者可用电脑操控工具操作 Xcode 完成

*阶段 C — 商店素材*
11. 商店截图（简中 + 英文），来源 = 阶段 A 第 5 项的脚本。**Apple 2026 规格只要求一档：iPhone with Dynamic Island (medium display)，接受 1179×2556 或 1206×2622 竖屏**（iPhone 18 Pro 模拟器的截图正好是 1206×2622）。6.9" 大屏档（1320×2868）可选，不传时 App Store Connect 自动缩放。截图不得含 alpha 通道。规格原文：https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
12. 文案（简中 + 英文）：名称（简醒 / Mornix）、副标题、描述、关键词、推广文本、支持 URL、隐私政策 URL、营销 URL（可空）
13. 隐私政策页：**独立公开仓库 `Chen-kaiyuan/mornix-privacy` + GitHub Pages（用户 2026-12-21 选 A）**；`index.html` 已写好（中英双语、自包含），**6 个 `{{...}}` 占位符待填**（生效日期 / 开发者姓名 / 联系邮箱 × 中英）。**占位符清零之前不要开 Pages**。草稿在工作区 `Mornix-隐私政策-草稿.md`

*阶段 D — 提审（用户在 Xcode 与 App Store Connect 里做；Xcode 内步骤协调者可代操）*
14. Product → Archive → Organizer → Distribute App → App Store Connect → Upload。（12-27 只走到 Upload 被拒这一步；之后的 TestFlight 处理、内部测试怎么开，**没做过，下轮补记**）
15. App Store Connect：新建 App、填 Bundle ID、年龄分级（4+）、隐私问卷（不收集数据）、价格（免费）、**供应地区**：英国、美国、中国香港、中国台湾、中国澳门（用户 2026-12-21 裁定；中国大陆等备案号）。语言仅简中 + 英文
16. 上传截图与文案 → 提交审核

**验收**
- [x] 阶段 A 合并树两设备全量：SE / 18 Pro 各 **265 单元 + 83 UI**（M7 基线 262 / 81，+3 单元 +2 UI 均为阶段 A 新增的隐私政策测试），0 警告，0 重启；生成器重跑零改动；`project.pbxproj` 里 `DEVELOPMENT_TEAM` 0 命中。（2026-12-21 协调者在 `09020a7` 上亲跑；此前 agent 两轮同数字。）
- [x] **`AlarmAuthorizationTests.streamUpdates` 已修稳**（`09020a7`）：自 M2 起它在全量并行跑时随机失败（M4–M7 各报告均有案，每轮审核都要多跑一遍证明是旧问题）。根因是测试用「墙钟轮询 5 秒」等一次 `@MainActor` 异步写入，机器忙时主执行器排队超过 5 秒（实测 6.4–7.4 秒）。现改为 `withObservationTracking` 事件回调 + 60 秒兜底（`MornixTests/AlarmAuthorizationTests.swift` 的 `armNextWrite`），**产品代码未动**。新基线：两台全量必须 `265 passed` / `Executed 83, with 0 failures`，**不再接受「已知偶发」**。
- [ ] **待修（用户 2026-12-21 裁定：稍后处理，不阻塞繁体分支合并）**：`ShareUITests.testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed` 在 SE 全量（M8-C1 分支 `fff3c49`，第 85/91 条位置）失败 1 次，`ShareUITests.swift:45` 等「系统分享面板关闭」5 秒超时；同一台 SE 单独重跑 16 次（3 次单跑 + 10 次 `-test-iterations` + 整套 3 轮）全过，18 Pro 全量过。该测试走英文界面，本分支未改 `ShareUITests.swift` 与分享产品代码。系统面板在独立进程里，5 秒窗口偏紧。修法 = 放宽到 15 秒 + 关闭点按重试，只改测试；修前另开分支，修后从本条移除。
- [ ] **新记一条偶发（2026-12-27，Archive 修复分支，未修）**：`ShareUITests.testWorldClockShareOpensThePreviewAndCopyTextShowsTheToast` 在 SE 全量失败 1 次（542 条里的第 1 条失败；`ShareUITests.swift:158`，`element(app, "mx.toast").label` 取不到）。**同一轮 18 Pro 全量过**；SE 上用同一份构建 `-test-iterations 10` 单独重跑 **10/10 过**。**观测**：日志时间线里 copy 按钮 t=12.07s 点下，`waitFor` 在 t=14.70s 确认 `mx.toast` 存在，下一行的新查询在 15.03 / 16.26 / 17.39s 三次重试都找不到。**解释（未证实）**：toast 存活 2.5 秒（`ToastCenter.duration`），`waitFor` 返回的就是它确认过的那个元素，但 158 行重新发了一次查询，慢机上确认时 toast 已临近消失。该分支没碰 `Toast.swift` / `ShareUITests.swift` / 分享与世界时钟代码，`Localizable.xcstrings` 跑前跑后 md5 相同。**修法（未做）**：158 行直接用 `waitFor` 的返回值取 `label`，不再发新查询；只改测试，走单独的规则 → 测试 → 突变流程。修后从本条移除。在那之前，SE 全量的验收口径是「542 条、最多这 1 条失败」，18 Pro 是 542 = 541 / 0 / 1 / 0
- [ ] 阶段 B 第 7 项截图：Mornix 与 MornixWidgets 两个 target 签名状态绿色、无黄色警告
- [ ] M2 真机验收 15 项，每项有录屏；任何一项失败 → 记入报告，**不合并**
- [ ] 真机 VoiceOver 录屏；Accessibility Inspector 零警告截图
- [x] `AppIcon.appiconset` 里有 1024 图（方案 ④，RGB 无 alpha 无元数据）；重跑图标脚本后产物逐字节不变（md5 `9ce3a4e6…` 两次一致）；与概念图逐像素零差（2026-12-21 核实）。**主屏幕 / 设置页 / 搜索页三处目检（深浅背景各一）待真机装上后做**
- [ ] 商店截图：必需档（1206×2622）× 两语言，每张实测像素尺寸相符、无 alpha 通道、无截断、无占位符；6.9" 可选档有则注明、无则写「未拍」
- [ ] 文案：中英文各一份，无「TODO」、无占位 URL
- [ ] 设置页有「隐私政策」行（identifier `mx.settings.privacy`），点开是隐私政策页；`mornix-privacy/index.html` 里 `{{` 0 命中；隐私政策 URL 可公开访问（无痕窗口验证），App 内与商店页都能点进去
- [ ] TestFlight 构建可安装到真机并运行
- [ ] `docs/reports/m8-report.md`，**必须写明「提审结果：已提交 / 被拒（原因）/ 未提交」**

**明确不在 M8 里**
- AdMob 接入（首版不接，M5 的占位条保留）——**2026-12-24 用户裁定改掉，已由 M11 做掉，见下面的 M11**
- 中国大陆上架（等备案号，另开里程碑）
- 自定义铃声、睡眠监测（二期）
- 修已知问题 Defect 1（用户裁定记录不修；若要修，另开分支）

### M11 — 接入 Google Mobile Ads SDK（分支 `feat/m11-admob`）

M5 留下的占位条换成真的横幅。用户 2026-12-24 裁定「本期接入广告」（§2 决策 5）。**只做底部横幅、只在闹钟 / 世界时钟 / 秒表三页**，这一点和 M5 一样，没变。

**任务（做成了什么）**
1. **依赖**：Swift Package，`gen-project.py` 里的 `PACKAGE_REFERENCES` / `RESOLVED_PINS` 产出包引用和 `Package.resolved`（不入仓的 `project.xcworkspace/` 下）。两个包：`swift-package-manager-google-mobile-ads` **13.13.0**（GMA）、`swift-package-manager-google-user-messaging-platform` **3.1.0**（UMP）。**Swift 的 import 不传递**：测试里用到 SDK 类型（`BannerView`）的文件要自己 `import GoogleMobileAds`，`@testable import Mornix` 拿不到。
2. **`Info.plist`**：`GADApplicationIdentifier`（没有它 SDK 启动即报错、不出广告）+ `SKAdNetworkItems` **50 条**（来源 `developers.google.com/admob/ios/3p-skadnetworks`，2026-01-30 更新版；手抄时 Smadex 那条抄错过一个字母——正确是 `pppxm28t8ap`，三个 p——改的时候**按官方顺序整表重写并逐条比对**）。App 自己的 `PrivacyInfo.xcprivacy` 没动：不跟踪、收集 0 类、只用 UserDefaults。
3. **`MxAdClient`**（`DesignSystem/MxAdClient.swift`）：`@MainActor` 单例。按 UMP 的顺序走：`MobileAds.shared.start()` → `requestConsentInfoUpdate`（每次启动都要，状态会在 App 不在前台时变）→ 读 `canRequestAds` → `loadAndPresentIfRequired`（需要表单才弹，否则什么都不做）→ 再读 `canRequestAds`；`privacyOptionsRequirementStatus == .required` 决定设置页有没有「隐私选项」行（`presentPrivacyOptionsForm`，可撤回同意）。UMP 出错（比如离线）时 `canRequestAds` 保持原值。
4. **`MxAdUnit`**：三页各一个正式广告单元（AdMob 2026-12-24 建，「方案 A」）。**`useLive = false`**——Debug 和 Release 现在都请求 Google 的**样例**单元；等 App 上架、AdMob 关联商店并审核通过后，改成 `true` 才切到正式单元（改一张表，不碰调用点）。
5. **`AdBannerView`**：真 `BannerView`；**没广告 / 还不能请求 = 高度 0，不留洞**（产品规则：横幅来之前页面不预留空白）。加载状态是每个视图自己的 `@State`。`MxPageScaffold` 的 `showsAd: Bool` 换成 `adPage: MxAdUnit.Page?`（设置页传 `nil`）。
6. **编译开关** `MX_ADS`（1 = 开，默认；0 = 关）映射到 `SWIFT_ACTIVE_COMPILATION_CONDITIONS` 里的 `ENABLE_ADS`。关广告构建里**测试同名同数**：用到 SDK 类型的辅助函数整段进 `#if ENABLE_ADS`，广告用例显示 skip 而不是空跑通过。
7. **测试 / 截图不弹同意表单**：Debug 构建里带**任一** `-mx*` 启动参数就不启动广告 SDK（`MornixApp.noAds(in:)`：`-mx` + **大写字母**；`-AppleLanguages` / `-mxtab` / `-MXTab` 都不算）。纯函数、`nonisolated`，有单元测试。`-mxNoAds` 显式开关保留，已被这条规则覆盖。
8. **本地化**：`settings.privacyOptions`（三语），键数 152 → **153**。
9. **上架身份（同一天定，已登记，改不了）**：Bundle ID `xyz.mornix.app`（§3.5 第 2 条）；App Store Connect 记录 Apple ID `6852063388`，`MxLinks.appStore` 已换成真值（见上面 M8 的第 4 条）。

**验收**（2026-12-25，全部通过；数字与日志路径见 `docs/reports/m11-report.md`）
- [x] 开广告构建，两台从零全量通过 —— **2026-12-26 补突变 D 测试缝后重跑**：18 Pro **523 = 522 过 / 0 败 / 1 预期失败**；SE **523 = 521 过 / 0 败 / 2 预期失败**（比 12-25 各多 1 条 = 新测试 `AdBannerTests.consentGate`）。预期失败都是 `main` 自带的已知问题（SE 多的一条是 375pt 上的 M7 缺陷 1）。编译诊断：1 警告（`AdBannerView.swift:206` 弃用，用户知情）/ 0 错误；崩溃 / 重启 / `.ips` / `sandbox_apply` 全 0。日志 `/tmp/mutD-{18pro,se,noads}.{log,xcresult}`，指纹跑前跑后 **1033 / 1033 相同**。
  - 运行时日志里有 **2 条 ` error: `**（带广告的两轮各有、关广告那轮 0）：`Synchronous remote object proxy returned error … com.apple.commcenter.coretelephony.xpc … No such process` —— **Google SDK 在模拟器上找电话服务**，模拟器没有这个进程；12-25 那轮同样 2 条。不是编译错误，不是 App 的错。
- [x] 关广告构建（`MX_ADS=0`）从零全量通过 —— SE **521 = 516 过 / 0 败 / 3 跳过 / 2 预期失败**，编译诊断 **0 / 0**。跳过的 3 条是 `AdBannerTests` 里 `#if !ENABLE_ADS` 的 `.disabled`（`constants` / `bannerGeometry` / `consentGate`）；UI 是 123 条而不是 125，`AdBannerUITests` 整个文件在 `#if ENABLE_ADS` 里（不编译，不是漏跑）。
- [x] 三页有横幅时：横幅在标签栏**上方**，底部内容不被盖住、不留洞；没广告 / 不能请求时高度 0 —— `AdBannerTests` 8 + `AlarmListLayoutTests` 2 + `AdBannerUITests` 4。**四个突变全杀**（2026-12-26 在最终代码上重跑，数字与 12-25 一致）：A：8pt 加回横幅外面 → 4 条败；B：无广告也留 60pt → 4 条败，含 `bannerIsShowing`；C：横幅无视调试高度 → 6 条败「not hittable」；**D：删掉同意闸门 → `consentGate` 败**（见下）。A / B / C 各 13 跑 / 9 / 4、9 / 4、7 / 6，还原后 md5 回到最终版，0 标记残留。
- [x] 设置页、编辑器、权限引导、响铃流程任何状态下都没有广告位 —— `testBannerIsOnThreeTabsAndNowhereElse`（`AdBannerUITests.swift:346`，**带着广告启动**）：编辑器全树恰 1 个 `mx.adBanner` 且不可点；权限引导 `notDetermined` / `denied` 两态 `banner.exists == false`；响铃页所有 `mx.adBanner` **不可点**。**响铃页这条是「不可点」不是「不存在」**——XCUITest 看得穿 cover，树不是证据，盖住本身由 M2 的像素检查证明。设置页：`testAdBannerBlockOnAdPagesAndNoneOnSettings`（`:254`）+ `MornixUITests.swift:96`。
- [x] `MX_ADS=0` 的产物里 SDK 代码 0 引用 —— **证据是字符串，不是符号**。`nm` / `otool -L` 对两个产物查 SDK 名字**都是 0**（带广告的产物也是），所以「符号 0 个」不能当证据。做法：从 SDK 二进制提取 **400 条 SDK 独有字符串**，带广告产物命中 **395 / 400**，关广告产物 **0 / 400**；`Mornix.debug.dylib` 10.3 MB → 6.3 MB。**只验了 GMA，UMP 没单独验。**
- [x] `docs/reports/m11-report.md`

**已知未做 / 待办**
- **「没同意就不请求」有测试守着了**（2026-12-26 补，用户裁定；12-25 突变 D 曾存活）。闸门是 `AdBannerView.swift:192` 一行 `guard width > 0, canRequestAds else { return }`。测试缝三处，全在 `#if DEBUG` / `#if ENABLE_ADS` 里，Release 产物不变：① `MxAdClient.debugSetCanRequestAds(_:)`（`MxAdClient.swift:170`）让测试能开关闸门——共享单例在测试宿主里的闸门是 SDK 说了算的，**模拟器上它会开**（12-26 实测：同意流程报「no form(s) configured」后横幅照样加载了样例广告）；② `MxBannerRepresentable` 从 `private` 改模块内可见（`:164`）；③ `Coordinator.hasRequested`（`:227`，= `requestedEpoch >= 0`）。测试 `AdBannerTests.consentGate`（`AdBannerTests.swift:317`）：闸门关 → 320 / 375 / 440 三个宽度都不请求；闸门开 → 三个宽度都请求且 `requestedEpoch == 0`（第一个前台期、恰一次）。**突变 D（删 `canRequestAds`）→ 1 跑 / 0 过 / 1 败，3 个 issue**（`AdBannerTests.swift:323`）。读的是「发没发请求」而不是布局：闸门关着时横幅都是 0pt，布局分不出「没请求」和「请求失败」。
  - **没覆盖、也没假装覆盖**：`updateUIView` 的另外两个守卫——「宽度 0 不请求」「同一前台期不叠加请求」。宿主视图总有宽度、`scenePhase` 在宿主里不变，单测够不着；要守得另造系统行为，没做。
  - **定向跑测试的写法**（这次踩的坑，比 12-25 记的更严）：**函数名要带括号**——`'-only-testing:MornixTests/AdBannerTests/consentGate()'`；不带括号、或只给到 suite（`-only-testing:MornixTests/AdBannerTests`）在 `build-for-testing` 出来的目录里**一条都不跑**，日志写 `Test run with 0 tests in 1 suite`、xcodebuild 却报 `** TEST SUCCEEDED **` + exit 0。每次都要看 xcresult 的 `totalTestCount`。名字用 `-enumerate-tests -test-enumeration-style flat -test-enumeration-format text` 查。
- **正式广告还没开**（`useLive = false`）。顺序：App Store 上架 → AdMob「添加商店」（**它是在 App Store 里搜并关联应用，没上架搜不到**，2026-12-25 实测「找不到您的应用」）→ AdMob 审核（解除「广告投放量受限」）→ `useLive = true` → 发下一版。**所以首版提审时 App 里是测试广告。**
- **首版带测试广告提审，苹果审核怎么看——没核实**，提审前要查苹果审核条款原文。
- `MX_ADS=0` 名不副实（已记，未修）：SDK **代码**确实没了（见上面验收第 5 条的字符串证据），但两个框架文件照样被 embed 进 `Mornix.app/Frameworks/`（实测各 33 KB，是包的包装层；pbxproj 的 Frameworks / Embed 条目没按 `MX_ADS` 区分）。默认构建不受影响。
- AdMob 欧洲法规同意消息（EEA / UK / 瑞士）用户说「先不做」；美国州级法规、IDFA 铺垫不做。App Store「App 隐私」标签未填。
- `AdBannerView.swift:201` 的 `currentOrientationAnchoredAdaptiveBanner` 弃用警告：**用户知情**。替代 API `largeAnchoredAdaptiveBanner` 允许横幅占到屏幕 20%，比现在高。

### M12 — 举报广告入口、广告信息面板、广告内容分级（分支 `feat/m12-ad-report`）

两件互不相干的事。用户 2026-12-26 裁定。苹果 2.5.18 要求带广告的 App 让用户「在不离开 App 的前提下看到用于定向这条广告的全部信息」并「能举报不当或不适龄的广告」，**但没说入口放哪**；横幅 SDK 自己什么也不提供（没有举报、静音、AdChoices 接口），实测样例广告上也没有任何徽标。所以入口由 App 自己给。

**任务（做成了什么）**
1. **内容分级 = 家长指引（PG）**：`MxAdClient.start()` 的**第一行**（`MxAdClient.swift:125`）`MobileAds.shared.requestConfiguration.maxAdContentRating = .parentalGuidance`，在 `MobileAds.shared.start()` 之前。SDK 不设 = 不设上限（Mature Audience）；App 将来评 4+。**不设 `ageRestrictedTreatment`**（App 不是面向儿童的，`.child` 是法律声明）。只此一行、只此一处。SDK 里的设置**覆盖** AdMob 后台的配置，后台不用改。
2. **ⓘ 按钮**（`AdBannerView.swift:189–192`）：叠在广告框右上角、向上凸出一个自身高度（44pt），底边贴广告顶边，**不占页面栏的一行**，与 `mx.adBanner` 零相交（UI 测试断言，不是目测）。只在有广告时存在。标识符 `mx.adInfo`（**不是** `mx.adBanner`——既有测试靠后者计数），颜色 `Color.mxInk2`（浅 5.616:1 / 深 7.392:1）。
   - **brief 里的一句话自相矛盾**：「向上偏移约半个自身高度，使底边贴到广告顶边」——要底边贴顶边，偏移必须是**整个**高度；偏一半按钮就压在广告上了，同一段话又禁止、R3 又断言零相交。按整高度做。
3. **面板 `AdInfoPanel`**（`DesignSystem/AdInfoPanel.swift`，`#if ENABLE_ADS`）：`.sheet`，不是 Safari。三节：① 关于这条广告（文案是用户的，每句都对着代码核过：不读广告标识符、位置、使用记录，不跟踪）；② 管理广告偏好——需要 UMP 表单时调 `presentPrivacyOptions()`，否则一行说明 + `Link` 到 My Ad Center（`MxLinks.adPreferences`，**不要自造任何别的 Google URL**，协调者凭记忆 recall 的三个「举报广告」帮助页全是 404）；③ 举报这条广告——四个原因单选，然后「隐藏这条广告」。
   - **举报后不出 toast**（brief §2.2.4 推翻了 §2.2.2 的 (d)）：`ToastCenter` 只带一个本地化键，装不下 `Link`。做法是第 ③ 节**原地替换**成确认块（说明 + 「向 Google 举报」链接 +「完成」）。`ToastCenter` 没动。
   - **从设置页进来**（`SettingsView.swift:239–259`「关于广告」行，`mx.settings.aboutAds`，始终显示）：同一个面板，`page` 传 `nil`，确认时只记录、**不隐藏**（设置页没有横幅）。
4. **`AdReportStore`**（`Core/Persistence/AdReportStore.swift`，`@MainActor @Observable`，实例在环境里 `MornixApp.swift:18/246`）：`record(page:reason:adNetwork:)` 追加日志、`hide(_:)` 把页面放进 `hiddenPages`，都在确认时做。**日志** = `UserDefaults` 里一个键的 JSON 数组，**最多 20 条**（丢最旧的），跨启动保留；每条**恰好四个字段**：ISO-8601 时间、页面 raw value、原因 raw value、`adNetworkClassName`（可为 nil）。**没有别的**——无 IDFA、无伪标识、无 IP、无广告文案、无 `dictionaryRepresentation`。**`hiddenPages` 只在内存里**：重新启动就解除隐藏。**所有配置都编译**（纯 `Codable` + `UserDefaults`，无 SDK 类型），唯一的写入方是面板。
   - `AdReportRecord` 的 `init(from:)` / `encode(to:)` 是**手写**的：合成 `Codable` 会丢掉值为 nil 的可选字段，那样一条记录的键集就随取值而变，R10「恰好四个字段」没法在 JSON 上断言。
5. **隐藏横幅 = 复用「没广告」那条路**：`AdBannerView.adHeightToShow` 的**第一句**是 `if isHidden { return 0 }`（`:144`），在 `#if DEBUG` 调试高度之前、在 `isLoaded` 之前——用户的明确动作压过一切。横幅 0pt、间距 0、ⓘ 消失，M11 为「没广告」建的一切免费跟上。隐藏期间 `updateUIView` **不发新请求**：`guard width > 0, canRequestAds, !isHidden`（`:292`）。已加载的广告留在 `BannerView` 里但不显示，SDK 的自动刷新继续跑——**接受**。
6. **本地化**：`gen-strings.py` 加 17 个键（16 个 `ad.*` + `settings.aboutAds`），键数 153 → **170**。
7. **大字号下按钮堆叠**：`MxDialogButton` 按设计是单行（DESIGN.md §4.6），两个并排各占面板一半，在 `.accessibility5` 下「Hide this ad」被画成「Hide thi…」。文案是用户的、不许改，所以**从 `.accessibility1` 起两个按钮竖排**（`AdInfoPanel.swift:243`）。

**验收**（2026-12-26，全部通过；数字与日志路径见 `docs/reports/m12-report.md`）
- [x] 开广告构建，两台从零全量通过：SE **540 = 538 过 / 0 败 / 2 预期失败**；18 Pro **540 = 539 过 / 0 败 / 1 预期失败**（基线 523 + 17 条新测试）。预期失败是 `main` 自带的（SE 多的一条是 M7 缺陷 1）。编译诊断 1 警告（M11 那行弃用，现在在 `:306`）/ 0 错误；崩溃 / 重启 / `.ips` / `sandbox_apply` 全 0。
- [x] 关广告构建（`MX_ADS=0`）从零全量通过：SE **528 = 521 过 / 0 败 / 2 预期失败 / 5 跳过**，编译诊断 **0 / 0**。5 条跳过 = M11 的 3 条 + M12 的 2 条 `.disabled` 双胞胎（`contentRating` / `reportedPageSendsNoRequest`）；`AdReportTests` 的 5 条在关广告构建里照跑。
  - **更正 M11 的一句话**：`AdBannerUITests` 并不是「整个文件在 `#if ENABLE_ADS` 里」——`testFramesForTheReportTable` 有个 `#else` 双胞胎（M11 自己的），所以关广告构建里 UI 是 **123** 条不是 121。
- [x] Release 两配置都构建成功（0 错误）；`mxAdBannerHeight` / `mxSeed` / `mxTab` / `debugSetCanRequestAds` 在 Release 二进制里各 **0**；关广告产物里面板 / SDK 字符串 0。
- [x] **ⓘ 的位置（两台，`-mxAdBannerHeight 60`）**：SE 广告 `(16, 516, 343×60)`、ⓘ `(315, 472, 44×44)`；18 Pro 广告 `(16, 723, 370×60)`、ⓘ `(342, 679, 44×44)`。两台都是 ⓘ 的底边 = 广告的顶边、右边对齐，零相交，命中区 44×44。带**真广告**（无 `-mx*` 参数、SDK 启动、Google 样例单元、什么都没点）也是同一几何。
- [x] **14 个突变全杀**（R1 ×2、R2、R3、R4、R5、R8、R9 ×2、R10、R12、R13、R14、大字号布局）。**两个首版突变是无效的、照实记录**：R10 加了个裸属性（手写 `encode` 不编码它）、R12 只写不读——都「存活」5/5，但它们什么可观察行为都没改，说明不了测试弱。改成真正违规的形态后各自被杀。还原后三套件重跑 **29 / 29**。
- [x] R11 源码规则：`grep -nE 'URLSession\|URLRequest\|NWConnection\|CKContainer\|WebKit' Mornix/Core/Persistence/AdReportStore.swift` → **0**；全 App 的 no-tracking grep → 0。
- [x] `docs/reports/m12-report.md`、`docs/reports/m12-screenshots/`（44 张）

**已知未做 / 待办**
- ~~**`LocalizationTests` 两张字形表里 28 个字列错了表**~~ → **已修（2026-12-26，单独一个小 PR，分支 `fix/glyph-tables-same-form`）**：`simplifiedOnlyGlyphs` 81 → **68**（移出去周度建撤流添睡索累通里默）、`traditionalOnlyGlyphs` 86 → **71**（移出前原只合始字平往末格段版甚般部）。它们简繁同形（ICU `Hans-Hant` / `Hant-Hans` 双向不变），列在「只属于一种字形」的表里只会在正确文案上误报。**新增一条守卫测试** `everyListedGlyphConvertsBetweenScripts`：两张表里每个字都必须被系统转换改写，否则测试红——以后再往表里加字，先确认转换真的会改它。突变：把 周 / 前 塞回去只有新测试红（旧的泄漏测试和它的对照都不红）；删掉真字 钟 则只有旧对照红、新测试不红——两条测试管的是不同的错。
- **「关于广告」行的位置：用户已定 = 保持现状**（权限卡最后一行，不再挪）。代价照旧（375pt 手机）：从 `.accessibility1` 起，「语言」行要滚一下才够得着（基线上它离标签栏只剩 **0.5pt**，新行含分隔线占 52.5pt）。`DynamicTypeUITests` 里 `mx.settings.language` 在 `atBottom`——**测试没说谎，只是断言得更少**。这是个接受了的取舍，不是待办。
- **EEA 下既有的一处局限（M11 的，不是 M12 造成的，只记录不修）**：同样那 0.5pt 的余量意味着在 EEA（同意表单让 `privacyOptionsRequired` 为真、「隐私选项」行显示时）**基线上**「语言」行在 `.accessibility1` 就要滚一下。这是由余量算出来的，不是量出来的（模拟器上没有 EEA 表单）。
- **没验证的**：正式广告单元（`useLive = false`，App 里出现过的全是 Google 样例创意；正式创意自带不带 AdChoices / 举报入口、ⓘ 会不会跟它并排——不知道）；线上请求实际生效的分级（R1 只读回 `requestConfiguration`，证明不了 Google 只给了 PG）；真机；VoiceOver 走面板；`privacyOptionsRequired == true` 的那条分支（模拟器不在 EEA，`presentPrivacyOptions()` **一次都没执行过**）；`ageRestrictedTreatment` 的缺席只靠读文件。
- **大字号（ax5）下的中文 / 深色 / 确认块只有截图，没有测试**：`testPanelAtLargestDynamicType` 只在英文下断言 frame；其余组合是用一次性探针拍的、**不在交付树里**，以后改了文案不会有测试变红，守着的只有「竖排 + 占满宽度」那条形状断言。探针拍到的 9 张都逐张看过，无截断。
- ~~**隐私政策要加一句**~~ → **已上线（2026-12-26）**：`mornix-privacy` 仓库 `main`@`54c02d2`，https://chen-kaiyuan.github.io/mornix-privacy/ 三处都改了、简英各一份：§5 新增一段讲 ⓘ 面板、「举报这条广告」→「隐藏这条广告」这条流程，以及记录只存本机（时间 / 页面 / 原因 / 广告网络名称，最多 20 条，不含广告标识符、设备标识符、IP 或广告内容，不发送给任何人，重启前隐藏该页广告；要让 Google 处理走「向 Google 举报」链接）；§2 本机数据表加一行「你的广告举报记录」；生效日期改为 2026-12-26。线上页面与提交内容逐字节核对过。
- **App Store Connect**：M12 本身没有新东西要申报。M11 留下的仍未做：App 隐私标签未填；「Data Not Linked to You」那一问要把举报记录考虑进去（存在 `UserDefaults`，理由 CA92.1，`PrivacyInfo.xcprivacy` 已申报、M12 没改）。

## 6. 完成一个里程碑后的步骤

1. 跑完整自评矩阵，循环到一轮零新问题
2. 写 `docs/reports/m<N>-report.md`
3. `git add` + `git commit`（英文提交信息）到里程碑分支
4. `git push -u origin feat/m<N>-...`（**协调者做**，见 §7；agent 只本地提交）
5. **停止。不要合并。** 向协调者报告：分支名、构建结果、测试结果、矩阵扫描结果、**未做的事**、报告路径

## 7. 如何推送、开 PR、合并（协调者执行，agent 不执行）

令牌保存在 macOS 钥匙串，**永远不要写进任何文件、提交、日志或命令输出**。

**本机的两条事实（2026-12-19 查清）**：

- **SSH 在这台机器上不可用。** `git`/`ssh` 不读 `HTTP_PROXY`，走系统代理这条不稳定路径，且非交互 shell 拿不到钥匙串里的 SSH 授权，
  握手阶段会挂死（exit 137/143）。**不要用 `git@github.com:` 远程，不要重试 SSH。**
- **可靠通道是 HTTPS + 沙箱代理 + 一次性 credential helper**，已封装成脚本
  `.workbuddy-ai/scratch/git-github.sh`（在工作区目录 `/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/` 下）。
  它在调用时从钥匙串取令牌，只存在于进程内存里。

```bash
G="/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/.workbuddy-ai/scratch/git-github.sh"

# 推送里程碑分支（路径含空格，必须加引号）
"$G" push origin feat/m3-clock-stopwatch
"$G" fetch origin --prune
"$G" ls-remote            # 查远端真实状态

# 开 PR / 合并 / 删分支：GitHub REST API，传输一律用 curl（Python urllib 的 TLS 握手在本环境会超时）
T=$(security find-generic-password -s github.com -a Chen-kaiyuan -w)   # 只在变量里用，不要 echo
# 开 PR：POST https://api.github.com/repos/Chen-kaiyuan/Mornix/pulls
#   {"title": "...", "head": "feat/m0-skeleton", "base": "main", "body": "..."}
# 合并：PUT https://api.github.com/repos/Chen-kaiyuan/Mornix/pulls/<n>/merge
#   {"merge_method": "merge"}
# 删远程分支：DELETE https://api.github.com/repos/Chen-kaiyuan/Mornix/git/refs/heads/<branch>
```

**任何 git / API 操作失败后，先用 `ls-remote` 或 REST API 查远端真实状态，再决定重试什么**——不要盲目重推。

注意：GitHub 的 GitHub 连接器（MCP）在这个仓库里**只有读权限**，创建分支会返回 `403 Resource not accessible by integration`。读仓库状态可以用它，写操作一律走上面的 API。

合并后：`git fetch --prune origin`，`git checkout main && git pull`，删除本地里程碑分支。

已于 2026-12-18 实测通过：建分支 → 推送 → 开 PR（#1）→ 合并 → 删分支。
