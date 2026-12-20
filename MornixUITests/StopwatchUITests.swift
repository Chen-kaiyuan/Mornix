import XCTest

/// M3 stopwatch flow (brief §6.2): start, pause, the Lap button keeping its
/// place while disabled, and reset.
///
/// The stopwatch uses the real `ContinuousClock` here (the `-mxSeed
/// stopwatch-idle` store is clean and idle, on throwaway defaults), so the
/// elapsed time is measured, not scripted. The app is launched with `-mxNow`
/// like every other UI test, which does not affect the stopwatch.
@MainActor
final class StopwatchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "stopwatch", "-mxLang", lang, "-mxHourCycle", "24",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "stopwatch-idle",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
            "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
        ]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// The displayed time, `mm:ss.cc` or `h:mm:ss.cc`.
    ///
    /// Since M6 the element's *name* is a sentence for VoiceOver ("3 minutes,
    /// 23 seconds") and the reading as drawn is its *value*.
    private func time(_ app: XCUIApplication) -> String {
        reading(element(app, "mx.stopwatch.time"))
    }

    /// What a cell shows, as text. A time cell's name is its spoken sentence
    /// and its value the reading as drawn; a word cell ("Lap 2", "Split")
    /// has no value — XCUITest reports an empty string — so its name is the
    /// text.
    private func reading(_ e: XCUIElement) -> String {
        if let value = e.value as? String, !value.isEmpty { return value }
        return e.label
    }

    /// Parses `mm:ss.cc` into hundredths of a second.
    private func hundredths(_ rendered: String) -> Int? {
        let parts = rendered.split(separator: ":").map(String.init)
        guard parts.count == 2, let m = Int(parts[0]) else { return nil }
        let sec = parts[1].split(separator: ".").map(String.init)
        guard sec.count == 2, let s = Int(sec[0]), let c = Int(sec[1]) else { return nil }
        return (m * 60 + s) * 100 + c
    }

    private func tapCenter(_ app: XCUIApplication, _ e: XCUIElement) {
        let f = e.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
    }

    private func waitUntil(_ what: String, timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    // MARK: - Idle

    func testIdleStopwatchReadsZeroAndOffersStart() throws {
        let app = launch()
        waitFor(app, "mx.stopwatch.time")
        XCTAssertEqual(time(app), "00:00.00")
        XCTAssertEqual(element(app, "mx.stopwatch.main").label, "Start")
        // Lap and Reset are disabled but in place at idle.
        XCTAssertFalse(element(app, "mx.stopwatch.lap").isEnabled)
        XCTAssertFalse(element(app, "mx.stopwatch.reset").isEnabled)
        XCTAssertEqual(element(app, "mx.stopwatch.reset").label, "Reset")
        // No lap table without laps.
        XCTAssertFalse(element(app, "mx.stopwatch.lapHeader").exists)
        // Three h44 buttons.
        for id in ["mx.stopwatch.lap", "mx.stopwatch.main", "mx.stopwatch.reset"] {
            XCTAssertEqual(element(app, id).frame.height, 44, accuracy: 1, "\(id) height")
        }
    }

    // MARK: - Start, pause, resume, reset (AGENT-GUIDE acceptance 6)

    func testStartPauseResumeReset() throws {
        let app = launch()
        waitFor(app, "mx.stopwatch.time")
        let main = waitFor(app, "mx.stopwatch.main")
        let lap = element(app, "mx.stopwatch.lap")
        let reset = element(app, "mx.stopwatch.reset")

        // The frame of the Lap button before anything happens.
        let lapFrameIdle = lap.frame

        main.tap()
        waitUntil("Start to become Pause") { self.element(app, "mx.stopwatch.main").label == "Pause" }
        XCTAssertTrue(lap.isEnabled, "Lap must be enabled while running")
        XCTAssertTrue(reset.isEnabled, "Reset must be enabled once time has been counted")

        // Let it run for at least 1.2 s.
        Thread.sleep(forTimeInterval: 1.2)
        waitUntil("the display to pass 1.00") { (self.hundredths(self.time(app)) ?? 0) >= 100 }
        let runningFrame = lap.frame
        XCTAssertEqual(runningFrame.origin.x, lapFrameIdle.origin.x, accuracy: 0.5, "Lap moved horizontally when it became enabled")
        XCTAssertEqual(runningFrame.origin.y, lapFrameIdle.origin.y, accuracy: 0.5, "Lap moved vertically when it became enabled")
        XCTAssertEqual(runningFrame.width, lapFrameIdle.width, accuracy: 0.5, "Lap changed width when it became enabled")
        XCTAssertEqual(runningFrame.height, lapFrameIdle.height, accuracy: 0.5, "Lap changed height when it became enabled")

        main.tap()
        waitUntil("Pause to become Resume") { self.element(app, "mx.stopwatch.main").label == "Resume" }
        let paused = time(app)
        XCTAssertGreaterThanOrEqual(hundredths(paused) ?? 0, 100, "after 1.2 s the paused time is \(paused)")
        // Paused: Lap is disabled and exactly where it was.
        //
        // The brief asks for `isHittable == false`. On this XCUITest a
        // disabled SwiftUI button still reports `isHittable == true` (it only
        // says the element is on screen and can be reached by a tap), so
        // that cannot be asserted; see the M3 report, 偏差. Disabled is
        // proven here by `isEnabled`, and below by a tap on the button's
        // centre doing nothing.
        XCTAssertFalse(lap.isEnabled, "Lap must be disabled while paused")
        XCTAssertEqual(lap.frame.origin.x, runningFrame.origin.x, accuracy: 0.5, "Lap moved when it was disabled")
        XCTAssertEqual(lap.frame.origin.y, runningFrame.origin.y, accuracy: 0.5, "Lap moved when it was disabled")
        XCTAssertEqual(lap.frame.width, runningFrame.width, accuracy: 0.5, "Lap changed width when it was disabled")
        XCTAssertEqual(lap.frame.height, runningFrame.height, accuracy: 0.5, "Lap changed height when it was disabled")

        // The time holds while paused — and a tap on the disabled Lap button
        // neither takes a lap nor restarts the clock.
        let rowsBefore = app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapRow").count
        tapCenter(app, lap)
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertEqual(time(app), paused, "the paused time moved on")
        XCTAssertEqual(element(app, "mx.stopwatch.main").label, "Resume", "a tap on the disabled Lap button restarted the stopwatch")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapRow").count, rowsBefore,
                       "a tap on the disabled Lap button took a lap")

        // Resume: the time goes on from where it stopped.
        main.tap()
        waitUntil("Resume to become Pause") { self.element(app, "mx.stopwatch.main").label == "Pause" }
        waitUntil("the time to pass the paused value") { (self.hundredths(self.time(app)) ?? 0) > (self.hundredths(paused) ?? 0) }
        main.tap()
        waitUntil("Pause to become Resume") { self.element(app, "mx.stopwatch.main").label == "Resume" }

        // Reset: back to zero and Start.
        reset.tap()
        waitUntil("the time to read zero") { self.time(app) == "00:00.00" }
        XCTAssertEqual(element(app, "mx.stopwatch.main").label, "Start")
        XCTAssertFalse(lap.isEnabled)
        XCTAssertFalse(reset.isEnabled)
        XCTAssertEqual(lap.frame.origin.y, lapFrameIdle.origin.y, accuracy: 0.5, "Lap moved after the reset")
    }

    // MARK: - Laps

    func testLapsAreListedNewestFirstWithSplitAndTotal() throws {
        let app = launch()
        waitFor(app, "mx.stopwatch.time")
        let main = element(app, "mx.stopwatch.main")
        let lap = element(app, "mx.stopwatch.lap")

        main.tap()
        waitUntil("Lap to become enabled") { self.element(app, "mx.stopwatch.lap").isEnabled }
        // A lap right after the start, then one about a second later.
        lap.tap()
        waitUntil("the first lap row") { self.element(app, "mx.stopwatch.lapHeader").exists }
        XCTAssertTrue(element(app, "mx.stopwatch.lapRow").exists, "a lap row must show after the first lap")
        Thread.sleep(forTimeInterval: 1.0)
        lap.tap()
        waitUntil("two lap rows") {
            app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapRow").count >= 6
        }

        main.tap()
        waitUntil("Pause to become Resume") { self.element(app, "mx.stopwatch.main").label == "Resume" }

        // Header: Lap | Split | Total.
        let headers = app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapHeader").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(headers, ["Lap", "Split", "Total"])

        // Each row is three cells: "Lap N", split, total. Newest first, so
        // the first row is Lap 2 and its split is about a second.
        let cells = app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapRow").allElementsBoundByIndex.map(reading)
        XCTAssertEqual(cells.count, 6, "two laps × three cells: \(cells)")
        XCTAssertEqual(cells[0], "Lap 2")
        XCTAssertEqual(cells[3], "Lap 1")
        let split2 = hundredths(cells[1]) ?? -1
        let total2 = hundredths(cells[2]) ?? -1
        let total1 = hundredths(cells[5]) ?? -1
        XCTAssertGreaterThanOrEqual(split2, 90, "the second split is \(cells[1])")
        // The second lap is taken after a 1 s sleep, but XCUITest's own tap
        // latency sits on top of that: measured 1.73 s once under load
        // (M4 review; the same test also failed once in the M3 review run),
        // against a 1.50 s ceiling. The bound covers that latency only —
        // the arithmetic check below (total₂ − total₁ = split₂) is what
        // proves the values are consistent, and it is untouched.
        XCTAssertLessThanOrEqual(split2, 250, "the second split is \(cells[1])")
        // total₂ = total₁ + split₂. Each value is truncated to the hundredth
        // on its own, so the displayed difference may be one hundredth off
        // the displayed split (0.369 → 0.36, 1.804 → 1.80, split 1.435 →
        // 1.43: 1.80 − 0.36 = 1.44). Allow that one hundredth.
        XCTAssertLessThanOrEqual(abs((total2 - total1) - split2), 1,
                                 "total₂ − total₁ ≠ split₂: \(cells[2]) − \(cells[5]) ≠ \(cells[1])")
        XCTAssertGreaterThan(total1, 0)

        // Reset clears the table.
        element(app, "mx.stopwatch.reset").tap()
        waitUntil("the lap table to go") { !self.element(app, "mx.stopwatch.lapHeader").exists }
        XCTAssertEqual(time(app), "00:00.00")
    }

    // MARK: - Chinese labels

    func testChineseLabels() throws {
        let app = launch(lang: "zh")
        waitFor(app, "mx.stopwatch.time")
        XCTAssertEqual(element(app, "mx.stopwatch.main").label, "启动")
        XCTAssertEqual(element(app, "mx.stopwatch.lap").label, "计次")
        XCTAssertEqual(element(app, "mx.stopwatch.reset").label, "重置")
        element(app, "mx.stopwatch.main").tap()
        waitUntil("the main button to read 暂停") { self.element(app, "mx.stopwatch.main").label == "暂停" }
        // Pause, then resume.
        element(app, "mx.stopwatch.main").tap()
        waitUntil("the main button to read 继续") { self.element(app, "mx.stopwatch.main").label == "继续" }
        XCTAssertFalse(element(app, "mx.stopwatch.lap").isEnabled, "Lap must be disabled while paused")
        element(app, "mx.stopwatch.main").tap()
        waitUntil("the main button to read 暂停") { self.element(app, "mx.stopwatch.main").label == "暂停" }
        waitUntil("Lap to become enabled again") { self.element(app, "mx.stopwatch.lap").isEnabled }
        element(app, "mx.stopwatch.lap").tap()
        waitFor(app, "mx.stopwatch.lapRow")
        element(app, "mx.stopwatch.main").tap()
        waitUntil("the main button to read 继续") { self.element(app, "mx.stopwatch.main").label == "继续" }
        let headers = app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapHeader").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(headers, ["计次", "单圈", "累计"])
        XCTAssertEqual(element(app, "mx.stopwatch.lapRow").label, "计次 1")
    }

    // MARK: - Seeded states (the screenshot matrix's own seeds)

    /// `-mxSeed stopwatch-paused`: 03:23.10 with five laps, newest first.
    func testPausedSeedShowsFiveLapsNewestFirst() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "stopwatch", "-mxLang", "en", "-mxHourCycle", "24",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "stopwatch-paused",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        waitFor(app, "mx.stopwatch.time")
        XCTAssertEqual(time(app), "03:23.10")
        XCTAssertEqual(element(app, "mx.stopwatch.main").label, "Resume")
        let cells = app.descendants(matching: .any).matching(identifier: "mx.stopwatch.lapRow").allElementsBoundByIndex.map(reading)
        XCTAssertEqual(cells, [
            "Lap 5", "00:42.10", "03:23.10",
            "Lap 4", "01:01.00", "02:41.00",
            "Lap 3", "00:55.00", "01:40.00",
            "Lap 2", "00:15.00", "00:45.00",
            "Lap 1", "00:30.00", "00:30.00",
        ])
    }
}
