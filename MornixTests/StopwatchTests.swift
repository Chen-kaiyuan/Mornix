import Foundation
import Testing
@testable import Mornix

/// `X.XX` seconds, exactly. `.seconds(3923.45)` is a hair below 3923.45
/// and truncates to `.44`, so hundredths are built from milliseconds.
private func sec(_ seconds: Int64, _ hundredths: Int64 = 0) -> Duration {
    .seconds(seconds) + .milliseconds(hundredths * 10)
}

/// The stopwatch (brief §6.1, items 7–10): formatting, laps, the phase
/// machine and kill-and-relaunch recovery.
///
/// No test sleeps: the stopwatch is given a fake `StopwatchClock` whose
/// reading the test moves by hand — the same seam production uses for
/// `ContinuousClock`.
@Suite("Stopwatch")
struct StopwatchTests {
    /// A monotonic clock the test advances by hand.
    private final class FakeStopwatchClock: StopwatchClock, @unchecked Sendable {
        /// One reading: nanoseconds since the clock was made.
        struct Hand: StopwatchInstant {
            let nanos: Int64
        }

        private let lock = NSLock()
        private var reading: Int64 = 0
        private var wall: Date

        init(wall: Date) {
            self.wall = wall
        }

        func now() -> any StopwatchInstant {
            lock.lock(); defer { lock.unlock() }
            return Hand(nanos: reading)
        }

        func duration(from start: any StopwatchInstant, to end: any StopwatchInstant) -> Duration {
            guard let a = start as? Hand, let b = end as? Hand else { return .zero }
            return .nanoseconds(max(0, b.nanos - a.nanos))
        }

        func wallDate() -> Date {
            lock.lock(); defer { lock.unlock() }
            return wall
        }

        /// Advance the reading and the wall clock together, by whole
        /// milliseconds — time passing normally.
        func advance(milliseconds: Int64) {
            lock.lock(); defer { lock.unlock() }
            reading += milliseconds * 1_000_000
            wall = wall.addingTimeInterval(TimeInterval(milliseconds) / 1000)
        }

        /// Move only the wall clock: the system time being changed.
        func moveWall(by seconds: TimeInterval) {
            lock.lock(); defer { lock.unlock() }
            wall = wall.addingTimeInterval(seconds)
        }
    }

    private func isolatedDefaults() -> UserDefaults {
        let name = "stopwatch-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    private static let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    private static func clock(at wall: Date = epoch) -> FakeStopwatchClock {
        FakeStopwatchClock(wall: wall)
    }

    // MARK: - 7. Formatting (brief §5.4)

    /// Minutes are always two digits, `00:30.00` — DESIGN.md §9.2-4 shows
    /// the running stopwatch as "00:35.44" and the prototype pads minutes to
    /// two. The brief's `0:00.00` / `0:30.00` differ here (M3 report, 偏差).
    @Test("mm:ss.cc under an hour, h:mm:ss.cc from an hour up")
    func formatting() {
        #expect(StopwatchFormat.string(.zero) == "00:00.00")
        #expect(StopwatchFormat.string(.seconds(30)) == "00:30.00")
        #expect(StopwatchFormat.string(sec(59, 99)) == "00:59.99")
        #expect(StopwatchFormat.string(sec(3600)) == "1:00:00.00")
        #expect(StopwatchFormat.string(sec(3923, 45)) == "1:05:23.45")
        #expect(StopwatchFormat.string(sec(11107, 90)) == "3:05:07.90")
    }

    @Test("the switch to the hour format happens at exactly one hour")
    func hourSwitch() {
        let last = StopwatchFormat.parts(sec(3599, 99))
        #expect(!last.hasHours && last.rendered == "59:59.99")
        let hour = StopwatchFormat.parts(sec(3600))
        #expect(hour.hasHours && hour.main == "1:00:00" && hour.hundredths == "00")
        let long = StopwatchFormat.parts(sec(11107, 90))
        #expect(long.main == "3:05:07" && long.hundredths == "90" && long.rendered == "3:05:07.90")
    }

    @Test("hundredths are truncated, never rounded up: 59.999 reads 59.99")
    func hundredthsTruncate() {
        #expect(StopwatchFormat.string(.milliseconds(999)) == "00:00.99")
        #expect(StopwatchFormat.string(.seconds(59) + .microseconds(999_999)) == "00:59.99")
    }

