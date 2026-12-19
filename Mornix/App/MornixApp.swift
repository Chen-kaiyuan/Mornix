import AlarmKit
import SwiftUI

@main
struct MornixApp: App {
    /// The app's single instance of each observable model, created once and
    /// handed to the tree through the environment.
    private let store = AlarmStore.live()
    private let settings = AppSettings()
    private let toast = ToastCenter()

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
    ///   -mxLang zh|en                            app language (Settings value)
    ///   -mxHourCycle 12|24                       hour cycle (Settings value)
    ///   -mxNow <ISO-8601>                        frozen "now" for the whole app
    ///   -mxSeed <name>                           a prepared set of alarms
    ///   -mxEditor <state>                        open the editor in that state
    ///   -mxRing                                  the ring seed's alarm is ringing
    ///   -mxPermission notDetermined|denied|authorized   the Settings page's permission state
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
        rootTree(store: store, settings: settings, initialTab: tab, stack: stack)
            .preferredColorScheme(theme ?? Self.colorScheme(from: settings.appearance))
            .onAppear(perform: startAlarmKit(stack))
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

    /// The tab view with every environment object and value attached, inside
    /// the toast host (which puts a message above the tab bar and ad banner),
    /// with the ringing page on top of both.
    private func rootTree(store: AlarmStore, settings: AppSettings, initialTab: MxTab,
                          stack: AlarmKitStack) -> some View {
        MxToastHost {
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
        .environment(stack.authorization)
        .environment(stack.scheduler)
        .environment(stack.runtime)
        .environment(\.mx, mxValues(settings))
        .environment(\.locale, mxValues(settings).language.locale)
    }

    private func mxValues(_ settings: AppSettings) -> MxEnvironmentValues {
        let language = settings.resolvedLanguage(preferredLanguages: Locale.preferredLanguages)
        return MxEnvironmentValues(language: language,
                                   hourCycle: settings.resolvedHourCycle(language: language))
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
    /// confirmTomorrow | confirmDelete.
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

    private static var frozenNow: Date? {
        ProcessInfo.processInfo.arguments["-mxNow"].flatMap(ISO8601DateFormatter().date(from:))
    }

    /// `-mxRing`: the prepared alarm is ringing in the Debug system. The
    /// runtime state follows from it through the normal listener path, so the
    /// ringing page is captured exactly as a real alarm would show it — with
    /// nothing scheduled in the real system.
    @MainActor
    static func applyRingFlag(to stack: AlarmKitStack) {
        guard ProcessInfo.processInfo.arguments.contains("-mxRing"),
              let isolated = stack.isolatedSystem else { return }
        isolated.alarmsList = [SystemAlarmFixture.alarm(id: DebugSeeds.ringingID, state: .alerting)]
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

    /// Settings with the `-mxLang` / `-mxHourCycle` overrides applied, on
    /// throwaway defaults so the matrix never reads (or writes) the user's.
    /// Made once per process, like `store`.
    @MainActor
    static var settings: AppSettings? {
        if let settings = box.settings { return settings }
        guard language != nil || hourCycle != nil else { return nil }
        let defaults = UserDefaults(suiteName: "mx-matrix-\(UUID().uuidString)")!
        if let language { defaults.set(language.rawValue, forKey: "settings.language") }
        if let hourCycle { defaults.set(hourCycle.rawValue, forKey: "settings.hourCycle") }
        let made = AppSettings(defaults: defaults)
        box.settings = made
        return made
    }

    /// Keeps the process's one Debug store and settings (see `store`).
    @MainActor private static let box = DebugModelBox()

    static var language: MxAppLanguage? {
        switch ProcessInfo.processInfo.arguments["-mxLang"] {
        case "zh": .zhHans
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
        default: []
        }
    }

    /// One enabled weekday alarm at 07:30 with snooze: what `-mxRing` rings.
    /// `ringNoSnooze` is the same alarm without snooze, for the page's
    /// single-button layout.
    static func ring(snooze: Bool) -> [AlarmRecord] {
        [
            AlarmRecord(id: ringingID, hour: 7, minute: 30, label: "Wake up",
                        repeat: .weekdays, enabled: true, snooze: snooze),
        ]
    }

    /// Three alarms as of `now`: "Work" 07:00 weekdays (enabled, rings
    /// tomorrow or Monday), "Weekend" 09:30 weekends (switched off), and a
    /// one-time alarm whose date has passed (expired pill).
    static func three(now: Date, calendar: Calendar) -> [AlarmRecord] {
        let today = CalendarDate(now, calendar: calendar)
        return [
            AlarmRecord(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                        hour: 7, minute: 0, label: "Work", repeat: .weekdays, enabled: true),
            AlarmRecord(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                        hour: 9, minute: 30, label: "Weekend", repeat: .weekends, enabled: false),
            AlarmRecord(id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                        hour: 18, minute: 15, label: "Call", repeat: .once,
                        targetDate: today.addingDays(-2, calendar: calendar), enabled: false),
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
}
#endif

private extension Array where Element == String {
    /// Returns the value following `flag`, or nil.
    subscript(flag: String) -> String? {
        guard let i = firstIndex(of: flag), i + 1 < count else { return nil }
        return self[i + 1]
    }
}

