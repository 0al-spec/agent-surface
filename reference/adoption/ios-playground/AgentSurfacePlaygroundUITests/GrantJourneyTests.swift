import XCTest

@MainActor
final class GrantJourneyTests: XCTestCase {
    func testInAppActivityOverlaysPhotosInLightAppearance() {
        checkInAppActivityOverlay(appearance: "Light")
    }

    func testInAppActivityOverlaysPhotosInDarkAppearance() {
        checkInAppActivityOverlay(appearance: "Dark")
    }

    private func checkInAppActivityOverlay(appearance: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons[appearance])
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["home.photos"])
        let firstPhoto = app.buttons["photo.0"]
        let originalPhoto = firstPhoto.frame
        let libraryBar = app.navigationBars["Library"]
        let originalTitle = libraryBar.staticTexts["Library"].frame
        capture("50-overlay-\(appearance.lowercased())-before")
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["preset.organize"])
        tap(app.buttons["Continue"])
        tap(app.buttons["Allow Access"])
        // Completion ends the native activity and exposes the real in-app fallback.
        let island = app.buttons["agent.island"]
        XCTAssertTrue(island.waitForExistence(timeout: 45))
        XCTAssertEqual(firstPhoto.frame.minY, originalPhoto.minY, accuracy: 1)
        XCTAssertEqual(libraryBar.staticTexts["Library"].frame.minY, originalTitle.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["photos.close"].isHittable)
        capture("51-overlay-\(appearance.lowercased())-compact")
        tap(island)
        XCTAssertTrue(app.buttons["Activity"].waitForExistence(timeout: 3))
        XCTAssertEqual(firstPhoto.frame.minY, originalPhoto.minY, accuracy: 1)
        XCTAssertEqual(libraryBar.staticTexts["Library"].frame.minY, originalTitle.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["photos.close"].isHittable)
        XCTAssertTrue(app.buttons["photos.options"].isHittable)
        capture("52-overlay-\(appearance.lowercased())-expanded")
        tap(island)
        let unscrolledPhoto = app.buttons["photo.9"].frame
        // Start inside the grid, above the native bottom accessory/tab bar.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
        capture("53-overlay-\(appearance.lowercased())-scrolled")
        XCTAssertLessThan(app.buttons["photo.9"].frame.minY, unscrolledPhoto.minY - 100)
        XCTAssertLessThan(libraryBar.staticTexts["Library"].frame.height, 30)
        let scrolledPhoto = app.buttons["photo.12"].frame
        tap(island)
        XCTAssertEqual(app.buttons["photo.12"].frame.minY, scrolledPhoto.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["photos.close"].isHittable)
        capture("54-overlay-\(appearance.lowercased())-scrolled-expanded")
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
    }

    func testExecutingASPGrantAndReceiptInspector() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["preset.organize"])
        tap(app.buttons["Continue"])
        tap(app.buttons["Allow Access"])
        tap(app.buttons["photos.agentAccess"])
        for _ in 0..<3 where !app.buttons["Pause Agent"].isHittable { app.swipeUp() }
        tap(app.buttons["Pause Agent"])
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeDown() }
        tap(app.buttons["activity.protocol"])
        XCTAssertTrue(app.navigationBars["Protocol Details"].waitForExistence(timeout: 3))
        capture("40-asp-protocol-details")
        tap(app.buttons["protocol.grant"])
        let grantJSON = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "grant_hash")).firstMatch
        XCTAssertTrue(grantJSON.exists)
        let issuedDocument = grantJSON.label
        capture("41-asp-issued-grant")
        tap(app.navigationBars["Agent Grant"].buttons.element(boundBy: 0))
        for _ in 0..<4 where !app.buttons["protocol.checkScope"].isHittable { app.swipeUp() }
        tap(app.buttons["protocol.checkScope"])
        XCTAssertTrue(app.staticTexts["protocol.scopeResult"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["protocol.scopeResult"].label.contains("outside this Grant"))
        capture("42-asp-scope-denial")
        tap(app.navigationBars["Protocol Details"].buttons.element(boundBy: 0))
        for _ in 0..<5 where !app.staticTexts["Blocked · resource out of scope"].isHittable { app.swipeUp() }
        tap(app.staticTexts["Blocked · resource out of scope"])
        XCTAssertTrue(app.staticTexts["Hashes and bindings verified"].waitForExistence(timeout: 3))
        capture("43-asp-denial-evidence")
        tap(app.buttons["Runtime Receipt"])
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "resource_out_of_scope")).firstMatch.exists)
        capture("44-asp-runtime-receipt")
        app.terminate()
        app.launchArguments = []
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.buttons["Resume Agent"].exists)
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.protocol"])
        tap(app.buttons["protocol.grant"])
        XCTAssertEqual(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "grant_hash")).firstMatch.label, issuedDocument)
        capture("45-asp-grant-after-relaunch")
    }

    func testGrantApprovalAndRevocationJourney() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        capture("01-home")
        tap(app.buttons["home.photos"])
        capture("02-photos")
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["preset.organize"])
        capture("03-grant")
        tap(app.buttons["Continue"])
        XCTAssertTrue(app.segmentedControls["permission.delete"].exists)
        let selectors = ["view", "edit", "organize", "share", "delete"].map { app.segmentedControls["permission.\($0)"] }
        for selector in selectors.dropFirst() {
            XCTAssertEqual(selector.frame.maxX, selectors[0].frame.maxX, accuracy: 1)
            XCTAssertEqual(selector.frame.width, selectors[0].frame.width, accuracy: 1)
        }
        capture("04-permissions")
        for _ in 0..<3 where app.buttons["permissions.scope"].frame.maxY >= app.buttons["Allow Access"].frame.minY {
            app.swipeUp()
        }
        tap(app.buttons["permissions.scope"])
        capture("05-scope")
        tap(app.buttons["scope.date"])
        tap(app.buttons["Last hour"])
        XCTAssertTrue(app.staticTexts["8 matching items"].waitForExistence(timeout: 3))
        tap(app.buttons["scope.date"])
        tap(app.buttons["Today"])
        tap(app.buttons["Apply Scope"])
        tap(app.buttons["Allow Access"])
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
        capture("22-home-with-agent")
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["Pause Agent"])
        XCTAssertTrue(app.staticTexts["Agent paused"].firstMatch.exists)
        capture("06-island-paused")
        let progress = app.progressIndicators["activity.progress"]
        let pausedValue = progress.value as? String
        tap(app.buttons["Resume Agent"])
        XCTAssertTrue(app.buttons["Pause Agent"].waitForExistence(timeout: 3))
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (progress.value as? String) != pausedValue
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        capture("07-active-grant")
        tap(app.buttons["activity.reviewDuplicates"])
        XCTAssertTrue(app.staticTexts["Move 12 photos to Trash?"].waitForExistence(timeout: 3))
        capture("08-approval")
        tap(app.buttons["Move 12 to Trash"])
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !app.staticTexts["Moved 12 photos to Recently Deleted"].exists { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["Moved 12 photos to Recently Deleted"].exists)
        capture("09-after-approval")
        for _ in 0..<3 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        let confirmation = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch
        tap(confirmation)
        XCTAssertTrue(app.buttons["agent.island"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["24 items"].firstMatch.exists)
        capture("10-revoked")
        tap(app.buttons["photos.options"])
        tap(app.buttons["Recently Deleted"])
        capture("13-recently-deleted")
        tap(app.buttons["Restore All Photos"])
        XCTAssertTrue(app.staticTexts["No Recently Deleted Photos"].waitForExistence(timeout: 3))
        tap(app.buttons["Close"])
        XCTAssertTrue(app.staticTexts["36 items"].firstMatch.exists)
        tap(app.buttons["photos.options"])
        tap(app.buttons["Activity Log"])
        XCTAssertTrue(app.staticTexts["Restored 12 photos"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Access revoked"].exists)
        capture("14-activity-log")
    }

    func testCardKeepsShellAndCancelsScopeDraft() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["preset.organize"])
        let primary = app.buttons["grant.primary"]
        let originalBottom = primary.frame.maxY
        let originalWidth = primary.frame.width
        XCTAssertFalse(app.buttons["grant.close"].exists)
        XCTAssertFalse(app.buttons["grant.back"].exists)
        XCTAssertEqual(app.buttons["grant.deny"].label, "Don't Allow")
        capture("16-card-overview")
        tap(primary)
        XCTAssertTrue(app.segmentedControls["permission.organize"].waitForExistence(timeout: 3))
        XCTAssertEqual(primary.frame.maxY, originalBottom, accuracy: 2)
        XCTAssertEqual(primary.frame.width, originalWidth, accuracy: 2)
        XCTAssertFalse(app.buttons["grant.close"].exists)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        XCTAssertEqual(app.buttons["grant.deny"].label, "Don't Allow")
        XCTAssertGreaterThan(app.buttons["grant.back"].frame.minY, primary.frame.maxY)
        capture("17-card-permissions")
        for _ in 0..<3 where app.buttons["permissions.scope"].frame.maxY >= primary.frame.minY { app.swipeUp() }
        tap(app.buttons["permissions.scope"])
        tap(app.buttons["scope.date"])
        tap(app.buttons["Last hour"])
        XCTAssertTrue(app.staticTexts["8 matching items"].waitForExistence(timeout: 3))
        capture("18-card-scope")
        tap(app.buttons["grant.back"])
        XCTAssertTrue(app.buttons["permissions.scope"].waitForExistence(timeout: 3))
        for _ in 0..<3 where app.buttons["permissions.scope"].frame.maxY >= primary.frame.minY { app.swipeUp() }
        tap(app.buttons["permissions.scope"])
        XCTAssertTrue(app.staticTexts["24 matching items"].waitForExistence(timeout: 3))
        tap(app.buttons["grant.back"])
        tap(app.buttons["grant.back"])
        XCTAssertTrue(app.buttons["preset.organize"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["preset.organize"].isSelected)
        XCTAssertEqual(primary.frame.maxY, originalBottom, accuracy: 2)
        capture("19-card-returned")
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.agentAccess"])
        tap(primary)
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.agentAccess"])
        tap(primary)
        app.staticTexts["Permissions"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        capture("35-card-dismissed")
        XCTAssertFalse(app.buttons["agent.island"].exists)
    }

    func testDarkAppearanceGrant() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons["Dark"])
        capture("11-dark-settings")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap(app.buttons["home.photos"])
        capture("23-dark-photos")
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.buttons["preset.readOnly"].exists)
        capture("12-dark-grant")
    }

    func testDeniedViewOffersAccessReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["preset.organize"])
        tap(app.buttons["Continue"])
        tap(app.segmentedControls["permission.view"].buttons["Deny"])
        tap(app.buttons["Allow Access"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.staticTexts["View access required"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Resume"].exists)
        capture("15-view-access-required")
        tap(app.buttons["Review Access"])
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 3))
    }

    func testPhotosOpensAndClosesIndependently() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.photos"])
        let libraryBar = app.navigationBars["Library"]
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(libraryBar.staticTexts["Library"].frame.height, 30)
        XCTAssertFalse(libraryBar.buttons["Back"].exists)
        capture("20-photos-large-title")
        tap(app.tabBars.buttons["Collections"])
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 3))
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
        capture("21-home-after-photos")

        tap(app.buttons["home.skydive"])
        XCTAssertTrue(app.buttons["grant.primary"].waitForExistence(timeout: 5))
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        tap(app.buttons["photos.close"])
        tap(app.buttons["home.photos"])
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(libraryBar.staticTexts["Library"].frame.height, 30)
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
    }

    func testNativeLiveActivityPauseResumeAndDeepLink() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["preset.organize"])
        tap(app.buttons["Continue"])
        tap(app.buttons["Allow Access"])
        tap(app.buttons["photos.agentAccess"])
        let nativeStatus = app.descendants(matching: .any)["activity.systemStatus"].firstMatch
        let live = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (nativeStatus.exists && (nativeStatus.value as? String) == "On") || app.staticTexts["On"].exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [live], timeout: 8), .completed)
        capture("29-native-status")
        for _ in 0..<2 where !app.buttons["Pause Agent"].isHittable { app.swipeUp() }
        tap(app.buttons["Pause Agent"])
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(springboard.wait(for: .runningForeground, timeout: 5))
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.01))
            .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.8)))
        XCTAssertTrue(springboard.buttons["Resume"].waitForExistence(timeout: 5))
        if springboard.buttons["Allow"].exists { tap(springboard.buttons["Allow"]) }
        capture("34-native-lock-screen")
        XCUIDevice.shared.press(.home)
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.045)).press(forDuration: 1.2)
        XCTAssertTrue(springboard.buttons["Resume"].waitForExistence(timeout: 5))
        capture("31-native-expanded-paused")
        tap(springboard.buttons["Resume"])
        XCTAssertTrue(springboard.buttons["Pause"].waitForExistence(timeout: 5))
        capture("32-native-expanded-running")
        tap(springboard.buttons["Pause"])
        XCTAssertTrue(springboard.buttons["Resume"].waitForExistence(timeout: 5))
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        XCTAssertTrue(springboard.buttons["Resume"].waitForNonExistence(timeout: 5))
        capture("30-native-compact")
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.045)).press(forDuration: 1.2)
        tap(springboard.buttons["Access"])
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Resume Agent"].exists)
        capture("33-native-deep-link")
        for _ in 0..<5 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch)
        XCTAssertTrue(app.buttons["activity.revoke"].waitForNonExistence(timeout: 5))
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 5),
                      "Missing element: \(element)", file: file, line: line)
        if !element.isHittable {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed,
                           "Element is not hittable: \(element)", file: file, line: line)
        }
        element.tap()
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png")
        try? screenshot.pngRepresentation.write(to: file)
        print("SCREENSHOT: \(file.path)")
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
