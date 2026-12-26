import AlarmKit
import SwiftUI

@main
struct MornixApp: App {
    /// M6: the one UIKit hook the app needs — which orientations a window may
    /// use. It asks `OrientationGate`, never a second source of truth: the
    /// gate holds the `AlarmRuntimeState` of the stack in use.
    @UIApplicationDelegateAdaptor(MxAppDelegate.self) private var appDelegate

    /// The app's single instance of each observable model, created once and
    /// handed to the tree through the environment.
    private let store = AlarmStore.live()
    private let settings = AppSettings()
    private let toast = ToastCenter()
    /// M12: the report log and the per-process hide. Created once, like the
    /// others; `hiddenPages` lives and dies with this instance.
    private let adReports = AdReportStore()
    private let worldClock = WorldClockStore()
    private let stopwatch = Stopwatch()

    /// AlarmKit wiring (M2) of the live store: one forwarding layer, the
    /// scheduler that owns every system call, the two things the system
    /// streams feed, and the listener that connects them.
    ///
    /// The Debug launch arguments (`-mxSeed`, `-mxNow`, …) show a prepared
    /// store instead; that one gets its own `AlarmKitStack` — built on the
    /// same system, so nothing is ever scheduled against a store the tree is
    /// not showing.
    ///
    /// Not `lazy`: reading a lazy property is mutating, and `body` cannot
    /// mutate the `App`. Built in `init` from the `store` and `settings`
    /// above — the same two instances the tree is given, never a second pair.
    /// Its creation only stores the `shared` manager; the streams are
    /// subscribed when `start` runs.
    private let liveStack: AlarmKitStack
    #if DEBUG
    /// Reference box: `App` is a struct whose `body` cannot mutate it, and
    /// the Debug stack must be made once and kept.
    private let debugStackBox = AlarmKitStackBox()
    #endif

