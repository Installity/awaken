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
    }

    @MainActor
    private func capture(_ name: String, _ app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
