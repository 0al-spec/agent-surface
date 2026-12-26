import XCTest

@MainActor
final class GrantJourneyTests: XCTestCase {
    func testGrantApprovalAndRevocationJourney() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        capture("01-home")
        tap(app.buttons["home.photos"])
        capture("02-photos")
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["preset.organize"])
        capture("03-grant")
        tap(app.buttons["Continue"])
        XCTAssertTrue(app.segmentedControls["permission.delete"].exists)
        capture("04-permissions")
        tap(app.buttons["permissions.scope"])
        capture("05-scope")
        tap(app.buttons["scope.date"])
        tap(app.buttons["Last hour"])
        XCTAssertTrue(app.staticTexts["8 matching items"].waitForExistence(timeout: 3))
        tap(app.buttons["scope.date"])
        tap(app.buttons["Today"])
        tap(app.buttons["Apply Scope"])
        tap(app.buttons["Allow Access"])
        tap(app.buttons["agent.island"])
        tap(app.buttons["Pause"])
        XCTAssertTrue(app.staticTexts["Agent paused"].firstMatch.exists)
        capture("06-island-paused")
        tap(app.buttons["Resume"])
        tap(app.buttons["Access"])
        capture("07-active-grant")
        tap(app.buttons["activity.reviewDuplicates"])
        XCTAssertTrue(app.staticTexts["Delete 12 photos?"].waitForExistence(timeout: 3))
        capture("08-approval")
        tap(app.buttons["Delete 12 Photos"])
        XCTAssertTrue(app.staticTexts["Deleted 12 duplicates"].waitForExistence(timeout: 5))
        capture("09-after-approval")
        for _ in 0..<3 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        let confirmation = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch
        tap(confirmation)
        XCTAssertTrue(app.buttons["agent.island"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["24 items"].firstMatch.exists)
        capture("10-revoked")
    }

    func testDarkAppearanceGrant() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons["Dark"])
        capture("11-dark-settings")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.buttons["preset.readOnly"].exists)
        capture("12-dark-grant")
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Missing element: \(element)", file: file, line: line)
        XCTAssertTrue(element.isHittable, "Element is not hittable: \(element)", file: file, line: line)
        element.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