    init() {
        liveStack = AlarmKitStack(store: store, settings: settings, system: AlarmKitScheduler())
    }

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            rootContent
        }
    }

    /// Debug-only launch arguments used by the screenshot matrix:
    ///
    ///   -mxTab alarms|clock|stopwatch|settings   initial tab
    ///   -mxTheme light|dark                      forced color scheme
    ///   -mxAppearance light|dark                 the app's appearance *setting*
    ///                                            (Settings value) — a share card
    ///                                            follows this, not -mxTheme (M4)
    ///   -mxLang zh|zh-Hant|en                   app language (Settings value)
    ///   -mxHourCycle 12|24                       hour cycle (Settings value)
    ///   -mxNow <ISO-8601>                        frozen "now" for the whole app
    ///   -mxSeed <name>                           a prepared set of alarms; or, for M3,
    ///                                            world-default | world-many | world-sf |
    ///                                            world-dubai | world-empty (world clock),
    ///                                            alarm-states, stopwatch-idle |
    ///                                            stopwatch-running | stopwatch-paused;
    ///                                            or, for M4, stopwatch-thirtyLaps |
    ///                                            stopwatch-thirtyOneLaps;
    ///                                            or, for M7, blocked (three alarms
    ///                                            that cannot be switched on);
    ///                                            or, for M9-C1, snoozeOdd (one
    ///                                            alarm whose snooze length is
    ///                                            off the editor's Menu list)
    ///   -mxEditor <state>                        open the editor in that state;
    ///                                            citySearch:<text> opens the add-city sheet;
    ///                                            shareCard opens the share preview (M4)
    ///   -mxRing                                  the ring seed's alarm is ringing
    ///   -mxPermission notDetermined|denied|authorized   the Settings page's permission state
    ///   -mxAdBannerHeight <pt>                show the ad banner as if an ad of that height
    ///                                            had arrived (M11); the SDK is not asked
    ///   -mxNoAds                               do not start the ad SDK (M11); on its
    ///                                            own, for a manual Debug launch
    ///
    /// M11: any `-mx*` argument at all also keeps the ad SDK from starting, so
    /// the UI tests and the screenshot matrix — every launch of which carries
    /// one — never meet the consent form and never reach Google. See
    /// `noAdsAtLaunch`.
    ///
    /// The reading code is compiled out in Release, so the arguments have no
    /// effect there.
    @ViewBuilder
    private var rootContent: some View {
        #if DEBUG
        let store = DebugLaunchOptions.store ?? store
        let settings = DebugLaunchOptions.settings ?? settings
        let tab = DebugLaunchOptions.tab
        let theme = DebugLaunchOptions.colorScheme
        // A prepared store or a scripted permission state gets its own stack,
        // made once per launch; the live app uses the live stack.
        let stack = DebugLaunchOptions.wantsDebugStack
            ? debugStackValue(store: store, settings: settings)
            : liveStack
        #else
        let tab = MxTab.alarms
        let theme: ColorScheme? = nil
        let stack = liveStack
        #endif
        // M6: the orientation gate reads this stack's ringing state. Idempotent
        // — the same stack every time `body` runs — so it is safe from here.
        let _ = appDelegate.orientationGate.runtime = stack.runtime
        rootTree(store: store, settings: settings, initialTab: tab, stack: stack)
            .preferredColorScheme(theme ?? Self.colorScheme(from: settings.appearance))
            .onAppear(perform: startAlarmKit(stack))
            // M11: the ad SDK starts with the tree. `start()` initialises
            // the SDK and runs the consent flow, which presents a form from
            // the key window — so it has to wait until there is one.
            // Skipped for a Debug launch with any `-mx*` argument: the UI
            // tests and the screenshot matrix must not be stopped by a
            // consent form, and must not reach Google at all — they drive
            // the banner through `-mxAdBannerHeight` instead.
            .onAppear {
                #if ENABLE_ADS
                if !Self.noAdsAtLaunch { MxAdClient.shared.start() }
                #endif
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task { @MainActor in await stack.updates.refresh() }
            }
    }

    #if DEBUG
    /// The Debug stack for the prepared store, created on first use and kept
    /// for the life of the process.
    ///
    /// It is built on an isolated system, never on `AlarmManager`: a prepared
    /// store must not schedule its seed alarms for real, and its reconciliation
    /// pass must not cancel the alarms the real app has in the system.
    private func debugStackValue(store: AlarmStore, settings: AppSettings) -> AlarmKitStack {
        if let existing = debugStackBox.value { return existing }
        let isolated = IsolatedAlarmScheduling()
        if let permission = DebugLaunchOptions.permissionState {
            isolated.authorizationState = permission
        }
        let made = AlarmKitStack(store: store, settings: settings, system: isolated)
        DebugLaunchOptions.applyRingFlag(to: made)
        debugStackBox.value = made
        return made
    }
    #endif

    /// Follow the two AlarmKit streams and reconcile with the system on
    /// launch; reconcile again on every return to the foreground (the app is
    /// suspended in the background and misses `alarmUpdates` meanwhile).
    private func startAlarmKit(_ stack: AlarmKitStack) -> () -> Void {
        {
            stack.authorization.start()
            stack.updates.start()
            Task { @MainActor in await stack.updates.refresh() }
        }
    }

    /// The appearance preference as a SwiftUI color scheme. Lives here, in
    /// the UI layer: `AppSettings` is Foundation-only (brief §3.1).
    static func colorScheme(from appearance: AppearancePreference) -> ColorScheme? {
        switch appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    /// Whether this launch must not start the ad SDK (M11). Debug only — a
    /// Release build always starts it, so the switch does not exist there.
    ///
    /// True when the launch carries *any* `-mx*` Debug argument, or the
    /// explicit `-mxNoAds`. The reason is the consent form: `start()` runs
    /// the UMP flow, which presents a form over the key window, and a UI
    /// test or a screenshot launch that meets it finds a page it did not
    /// ask for. Every such launch already carries a Debug argument (a tab,
    /// a seed, a frozen clock), so the rule is one the tests satisfy without
    /// knowing it exists — a new test cannot forget it. The cost is that a
    /// manual Debug launch with any `-mx*` argument shows no ad either; to
    /// see an ad in Debug, launch without them.
    ///
    /// The banner's own Debug hook, `-mxAdBannerHeight`, is one of these
    /// arguments, so "an ad is shown" in the tests is never a request.
    static var noAdsAtLaunch: Bool {
        #if DEBUG
        noAds(in: ProcessInfo.processInfo.arguments)
        #else
        false
        #endif
    }

    /// The rule behind `noAdsAtLaunch`, on the argument list it is given so
    /// that it can be tested: an argument of the form `-mx` + a capital
    /// letter — how every Debug argument above is named (`-mxTab`,
    /// `-mxSeed`, …). Standard arguments such as `-AppleLanguages` do not
    /// match, and neither does anything that merely starts with `-mx` in
    /// another case.
    ///
    /// `nonisolated`: it reads no state — only the list it is given — so it
    /// must not inherit the main actor from the `App` around it (the same
    /// reason as `SoundPreviewPlayer.bundledFileURL`).
    nonisolated static func noAds(in arguments: [String]) -> Bool {
        arguments.contains { arg in
            guard arg.hasPrefix("-mx") else { return false }
            return arg.dropFirst(3).first.map { $0.isUppercase } ?? false
        }
    }

    /// The tab view with every environment object and value attached, inside
    /// the toast host (which puts a message above the tab bar and ad banner),
    /// with the ringing page on top of both.
    private func rootTree(store: AlarmStore, settings: AppSettings, initialTab: MxTab,
                          stack: AlarmKitStack) -> some View {
        // With a `world-` / `stopwatch-` seed (Debug only) the pages get the
        // prepared object instead of the app's own. `DebugLaunchOptions`
        // does not exist in Release, and neither does the substitution.
        #if DEBUG
        let worldClock = DebugLaunchOptions.worldClock ?? worldClock
        let stopwatch = DebugLaunchOptions.stopwatch ?? stopwatch
        #endif
        return MxToastHost {
            MxRootTabView(initialTab: initialTab)
        }
        // `.background` before the `.environment` modifiers: with them in the
        // other order the ringing host crashed at launch with "No Observable
        // object of type AlarmRuntimeState found" (observed on the iOS 27.3
        // simulator), so the environment is applied outside of it.
        .background {
            // A view of its own: the ringing page is presented from outside
            // the tab view so it covers the tab bar and the ad banner too.
            AlarmRingingHost()
        }
        .environment(store)
        .environment(settings)
        .environment(toast)
        // M12: in every configuration — the store is `Codable` structs and
        // `UserDefaults`, and `AdBannerView` reads it (ads on) while the
        // panel that writes it exists only then.
        .environment(adReports)
        .environment(worldClock)
        .environment(stopwatch)
        .environment(stack.authorization)
        .environment(stack.scheduler)
        .environment(stack.runtime)
        // M11: the ad client every `AdBannerView` reads the consent gate
        // from — only in a build that has one (see `MxAdEnvironment`).
        .modifier(MxAdEnvironment())
        .environment(\.mx, mxValues(settings))
        .environment(\.locale, mxValues(settings).language.locale)
        // M11: `-mxAdBannerHeight` makes the banner show without the SDK.
        #if DEBUG
        .debugAdBannerHeight(DebugLaunchOptions.adBannerHeight)
        #endif
    }

    private func mxValues(_ settings: AppSettings) -> MxEnvironmentValues {
        let language = settings.resolvedLanguage(preferredLanguages: Locale.preferredLanguages)
        return MxEnvironmentValues(language: language,
                                   hourCycle: settings.resolvedHourCycle(language: language))
    }
}

