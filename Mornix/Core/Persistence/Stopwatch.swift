import Foundation
import OSLog

/// A point on a `StopwatchClock`. Opaque: only the clock that made it can
/// measure from it.
protocol StopwatchInstant: Sendable {}

/// A monotonic clock the stopwatch reads (brief §6.1 item 8).
///
/// Production is `ContinuousClock`, wrapped so tests can inject a fake and
/// never sleep — the same seam `AlarmScheduling` gives the alarm scheduler.
protocol StopwatchClock: Sendable {
    /// The clock's reading now.
    func now() -> any StopwatchInstant
    /// How much time passed between two readings: `to` − `from`, never negative.
    func duration(from start: any StopwatchInstant, to end: any StopwatchInstant) -> Duration
    /// The wall-clock time, for the recovery anchor (brief §5.2 b).
    func wallDate() -> Date
}

/// `ContinuousClock` behind `StopwatchClock`.
struct ContinuousStopwatchClock: StopwatchClock {
    private let clock = ContinuousClock()

    func now() -> any StopwatchInstant { clock.now }

    func duration(from start: any StopwatchInstant, to end: any StopwatchInstant) -> Duration {
        guard let start = start as? ContinuousClock.Instant, let end = end as? ContinuousClock.Instant else {
            return .zero
        }
        // `a.duration(to: b)` is positive when `b` is later than `a`.
        return max(.zero, start.duration(to: end))
    }

    func wallDate() -> Date { Date() }
}

/// The production clock's reading, as the stopwatch's opaque instant.
/// `ContinuousClock.Instant` is `Sendable`, so it can stand in directly.
/// (No `@retroactive`: the protocol is this module's own.)
extension ContinuousClock.Instant: StopwatchInstant {}

/// The stopwatch (M3, brief §5): elapsed time, laps and the phase its page
/// is in.
///
/// While running, the elapsed time is `accumulated + duration(runStart →
/// now)`; `accumulated` is the time banked before the current run. Pausing
/// banks the run into `accumulated`.
///
/// `ContinuousClock.Instant` can be neither persisted nor built from a
/// `Date`, so kill-and-relaunch recovery goes through a wall-clock anchor
/// (brief §5.2 option b): while running, the run's start is also recorded
/// as a `Date`, and a relaunch adds whatever the wall clock says has passed
/// since. From that moment the run is exact again, on the monotonic clock.
@MainActor
@Observable
final class Stopwatch {
    /// One lap: the split since the previous lap, and the total at the lap.
    /// `Codable` so the whole recovery anchor is one encoded blob.
    struct Lap: Equatable, Codable, Sendable {
        let split: Duration
        let total: Duration
    }

    /// What the page shows as a whole.
    enum Phase: Equatable, Sendable {
        /// Never started, or reset.
        case idle
        case running
        /// Started and paused; the elapsed time is kept.
        case paused
    }

    /// The recovery anchor written to `UserDefaults`: everything a relaunch
    /// needs. `Duration` and `Date` are both `Codable`, so the record is
    /// one JSON blob — the same approach as the alarm store's file, in
    /// `UserDefaults` because it is small and changes often.
    private struct Anchor: Codable {
        var running: Bool
        /// Everything banked before the current run; all of the elapsed
        /// time when not running.
        var accumulated: Duration
        /// Wall-clock time the current run started at. Meaningful only
        /// while `running`; the epoch otherwise.
        var startDate: Date
        var laps: [Lap]
    }

    private enum Key {
        static let anchor = "stopwatch.anchor"
    }

    private static let logger = Logger(subsystem: "xyz.mornix.app", category: "Stopwatch")

    private let clock: any StopwatchClock
    private let defaults: UserDefaults

    /// Time banked before the current run — and all of the elapsed time
    /// once paused or idle.
    private(set) var accumulated: Duration
    /// The reading the current run started from; `nil` unless running.
    private var runStart: (any StopwatchInstant)?
    /// Wall-clock time the current run started at; the recovery anchor.
    private var runStartedAt: Date?
    private(set) var laps: [Lap]
    private(set) var isRunning: Bool

