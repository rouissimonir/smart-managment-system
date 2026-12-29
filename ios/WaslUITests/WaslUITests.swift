import XCTest

final class WaslUITests: XCTestCase {
    func testManualOnboardingAndCoveredTransition() {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        if app.buttons["Continue"].waitForExistence(timeout: 4) {
            app.buttons["Continue"].tap()
            app.buttons["Continue"].tap()
            app.buttons["Practice without microphone"].tap()
        }

        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 4))
        app.buttons["Hint"].tap()
        app.buttons["Save place"].tap()
        XCTAssertTrue(app.buttons["Finish"].exists)
        app.buttons["Finish"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'transitions practiced'")).firstMatch.waitForExistence(timeout: 4))
    }
}
