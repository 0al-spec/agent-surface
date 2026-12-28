import XCTest

@MainActor
final class GrantJourneyTests: XCTestCase {
    private let english = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    private let russian = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]

    private func launchWithoutGrant(language: [String]? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (language ?? english) + ["--reset-demo"]
        app.launch()
        let chat = app.buttons["home.skydive"]
        XCTAssertTrue(chat.waitForExistence(timeout: 5))
        // A warm simulator launch can retain the previous task. Start a fresh
        // process with --reset-demo before testing a new grant.
        if let status = chat.value as? String, !status.isEmpty {
            app.terminate()
            app.launch()
            XCTAssertTrue(chat.waitForExistence(timeout: 5))
            XCTAssertEqual(chat.value as? String ?? "", "")
        }
        return app
    }

    func testRussianChatAndGrantSurviveLanguageChange() {
        continueAfterFailure = false
        let app = launchWithoutGrant(language: russian)
        XCTAssertEqual(app.staticTexts["home.widget.calendar"].label, "Календарь")
        XCTAssertEqual(app.staticTexts["home.widget.photos"].label, "Фото")
        XCTAssertEqual(app.buttons["home.photos"].label, "Фото")
        tap(app.buttons["home.settings"])
        XCTAssertTrue(app.segmentedControls.buttons["Системное"].exists)
        XCTAssertEqual(app.buttons["settings.reset"].label, "Сбросить демо")
        XCTAssertTrue(app.buttons["settings.reset"].isHittable)
        capture("ru-settings")
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["home.skydive"])
        let request = app.buttons["chat.photos"]
        XCTAssertTrue(request.waitForExistence(timeout: 5))
        XCTAssertEqual(request.label, "Настроить доступ в «Фото»")
        XCTAssertTrue(app.staticTexts["chat.question"].label.contains("сегодняшние фото"))
        capture("ru-chat")
        tap(request)
        let primary = app.buttons["grant.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertEqual(primary.label, "Разрешить доступ к 24 фото")
        XCTAssertLessThan(app.buttons["grant.duration"].frame.maxY, primary.frame.minY)
        capture("ru-grant")
        tap(app.buttons["grant.permissions"])
        XCTAssertTrue(app.segmentedControls["permission.delete"].buttons["Спросить"].isSelected)
        let picker = app.segmentedControls["permission.delete"]
        XCTAssertGreaterThan(picker.frame.width, 210)
        XCTAssertEqual(picker.frame.minX, app.segmentedControls["permission.organize"].frame.minX, accuracy: 1)
        capture("ru-permissions")
        tap(app.buttons["permissions.presets"])
        XCTAssertTrue(app.buttons["preset.organize"].waitForExistence(timeout: 3))
        capture("ru-presets")
        tap(app.buttons["preset.organize"])
        tap(primary)
        tap(app.buttons["permissions.scope"])
        let bill = app.buttons["scope.item.2"]
        XCTAssertTrue(bill.label.contains("Счёт по ипотеке"))
        tap(bill)
        XCTAssertTrue(app.staticTexts["Выбрано 23 из 24"].exists)
        capture("ru-scope")
        tap(primary)
        XCTAssertEqual(primary.label, "Разрешить доступ к 23 фото")
        tap(primary)
        tap(app.buttons["photos.pauseResume"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.navigationBars["Доступ агента"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Все фото · Сегодня"].exists)
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Продолжить")
        capture("ru-access")
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.protocol"])
        XCTAssertTrue(app.navigationBars["Подробности протокола"].waitForExistence(timeout: 3))
        for _ in 0..<4 where !app.buttons["protocol.checkScope"].isHittable { app.swipeUp() }
        tap(app.buttons["protocol.checkScope"])
        XCTAssertTrue(app.staticTexts["protocol.scopeResult"].label.contains("Счёт по ипотеке"))
        capture("ru-denial")

        // A language change must keep the grant, its scope, the pause and the activity log.
        app.terminate()
        app.launchArguments = english
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["23 matching items"].exists)
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Resume")
        for _ in 0..<5 where !app.buttons["activity.log"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.log"])
        XCTAssertTrue(app.staticTexts["Access granted"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Blocked · resource out of scope"].exists)
    }

    func testHomeDockAndSearch() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        let chat = app.buttons["home.skydive"]
        let photos = app.buttons["home.photos"]
        let settings = app.buttons["home.settings"]
        let search = app.buttons["home.search"]
        capture("70-home-dock")
        let calendarCaption = app.staticTexts["home.widget.calendar"]
        let photosCaption = app.staticTexts["home.widget.photos"]
        XCTAssertEqual(calendarCaption.label, "Calendar")
        XCTAssertEqual(photosCaption.label, "Photos")
        XCTAssertEqual(calendarCaption.frame.midY, photosCaption.frame.midY, accuracy: 1)
        XCTAssertLessThan(calendarCaption.frame.maxY, photos.frame.minY)
        XCTAssertLessThan(calendarCaption.frame.midX, app.frame.midX)
        XCTAssertGreaterThan(photosCaption.frame.midX, app.frame.midX)
        XCTAssertEqual(chat.label, "Skydive")
        XCTAssertEqual(app.buttons.matching(identifier: "home.skydive").count, 1)
        XCTAssertFalse(app.staticTexts["Your photos. Your agent."].exists)
        XCTAssertFalse(app.staticTexts["Agent Surface · Interactive concept"].exists)
        XCTAssertFalse(app.buttons["home.trySkydive"].exists)
        XCTAssertLessThan(photos.frame.midX, settings.frame.midX)
        XCTAssertLessThan(settings.frame.midX, app.frame.midX)
        XCTAssertEqual(photos.frame.minY, settings.frame.minY, accuracy: 1)
        XCTAssertGreaterThan(chat.frame.midX, app.frame.midX + min(520, app.frame.width) * 0.25)
        XCTAssertEqual(chat.frame.width, chat.frame.height, accuracy: 1)
        XCTAssertGreaterThan(chat.frame.minY, search.frame.maxY)
        XCTAssertLessThan(app.frame.maxY - chat.frame.maxY, 60)
        tap(search)
        let field = app.textFields["home.searchField"]
        tap(field)
        XCTAssertTrue(app.buttons["home.result.Photos"].exists)
        XCTAssertFalse(app.buttons["home.photos"].isHittable)
        field.typeText("sky")
        capture("71-home-search")
        XCTAssertTrue(app.buttons["home.result.Photos"].waitForNonExistence(timeout: 3))
        tap(app.buttons["home.result.Skydive"])
        XCTAssertTrue(app.buttons["chat.photos"].waitForExistence(timeout: 5))
        tap(app.buttons["chat.close"])
        XCTAssertTrue(chat.waitForExistence(timeout: 3))
        XCTAssertFalse(field.exists)
        chat.press(forDuration: 1)
        tap(app.buttons["Agent Access"].firstMatch)
        XCTAssertTrue(app.buttons["grant.primary"].waitForExistence(timeout: 5))
    }

    func testHomeIslandSharesProgressAndControlsWithPhotos() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        let island = app.buttons["home.island"]
        let photos = app.buttons["home.photos"]
        let originalFrame = photos.frame
        XCTAssertFalse(island.exists)
        tap(photos)
        tap(app.buttons["photos.agentAccess"])
        chooseOrganize(in: app)
        tap(app.buttons["grant.primary"])
        XCTAssertTrue(app.buttons["photos.pauseResume"].waitForExistence(timeout: 5))
        XCTAssertFalse(island.exists)
        tap(app.buttons["photos.close"])
        XCTAssertTrue(island.waitForExistence(timeout: 4))
        XCTAssertEqual(photos.frame, originalFrame)
        let count = island.value as? String
        XCTAssertTrue(count?.contains("of 24") == true)
        let progress = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", count ?? ""), object: island)
        XCTAssertEqual(XCTWaiter.wait(for: [progress], timeout: 6), .completed)
        capture("island-compact")
        let runningFrame = island.frame
        // The accessible hit target extends to the top of the screen.
        if app.frame.width == 420 && app.frame.height == 912 {
            XCTAssertEqual(runningFrame.maxY, 57, accuracy: 1)
            XCTAssertEqual(runningFrame.minX, 120, accuracy: 1)
            XCTAssertEqual(runningFrame.maxX, 308.5, accuracy: 1)
        }
        let wider = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            island.frame.width > runningFrame.width
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [wider], timeout: 25), .completed)
        XCTAssertGreaterThan(island.frame.width, runningFrame.width)
        // The capsule grows before the new digits finish rolling into view.
        Thread.sleep(forTimeInterval: 0.45)
        capture("island-wide")
        island.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).press(forDuration: 0.65)
        let control = app.buttons["home.island.pauseResume"]
        let access = app.buttons["home.island.access"]
        XCTAssertTrue(control.waitForExistence(timeout: 3))
        XCTAssertEqual(control.label, "Pause")
        XCTAssertEqual(photos.frame, originalFrame)
        XCTAssertGreaterThanOrEqual(control.frame.height.rounded(), 44)
        XCTAssertLessThan(control.frame.maxX, access.frame.minX)
        capture("island-expanded")
        tap(control)
        XCTAssertEqual(control.label, "Resume")
        let pausedCount = app.staticTexts["home.island.count"].label
        XCTAssertEqual(app.buttons["home.island.collapse"].value as? String, "Agent paused")
        capture("island-paused")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(island.waitForExistence(timeout: 3))
        XCTAssertEqual(island.value as? String, pausedCount)
        XCTAssertLessThan(island.frame.width, runningFrame.width)
        XCTAssertEqual(island.frame.minX, runningFrame.minX, accuracy: 1)
        capture("island-paused-compact")
        island.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
        tap(control)
        XCTAssertEqual(control.label, "Pause")
        tap(access)
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Pause")
        XCTAssertFalse(island.exists)
        for _ in 0..<5 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch)
        tap(app.buttons["photos.close"])
        XCTAssertTrue(photos.waitForExistence(timeout: 3))
        XCTAssertFalse(island.exists)
    }

    func testOrganizingInPhotosAccessory() {
        checkActivityBar(appearance: "Light", organize: true)
    }

    func testReviewingInPhotosAccessory() {
        checkActivityBar(appearance: "Dark", organize: false)
    }

    private func checkActivityBar(appearance: String, organize: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons[appearance])
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["home.photos"])
        let firstPhoto = app.buttons["photo.0"]
        let originalPhoto = firstPhoto.frame
        let libraryBar = app.navigationBars["Library"]
        let originalTitle = libraryBar.staticTexts["Library"].frame
        let access = app.buttons["photos.agentAccess"]
        let control = app.buttons["photos.pauseResume"]
        tap(access)
        if organize { chooseOrganize(in: app) }
        tap(app.buttons["grant.primary"])

        XCTAssertTrue(control.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["home.skydive"].isHittable)
        XCTAssertTrue(access.label.contains(organize ? "Organizing photos" : "Reviewing photos"))
        XCTAssertTrue(access.label.contains("of 24"))
        XCTAssertEqual(firstPhoto.frame.minY, originalPhoto.minY, accuracy: 1)
        XCTAssertEqual(libraryBar.staticTexts["Library"].frame.minY, originalTitle.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["photos.options"].isHittable)
        XCTAssertLessThanOrEqual(access.frame.maxX, control.frame.minX)
        XCTAssertGreaterThanOrEqual(control.frame.width, 44)
        if organize {
            let firstAddition = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "NOT (label CONTAINS %@)", "0 of 24"), object: access
            )
            XCTAssertEqual(XCTWaiter.wait(for: [firstAddition], timeout: 6), .completed)
        }
        capture("50-bar-\(appearance.lowercased())-running")
        tap(control)
        XCTAssertEqual(control.label, "Resume Skydive")
        XCTAssertTrue(access.label.contains("Paused"))
        let paused = access.label
        capture("51-bar-\(appearance.lowercased())-paused")
        tap(app.tabBars.buttons["Collections"])
        XCTAssertEqual(access.label, paused)
        capture("58-bar-\(appearance.lowercased())-collections")
        let album = app.buttons[organize ? "Skydive Picks" : "Vacation"].firstMatch
        XCTAssertTrue(album.waitForExistence(timeout: 3))
        if app.frame.height >= 900 && app.frame.width < 500 {
            XCTAssertLessThan(album.frame.maxY, access.frame.minY)
        }
        tap(app.tabBars.buttons["Library"])
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
        let skydive = app.buttons["home.skydive"]
        XCTAssertEqual(skydive.value as? String, "Agent paused")
        capture("52-bar-\(appearance.lowercased())-home")
        skydive.press(forDuration: 1)
        tap(app.buttons["Resume Skydive"].firstMatch)
        tap(app.buttons["home.photos"])
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertEqual(control.label, "Pause Skydive")
        let unscrolledPhoto = app.buttons["photo.9"].frame
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
        XCTAssertLessThan(app.buttons["photo.9"].frame.minY, unscrolledPhoto.minY - 100)
        XCTAssertTrue(libraryBar.staticTexts["Library"].isHittable)
        let scrolledPhoto = app.buttons["photo.12"].frame
        capture("53-bar-\(appearance.lowercased())-scrolled")
        XCTAssertTrue(control.waitForNonExistence(timeout: organize ? 60 : 35))
        XCTAssertTrue(access.label.contains(organize ? "Organized 24 photos" : "Reviewed 24 photos"))
        XCTAssertEqual(app.buttons["photo.12"].frame.minY, scrolledPhoto.minY, accuracy: 1)
        XCTAssertTrue(app.buttons["photos.close"].isHittable)
        XCTAssertTrue(app.buttons["photos.options"].isHittable)
        XCTAssertFalse(app.buttons["home.island"].exists)
        capture("54-bar-\(appearance.lowercased())-completed")
        tap(access)
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["All done"].exists)
        XCTAssertFalse(app.buttons["activity.pauseResume"].exists)
    }

    func testEditAccessFollowsProtocolDetailsAndOpensCurrentGrant() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons["Dark"])
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["chat.photos"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["activity.pauseResume"])
        let edit = app.buttons["activity.editAccess"]
        let review = app.buttons["activity.reviewDuplicates"]
        for _ in 0..<3 where !review.isHittable { app.swipeUp() }
        XCTAssertTrue(edit.isHittable)
        XCTAssertEqual(edit.label, "Edit Access")
        XCTAssertLessThanOrEqual(app.buttons["activity.protocol"].frame.maxY, edit.frame.minY)
        XCTAssertLessThanOrEqual(edit.frame.maxY, review.frame.minY)
        capture("96-edit-access")
        tap(edit)
        XCTAssertTrue(app.buttons["grant.permissions"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["grant.permissions"].label.contains("Organize"))
        XCTAssertEqual(app.buttons["grant.primary"].label, "Allow 24 Photos")
    }

    func testRecentActivityUpdatesWhileAccessIsOpen() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        chooseOrganize(in: app)
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 4))
        let summary = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Organized ")).firstMatch
        for _ in 0..<3 where !summary.isHittable { app.swipeUp() }
        XCTAssertTrue(summary.waitForExistence(timeout: 4))
        XCTAssertTrue(summary.isHittable)
        let initial = summary.label
        capture("90-recent-before")
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            summary.exists && summary.label != initial && summary.label.hasSuffix(" photos")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 7), .completed)
        capture("91-recent-after")
        tap(summary)
        XCTAssertTrue(app.navigationBars["Photo Receipts"].waitForExistence(timeout: 4))
        let first = app.staticTexts["Photo 1"]
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        capture("92-recent-receipts")
        tap(first)
        XCTAssertTrue(app.staticTexts["Hashes and bindings verified"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Added 1 photo to Skydive Picks"].exists)
    }

    func testExecutingASPGrantAndReceiptInspector() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        let skydive = app.buttons["home.skydive"]
        XCTAssertTrue(skydive.waitForExistence(timeout: 5))
        skydive.press(forDuration: 1)
        tap(app.buttons["Agent Access"].firstMatch)
        chooseOrganize(in: app)
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["activity.pauseResume"])
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeUp() }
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
        app.launchArguments = english
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Resume")
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.protocol"])
        tap(app.buttons["protocol.grant"])
        XCTAssertEqual(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "grant_hash")).firstMatch.label, issuedDocument)
        capture("45-asp-grant-after-relaunch")
    }

    func testGrantApprovalAndRevocationJourney() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        capture("01-home")
        tap(app.buttons["home.photos"])
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 3))
        capture("02-photos")
        tap(app.buttons["photos.agentAccess"])
        chooseOrganize(in: app)
        capture("03-grant")
        tap(app.buttons["grant.permissions"])
        XCTAssertTrue(app.segmentedControls["permission.delete"].exists)
        let selectors = ["view", "edit", "organize", "share", "delete"].map { app.segmentedControls["permission.\($0)"] }
        for selector in selectors.dropFirst() {
            XCTAssertEqual(selector.frame.maxX, selectors[0].frame.maxX, accuracy: 1)
            XCTAssertEqual(selector.frame.width, selectors[0].frame.width, accuracy: 1)
        }
        capture("04-permissions")
        tap(app.buttons["grant.primary"])
        tap(app.buttons["permissions.scope"])
        capture("05-scope")
        tap(app.buttons["scope.date"])
        tap(app.buttons["Last hour"])
        XCTAssertTrue(app.staticTexts["8 of 8 selected"].waitForExistence(timeout: 3))
        tap(app.buttons["scope.date"])
        tap(app.buttons["Today"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
        capture("22-home-with-agent")
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        let taskControl = app.buttons["activity.pauseResume"]
        XCTAssertTrue(taskControl.waitForExistence(timeout: 4))
        XCTAssertEqual(taskControl.label, "Pause")
        XCTAssertTrue(taskControl.isHittable)
        XCTAssertGreaterThanOrEqual(taskControl.frame.height, 44)
        XCTAssertLessThan(taskControl.frame.height, 65)
        XCTAssertGreaterThan(taskControl.frame.width, taskControl.frame.height)
        let live = app.descendants(matching: .any)["activity.systemStatus"].firstMatch
        XCTAssertLessThanOrEqual(taskControl.frame.maxY, live.frame.minY)
        let initialControl = taskControl.frame
        tap(taskControl)
        XCTAssertTrue(app.staticTexts["Agent paused"].firstMatch.exists)
        XCTAssertEqual(taskControl.label, "Resume")
        XCTAssertEqual(taskControl.frame.size, initialControl.size)
        XCTAssertEqual(taskControl.frame.midY, initialControl.midY, accuracy: 1)
        XCTAssertEqual(taskControl.frame.midX, initialControl.midX, accuracy: 1)
        capture("06-access-paused")
        let progress = app.progressIndicators["activity.progress"]
        let pausedValue = progress.value as? String
        tap(taskControl)
        XCTAssertEqual(taskControl.label, "Pause")
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (progress.value as? String) != pausedValue
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        capture("07-active-grant")
        for _ in 0..<2 where !app.buttons["activity.reviewDuplicates"].isHittable { app.swipeUp() }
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
        XCTAssertTrue(app.buttons["photos.agentAccess"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        XCTAssertFalse(app.buttons["photos.pauseResume"].exists)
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
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        chooseOrganize(in: app)
        let primary = app.buttons["grant.primary"]
        let originalBottom = primary.frame.maxY
        let originalWidth = primary.frame.width
        XCTAssertFalse(app.buttons["grant.close"].exists)
        XCTAssertFalse(app.buttons["grant.back"].exists)
        XCTAssertEqual(app.buttons["grant.deny"].label, "Don't Allow")
        capture("16-card-overview")
        tap(app.buttons["grant.permissions"])
        XCTAssertTrue(app.segmentedControls["permission.organize"].waitForExistence(timeout: 3))
        XCTAssertEqual(primary.frame.maxY, originalBottom, accuracy: 2)
        XCTAssertEqual(primary.frame.width, originalWidth, accuracy: 2)
        XCTAssertFalse(app.buttons["grant.close"].exists)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        XCTAssertEqual(app.buttons["grant.deny"].label, "Don't Allow")
        XCTAssertEqual(primary.label, "Done")
        capture("17-card-permissions")
        tap(primary)
        tap(app.buttons["permissions.scope"])
        tap(app.buttons["scope.date"])
        tap(app.buttons["Last hour"])
        XCTAssertTrue(app.staticTexts["8 of 8 selected"].waitForExistence(timeout: 3))
        capture("18-card-scope")
        tap(app.buttons["grant.back"])
        XCTAssertTrue(app.buttons["permissions.scope"].waitForExistence(timeout: 3))
        tap(app.buttons["permissions.scope"])
        XCTAssertTrue(app.staticTexts["24 of 24 selected"].waitForExistence(timeout: 3))
        tap(app.buttons["grant.back"])
        XCTAssertTrue(app.buttons["grant.permissions"].label.contains("Organize"))
        XCTAssertEqual(primary.frame.maxY, originalBottom, accuracy: 2)
        capture("19-card-returned")
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["grant.permissions"])
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.agentAccess"])
        tap(app.buttons["grant.permissions"])
        app.staticTexts["Permissions"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(primary.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        capture("35-card-dismissed")
        XCTAssertFalse(app.buttons["photos.pauseResume"].exists)
    }

    func testSettingsAppearance() throws {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.settings"])
        let picker = app.segmentedControls.firstMatch
        let options = picker.buttons
        XCTAssertTrue(options["System"].isSelected)
        let systemIsDark = XCUIDevice.shared.appearance == .dark
        tap(options["Light"])
        XCTAssertTrue(options["Light"].isSelected)
        capture("s1-settings-light")
        XCTAssertFalse(try rendersDark(picker))
        tap(options["Dark"])
        XCTAssertTrue(options["Dark"].isSelected)
        capture("s2-settings-dark")
        XCTAssertTrue(try rendersDark(picker))
        tap(options["System"])
        XCTAssertTrue(options["System"].isSelected)
        capture("s3-settings-system-return")
        XCTAssertEqual(try rendersDark(picker), systemIsDark)
        tap(options["Light"])
        XCTAssertFalse(try rendersDark(picker))
        tap(options["System"])
        XCTAssertEqual(try rendersDark(picker), systemIsDark)
        #if targetEnvironment(simulator)
        let device = XCUIDevice.shared
        let updated: Bool
        do {
            let original = device.appearance
            defer { device.appearance = original }
            device.appearance = systemIsDark ? .light : .dark
            XCTAssertTrue(options["System"].waitForExistence(timeout: 3))
            updated = try rendersDark(picker)
            capture("s4-settings-device-change")
        }
        XCTAssertEqual(updated, !systemIsDark)
        #endif
        tap(options["Dark"])
        app.terminate()
        app.launchArguments = english
        app.launch()
        tap(app.buttons["home.settings"])
        XCTAssertTrue(options["Dark"].isSelected)
        XCTAssertTrue(try rendersDark(picker))
    }

    // The selected segment can change while the presented Settings UI stays light.
    // Sample the whole control so the check is independent of screen coordinates.
    private func rendersDark(_ element: XCUIElement) throws -> Bool {
        let image = try XCTUnwrap(element.screenshot().image.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1,
                                              bitsPerComponent: 8, bytesPerRow: 1,
                                              space: CGColorSpaceCreateDeviceGray(),
                                              bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return try XCTUnwrap(context.data).load(as: UInt8.self) < 128
    }

    func testSettingsResetConfirmation() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.settings"])
        let reset = app.buttons["settings.reset"]
        let access = app.buttons["settings.agentAccess"]
        tap(access)
        tap(app.buttons["grant.primary"])
        tap(reset)
        XCTAssertTrue(app.staticTexts["Start again?"].waitForExistence(timeout: 3))
        capture("s5-settings-confirmation")
        if app.buttons["Cancel"].exists {
            tap(app.buttons["Cancel"])
        } else {
            // A popover dismisses on an outside tap.
            app.navigationBars["Settings"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        tap(access)
        tap(app.navigationBars["Agent Access"].buttons["Close"])
        tap(reset)
        tap(app.buttons.matching(identifier: "settings.confirmReset").firstMatch)
        XCTAssertTrue(app.staticTexts["Start again?"].waitForNonExistence(timeout: 3))
        tap(access)
        XCTAssertTrue(app.buttons["grant.primary"].waitForExistence(timeout: 3))
    }

    func testDarkAppearanceGrant() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons["Dark"])
        capture("11-dark-settings")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap(app.buttons["home.photos"])
        capture("23-dark-photos")
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.buttons["grant.permissions"].label.contains("Read Only"))
        capture("12-dark-grant")
        tap(app.buttons["grant.permissions"])
        let presets = app.buttons["permissions.presets"]
        for (id, title) in [("readOnly", "Read Only"), ("fullAccess", "Full Access"),
                            ("custom", "Custom"), ("organize", "Organize")] {
            tap(presets)
            XCTAssertFalse(app.buttons["grant.primary"].exists)
            tap(app.buttons["preset.\(id)"])
            XCTAssertTrue(presets.waitForExistence(timeout: 3))
            XCTAssertTrue(presets.label.contains(title))
        }
        tap(presets)
        XCTAssertTrue(app.buttons["preset.organize"].isSelected)
        capture("88-dark-presets")
        tap(app.buttons["grant.back"])
        XCTAssertTrue(presets.label.contains("Organize"))
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
    }

    func testDeniedViewOffersAccessReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        chooseOrganize(in: app)
        tap(app.buttons["grant.permissions"])
        tap(app.segmentedControls["permission.view"].buttons["Deny"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["grant.primary"])
        XCTAssertTrue(app.buttons["photos.agentAccess"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("View access required"))
        XCTAssertFalse(app.buttons["photos.pauseResume"].exists)
        capture("55-bar-view-required")
        tap(app.buttons["photos.close"])
        let island = app.buttons["home.island"]
        XCTAssertTrue(island.waitForExistence(timeout: 4))
        island.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.65)).tap()
        let access = app.buttons["home.island.access"]
        XCTAssertTrue(access.waitForExistence(timeout: 3))
        XCTAssertEqual(access.label, "Review Access")
        XCTAssertFalse(app.buttons["home.island.pauseResume"].exists)
        capture("island-locked")
        tap(access)
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["View access required"].firstMatch.exists)
        XCTAssertFalse(app.buttons["activity.pauseResume"].exists)
        let review = app.buttons["activity.reviewAccess"]
        XCTAssertTrue(review.isHittable)
        XCTAssertEqual(review.label, "Review Access")
        XCTAssertLessThan(review.frame.height, 65)
        XCTAssertGreaterThan(review.frame.width, review.frame.height)
        capture("15-view-access-required")
        tap(review)
        XCTAssertTrue(app.buttons["grant.permissions"].waitForExistence(timeout: 3))
    }

    func testPhotosOpensAndClosesIndependently() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.photos"])
        let libraryBar = app.navigationBars["Library"]
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertFalse(libraryBar.buttons["Back"].exists)
        capture("20-photos-large-title")
        let initialTitle = libraryBar.staticTexts["Library"].firstMatch.frame
        XCTAssertGreaterThan(initialTitle.width, 85)
        XCTAssertLessThan(initialTitle.minX, 32)
        XCTAssertLessThan(initialTitle.maxX, app.buttons["photos.options"].frame.minX)
        XCTAssertTrue(app.buttons["photos.options"].frame.intersects(libraryBar.frame))
        let bill = app.buttons["photo.2"]
        XCTAssertTrue(bill.label.contains("Mortgage statement"))
        tap(bill)
        let statement = app.navigationBars["Mortgage statement"]
        XCTAssertTrue(statement.waitForExistence(timeout: 3))
        capture("93-mortgage-statement")
        tap(statement.buttons["Close"])
        XCTAssertTrue(statement.waitForNonExistence(timeout: 3))
        tap(app.tabBars.buttons["Collections"])
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 3))
        let collectionsTitle = app.navigationBars["Collections"].staticTexts["Collections"].firstMatch.frame
        XCTAssertGreaterThan(collectionsTitle.width, 135)
        XCTAssertEqual(collectionsTitle.minX, initialTitle.minX, accuracy: 1)
        XCTAssertLessThan(collectionsTitle.maxX, app.buttons["photos.options"].frame.minX)
        capture("56-collections")
        tap(app.buttons["Favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photo.0"].exists)
        XCTAssertFalse(app.buttons["photo.1"].exists)
        tap(app.navigationBars["Favorites"].buttons.element(boundBy: 0))
        tap(app.tabBars.buttons["Search"])
        let field = app.searchFields.firstMatch
        tap(field)
        field.typeText("Forest")
        XCTAssertTrue(app.buttons["photo.4"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["photo.0"].exists)
        capture("57-photo-search")
        tap(app.buttons["photo.4"])
        XCTAssertTrue(app.navigationBars["Forest walk"].waitForExistence(timeout: 3))
        capture("59-photo-detail")
        tap(app.navigationBars["Forest walk"].buttons["Close"])
        XCTAssertTrue(app.navigationBars["Forest walk"].waitForNonExistence(timeout: 3))
        tap(app.buttons["Close"])
        tap(app.tabBars.buttons["Library"])
        tap(app.buttons["photos.options"])
        tap(app.buttons["Videos"])
        XCTAssertTrue(app.buttons["photo.30"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["photo.0"].exists)
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
        capture("21-home-after-photos")

        tap(app.buttons["home.skydive"])
        XCTAssertTrue(app.buttons["chat.photos"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["grant.primary"].exists)
        tap(app.buttons["chat.photos"])
        XCTAssertTrue(app.buttons["grant.primary"].waitForExistence(timeout: 5))
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.close"])
        tap(app.buttons["chat.close"])
        tap(app.buttons["home.photos"])
        XCTAssertTrue(libraryBar.waitForExistence(timeout: 3))
        XCTAssertEqual(libraryBar.staticTexts["Library"].firstMatch.frame.height, initialTitle.height, accuracy: 1)
        tap(app.buttons["photos.close"])
        XCTAssertTrue(app.buttons["home.photos"].waitForExistence(timeout: 3))
    }

    func testSkydiveNewChatAndManualPrompt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.settings"])
        tap(app.segmentedControls.buttons["Dark"])
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["home.skydive"])
        XCTAssertTrue(app.buttons["chat.photos"].waitForExistence(timeout: 5))
        capture("63-chat-dark")
        tap(app.buttons["chat.new"])
        XCTAssertTrue(app.buttons["chat.suggestion"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["chat.photos"].exists)
        capture("64-chat-welcome")
        let field = app.descendants(matching: .any)["chat.input"].firstMatch
        tap(field)
        field.typeText("Organize my photos")
        tap(app.buttons["chat.send"])
        XCTAssertTrue(app.buttons["chat.photos"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["chat.question"].label.contains("Organize my photos"))
        XCTAssertFalse(app.buttons["grant.primary"].exists)
        capture("65-chat-typed")
        tap(app.buttons["chat.new"])
        tap(app.buttons["chat.suggestion"])
        XCTAssertTrue(app.buttons["chat.photos"].waitForExistence(timeout: 5))
        tap(app.buttons["chat.close"])
        tap(app.buttons["home.photos"])
        tap(app.buttons["photos.agentAccess"])
        XCTAssertTrue(app.buttons["grant.permissions"].label.contains("Read Only"))
    }

    func testSkydiveChatRequestsOrganizationInPhotos() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.skydive"])
        let request = app.buttons["chat.photos"]
        XCTAssertTrue(app.staticTexts["chat.question"].waitForExistence(timeout: 3))
        XCTAssertTrue(request.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["grant.primary"].exists)
        XCTAssertFalse(app.buttons["photos.close"].isHittable)
        capture("60-skydive-chat")
        tap(request)
        let permissions = app.buttons["grant.permissions"]
        XCTAssertTrue(permissions.waitForExistence(timeout: 4))
        XCTAssertTrue(permissions.label.contains("Organize"))
        XCTAssertFalse(app.buttons["preset.fullAccess"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["grant.processing"].firstMatch.isHittable)
        XCTAssertEqual(app.buttons["grant.primary"].label, "Allow 24 Photos")
        capture("61-chat-photos-request")
        tap(app.buttons["grant.deny"])
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
        tap(app.buttons["photos.close"])
        tap(request)
        tap(app.buttons["grant.primary"])
        XCTAssertTrue(app.buttons["photos.pauseResume"].waitForExistence(timeout: 5))
        tap(app.buttons["photos.pauseResume"])
        tap(app.buttons["photos.close"])
        XCTAssertTrue(request.waitForExistence(timeout: 3))
        capture("62-chat-paused")
        tap(request)
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["All Photos · Today"].exists)
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Resume")
        XCTAssertFalse(app.buttons["grant.primary"].exists)
        tap(app.buttons["Close"])
        tap(app.buttons["photos.close"])
        tap(app.buttons["chat.close"])
        let homeChat = app.buttons["home.skydive"]
        XCTAssertTrue(homeChat.waitForExistence(timeout: 3))
        XCTAssertEqual(homeChat.value as? String, "Agent paused")
        XCTAssertFalse(app.buttons["home.pauseResume"].exists)
        homeChat.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Resume Skydive"].firstMatch.waitForExistence(timeout: 3))
        capture("72-home-quick-actions")
        tap(app.buttons["Agent Access"].firstMatch)
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
    }

    func testNativeLiveActivityPauseResumeAndDeepLink() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["chat.photos"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.agentAccess"])
        let nativeStatus = app.descendants(matching: .any)["activity.systemStatus"].firstMatch
        let live = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (nativeStatus.exists && (nativeStatus.value as? String) == "On") || app.staticTexts["On"].exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [live], timeout: 8), .completed)
        capture("29-native-status")
        tap(app.buttons["activity.pauseResume"])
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
        XCTAssertEqual(app.buttons["activity.pauseResume"].label, "Resume")
        capture("33-native-deep-link")
        for _ in 0..<5 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch)
        XCTAssertTrue(app.buttons["activity.revoke"].waitForNonExistence(timeout: 5))
    }

    func testExcludePhotoAndUndoFromLog() {
        continueAfterFailure = false
        let app = launchWithoutGrant()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["chat.photos"])
        let primary = app.buttons["grant.primary"]
        XCTAssertEqual(primary.label, "Allow 24 Photos")
        capture("80-contextual-grant")
        tap(app.buttons["permissions.scope"])
        tap(app.buttons["scope.toggleAll"])
        XCTAssertFalse(primary.isEnabled)
        tap(app.buttons["scope.toggleAll"])
        let bill = app.buttons["scope.item.2"]
        XCTAssertTrue(bill.label.contains("Mortgage statement"))
        XCTAssertTrue(bill.isSelected)
        capture("94-mortgage-selected")
        tap(bill)
        XCTAssertFalse(bill.isSelected)
        XCTAssertTrue(app.staticTexts["23 of 24 selected"].exists)
        capture("81-exclusion")
        tap(primary)
        XCTAssertEqual(primary.label, "Allow 23 Photos")
        capture("82-adjusted-grant")
        tap(primary)
        let bar = app.buttons["photos.agentAccess"]
        let progressed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            bar.label.range(of: #"\b([3-9]|1[0-9]|2[0-2]) of 23"#, options: .regularExpression) != nil
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [progressed], timeout: 12), .completed)
        tap(app.buttons["photos.pauseResume"])
        tap(app.buttons["photos.options"])
        tap(app.buttons["Activity Log"])
        capture("83-log")
        tap(app.buttons["history.review.organize"])
        XCTAssertTrue(app.buttons["history.photo.1"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["history.photo.3"].exists)
        XCTAssertFalse(app.buttons["history.photo.2"].exists)
        capture("84-undo")
        tap(app.buttons["history.undo"])
        XCTAssertTrue(app.navigationBars["Activity Log"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["history.review.organize"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Removed ")).firstMatch.exists)
        capture("85-undone")
        tap(app.buttons["Close"])
        tap(bar)
        for _ in 0..<3 where !app.buttons["activity.protocol"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.protocol"])
        for _ in 0..<4 where !app.buttons["protocol.checkScope"].isHittable { app.swipeUp() }
        tap(app.buttons["protocol.checkScope"])
        let result = app.staticTexts["protocol.scopeResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertTrue(result.label.contains("Mortgage statement"))
        XCTAssertTrue(result.label.contains("outside this Grant"))
        capture("95-mortgage-blocked")
    }

    func testRestoreBatchFromActivityLogAfterRevoking() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = english + ["--reset-demo"]
        app.launch()
        tap(app.buttons["home.skydive"])
        tap(app.buttons["chat.photos"])
        tap(app.buttons["grant.primary"])
        tap(app.buttons["photos.pauseResume"])
        tap(app.buttons["photos.agentAccess"])
        for _ in 0..<3 where !app.buttons["activity.reviewDuplicates"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.reviewDuplicates"])
        tap(app.buttons["Move 12 to Trash"])
        XCTAssertTrue(app.navigationBars["Agent Access"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !app.buttons["activity.revoke"].isHittable { app.swipeUp() }
        tap(app.buttons["activity.revoke"])
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Revoke Access", "activity.revoke")).firstMatch)
        tap(app.buttons["photos.options"])
        tap(app.buttons["Activity Log"])
        tap(app.buttons["history.review.delete"])
        XCTAssertTrue(app.buttons["history.photo.1"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["history.photo.0"].exists)
        capture("87-restore")
        tap(app.buttons["history.undo"])
        XCTAssertTrue(app.staticTexts["Restored 12 photos"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["history.review.delete"].exists)
        tap(app.buttons["Close"])
        XCTAssertTrue(app.staticTexts["36 items"].firstMatch.exists)
        XCTAssertTrue(app.buttons["photos.agentAccess"].label.contains("Let Skydive"))
    }

    private func chooseOrganize(in app: XCUIApplication) {
        tap(app.buttons["grant.permissions"])
        tap(app.buttons["permissions.presets"])
        capture("86-presets")
        tap(app.buttons["preset.organize"])
        XCTAssertTrue(app.buttons["permissions.presets"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.segmentedControls["permission.organize"].buttons["Allow"].isSelected)
        tap(app.buttons["grant.primary"])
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
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
