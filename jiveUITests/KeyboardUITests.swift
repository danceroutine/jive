import XCTest

@MainActor
final class KeyboardUITests: XCTestCase {
    private func capture(_ title: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = title
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testPractice() {
        let app = XCUIApplication()
        app.launch()
        capture("Welcome")
        let field = app.textViews.firstMatch
        field.tap()
        let key = { (letter: String) in app.descendants(matching: .any)["key." + letter].firstMatch }
        guard key("a").waitForExistence(timeout: 5) else {
            capture("NoKeys")
            return XCTFail(app.debugDescription)
        }
        XCTAssertTrue(
            app.descendants(matching: .any)["Loading dictionary…"].firstMatch.waitForNonExistence(timeout: 12))
        capture("Jive")
        key("t").press(forDuration: 0.08, thenDragTo: key("o"))
        capture("Swipe")
        XCTAssertEqual(field.value as? String, "To")
        key("Delete").tap()
        key("a").tap()
        capture("Lower")
        key("more").tap()
        capture("Digits")
        key("1").tap()
        key("letters").tap()
        key("space").tap()
        key("w").tap()
        key("o").tap()
        key("r").tap()
        key("d").tap()
        XCTAssertEqual(field.value as? String, "A1 word")
        key("Delete").tap()
        XCTAssertEqual(field.value as? String, "A1 wor")
        key("more").press(forDuration: 0.65)
        capture("Preferences")
        XCTAssertTrue(app.switches["Auto-Correction"].exists)
        app.buttons.matching(identifier: "Done").allElementsBoundByIndex.last?.tap()
    }

    func testInstallExtension() throws {
        #if !targetEnvironment(simulator)
            throw XCTSkip("Settings test requires a disposable simulator")
        #else
            guard ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] == "Jive Local Tests" else {
                throw XCTSkip("Use scripts/test-ios.py to run the keyboard installation test")
            }
            let app = XCUIApplication()
            app.launch()
            let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
            settings.launch()
            for item in [
                settings.staticTexts["General"].firstMatch, settings.staticTexts["Keyboard"].firstMatch,
                settings.cells["KEYBOARDS"].firstMatch, settings.cells["AddNewKeyboard"].firstMatch,
                settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Jive'"))
                    .firstMatch,
            ] {
                guard item.waitForExistence(timeout: 5) else {
                    capture("Settings")
                    return XCTFail(settings.debugDescription)
                }
                item.tap()
            }
            capture("Enabled")
            app.activate()
            app.buttons["System"].tap()
            app.textViews.firstMatch.tap()
            if app.buttons["Continue"].waitForExistence(timeout: 2) { app.buttons["Continue"].tap() }
            capture("System")
            let next = app.coordinate(withNormalizedOffset: CGVector(dx: 0.105, dy: 0.953))
            let key = app.descendants(matching: .any)["key.h"].firstMatch
            for _ in 0..<3 {
                if key.waitForExistence(timeout: 2) { break }
                next.tap()
            }
            XCTAssertTrue(
                app.descendants(matching: .any)["Loading dictionary…"].firstMatch.waitForNonExistence(timeout: 12))
            capture("Extension")
            guard key.exists else { return XCTFail(app.debugDescription) }
            key.tap()
            app.descendants(matching: .any)["key.i"].firstMatch.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi")
            let other = { (letter: String) in app.descendants(matching: .any)["key." + letter].firstMatch }
            other("space").tap()
            other("t").press(forDuration: 0.08, thenDragTo: other("o"))
            capture("ExtensionSwipe")
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi to")
            let too = app.descendants(matching: .any)["candidate.too"].firstMatch
            guard too.waitForExistence(timeout: 2) else { return XCTFail(app.debugDescription) }
            too.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi too")
            other("Delete").tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi ")
            // "as" and "ass" share a path. The labeled spelling must remain reachable on first use.
            other("a").press(forDuration: 0.08, thenDragTo: other("s"))
            let alternative = app.descendants(matching: .any)["candidate.ass"].firstMatch
            guard alternative.waitForExistence(timeout: 3) else { return XCTFail("Missing swipe spelling") }
            alternative.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi ass")
            other("Delete").tap()
            other("Emoji").tap()
            capture("Emoji")
            let face = app.descendants(matching: .any)["grinning face"].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 3))
            face.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi 😀")
        #endif
    }
}
