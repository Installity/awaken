import XCTest

final class AwakenUITests: XCTestCase {
    @MainActor
    func testManualJournalWithoutHealthAccess() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", UUID().uuidString]
        app.launch()

        XCTAssertTrue(app.buttons["connect-health"].waitForExistence(timeout: 10))
        capture("Permission", app)
        app.buttons["skip-health"].tap()

        let tabs = app.tabBars
        XCTAssertTrue(tabs.buttons["Home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["sleep-debt"].exists)
        capture("Home", app)

        tabs.buttons["Log"].tap()
        app.buttons["add-night"].tap()
        app.buttons["save-night"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-night"].waitForExistence(timeout: 5))
        capture("Log", app)

        tabs.buttons["Schedule"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["energy-chart"].waitForExistence(timeout: 5))
        capture("Schedule", app)

        tabs.buttons["Settings"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["health-status"].waitForExistence(timeout: 5))
        capture("Settings", app)

        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.buttons["Log"].waitForExistence(timeout: 5))
        tabs.buttons["Log"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["journal-night"].waitForExistence(timeout: 5))

        app.open(URL(string: "awaken://schedule")!)
        XCTAssertTrue(app.descendants(matching: .any)["energy-chart"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabs.buttons["Schedule"].isSelected)

        app.open(URL(string: "awaken://home")!)
        XCTAssertTrue(app.descendants(matching: .any)["sleep-debt"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabs.buttons["Home"].isSelected)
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
    private func capture(_ name: String, _ app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
