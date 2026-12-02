import XCTest

final class AwakenUITests: XCTestCase {
    @MainActor
    func testManualJournalWithoutHealthAccess() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", UUID().uuidString]
        app.launchEnvironment["AWAKEN_TEST_SLEEP_NEED"] = "525"
        app.launch()

        XCTAssertTrue(app.buttons["connect-health"].waitForExistence(timeout: 10))
        capture("Permission", app)
        app.buttons["skip-health"].tap()

        let tabs = app.tabBars
        XCTAssertTrue(tabs.buttons["Sleep"].waitForExistence(timeout: 5))
        let debt = app.staticTexts["sleep-debt"]
        XCTAssertTrue(debt.exists)
        XCTAssertEqual(debt.label, "Sleep debt")
        XCTAssertEqual(debt.value as? String, "0 minutes")
        let energy = app.buttons["energy-potential"]
        XCTAssertEqual(energy.label, "Energy potential")
        XCTAssertEqual(energy.value as? String, "100%")
        capture("Sleep", app)

        tabs.buttons["Log"].tap()
        app.buttons["add-night"].tap()
        app.buttons["save-night"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-night"].waitForExistence(timeout: 5))
        capture("Log", app)

        tabs.buttons["Sleep"].tap()
        XCTAssertEqual(debt.value as? String, "45 minutes")
        XCTAssertEqual(energy.value as? String, "96%")
        energy.tap()
        XCTAssertTrue(app.descendants(matching: .any)["energy-chart"].waitForExistence(timeout: 5))
        capture("Energy", app)

        tabs.buttons["Sleep"].tap()
        let nextUp = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "next-up-")).firstMatch
        if !nextUp.isHittable { app.swipeUp() }
        nextUp.tap()
        XCTAssertTrue(tabs.buttons["Energy"].isSelected)

        tabs.buttons["Sleep"].tap()
        let profile = app.buttons["sleep-settings"]
        if !profile.isHittable { app.swipeDown() }
        profile.tap()
        XCTAssertTrue(tabs.buttons["Settings"].isSelected)
        XCTAssertTrue(app.descendants(matching: .any)["health-status"].waitForExistence(timeout: 5))
        capture("Settings", app)

        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.buttons["Log"].waitForExistence(timeout: 5))
        tabs.buttons["Log"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-night"].waitForExistence(timeout: 5))

        app.open(URL(string: "awaken://schedule")!)
        XCTAssertTrue(app.descendants(matching: .any)["energy-chart"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabs.buttons["Energy"].isSelected)

        app.open(URL(string: "awaken://home")!)
        XCTAssertTrue(app.descendants(matching: .any)["sleep-debt"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabs.buttons["Sleep"].isSelected)
    }

    @MainActor
    func testImportedSleepSourceAttribution() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", UUID().uuidString, "--sleep-source-fixtures"]
        app.launch()

        let log = app.tabBars.buttons["Log"]
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        log.tap()
        let nights = app.descendants(matching: .any).matching(identifier: "journal-night")
        for source in ["Apple Watch and Sleep Cycle", "Sleep Cycle", "Apple Watch"] {
            let night = nights.matching(NSPredicate(format: "label ENDSWITH %@", "Recorded by \(source)")).firstMatch
            XCTAssertTrue(night.waitForExistence(timeout: 5), "Missing night recorded by \(source)")
        }
        capture("Log sleep sources", app)

        app.tabBars.buttons["Settings"].tap()
        let heading = app.staticTexts["Sources in Apple Health"]
        let cycle = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "com.lexwarelabs.goodmorning")
        ).firstMatch
        for _ in 0..<3 where !cycle.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(heading.exists)
        XCTAssertTrue(cycle.isHittable)
        XCTAssertTrue(cycle.label.contains("iPhone16,1"))
        XCTAssertTrue(cycle.label.contains("Classified as: Sleep Cycle"))
        XCTAssertTrue(cycle.label.contains("2 samples"))
        capture("Settings sleep sources", app)
    }

    @MainActor
    func testEnergyTimeline() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", UUID().uuidString, "--energy-test-minute", "874"]
        app.launch()

        let skip = app.buttons["skip-health"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10))
        skip.tap()

        let energy = app.tabBars.buttons.matching(NSPredicate(format: "label IN %@", ["Energy", "Schedule"])).firstMatch
        energy.tap()
        XCTAssertTrue(app.descendants(matching: .any)["energy-empty"].waitForExistence(timeout: 5))
        capture("Energy-empty", app)

        app.tabBars.buttons["Log"].tap()
        app.buttons["add-night"].tap()
        app.buttons["save-night"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-night"].waitForExistence(timeout: 5))

        energy.tap()
        let now = app.descendants(matching: .any)["energy-now"]
        let scroll = app.scrollViews["energy-scroll"]
        XCTAssertTrue(now.waitForExistence(timeout: 5))
        XCTAssertTrue(scroll.frame.contains(now.frame), "The timeline should open scrolled to now")

        let peak = app.buttons["energy-morningPeak"]
        let dip = app.buttons["energy-afternoonDip"]
        XCTAssertTrue(peak.isHittable)
        XCTAssertTrue(dip.isHittable)
        capture("Energy-now-peak-dip", app)

        let explorer = app.descendants(matching: .any)["energy-explorer"]
        let scrubOrigin = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0))
            .withOffset(CGVector(dx: 0, dy: now.frame.midY - scroll.frame.minY))
        let start = scrubOrigin.withOffset(CGVector(dx: 0, dy: -45))
        let finish = scrubOrigin.withOffset(CGVector(dx: 0, dy: 40))
        start.press(forDuration: 0.5, thenDragTo: finish, withVelocity: .slow, thenHoldForDuration: 1.2)
        let reading = explorer.value as? String ?? ""
        XCTAssertTrue(reading.contains("Afternoon dip"), "Unexpected scrub reading: \(reading)")
        XCTAssertFalse(app.descendants(matching: .any)["energy-scrub-card"].exists,
                       "The floating card should dismiss when touch ends")
        XCTAssertTrue(now.exists)

        dip.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Afternoon dip"].exists)
        capture("Energy-dip-tip", app)
        app.buttons["Done"].tap()

        app.buttons["Tomorrow"].tap()
        XCTAssertFalse(now.exists)
        XCTAssertTrue(app.buttons["energy-morningLight"].isHittable)
        capture("Energy-tomorrow", app)

        app.buttons["Today"].tap()
        scroll.swipeUp()
        XCTAssertTrue(app.buttons["energy-eveningPeak"].isHittable)
        capture("Energy-evening", app)
    }

    @MainActor
    private func capture(_ name: String, _ app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
