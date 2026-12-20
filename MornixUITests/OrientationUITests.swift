import XCTest

/// M6 landscape (brief §2.4): the app stays portrait on every page except
/// the ringing page, which lays out time left and buttons right.
///
/// The Info.plist allows three iPhone orientations; `MxAppDelegate` narrows
/// that to portrait unless an alarm is alerting. So on the four tab pages
/// and in the editor a rotation is refused by the system and the page keeps
/// its portrait frame — asserted here by measuring the app's window frame,
/// which does not change when the device is turned.
@MainActor
final class OrientationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        // `tearDownWithError` is not main-actor isolated; the reset is.
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + [
            "-mxNow", "2026-12-19T02:00:00Z", "-mxLang", "en", "-mxHourCycle", "12", "-mxTheme", "light",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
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

    /// Gives the rotation a moment, then waits until `condition` holds.
    private func settle(_ what: String, timeout: TimeInterval = 4, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    /// Turns the device and waits until the window has turned *and* the
    /// content has stopped rotating.
    ///
    /// The window frame flips first; the content's rotation animation runs on
    /// for about half a second after that, and frames read meanwhile come
    /// back transposed — measured on the SE: Stop read 37 × 161 in the
    /// portrait window, time 96 × 235.
    private func turn(_ app: XCUIApplication, to orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        let landscape = orientation.isLandscape
        settle("the window to turn") { (app.frame.width > app.frame.height) == landscape }
        Thread.sleep(forTimeInterval: 1.0)
    }

    // MARK: - (a) Every page but the ringing page stays portrait

    func testFourTabPagesStayPortraitWhenTheDeviceTurns() {
        for (tab, marker) in [("alarms", "mx.pageTitle"), ("clock", "mx.pageTitle"),
                              ("stopwatch", "mx.pageTitle"), ("settings", "mx.pageTitle")] {
            let app = launch(["-mxTab", tab, "-mxSeed", "alarm-states"])
            waitFor(app, marker)
            let before = app.frame
            XCUIDevice.shared.orientation = .landscapeLeft
            settle("\(tab): the rotation to be refused") {
                XCUIDevice.shared.orientation == .landscapeLeft
            }
            // Let any interface rotation finish.
            Thread.sleep(forTimeInterval: 1.5)
            let after = app.frame
            XCTAssertTrue(after.height > after.width,
                          "\(tab): the page rotated — frame \(after) (was \(before))")
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
    }

    func testEditorStaysPortraitWhenTheDeviceTurns() {
        let app = launch(["-mxTab", "alarms", "-mxSeed", "three", "-mxEditor", "edit"])
        waitFor(app, "mx.editor.save")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
        let after = app.frame
        XCTAssertTrue(after.height > after.width, "the editor rotated — frame \(after)")
        XCTAssertTrue(element(app, "mx.editor.save").isHittable, "Save must still be reachable")
    }

    // MARK: - (b) The ringing page turns

    func testRingingPageLaysOutTimeLeftAndButtonsRightInLandscape() {
        let app = launch(["-mxTab", "alarms", "-mxSeed", "ring", "-mxRing"])
        let time = waitFor(app, "mx.ring.time")
        waitFor(app, "mx.ring.stop")
        XCTAssertTrue(app.frame.height > app.frame.width, "the ringing page starts upright: \(app.frame)")

        turn(app, to: .landscapeLeft)

        let timeFrame = time.frame
        let stop = element(app, "mx.ring.stop")
        let snooze = element(app, "mx.ring.snooze")
        XCTAssertTrue(stop.frame.minX > timeFrame.maxX,
                      "Stop must sit right of the time: stop \(stop.frame), time \(timeFrame)")
        XCTAssertTrue(snooze.exists && snooze.frame.minX > timeFrame.maxX,
                      "Snooze must sit right of the time: \(snooze.frame), time \(timeFrame)")
        XCTAssertTrue(time.isHittable && stop.isHittable && snooze.isHittable,
                      "time, Stop and Snooze must all be reachable")
        // Both buttons fit the window's height.
        XCTAssertTrue(stop.frame.maxY <= app.frame.maxY, "Stop runs off the bottom: \(stop.frame), app \(app.frame)")
        XCTAssertTrue(stop.frame.minY >= app.frame.minY, "Stop runs off the top: \(stop.frame), app \(app.frame)")
        // Upright again once the device is turned back.
        turn(app, to: .portrait)
        let uprightTime = time.frame, uprightStop = element(app, "mx.ring.stop").frame
        XCTAssertTrue(uprightStop.minY > uprightTime.maxY,
                      "upright, Stop is below the time: \(uprightStop) vs \(uprightTime)")
    }

    // MARK: - Evidence: the frames and the landscape captures

    /// Writes the measured landscape frames to the log and captures the page
    /// on its side in both languages and both appearances. The ringing page is
    /// forced night, so the light and dark captures are expected to be the
    /// same image; both are taken so the report can say so from a comparison
    /// and not from the design document.
    func testRecordLandscapeFramesAndCapture() throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("mx-landscape", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // The default size in both languages and both appearances, then
        // `.accessibility1` (the brief's "five sizes" end) once: the point of
        // `ViewThatFits` is that the time steps down when the column is too
        // short for `display-ring`.
        let rounds: [(lang: String, theme: String, size: String)] = [
            ("zh", "light", "UICTContentSizeCategoryL"), ("zh", "dark", "UICTContentSizeCategoryL"),
            ("en", "light", "UICTContentSizeCategoryL"), ("en", "dark", "UICTContentSizeCategoryL"),
            ("en", "light", "UICTContentSizeCategoryAccessibilityM"),
            ("zh", "light", "UICTContentSizeCategoryAccessibilityM"),
        ]
        for round in rounds {
            let app = XCUIApplication()
            app.launchArguments = [
                "-mxTab", "alarms", "-mxSeed", "ring", "-mxRing", "-mxTheme", round.theme, "-mxLang", round.lang,
                "-mxNow", "2026-12-19T02:00:00Z", "-mxHourCycle", "12",
                "-UIPreferredContentSizeCategoryName", round.size,
                "-AppleLanguages", "(\(round.lang == "zh" ? "zh-Hans" : "en"))", "-AppleLocale", round.lang == "zh" ? "zh_CN" : "en_US",
            ]
            app.launch()
            let time = waitFor(app, "mx.ring.time")
            waitFor(app, "mx.ring.stop")
            let upright = "upright app \(app.frame) time \(time.frame)"
            turn(app, to: .landscapeLeft)
            let stop = element(app, "mx.ring.stop"), snooze = element(app, "mx.ring.snooze")
            let line = "MX-LANDSCAPE \(round.lang)/\(round.theme)/\(round.size): \(upright) | landscape app \(app.frame) "
                + "time \(time.frame) label \(element(app, "mx.ring.label").frame) "
                + "note \(element(app, "mx.ring.note").frame) "
                + "snooze \(snooze.frame) stop \(stop.frame) noAds \(element(app, "mx.ring.noAds").frame)"
            print(line)
            NSLog("%@", line)

            let name = round.size == "UICTContentSizeCategoryL"
                ? "m6-ring-landscape-\(round.lang)-\(round.theme).png"
                : "m6-ring-landscape-\(round.lang)-\(round.theme)-ax1.png"
            // The layout contract holds at every size recorded here.
            XCTAssertTrue(stop.frame.minX > time.frame.maxX, "Stop must sit right of the time: \(stop.frame), time \(time.frame)")
            XCTAssertTrue(stop.frame.maxY <= app.frame.maxY && stop.frame.minY >= app.frame.minY,
                          "Stop runs off the window: \(stop.frame), app \(app.frame)")
            XCTAssertTrue(time.isHittable && stop.isHittable && snooze.isHittable, "time, Stop and Snooze must be reachable")

            let png = XCUIScreen.main.screenshot().pngRepresentation
            try png.write(to: dir.appendingPathComponent(name))
            MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
            app.terminate()
        }
        // Where the runner process can read them back.
        let attach = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attach.name = "mx-landscape-dir"
        attach.lifetime = .keepAlways
        add(attach)
        NSLog("MX-LANDSCAPE-DIR %@", dir.path)
    }
}