/// Puts the ad client into the environment — in a build that has one.
///
/// `View.environment(_:)` is written for a non-optional object. Passing an
/// `Optional` (a `nil` client with `MX_ADS=0`) is not a documented path, so
/// the choice is made at compile time instead: the modifier injects nothing
/// at all when there is no client, and no view looks for one then.
private struct MxAdEnvironment: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        #if ENABLE_ADS
        content.environment(MxAdClient.shared)
        #else
        content
        #endif
    }
}

/// Everything the app needs around AlarmKit for one (store, settings) pair
/// (M2): the forwarding layer, the scheduler, the authorization and runtime
/// state, and the listener that feeds them. Created once; the views get its
/// parts through the environment.
@MainActor
final class AlarmKitStack {
    let scheduler: AlarmScheduler
    let authorization: AlarmAuthorization
    let runtime: AlarmRuntimeState
    let updates: AlarmUpdateListener
    #if DEBUG
    /// Set when this stack is isolated from `AlarmManager` (Debug only).
    private(set) var isolatedSystem: IsolatedAlarmScheduling?
    #endif

    init(store: AlarmStore, settings: AppSettings, system: any AlarmScheduling) {
        let authorization = AlarmAuthorization(system: system)
        self.authorization = authorization
        #if DEBUG
        isolatedSystem = system as? IsolatedAlarmScheduling
        #endif
        scheduler = AlarmScheduler(
            store: store, system: system,
            strings: {
                AlarmSystemStrings.resolve(
                    language: settings.resolvedLanguage(preferredLanguages: Locale.preferredLanguages))
            },
            snoozeMinutes: { settings.snoozeMinutes },
            authorization: { authorization.state },
            requestAuthorization: { await authorization.request() })
        runtime = AlarmRuntimeState()
        updates = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)
    }
}

#if DEBUG
/// Keeps the process's one Debug `AlarmStore` and `AppSettings`, for the same
/// reason `AlarmKitStackBox` exists: a static computed property that builds a
/// new instance on every read is fine for views that only read it, and wrong
/// as soon as two things must agree on one instance.
@MainActor
final class DebugModelBox {
    var store: AlarmStore?
    var settings: AppSettings?
    var worldClock: WorldClockStore?
    var stopwatch: Stopwatch?
}
#endif