    init(clock: any StopwatchClock = ContinuousStopwatchClock(), defaults: UserDefaults = .standard) {
        self.clock = clock
        self.defaults = defaults
        let anchor = Self.load(from: defaults)
        accumulated = anchor.accumulated
        laps = anchor.laps
        isRunning = false
        runStart = nil
        runStartedAt = nil
        if anchor.running {
            // The process was killed mid-run. What the wall clock says has
            // passed since the anchor's start is banked at once; the run
            // then restarts from "now" on the monotonic clock, so it is
            // exact from here on.
            let since = clock.wallDate().timeIntervalSince(anchor.startDate)
            accumulated += Duration.seconds(max(0, since))
            runStart = clock.now()
            runStartedAt = clock.wallDate()
            isRunning = true
            Self.logger.notice("Stopwatch recovered after relaunch, running, \(self.accumulated.components.seconds, privacy: .public)s banked")
        }
    }

    var phase: Phase {
        if isRunning { return .running }
        return accumulated > .zero ? .paused : .idle
    }

    /// Localisation key of the main button in the current phase (brief
    /// §5.1): Start / Pause / Resume.
    var mainButtonKey: String {
        switch phase {
        case .idle: "sw.start"
        case .running: "sw.pause"
        case .paused: "sw.resume"
        }
    }

    /// Laps can be taken only while running (brief §5.3).
    var canLap: Bool { isRunning }

    /// The elapsed time now.
    var elapsed: Duration {
        accumulated + currentRun
    }

    /// The current, not yet banked run; `.zero` while not running.
    private var currentRun: Duration {
        guard isRunning, let runStart else { return .zero }
        return clock.duration(from: runStart, to: clock.now())
    }

    /// Start from idle, or resume from paused.
    func start() {
        guard !isRunning else { return }
        runStart = clock.now()
        runStartedAt = clock.wallDate()
        isRunning = true
        persist()
    }

    /// Bank the run and stop the clock.
    func pause() {
        guard isRunning else { return }
        accumulated += currentRun
        runStart = nil
        runStartedAt = nil
        isRunning = false
        persist()
    }

    /// The main button: start / pause / resume.
    func toggle() {
        switch phase {
        case .idle, .paused: start()
        case .running: pause()
        }
    }

    /// Take a lap: the split is the time since the previous lap, the total
    /// the elapsed time at the lap. Only while running; ignored otherwise.
    func lap() {
        guard isRunning else { return }
        let total = elapsed
        let previous = laps.last?.total ?? .zero
        laps.append(Lap(split: total - previous, total: total))
        persist()
    }

    /// Reset: zero the time, drop the laps, back to idle.
    func reset() {
        accumulated = .zero
        runStart = nil
        runStartedAt = nil
        isRunning = false
        laps = []
        persist()
    }

    #if DEBUG
    /// Puts the stopwatch straight into a prepared state (the screenshot
    /// matrix, `-mxSeed stopwatch-*`). Debug only; nothing in the app calls
    /// it. On the frozen Debug clock a "running" stopwatch holds its digits.
    func debugRestore(running: Bool, accumulated: Duration, laps: [Lap]) {
        self.accumulated = accumulated
        self.laps = laps
        isRunning = false
        runStart = nil
        runStartedAt = nil
        if running {
            runStart = clock.now()
            runStartedAt = clock.wallDate()
            isRunning = true
        }
        persist()
    }
    #endif

    /// Write the current state as the recovery anchor.
    private func persist() {
        let anchor = Anchor(running: isRunning, accumulated: accumulated,
                            startDate: runStartedAt ?? Date(timeIntervalSince1970: 0), laps: laps)
        if let data = try? JSONEncoder().encode(anchor) {
            defaults.set(data, forKey: Key.anchor)
        }
    }

    /// Read the recovery anchor, or an idle stopwatch when there is none or
    /// it cannot be decoded.
    private static func load(from defaults: UserDefaults) -> Anchor {
        guard let data = defaults.data(forKey: Key.anchor),
              let anchor = (try? JSONDecoder().decode(Anchor.self, from: data)) else {
            return Anchor(running: false, accumulated: .zero,
                          startDate: Date(timeIntervalSince1970: 0), laps: [])
        }
        return anchor
    }
}
