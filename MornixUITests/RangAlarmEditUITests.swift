import XCTest

/// M10-A: a one-time alarm that rang, edited and saved again, rings again.
///
/// Found on the device on 2026-12-23 while tracing the user's report
/// (「已存在的闹钟改设置后保存不了」): an alarm that had rung that morning and
/// been switched off by the ring (AGENT-GUIDE §2.1 「响铃后」), opened in the
/// editor and saved — through "Set for tomorrow?" — answered with the toast
/// "Alarm saved" and a closed editor, and left the switch **off**. Nothing
/// was scheduled. The alarm would not have rung the next day, and nothing on
/// screen said so.
///
/// Not the user's symptom as they described it: on this path the save
/// *succeeds* (no error, the page closes); 「保存不了」 is a page that stays
/// open. Which path the user took is for them to say — this file pins the
/// silent one, which is a defect whether or not it is the same one.
///
/// The cause was two rules that did not meet: 「响铃后」 switches the alarm off
/// and 「编辑不改写用户未碰的字段：开关状态」 keeps it off through the edit —
/// while 「不能开启的闹钟」 says the way to use a rang alarm again is to edit
/// it. The edit is a fresh schedule (`rangAt` cleared, a date still ahead),
/// and `AlarmStore.save` now switches such an alarm back on (M10-A). A switch
/// the *user* turned off is still left alone.
///
/// These are the two doors the editor has, read off the screen: with the
/// "Set for tomorrow?" dialog (`-mxSeed rangToday`, the shape the user's
/// phone held: 13:50, rang, off, its confirmed date that same day) and
/// without it (`-mxSeed blocked`'s "Rang" row, whose confirmed date is still
/// ahead, so the save goes straight through).
///
/// Every locator is an `mx.` accessibility identifier; the dialog's and the
/// toast's texts are compared, never used to find an element.
@MainActor
final class RangAlarmEditUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Every element with `id`, in index order.
    private func elements(_ app: XCUIApplication, _ id: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: id)
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    private func waitUntil(_ what: String, timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    /// `-mxNow` is 10:00 local on the UI tests' day, on an isolated system
    /// whose permission is granted, so a save reaches the (fake) schedule.
    private func launch(seed: String, lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", seed,
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        return app
    }

    /// The switch of the row whose time reads `time`, and its value ("1" on).
    private func toggle(_ app: XCUIApplication, time: String) -> XCUIElement {
        let times = elements(app, "mx.alarm.time")
        let index = (0..<times.count).first { times.element(boundBy: $0).label == time }
        XCTAssertNotNil(index, "no row reads \(time): \(0..<times.count).map { times.element(boundBy: $0).label }")
        return elements(app, "mx.alarm.toggle").element(boundBy: index ?? 0)
    }

    /// Opens the row whose time reads `time` in the editor.
    private func openEditor(_ app: XCUIApplication, time: String) {
        let times = elements(app, "mx.alarm.time")
        let index = (0..<times.count).first { times.element(boundBy: $0).label == time }
        XCTAssertNotNil(index, "no row reads \(time)")
        elements(app, "mx.alarm.row").element(boundBy: index ?? 0).tap()
        waitFor(app, "mx.editor.save")
    }

    // MARK: - 1. Through "Set for tomorrow?" — the shape on the user's phone

    /// `-mxSeed rangToday`: 08:00 today, rang at 08:00, switched off by the
    /// ring; its date (today) is past. Editing and tapping Save asks
    /// "Set for tomorrow?" — confirming must leave the alarm switched ON.
    /// (The alarm on the user's phone was at 13:50; the seed's hour is 08:00
    /// — the shape is what is reproduced, not the time.)
    func testConfirmingTomorrowOnARangAlarmSwitchesItBackOn() {
        let app = launch(seed: "rangToday", lang: "zh-Hant")
        waitFor(app, "mx.alarm.row")
        let switch_ = toggle(app, time: "08:00")
        XCTAssertEqual(switch_.value as? String, "0", "the rang alarm starts switched off")
        // The row says it rang (the "Rang" pill outranks "Expired").
        XCTAssertTrue(element(app, "mx.alarm.label").exists)

        openEditor(app, time: "08:00")
        // The time is not changed: the dialog is what the rule asks for
        // (the confirmed date, today, is past).
        element(app, "mx.editor.save").tap()
        XCTAssertEqual(waitFor(app, "mx.confirm.title").label, "設為明天？", "the dialog must come up")

        // Confirm. Read the switch as soon as the list is back, before
        // anything else could have touched it.
        element(app, "mx.confirm.ok").tap()
        waitFor(app, "mx.alarm.row")
        let after = toggle(app, time: "08:00")
        waitUntil("the alarm's switch to be on") { (after.value as? String) == "1" }
        XCTAssertEqual(after.value as? String, "1",
                       "「設為明天」 is a request for the alarm to ring tomorrow: the switch must be on")
        print("MX-M10A-RANG after confirm: toggle \(after.value as? String ?? "nil")")

        // The "Rang" pill is gone with `rangAt`: the alarm is a scheduled one
        // again, not a thing of the past.
        print("MX-M10A-RANG row label after: '\(element(app, "mx.alarm.row").label)'")
        XCTAssertFalse(element(app, "mx.alarm.row").label.contains("已響"), "the row still says it rang")
        // (The "saved" toast is covered by `M8C1ZHTests`; it is gone by the
        // time the switch has been read, 2.5 s after it was shown.)
    }

    // MARK: - 2. Without the dialog — the confirmed date is still ahead

    /// `-mxSeed blocked`'s first row: 06:30, rang yesterday, confirmed for
    /// tomorrow — still ahead, so no dialog (the rule's one exception) and
    /// the save goes straight through. The switch must come back on.
    func testSavingARangAlarmWithAFutureDateSwitchesItBackOn() {
        let app = launch(seed: "blocked")
        waitFor(app, "mx.alarm.row")
        let switch_ = toggle(app, time: "06:30")
        XCTAssertEqual(switch_.value as? String, "0")

        openEditor(app, time: "06:30")
        element(app, "mx.editor.save").tap()

        // No dialog: the save goes straight through.
        XCTAssertFalse(element(app, "mx.confirm.title").waitForExistence(timeout: 1), "no dialog for a date still ahead")
        waitFor(app, "mx.alarm.row")
        let after = toggle(app, time: "06:30")
        waitUntil("the alarm's switch to be on") { (after.value as? String) == "1" }
        XCTAssertEqual(after.value as? String, "1", "a fresh schedule for tomorrow, switched on")
        print("MX-M10A-RANG after save: toggle \(after.value as? String ?? "nil")")
    }

    // MARK: - 3. The fix's edge, pinned: a shape it does not reach

    /// `-mxSeed blocked`'s second row: 08:45, expired, never rang, off.
    ///
    /// This is *not* the shape the fix is for: `rangAt == nil`, so the off
    /// switch cannot be told from one the user turned by hand (switch off a
    /// future one-time alarm, let its day pass — it looks exactly like
    /// this). Confirming "Set for tomorrow?" here still leaves the switch
    /// off — so, as before, it is saved and does not ring until the user
    /// turns it on (which they can: nothing blocks an alarm with `rangAt ==
    /// nil` and a future date).
    ///
    /// Whether this shape should also come back on is a ruling for the user
    /// (see the M10-A report); pinned here so the scope is stated, not
    /// assumed.
    func testSavingAnExpiredAlarmThatNeverRangKeepsItsSwitch_OffByDesign() {
        let app = launch(seed: "blocked")
        waitFor(app, "mx.alarm.row")
        let switch_ = toggle(app, time: "08:45")
        XCTAssertEqual(switch_.value as? String, "0")

        openEditor(app, time: "08:45")
        element(app, "mx.editor.save").tap()
        XCTAssertEqual(waitFor(app, "mx.confirm.title").label, "Set for tomorrow?")
        element(app, "mx.confirm.ok").tap()
        waitFor(app, "mx.alarm.row")

        // Give any switch-on a moment to show, then read it.
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        let after = toggle(app, time: "08:45")
        XCTAssertEqual(after.value as? String, "0", "out of scope: the switch is left as it was")
        print("MX-M10A-RANG expired-never-rang, after confirm: toggle \(after.value as? String ?? "nil")")
    }
}