    /// M6: the VoiceOver name of a time is a sentence in the app's language,
    /// with the hundredths left out. Fixed strings rather than a comparison
    /// against the formatter itself, so a wording change shows up.
    @Test("the spoken time is a sentence in English and in Chinese")
    func spoken() {
        let en = Locale(identifier: "en_US")
        let zh = Locale(identifier: "zh_CN")
        #expect(StopwatchFormat.spoken(.zero, locale: en) == "0 seconds")
        #expect(StopwatchFormat.spoken(.seconds(30), locale: en) == "30 seconds")
        #expect(StopwatchFormat.spoken(.seconds(203) + .milliseconds(10), locale: en) == "3 minutes, 23 seconds")
        #expect(StopwatchFormat.spoken(.seconds(3923), locale: en) == "1 hour, 5 minutes")
        #expect(StopwatchFormat.spoken(.seconds(203), locale: zh) == "3分钟23秒钟")
        #expect(StopwatchFormat.spoken(.seconds(30), locale: zh) == "30秒钟")
    }

    /// M8-C1: the same sentence in Traditional Chinese. The system formats
    /// it in the `zh_HK` locale — `.zhHant.locale` — so the wording follows
    /// the language with no key of its own; this pins that it really is the
    /// Traditional one (分鐘, not 分钟) and not the Simplified locale's.
    @Test("the spoken time is a Traditional Chinese sentence for the zh-Hant locale")
    func spokenTraditionalChinese() {
        let hant = MxAppLanguage.zhHant.locale
        #expect(hant.identifier == "zh_HK")
        #expect(StopwatchFormat.spoken(.seconds(203), locale: hant) == "3分鐘23秒")
        #expect(StopwatchFormat.spoken(.seconds(30), locale: hant) == "30秒")
        #expect(StopwatchFormat.spoken(.seconds(3923), locale: hant) == "1小時5分鐘")
        // … and it is not what the Simplified locale says.
        #expect(StopwatchFormat.spoken(.seconds(203), locale: MxAppLanguage.zhHans.locale) == "3分钟23秒钟")
    }

    // MARK: - 8. Laps (brief §5.3; AGENT-GUIDE acceptance 4)

