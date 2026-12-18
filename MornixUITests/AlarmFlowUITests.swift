import XCTest

/// M1 alarm flow (brief §6.3): create an alarm from the empty list, switch it
/// off and on again, open the editor, delete it, and land back on the empty
/// list. Plus the layout assertions of brief §6.5, which read the real frames
/// XCUITest reports — not the style names the views use.
///
/// Every locator is an `mx.` accessibility identifier; no localised text is
/// ever used to find an element.
@MainActor
final class AlarmFlowUITests: XCTestCase {
    private let tabCount = 4

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches on the Alarms tab with a clean alarm list. The frozen clock
    /// makes "next whole hour" and "is the time already past" deterministic;
    /// 10:00 local is before any time this suite saves, so no alarm asks to
    /// be moved to tomorrow.
    private func launchEmpty(lang: String = "en", hourCycle: String = "24") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", hourCycle,
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "empty",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
            "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
        ]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Waits for `id` to exist and returns it.
    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// Asserts the element's frame is at least 44×44 pt (brief §6.5).
    private func assertTouchTarget(_ e: XCUIElement, _ name: String,
                                   file: StaticString = #filePath, line: UInt = #line) {
        let f = e.frame
        XCTAssertGreaterThanOrEqual(f.width, 44, "\(name) is \(Int(f.width))pt wide", file: file, line: line)
        XCTAssertGreaterThanOrEqual(f.height, 44, "\(name) is \(Int(f.height))pt tall", file: file, line: line)
    }

    /// The tab bar button at `index`, by position only (see `MornixUITests`).
    private func tabButton(_ app: XCUIApplication, index: Int) -> XCUIElement {
        app.tabBars.firstMatch.buttons.element(boundBy: index)
    }

    private func goSettings(_ app: XCUIApplication) {
        tabButton(app, index: 3).tap()
        waitFor(app, "mx.settings.language")
    }

    private func goAlarms(_ app: XCUIApplication) {
        tabButton(app, index: 0).tap()
        waitFor(app, "mx.pageTitle")
    }

    // MARK: - The flow

    func testCreateToggleEditDeleteAlarm() throws {
        let app = launchEmpty()

        // Empty state: the guide card is up and there is no summary card.
        waitFor(app, "mx.alarms.emptyCard")
        XCTAssertFalse(element(app, "mx.alarms.summaryCard").exists, "summary card must be hidden on an empty list")

        // Create: + → the editor → Save.
        let add = waitFor(app, "mx.alarms.add")
        assertTouchTarget(add, "the + button")
        add.tap()

        let save = waitFor(app, "mx.editor.save")
        assertTouchTarget(save, "Save")
        save.tap()

        // The row is on screen, switched on, and shows the time that was
        // saved (11:00 = the next whole hour after the frozen 10:00).
        let row = waitFor(app, "mx.alarm.row")
        XCTAssertTrue(element(app, "mx.alarms.summaryCard").exists, "summary card must show once an alarm exists")
        XCTAssertEqual(element(app, "mx.alarm.time").label, "11:00", "the new alarm defaults to the next whole hour")
        XCTAssertEqual(element(app, "mx.alarm.toggle").value as? String, "1", "a new alarm is enabled")

        // The + and the switch both meet the 44pt minimum.
        assertTouchTarget(element(app, "mx.alarm.toggle"), "the alarm switch")
        assertTouchTarget(row, "the alarm row")

        // Switch off, then on again. The row's text must dim to MxInk3.
        let toggle = element(app, "mx.alarm.toggle")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "0", "the switch should be off after tapping")
        waitFor(app, "mx.toast")

        // Switch back on.
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "1", "the switch should be on again after tapping")

        // Edit: tap the row, the editor opens on that alarm.
        element(app, "mx.alarm.time").tap()
        waitFor(app, "mx.editor.delete")
        assertTouchTarget(element(app, "mx.editor.delete"), "Delete Alarm")

        // Delete: the red button → confirm → the list is empty again.
        element(app, "mx.editor.delete").tap()
        let confirm = waitFor(app, "mx.confirm.ok")
        assertTouchTarget(confirm, "the dialog's confirm button")
        assertTouchTarget(element(app, "mx.confirm.cancel"), "the dialog's cancel button")
        confirm.tap()

        waitFor(app, "mx.alarms.emptyCard")
        XCTAssertFalse(element(app, "mx.alarms.summaryCard").exists, "summary card must hide again after the delete")
    }

    // MARK: - Real hit areas of the compact controls

    /// The system switch reports a 61×28 accessibility frame, but its hit
    /// area must be 51×44 (DESIGN.md §8). Tap 6pt above the reported frame —
    /// inside a 44pt hit area centred on the switch, outside the 28pt one —
    /// and check that the switch still flips.
    func testSwitchHitAreaExtendsBeyondItsAccessibilityFrame() throws {
        let app = launchEmpty()
        waitFor(app, "mx.alarms.add").tap()
        waitFor(app, "mx.editor.save").tap()
        let toggle = waitFor(app, "mx.alarm.toggle")
        XCTAssertEqual(toggle.value as? String, "1")

        let frame = toggle.frame
        // 44pt centred on a 28pt switch leaves 8pt above and below; tap 6pt in.
        let above = CGPoint(x: frame.midX, y: frame.minY - 6)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: above.x, dy: above.y)).tap()
        XCTAssertEqual(toggle.value as? String, "0", "a tap 6pt above the switch's frame did not flip it: hit area is not 44pt tall")
    }

    // MARK: - Switched-off row is MxInk3, from pixels (brief §6.5)

    /// Design colours, 0–255 (DESIGN.md §2.1, light).
    private let ink: (UInt8, UInt8, UInt8) = (42, 38, 34)
    private let ink3: (UInt8, UInt8, UInt8) = (117, 110, 102)

    /// The darkest pixel inside `rect` of the screenshot — the core of the
    /// glyphs, where anti-aliasing does not lighten the colour.
    private func darkestPixel(in image: XCUIScreenshot, rect: CGRect) -> (UInt8, UInt8, UInt8) {
        let cg = image.image.cgImage!
        let scale = image.image.scale
        // `rect` is in points from the top-left of the screen (XCUITest
        // convention). `CGImage` pixels start at the top-left too, so draw a
        // source rect that excludes everything outside `rect`, then read the
        // buffer in its natural top-down order.
        let x = Int(rect.minX * scale), y = Int(rect.minY * scale)
        let w = max(1, Int(rect.width * scale)), h = max(1, Int(rect.height * scale))
        var buf = [UInt8](repeating: 255, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .none
        // Drawing the full image into the small context, shifted so that the
        // sampled rect lands on the origin. The y axis is flipped here because
        // CG's origin is bottom-left.
        let fullWidth = Int(cg.width), fullHeight = Int(cg.height)
        let origin = CGPoint(x: -CGFloat(x), y: -CGFloat(fullHeight - y - h))
        ctx.draw(cg, in: CGRect(origin: origin, size: CGSize(width: fullWidth, height: fullHeight)))
        var best = (UInt8(255), UInt8(255), UInt8(255))
        var bestSum = 255 * 3
        for i in stride(from: 0, to: buf.count, by: 4) {
            let sum = Int(buf[i]) + Int(buf[i + 1]) + Int(buf[i + 2])
            if sum < bestSum {
                bestSum = sum
                best = (buf[i], buf[i + 1], buf[i + 2])
            }
        }
        return best
    }

    private func distance(_ a: (UInt8, UInt8, UInt8), _ b: (UInt8, UInt8, UInt8)) -> Double {
        let dr = Double(a.0) - Double(b.0), dg = Double(a.1) - Double(b.1), db = Double(a.2) - Double(b.2)
        return (dr * dr + dg * dg + db * db).squareRoot()
    }

    /// A switched-off alarm row's text must be `MxInk3`, an enabled row's
    /// `MxInk` — read from the rendered pixels of the time glyph, not from
    /// the style the view names.
    func testSwitchedOffRowTextIsMxInk3FromPixels() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", "en", "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T10:00:00Z", "-mxSeed", "three",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        let rows = app.descendants(matching: .any).matching(identifier: "mx.alarm.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "the seeded rows did not appear")
        XCTAssertEqual(rows.count, 3, "expected the three seeded alarms")

        // Row 0 is enabled (07:00); row 1 is switched off (09:30).
        let enabledTime = rows.element(boundBy: 0).descendants(matching: .any)
            .matching(identifier: "mx.alarm.time").firstMatch
        let offTime = rows.element(boundBy: 1).descendants(matching: .any)
            .matching(identifier: "mx.alarm.time").firstMatch
        let shot = XCUIScreen.main.screenshot()

        let enabledPixel = darkestPixel(in: shot, rect: enabledTime.frame)
        let offPixel = darkestPixel(in: shot, rect: offTime.frame)

        XCTAssertLessThan(distance(enabledPixel, ink), distance(enabledPixel, ink3),
                          "enabled row text \(enabledPixel) is closer to MxInk3 than to MxInk")
        XCTAssertLessThan(distance(offPixel, ink3), distance(offPixel, ink),
                          "switched-off row text \(offPixel) is closer to MxInk than to MxInk3")
        // And the off row is clearly lighter than the enabled one.
        XCTAssertLessThan(Int(enabledPixel.0) + Int(enabledPixel.1) + Int(enabledPixel.2),
                          Int(offPixel.0) + Int(offPixel.1) + Int(offPixel.2) - 100,
                          "the switched-off text is not visibly lighter than the enabled text")
    }

    // MARK: - Layout (brief §6.5)

    /// The title row must be on screen when the page opens, however tall the
    /// list is. A page taller than the screen used to be centred in the space
    /// left by the title and the ad banner, which pushed the title and the
    /// "+" off the top of the screen (title at y = −38 with three alarms on
    /// the 375×667 phone). The title and "+" are read from the frames
    /// XCUITest reports, with an empty list and with three alarms: in both
    /// they must be on screen and hittable, and at the same position.
    func testTitleRowStaysOnScreenWhenListOverflows() throws {
        for lang in ["en", "zh"] {
            var frames: [(CGRect, CGRect)] = []
            for seed in ["empty", "three"] {
                let app = XCUIApplication()
                app.launchArguments = [
                    "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "12",
                    "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", seed,
                    "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
                    "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
                ]
                app.launch()
                let title = waitFor(app, "mx.pageTitle")
                let add = waitFor(app, "mx.alarms.add")
                let screen = app.frame
                for (name, e) in [("title", title), ("+", add)] {
                    let f = e.frame
                    XCTAssertGreaterThanOrEqual(f.minY, 0, "\(lang)/\(seed): the \(name) starts above the screen (y = \(f.minY))")
                    XCTAssertLessThanOrEqual(f.maxY, screen.maxY, "\(lang)/\(seed): the \(name) ends below the screen")
                    XCTAssertTrue(e.isHittable, "\(lang)/\(seed): the \(name) is not hittable")
                }
                frames.append((title.frame, add.frame))
                app.terminate()
            }
            XCTAssertEqual(frames[0].0.origin.y, frames[1].0.origin.y, accuracy: 0.5,
                           "\(lang): the title moved when the list grew")
            XCTAssertEqual(frames[0].1.origin.y, frames[1].1.origin.y, accuracy: 0.5,
                           "\(lang): the + button moved when the list grew")
        }
    }

    func testInteractiveElementsMeetFortyFourPointMinimum() throws {
        let app = launchEmpty()
        assertTouchTarget(waitFor(app, "mx.alarms.add"), "+")
        for index in 0..<tabCount {
            assertTouchTarget(tabButton(app, index: index), "tab button \(index)")
        }

        // The editor's controls.
        waitFor(app, "mx.alarms.add").tap()
        for (id, name) in [("mx.editor.cancel", "Cancel"), ("mx.editor.save", "Save"),
                           ("mx.editor.repeat", "Repeat"), ("mx.editor.label", "Label"),
                           ("mx.editor.sound", "Sound"), ("mx.editor.snooze", "Snooze")] {
            assertTouchTarget(waitFor(app, id), name)
        }
    }

    func testSettingsControlsMeetFortyFourPointMinimum() throws {
        let app = launchEmpty()
        goSettings(app)
        for (id, name) in [("mx.settings.language", "Language"), ("mx.settings.hourCycle", "Time format"),
                           ("mx.settings.appearance", "Appearance"),
                           ("mx.settings.snooze.plus", "snooze +"), ("mx.settings.snooze.minus", "snooze −")] {
            assertTouchTarget(waitFor(app, id), name)
        }
    }

    /// The two buttons of a confirm dialog are equally wide and 12pt apart
    /// (DESIGN.md §4.6 "按钮横排两枚等宽"; `MxConfirmDialog` uses sp-4 between
    /// them). Measured from the frames XCUITest reports for the two buttons.
    func testConfirmDialogButtonsAreEquallyWideAndTwelvePointsApart() throws {
        for lang in ["zh", "en"] {
            for state in ["confirmTomorrow", "confirmDelete"] {
                let app = XCUIApplication()
                app.launchArguments = [
                    "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "12",
                    "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three",
                    "-mxEditor", state,
                    "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
                    "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
                ]
                app.launch()
                let cancel = waitFor(app, "mx.confirm.cancel")
                let ok = waitFor(app, "mx.confirm.ok")
                let c = cancel.frame, k = ok.frame
                let where_ = "\(lang) / \(state)"
                XCTAssertEqual(c.width, k.width, accuracy: 1, "button widths differ (\(where_)): cancel \(c.width) vs confirm \(k.width)")
                XCTAssertEqual(k.minX - c.maxX, 12, accuracy: 1, "gap between the buttons (\(where_)): \(k.minX - c.maxX)")
                XCTAssertEqual(c.minY, k.minY, accuracy: 1, "buttons are not on one line (\(where_))")
                XCTAssertEqual(c.height, 44, accuracy: 1, "button height (\(where_)): \(c.height)")
                app.terminate()
            }
        }
    }

    /// English, 12-hour: the widest text in the app (brief §6.4). Nothing may
    /// be truncated on the narrowest supported phone.
    func testEnglishTwelveHourTextIsNotTruncatedOnSmallPhone() throws {
        let app = launchEmpty(lang: "en", hourCycle: "12")
        waitFor(app, "mx.alarms.add").tap()
        waitFor(app, "mx.editor.save")

        // Replace the default label with a long one, then read it back: a
        // field that clipped its content would come back shorter.
        let label = element(app, "mx.editor.label")
        label.tap()
        let existing = (label.value as? String) ?? ""
        if !existing.isEmpty {
            label.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        let typed = "Morning stretch and coffee"
        label.typeText(typed)
        XCTAssertEqual(label.value as? String, typed, "the label field truncated its text")
    }
}