#if DEBUG
/// Holds the process's one Debug `AlarmKitStack`. A class, because `App` is a
/// struct whose `body` cannot mutate stored properties.
@MainActor
final class AlarmKitStackBox {
    var value: AlarmKitStack?
}
#endif

#if DEBUG
/// Parses the Debug-only launch arguments. Exists only in Debug builds.
enum DebugLaunchOptions {
    static var tab: MxTab {
        MxTab(rawValue: ProcessInfo.processInfo.arguments["-mxTab"] ?? "") ?? .alarms
    }

    /// The editor state to open on launch: new | edit | custom |
    /// confirmTomorrow | confirmDelete. `listConfirmDelete` (M9-C3) is the
    /// Alarms page's own delete confirmation, over the list — no editor.
    static var editor: String? {
        ProcessInfo.processInfo.arguments["-mxEditor"]
    }

    static var colorScheme: ColorScheme? {
        switch ProcessInfo.processInfo.arguments["-mxTheme"] {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    /// The instant `-mxNow` freezes the whole app's "now" to, or `nil`.
    /// Read by the world clock too, so its screenshots show a fixed time.
    static var frozenNow: Date? {
        ProcessInfo.processInfo.arguments["-mxNow"].flatMap(ISO8601DateFormatter().date(from:))
    }

    /// `-mxRing`: the prepared alarm is ringing in the Debug system. The
    /// runtime state follows from it through the normal listener path, so the
    /// ringing page is captured exactly as a real alarm would show it — with
    /// nothing scheduled in the real system.
    @MainActor
    static func applyRingFlag(to stack: AlarmKitStack) {
        guard let isolated = stack.isolatedSystem else { return }
        if ProcessInfo.processInfo.arguments.contains("-mxRing") {
            isolated.alarmsList = [SystemAlarmFixture.alarm(id: DebugSeeds.ringingID, state: .alerting)]
        }
        // `-mxSeed alarm-states` (M2's missing row screenshots): one alarm
        // the re-schedule is refused for, one snoozing, one paused. The
        // states come about the way they do in the real app — the listener
        // derives 贪睡中 / 已暂停 from the system's own alarm states, and
        // 待重新调度 from `syncOnLaunch` refusing to re-schedule.
        if ProcessInfo.processInfo.arguments["-mxSeed"] == "alarm-states" {
            isolated.refusedIDs = [DebugSeeds.rescheduleID]
            isolated.alarmsList = [
                SystemAlarmFixture.alarm(id: DebugSeeds.snoozingID, state: .countdown, postAlert: 8 * 60),
                SystemAlarmFixture.alarm(id: DebugSeeds.pausedID, state: .paused),
            ]
        }
    }

    /// A store with a frozen clock (`-mxNow`) and, with `-mxSeed three`, three
    /// prepared alarms: one enabled, one switched off, one expired.
    ///
    /// Made once per process and kept. It used to be rebuilt on every read,
    /// which was harmless while the views only read it — but the scheduler
    /// (M2) is built against one store and must see the saves the editor
    /// makes, so a second instance would leave it working on a list nobody
    /// is looking at.
    @MainActor
    static var store: AlarmStore? {
        if let store = box.store { return store }
        guard frozenNow != nil || ProcessInfo.processInfo.arguments["-mxSeed"] != nil else { return nil }
        let now = frozenNow ?? Date.now
        let store = AlarmStore(fileURL: nil, now: { now }, calendar: .current)
        let seed = ProcessInfo.processInfo.arguments["-mxSeed"] ?? ""
        if let alarms = DebugSeeds.alarms(named: seed, now: now, calendar: .current) {
            alarms.forEach { store.upsert($0) }
        }
        box.store = store
        return store
    }

    /// Settings with the `-mxLang` / `-mxHourCycle` / `-mxAppearance`
    /// overrides applied, on throwaway defaults so the matrix never reads (or
    /// writes) the user's. Made once per process, like `store`.
    @MainActor
    static var settings: AppSettings? {
        if let settings = box.settings { return settings }
        guard language != nil || hourCycle != nil || appearance != nil else { return nil }
        let defaults = UserDefaults(suiteName: "mx-matrix-\(UUID().uuidString)")!
        if let language { defaults.set(language.rawValue, forKey: "settings.language") }
        if let hourCycle { defaults.set(hourCycle.rawValue, forKey: "settings.hourCycle") }
        if let appearance { defaults.set(appearance.rawValue, forKey: "settings.appearance") }
        let made = AppSettings(defaults: defaults)
        box.settings = made
        return made
    }

    /// Keeps the process's one Debug store and settings (see `store`).
    @MainActor private static let box = DebugModelBox()

    /// `-mxSeed world-*`: a prepared world clock on throwaway defaults, made
    /// once per process like `store`. `world-default` is the four default
    /// cities on a clean store — what the UI tests launch with, so a run
    /// never inherits the cities an earlier run left behind. `nil` without
    /// a `world-` seed.
    @MainActor
    static var worldClock: WorldClockStore? {
        if let made = box.worldClock { return made }
        let name = ProcessInfo.processInfo.arguments["-mxSeed"] ?? ""
        guard name.hasPrefix("world-") else { return nil }
        let defaults = UserDefaults(suiteName: "mx-matrix-\(UUID().uuidString)")!
        let made = WorldClockStore(defaults: defaults)
        switch name {
        case "world-many":
            DebugSeeds.worldMany.forEach { made.add($0) }
        case "world-sf":
            DebugSeeds.worldSanFrancisco.forEach { made.add($0) }
        case "world-dubai":
            DebugSeeds.worldDubai.forEach { made.add($0) }
        case "world-empty":
            made.removeAll()
        case "world-default":
            break
        default:
            return nil
        }
        box.worldClock = made
        return made
    }

    /// `-mxSeed stopwatch-*`: a stopwatch launched in a prepared state, on a
    /// Debug clock that does not move (so `-mxNow` freezing also holds the
    /// digits still — `ContinuousClock` itself ignores `-mxNow`). `nil`
    /// without the argument.
    ///
    /// `stopwatch-idle` is a clean, idle stopwatch on throwaway defaults with
    /// the real clock: what the UI tests launch with, so a run never resumes
    /// a stopwatch an earlier run left running.
    @MainActor
    static var stopwatch: Stopwatch? {
        if let made = box.stopwatch { return made }
        let name = ProcessInfo.processInfo.arguments["-mxSeed"] ?? ""
        guard name.hasPrefix("stopwatch-") else { return nil }
        let defaults = UserDefaults(suiteName: "mx-matrix-\(UUID().uuidString)")!
        if name == "stopwatch-idle" {
            let made = Stopwatch(defaults: defaults)
            box.stopwatch = made
            return made
        }
        let made = Stopwatch(clock: FrozenStopwatchClock(wall: frozenNow ?? Date.now), defaults: defaults)
        guard DebugSeeds.stopwatch(named: name, into: made) else { return nil }
        box.stopwatch = made
        return made
    }

    static var language: MxAppLanguage? {
        switch ProcessInfo.processInfo.arguments["-mxLang"] {
        case "zh": .zhHans
        case "zh-Hant": .zhHant
        case "en": .en
        default: nil
        }
    }

    static var hourCycle: HourCyclePreference? {
        switch ProcessInfo.processInfo.arguments["-mxHourCycle"] {
        case "12": .h12
        case "24": .h24
        default: nil
        }
    }

    /// `-mxAppearance light|dark`: the app's own appearance *setting*
    /// (`AppSettings.appearance`), as the Settings page would set it. Distinct
    /// from `-mxTheme`, which forces the colour scheme the whole tree is
    /// drawn in: with `-mxTheme light -mxAppearance dark` the screen is light
    /// and a share card — which follows the setting, not the screen — is
    /// dark, which is what the M4 matrix verifies (brief §2).
    static var appearance: AppearancePreference? {
        switch ProcessInfo.processInfo.arguments["-mxAppearance"] {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    /// `-mxPermission notDetermined|denied|authorized`: the alarm permission
    /// state the Settings page shows. Only the isolated (Debug) system
    /// answers with it; the real permission is never touched. Without the
    /// argument the isolated system is authorized, so a prepared store saves
    /// and switches alarms the way the app does with the permission granted.
    @MainActor
    static var permissionState: AlarmManager.AuthorizationState? {
        switch ProcessInfo.processInfo.arguments["-mxPermission"] {
        case "notDetermined": .notDetermined
        case "denied": .denied
        case "authorized": .authorized
        default: nil
        }
    }

    /// `-mxAdBannerHeight <pt>` (M11): the height the ad banner shows as if
    /// an ad of that size had arrived, or `nil` to follow the SDK. The UI
    /// tests use it because whether the SDK delivers an ad in a simulator
    /// is neither fast nor guaranteed, and a layout assertion needs to be
    /// both. It changes only what the page reserves; the consent flow and
    /// the SDK's own request still run exactly as in the app.
    static var adBannerHeight: CGFloat? {
        guard let text = ProcessInfo.processInfo.arguments["-mxAdBannerHeight"],
              let value = Double(text) else { return nil }
        return CGFloat(value)
    }

    /// Whether any Debug argument asks for a prepared store or stack.
    @MainActor
    static var wantsDebugStack: Bool {
        store != nil || ProcessInfo.processInfo.arguments["-mxPermission"] != nil
            || ProcessInfo.processInfo.arguments.contains("-mxRing")
    }
}

/// Prepared alarm sets for the screenshot matrix (Debug only).
enum DebugSeeds {
    /// The id of the alarm of the `ring` set — the one `-mxRing` rings.
    static let ringingID = UUID(uuidString: "66666666-6666-6666-6666-666666666666")!

    /// The alarms of the named set, or `nil` for an unknown / empty name.
    static func alarms(named name: String, now: Date, calendar: Calendar) -> [AlarmRecord]? {
        switch name {
        case "three": three(now: now, calendar: calendar)
        case "neutral": neutral(now: now, calendar: calendar)
        case "ring", "ringNoSnooze": ring(snooze: name == "ring")
        case "snoozeOdd": snoozeOdd
        case "alarm-states": alarmStates(now: now, calendar: calendar)
        case "blocked": blocked(now: now, calendar: calendar)
        case "rangToday": rangToday(now: now, calendar: calendar)
        default: []
        }
    }

    // MARK: - Row states the M2 matrix left out

    static let rescheduleID = UUID(uuidString: "77777777-7777-7777-7777-777777777777")!
    static let snoozingID = UUID(uuidString: "88888888-8888-8888-8888-888888888888")!
    static let pausedID = UUID(uuidString: "99999999-9999-9999-9999-999999999999")!

    /// `-mxSeed alarm-states`: three enabled alarms, one per live row state
    /// (`applyRingFlag` sets up the system side). All three repeat daily so
    /// none of them is expired or rang.
    static func alarmStates(now: Date, calendar: Calendar) -> [AlarmRecord] {
        [
            AlarmRecord(id: rescheduleID, hour: 6, minute: 15, label: "Reschedule", repeat: .daily, enabled: true),
            AlarmRecord(id: snoozingID, hour: 7, minute: 30, label: "Snoozing", repeat: .daily, enabled: true),
            AlarmRecord(id: pausedID, hour: 8, minute: 45, label: "Paused", repeat: .daily, enabled: true),
        ]
    }

    /// One enabled weekday alarm at 07:30 with snooze: what `-mxRing` rings.
    /// `ringNoSnooze` is the same alarm without snooze, for the page's
    /// single-button layout.
    ///
    /// M9-C1: it snoozes 15 minutes — the alarm's own value, not the default
    /// 9 — so the tests that read the ringing page's button ("Snooze 15
    /// minutes") tell the per-alarm length from the Settings default.
    /// `ringNoSnooze` shares this record; its length is never shown or
    /// scheduled, since the alarm does not snooze.
    static func ring(snooze: Bool) -> [AlarmRecord] {
        [
            AlarmRecord(id: ringingID, hour: 7, minute: 30, label: "Wake up",
                        repeat: .weekdays, enabled: true, snooze: snooze, snoozeMinutes: 15),
        ]
    }

    /// `-mxSeed snoozeOdd` (M9-C1): one alarm whose snooze length is not one
    /// of `AppSettings.snoozeChoices`, for the editor's Menu listing it as an
    /// extra row.
    static let snoozeOdd: [AlarmRecord] = [
        AlarmRecord(id: UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")!,
                    hour: 6, minute: 45, label: "Odd", repeat: .daily, enabled: true,
                    snooze: true, snoozeMinutes: 7),
    ]

    /// Three alarms as of `now`: "Work" 07:00 weekdays (enabled, rings
    /// tomorrow or Monday), "Weekend" 09:30 weekends (switched off), and a
    /// one-time alarm whose date has passed (expired pill).
    ///
    /// M9-C1: "Work" snoozes 15 minutes, so `-mxEditor edit` — which opens the
    /// first alarm — shows a length that is not the default 9.
    /// M9-C2: "Work" plays `birdsong`, so the same editor shows a sound that
    /// is not the default, and the list's first meta line reads "Weekdays ·
    /// Birdsong".
    static func three(now: Date, calendar: Calendar) -> [AlarmRecord] {
        let today = CalendarDate(now, calendar: calendar)
        return [
            AlarmRecord(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                        hour: 7, minute: 0, label: "Work", repeat: .weekdays, enabled: true,
                        snoozeMinutes: 15, sound: .birdsong),
            AlarmRecord(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                        hour: 9, minute: 30, label: "Weekend", repeat: .weekends, enabled: false),
            AlarmRecord(id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                        hour: 18, minute: 15, label: "Call", repeat: .once,
                        targetDate: today.addingDays(-2, calendar: calendar), enabled: false),
        ]
    }

    // MARK: - Alarms that cannot be switched on (M7)

    static let expiredID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!
    static let rangID = UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!
    static let noWeekdaysID = UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!

    /// `-mxSeed blocked`: three switched-off alarms, one per reason the app
    /// refuses to switch one on (AGENT-GUIDE §2.1) — the set the UI tests of
    /// the three "cannot enable" toasts launch with. Listed in the order the
    /// page shows them (time ascending), so a test addresses a row by index.
    ///
    ///   06:30 "Rang"      once, already rang (`rangAt`), its date still ahead
    ///                     — `rang` outranks `expired`, so this row is the
    ///                     proof of that order
    ///   08:45 "Expired"   once, its date two days past, never rang
    ///   20:15 "No repeat" custom, no weekday selected
    ///
    /// All three are off; switching any on is refused with a toast and leaves
    /// the switch off.
    static func blocked(now: Date, calendar: Calendar) -> [AlarmRecord] {
        let today = CalendarDate(now, calendar: calendar)
        return [
            AlarmRecord(id: rangID, hour: 6, minute: 30, label: "Rang", repeat: .once,
                        targetDate: today.addingDays(1, calendar: calendar), enabled: false,
                        rangAt: now.addingTimeInterval(-24 * 3600)),
            AlarmRecord(id: expiredID, hour: 8, minute: 45, label: "Expired", repeat: .once,
                        targetDate: today.addingDays(-2, calendar: calendar), enabled: false),
            AlarmRecord(id: noWeekdaysID, hour: 20, minute: 15, label: "No repeat", repeat: .custom,
                        weekdays: [], enabled: false),
        ]
    }

    /// Two alarms, both switched off: the summary card's neutral state.
    static func neutral(now: Date, calendar: Calendar) -> [AlarmRecord] {
        [
            AlarmRecord(id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                        hour: 6, minute: 45, label: "Work", repeat: .weekdays, enabled: false),
            AlarmRecord(id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
                        hour: 21, minute: 0, label: "Weekend", repeat: .daily, enabled: false),
        ]
    }

    // MARK: - A one-time alarm that rang today (M10-A)

    static let rangTodayID = UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")!

    /// `-mxSeed rangToday` (M10-A): the shape the user's phone held on
    /// 2026-12-23 — a one-time alarm that rang earlier today and was switched
    /// off by the ring (`AlarmRuntimeState.apply`: `rangAt` set, `enabled`
    /// false), its confirmed date being today, now past. Opening its editor
    /// and tapping Save asks "Set for tomorrow?"; confirming used to say
    /// "saved" and leave the switch off, so nothing was scheduled (seen on
    /// the device with a probe the same day; the alarm that did not ring the
    /// next morning is what would have followed).
    ///
    /// With the UI tests' frozen clock (10:00 local), 08:00 has passed.
    static func rangToday(now: Date, calendar: Calendar) -> [AlarmRecord] {
        let today = CalendarDate(now, calendar: calendar)
        return [
            AlarmRecord(id: rangTodayID, hour: 8, minute: 0, label: "", repeat: .once,
                        targetDate: today, enabled: false,
                        rangAt: today.date(hour: 8, minute: 0, calendar: calendar)),
        ]
    }

    // MARK: - World clock (M3)

    /// The 12 cities of `-mxSeed world-many`: the four defaults plus eight
    /// more, among them the catalogue's longest English name (San
    /// Francisco) and its non-whole-hour zones (Kolkata, Kathmandu, Kuala
    /// Lumpur) — the rows most likely to overflow.
    static let worldMany: [City] = [
        "Asia/Shanghai", "Europe/London", "America/New_York", "Australia/Sydney",
        "America/Los_Angeles", "Asia/Kolkata", "Asia/Kathmandu", "Asia/Kuala_Lumpur",
        "Asia/Tokyo", "Europe/Paris", "America/Sao_Paulo", "Pacific/Auckland",
    ].compactMap(CityCatalogue.city(for:))

    /// The cities `-mxSeed world-sf` adds to the four defaults: the three
    /// default cities whose time is earlier than San Francisco's, and San
    /// Francisco. The seeded store therefore shows five cities (New York,
    /// 21:00, stays on after them). At 02:00Z San Francisco is 18:00 and
    /// lands fourth — on the first screen even of the smallest phone, where
    /// in the 12-city list it is tenth, out of a simctl capture's reach.
    /// This is the set the "San Francisco × en × 12h on the narrow phone"
    /// check is made on.
    static let worldSanFrancisco: [City] = [
        "Asia/Shanghai", "Europe/London", "Australia/Sydney", "America/Los_Angeles",
    ].compactMap(CityCatalogue.city(for:))

    /// The one city `-mxSeed world-dubai` adds to the four defaults. At the
    /// matrix's frozen clock (02:00Z) the order is London 02:00, Dubai 06:00
    /// (row 2), Beijing 10:00, Sydney 13:00, New York 21:00, so Dubai is on
    /// the first screen. In English its description, "United Arab Emirates
    /// · Today" (154.125pt), does not fit the 343pt card's 148.625pt text
    /// column and wraps onto a second line — the `world-dubai` screenshots
    /// (`m3-se-world-dubai-en12-*.png`) show that wrap, and the checker
    /// asserts it from the pixels.
    static let worldDubai: [City] = ["Asia/Dubai"].compactMap(CityCatalogue.city(for:))

    // MARK: - Stopwatch (M3)

    /// Puts `stopwatch` into the state of a `-mxSeed stopwatch-*` set.
    /// Returns `false` for any other seed name.
    ///
    /// The clock is frozen (see `FrozenStopwatchClock`), so "running" here
    /// means the page shows the running state with digits that hold still —
    /// what a screenshot needs. `stopwatch-running` reads 1:05:23.45 (the
    /// hour format); `stopwatch-paused` is paused at 3:23.10 with five laps.
    @MainActor
    static func stopwatch(named name: String, into stopwatch: Stopwatch) -> Bool {
        // Exact constructions: `.seconds(3923.45)` truncates to `.44` (the
        // Double is a hair below 3923.45), so hundredths are built from
        // integer seconds + milliseconds.
        func exact(_ seconds: Int64, _ hundredths: Int64) -> Duration {
            .seconds(seconds) + .milliseconds(hundredths * 10)
        }
        switch name {
        case "stopwatch-running":
            stopwatch.debugRestore(running: true, accumulated: exact(3923, 45), laps: [])
        case "stopwatch-paused":
            stopwatch.debugRestore(running: false, accumulated: exact(203, 10), laps: [
                .init(split: exact(30, 0), total: exact(30, 0)),
                .init(split: exact(15, 0), total: exact(45, 0)),
                .init(split: exact(55, 0), total: exact(100, 0)),
                .init(split: exact(61, 0), total: exact(161, 0)),
                .init(split: exact(42, 10), total: exact(203, 10)),
            ])
        // M4: the share card at its 30-row cap, and one lap past it. Lap n
        // is n × 0.7 s and the 15th is 0.95 s, so no two totals collide.
        case "stopwatch-thirtyLaps", "stopwatch-thirtyOneLaps":
            let count = name == "stopwatch-thirtyLaps" ? 30 : 31
            let laps = DebugSeeds.laps(count)
            stopwatch.debugRestore(running: false, accumulated: laps.last?.total ?? .zero, laps: laps)
        default:
            return false
        }
        return true
    }

    /// `count` laps for the M4 share-card seeds: lap n takes 0.7 s (the
    /// 15th 0.95 s), oldest first.
    static func laps(_ count: Int) -> [Stopwatch.Lap] {
        var made: [Stopwatch.Lap] = []
        var total = Duration.zero
        for n in 1...max(count, 0) {
            let split = n == 15 ? Duration.milliseconds(950) : Duration.milliseconds(700)
            total += split
            made.append(.init(split: split, total: total))
        }
        return made
    }
}

/// A `StopwatchClock` whose reading never moves (Debug only). The
/// screenshot matrix freezes the whole app's "now" with `-mxNow`;
/// `ContinuousClock` ignores that argument, so a seeded stopwatch is given
/// this clock instead and its digits hold still for the capture.
struct FrozenStopwatchClock: StopwatchClock {
    /// The one reading every `now()` returns.
    private let instant = ContinuousClock().now
    let wall: Date

    func now() -> any StopwatchInstant { instant }

    func duration(from start: any StopwatchInstant, to end: any StopwatchInstant) -> Duration { .zero }

    func wallDate() -> Date { wall }
}
#endif

private extension Array where Element == String {
    /// Returns the value following `flag`, or nil.
    subscript(flag: String) -> String? {
        guard let i = firstIndex(of: flag), i + 1 < count else { return nil }
        return self[i + 1]
    }
}