    @Test("laps at 0:30, 0:45 and 1:40 split 30 / 15 / 55 seconds")
    @MainActor
    func laps() {
        let clock = Self.clock()
        let sw = Stopwatch(clock: clock, defaults: isolatedDefaults())
        sw.start()
        clock.advance(milliseconds: 30_000)
        sw.lap()
        clock.advance(milliseconds: 15_000)
        sw.lap()
        clock.advance(milliseconds: 55_000)
        sw.lap()
        #expect(sw.laps == [
            .init(split: sec(30), total: sec(30)),
            .init(split: sec(15), total: sec(45)),
            .init(split: sec(55), total: sec(100)),
        ])
        #expect(StopwatchFormat.string(sw.elapsed) == "01:40.00")
    }

    @Test("a lap counts only running time, across a pause")
    @MainActor
    func lapAcrossPause() {
        let clock = Self.clock()
        let sw = Stopwatch(clock: clock, defaults: isolatedDefaults())
        sw.start()
        clock.advance(milliseconds: 30_000)
        sw.lap()
        clock.advance(milliseconds: 10_000)
        sw.pause()
        // Paused time is not elapsed time, and a lap is refused meanwhile.
        clock.advance(milliseconds: 9_000)
        sw.lap()
        #expect(sw.laps.count == 1)
        sw.toggle()
        clock.advance(milliseconds: 15_000)
        sw.lap()
        #expect(sw.laps == [
            .init(split: sec(30), total: sec(30)),
            .init(split: sec(25), total: sec(55)),
        ])
    }

    // MARK: - 9. The phase machine (brief §5.1)

    @Test("start, pause, resume, pause, reset: phase, elapsed, button and lap at each step")
    @MainActor
    func stateMachine() {
        let clock = Self.clock()
        let sw = Stopwatch(clock: clock, defaults: isolatedDefaults())
        // Idle: nothing counted, Start offered, Lap unavailable.
        #expect(sw.phase == .idle)
        #expect(sw.elapsed == .zero && sw.mainButtonKey == "sw.start" && !sw.canLap)
        sw.toggle()
        #expect(sw.phase == .running && sw.mainButtonKey == "sw.pause" && sw.canLap)
        clock.advance(milliseconds: 12_340)
        #expect(sw.elapsed == sec(12, 34))
        sw.toggle()
        #expect(sw.phase == .paused && sw.mainButtonKey == "sw.resume" && !sw.canLap)
        #expect(sw.elapsed == sec(12, 34))
        clock.advance(milliseconds: 60_000)
        #expect(sw.elapsed == sec(12, 34), "a paused stopwatch does not count time")
        sw.toggle()
        #expect(sw.phase == .running && sw.mainButtonKey == "sw.pause" && sw.canLap)
        #expect(sw.elapsed == sec(12, 34))
        clock.advance(milliseconds: 5_000)
        #expect(sw.elapsed == sec(17, 34))
        sw.toggle()
        #expect(sw.phase == .paused && sw.mainButtonKey == "sw.resume" && !sw.canLap)
        #expect(sw.elapsed == sec(17, 34))
        sw.lap()
        #expect(sw.laps.isEmpty)
        sw.reset()
        #expect(sw.phase == .idle && sw.elapsed == .zero && sw.laps.isEmpty)
        #expect(sw.mainButtonKey == "sw.start" && !sw.canLap)
    }

    @Test("ignored calls: start while running, pause while paused, lap while not running")
    @MainActor
    func ignoredCalls() {
        let clock = Self.clock()
        let sw = Stopwatch(clock: clock, defaults: isolatedDefaults())
        sw.pause()
        sw.lap()
        #expect(sw.phase == .idle && sw.laps.isEmpty)
        sw.start()
        clock.advance(milliseconds: 8_000)
        // A second start must not restart the run.
        sw.start()
        #expect(sw.elapsed == sec(8))
        clock.advance(milliseconds: 2_000)
        #expect(sw.elapsed == sec(10))
        sw.pause()
        sw.pause()
        #expect(sw.phase == .paused && sw.elapsed == sec(10))
    }

    // MARK: - 10. Recovery after the process is killed (brief §5.2 b)

    @Test("killed while running: the new instance adds the wall-clock time since the anchor")
    @MainActor
    func recoversRunning() {
        let defaults = isolatedDefaults()
        let clock = Self.clock()
        let before = Stopwatch(clock: clock, defaults: defaults)
        before.start()
        clock.advance(milliseconds: 30_000)
        before.lap()
        clock.advance(milliseconds: 10_000)
        // "Killed" here: `before` is never touched again. The anchor on disk
        // says running, 0 banked, started at the epoch, one lap. The process
        // comes back 60 s later.
        let relaunched = Stopwatch(clock: Self.clock(at: Self.epoch.addingTimeInterval(100)), defaults: defaults)
        #expect(relaunched.phase == .running && relaunched.canLap && relaunched.mainButtonKey == "sw.pause")
        #expect(relaunched.elapsed == sec(100))
        #expect(relaunched.laps == [.init(split: sec(30), total: sec(30))])
    }

    @Test("after recovery the run is exact again on the monotonic clock")
    @MainActor
    func exactAfterRecovery() {
        let defaults = isolatedDefaults()
        let clock = Self.clock()
        Stopwatch(clock: clock, defaults: defaults).start()
        clock.advance(milliseconds: 45_000)
        let second = Self.clock(at: clock.wallDate().addingTimeInterval(20))
        let relaunched = Stopwatch(clock: second, defaults: defaults)
        #expect(relaunched.elapsed == sec(65))
        second.advance(milliseconds: 1_500)
        #expect(relaunched.elapsed == sec(66, 50))
        // Only the dead period depends on the wall clock: a system-time
        // change from here on does not move the reading.
        second.moveWall(by: 3600)
        #expect(relaunched.elapsed == sec(66, 50))
        second.advance(milliseconds: 500)
        #expect(relaunched.elapsed == sec(67))
    }

    @Test("a wall clock that went backwards never makes the recovered time negative")
    @MainActor
    func recoveryWithBackwardsClock() {
        let defaults = isolatedDefaults()
        let clock = Self.clock()
        let before = Stopwatch(clock: clock, defaults: defaults)
        before.start()
        clock.advance(milliseconds: 20_000)
        before.pause()
        // Resumed at the epoch + 20 s, then killed.
        before.toggle()
        let relaunched = Stopwatch(clock: Self.clock(at: Self.epoch.addingTimeInterval(-3600)), defaults: defaults)
        #expect(relaunched.phase == .running)
        #expect(relaunched.elapsed == sec(20), "only the banked time; nothing is subtracted")
    }

    @Test("killed while paused: the new instance is paused, same elapsed time and laps")
    @MainActor
    func recoversPaused() {
        let defaults = isolatedDefaults()
        let clock = Self.clock()
        let before = Stopwatch(clock: clock, defaults: defaults)
        before.start()
        clock.advance(milliseconds: 30_000)
        before.lap()
        clock.advance(milliseconds: 15_000)
        before.lap()
        clock.advance(milliseconds: 55_000)
        before.pause()
        // "Killed", relaunched a day later: the wall clock plays no part.
        let relaunched = Stopwatch(clock: Self.clock(at: Self.epoch.addingTimeInterval(86_400)), defaults: defaults)
        #expect(relaunched.phase == .paused)
        #expect(relaunched.mainButtonKey == "sw.resume" && !relaunched.canLap)
        #expect(relaunched.elapsed == sec(100))
        #expect(relaunched.laps.map(\.split) == [sec(30), sec(15)])
        // A reset after recovery persists: the next launch is idle too.
        relaunched.reset()
        let next = Stopwatch(clock: Self.clock(), defaults: defaults)
        #expect(next.phase == .idle && next.elapsed == .zero && next.laps.isEmpty)
    }

    @Test("an unreadable anchor is an idle stopwatch, not a crash")
    @MainActor
    func corruptAnchor() {
        let defaults = isolatedDefaults()
        defaults.set(Data("not json".utf8), forKey: "stopwatch.anchor")
        let sw = Stopwatch(clock: Self.clock(), defaults: defaults)
        #expect(sw.phase == .idle && sw.elapsed == .zero && sw.laps.isEmpty)
    }

    #if DEBUG
    @Test("the screenshot seeds: 1:05:23.45 running, 03:23.10 paused with five laps")
    @MainActor
    func debugSeeds() {
        let running = Stopwatch(clock: Self.clock(), defaults: isolatedDefaults())
        #expect(DebugSeeds.stopwatch(named: "stopwatch-running", into: running))
        #expect(running.phase == .running && StopwatchFormat.string(running.elapsed) == "1:05:23.45")
        let paused = Stopwatch(clock: Self.clock(), defaults: isolatedDefaults())
        #expect(DebugSeeds.stopwatch(named: "stopwatch-paused", into: paused))
        #expect(paused.phase == .paused && StopwatchFormat.string(paused.elapsed) == "03:23.10")
        #expect(paused.laps.count == 5)
        #expect(paused.laps.map(\.split).map(StopwatchFormat.string) == ["00:30.00", "00:15.00", "00:55.00", "01:01.00", "00:42.10"])
        #expect(DebugSeeds.stopwatch(named: "no-such-seed", into: paused) == false)
    }

    /// The M4 share-card seeds: exactly 30 and 31 laps, paused, with the
    /// total the last lap ended at.
    @Test("the M4 screenshot seeds: 30 and 31 laps, paused, totals consistent")
    @MainActor
    func debugShareSeeds() {
        for (name, count) in [("stopwatch-thirtyLaps", 30), ("stopwatch-thirtyOneLaps", 31)] {
            let watch = Stopwatch(clock: Self.clock(), defaults: isolatedDefaults())
            #expect(DebugSeeds.stopwatch(named: name, into: watch))
            #expect(watch.phase == .paused)
            #expect(watch.laps.count == count)
            #expect(watch.elapsed == watch.laps.last?.total)
            #expect(!watch.isRunning && watch.elapsed > .zero, "\(name) must have a result to share")
        }
        #expect(DebugSeeds.laps(3).map(\.total).map(StopwatchFormat.string) == ["00:00.70", "00:01.40", "00:02.10"])
        // 30 × 0.70 s + one 0.95 s (the 15th) = 21.95 s.
        #expect(StopwatchFormat.string(DebugSeeds.laps(31).last!.total) == "00:21.95")
    }
    #endif
}

/// The asset values the stopwatch's hundredths colour rests on (the
/// coordinator's decision B, M3). `StopwatchDisplay` paints the running
/// hundredths `mxAccentInk`; SwiftUI `foregroundStyle` colours cannot be
/// read back from a test, so what is pinned here is the reason for that
/// choice — the numbers — read from the compiled asset catalogue.
@Suite("Stopwatch · hundredths colour")
struct StopwatchHundredthsColorTests {
    /// The WCAG floor for normal-size text (DESIGN.md: "所有文字对比度 ≥ 4.5:1").
    private static let floor = 4.5

    @Test("MxAccentInk as text on the page background reaches 4.5:1 in both appearances")
    func accentInkPasses() {
        for dark in [false, true] {
            let ratio = TestColor.contrast(TestColor.rgba("MxAccentInk", dark: dark),
                                           TestColor.rgba("MxBackground", dark: dark))
            #expect(ratio >= Self.floor, "\(dark ? "dark" : "light"): MxAccentInk on MxBackground is \(ratio)")
        }
    }

    @Test("MxAccentInk reads better than MxAccent on the page background")
    func accentInkBeatsAccent() {
        for dark in [false, true] {
            let background = TestColor.rgba("MxBackground", dark: dark)
            let ink = TestColor.contrast(TestColor.rgba("MxAccentInk", dark: dark), background)
            let accent = TestColor.contrast(TestColor.rgba("MxAccent", dark: dark), background)
            #expect(ink > accent, "\(dark ? "dark" : "light"): MxAccentInk \(ink) vs MxAccent \(accent)")
        }
    }

    /// The number the decision turns on: the fill colour used as text fails
    /// the WCAG AA floor in the light appearance. If the asset ever changes
    /// so that it passes, this records that the reason for the choice is
    /// gone — the choice itself stays (it is the design system's rule).
    @Test("MxAccent as text would fail 4.5:1 in light")
    func accentFailsInLight() {
        let light = TestColor.contrast(TestColor.rgba("MxAccent", dark: false),
                                       TestColor.rgba("MxBackground", dark: false))
        #expect(light < Self.floor, "MxAccent on MxBackground in light is \(light)")
    }
}
