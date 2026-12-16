import XCTest

@MainActor
final class KeyboardUITests: XCTestCase {
    private func capture(_ title: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = title
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func selectField(_ title: String, in app: XCUIApplication) {
        app.buttons["Field type"].tap()
        let choice = app.buttons[title].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 3))
        choice.tap()
    }

    func testPracticeFieldTypes() {
        let app = XCUIApplication()
        app.launch()
        let field = app.textViews.firstMatch
        let key = { (name: String) in app.descendants(matching: .any)["key." + name].firstMatch }
        selectField("Number pad", in: app)
        field.tap()
        XCTAssertTrue(key("1").waitForExistence(timeout: 4))
        XCTAssertFalse(key("a").exists)
        XCTAssertFalse(key("space").exists)
        XCTAssertFalse(key(".").exists)
        XCTAssertFalse(app.buttons["Emoji"].exists)
        capture("NumberPad")
        key("0").tap()
        key("9").tap()
        key("Delete").tap()
        XCTAssertEqual(field.value as? String, "0")
        selectField("Decimal pad", in: app)
        let separator = Locale.current.decimalSeparator ?? "."
        key(separator).tap()
        key("5").tap()
        XCTAssertEqual(field.value as? String, "0" + separator + "5")
        capture("DecimalPad")
        selectField("Numbers and punctuation", in: app)
        XCTAssertTrue(key("1").waitForExistence(timeout: 3))
        key("-").tap()
        selectField("Email address", in: app)
        key("a").tap()
        key("@").tap()
        key("b").tap()
        key(".").tap()
        capture("Email")
        selectField("URL", in: app)
        key("x").tap()
        key(".com").tap()
        key("/").tap()
        XCTAssertEqual(field.value as? String, "0" + separator + "5-a@b.x.com/")
        capture("URL")
        selectField("Web search", in: app)
        XCTAssertTrue(key("search").waitForExistence(timeout: 3))
        XCTAssertTrue(key(".").exists)
        capture("WebSearch")
        selectField("Social", in: app)
        XCTAssertTrue(key("#").waitForExistence(timeout: 3))
        XCTAssertTrue(key("@").exists)
        capture("Social")
        selectField("ASCII", in: app)
        XCTAssertTrue(key("a").waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Emoji"].exists)
        key("more").tap()
        key("#+=").tap()
        XCTAssertFalse(key("€").exists)
        XCTAssertTrue(key("`").exists)
        capture("ASCII")
        selectField("ASCII number pad", in: app)
        XCTAssertTrue(key("0").waitForExistence(timeout: 3))
        XCTAssertFalse(key("space").exists)
        XCTAssertFalse(key(separator).exists)
        key("7").tap()
        XCTAssertEqual(field.value as? String, "0" + separator + "5-a@b.x.com/7")
        capture("ASCIINumberPad")
    }

    private func setCapitals(_ enabled: Bool, in app: XCUIApplication) {
        app.buttons["Keyboard settings"].tap()
        let toggle = app.switches["Auto-Capitalization"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        let expected = enabled ? "1" : "0"
        if toggle.value as? String != expected {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        }
        XCTAssertEqual(toggle.value as? String, expected)
        app.navigationBars["Keyboard settings"].buttons["Done"].tap()
    }

    func testKeyboardSettings() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Keyboard settings"].tap()
        XCTAssertTrue(app.staticTexts["Powered by FUTO Swipe"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["Practice keyboard"].exists)
        XCTAssertFalse(app.staticTexts["Keyboard in other apps"].exists)
        for name in ["Swipe Assistance", "Auto-Correction", "Auto-Capitalization", "Haptics"] {
            XCTAssertTrue(app.switches[name].firstMatch.exists)
        }
        let support = app.descendants(matching: .any)["Buy us a dumpling"].firstMatch
        if !support.isHittable { app.swipeUp() }
        XCTAssertTrue(support.wait(for: \.isHittable, toEqual: true, timeout: 3))
        capture("KeyboardSettings")
        app.buttons["Forget Saved Words"].tap()
        XCTAssertTrue(app.buttons["Forget All"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        app.buttons["Model license"].tap()
        let license = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "FUTO Model Weights License"))
            .firstMatch
        XCTAssertTrue(license.waitForExistence(timeout: 3))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].tap()

        setCapitals(false, in: app)
        app.textViews.firstMatch.tap()
        let key = app.descendants(matching: .any)["key.h"].firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 4))
        key.tap()
        XCTAssertEqual(app.textViews.firstMatch.value as? String, "h")
        app.descendants(matching: .any)["key.Delete"].firstMatch.tap()
        setCapitals(true, in: app)
        app.textViews.firstMatch.tap()
        key.tap()
        XCTAssertEqual(app.textViews.firstMatch.value as? String, "H")
    }

    func testPractice() {
        let app = XCUIApplication()
        app.launch()
        capture("Welcome")
        app.buttons["Keyboard guide"].tap()
        let settingsLink = app.descendants(matching: .any)["Open Jive settings"].firstMatch
        XCTAssertTrue(settingsLink.waitForExistence(timeout: 3))
        capture("Guide")
        app.buttons["Done"].tap()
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
        XCTAssertTrue(key("1").waitForExistence(timeout: 3))
        XCTAssertFalse(app.switches["Auto-Correction"].exists)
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
            let system = app.buttons["System"]
            XCTAssertTrue(system.wait(for: \.isHittable, toEqual: true, timeout: 5))
            system.tap()
            guard system.wait(for: \.isSelected, toEqual: true, timeout: 3) else {
                capture("SystemTab")
                return XCTFail("The practice field did not switch to the system input method")
            }
            app.textViews.firstMatch.tap()
            if app.buttons["Continue"].waitForExistence(timeout: 2) { app.buttons["Continue"].tap() }
            capture("System")
            let next = app.coordinate(withNormalizedOffset: CGVector(dx: 0.105, dy: 0.953))
            let key = { (name: String) in app.descendants(matching: .any)["key." + name].firstMatch }
            // iOS can select its default keyboard again for a new input session.
            // Only use the globe when Jive is absent, so a stale Jive layout fails the test.
            func selectJive() throws {
                enum Failure: Error { case missingJiveKeyboard }
                for _ in 0..<3 {
                    if key("Delete").waitForExistence(timeout: 1) { return }
                    next.tap()
                }
                guard key("Delete").waitForExistence(timeout: 2) else {
                    capture("MissingExtension")
                    throw Failure.missingJiveKeyboard
                }
            }
            try selectJive()
            XCTAssertTrue(
                app.descendants(matching: .any)["Loading dictionary…"].firstMatch.waitForNonExistence(timeout: 12))
            guard key("h").exists, app.descendants(matching: .any)["key.Emoji"].firstMatch.exists else {
                capture("MissingExtension")
                return XCTFail(app.debugDescription)
            }
            capture("Extension")
            // The System tab uses the installed extension process. Change the app's settings
            // twice while that process is alive and verify the resulting input in the host.
            setCapitals(false, in: app)
            app.textViews.firstMatch.tap()
            try selectJive()
            key("h").tap()
            XCTAssertEqual(app.textViews.firstMatch.value as? String, "h")
            key("Delete").tap()
            setCapitals(true, in: app)
            app.textViews.firstMatch.tap()
            try selectJive()
            key("h").tap()
            XCTAssertEqual(app.textViews.firstMatch.value as? String, "H")
            app.descendants(matching: .any)["key.i"].firstMatch.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi")
            // The dumpling in the lower-right corner is part of the space key.
            let space = key("space")
            XCTAssertEqual(space.label, "space")
            space.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.7)).tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi ")
            key("t").press(forDuration: 0.08, thenDragTo: key("o"))
            capture("ExtensionSwipe")
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi to")
            let too = app.descendants(matching: .any)["candidate.too"].firstMatch
            guard too.waitForExistence(timeout: 2) else { return XCTFail(app.debugDescription) }
            too.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi too")
            key("Delete").tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi ")
            // "as" and "ass" share a path. The labeled spelling must remain reachable on first use.
            key("a").press(forDuration: 0.08, thenDragTo: key("s"))
            let alternative = app.descendants(matching: .any)["candidate.ass"].firstMatch
            guard alternative.waitForExistence(timeout: 3) else { return XCTFail("Missing swipe spelling") }
            alternative.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi ass")
            key("Delete").tap()
            key("Emoji").tap()
            capture("Emoji")
            let face = app.descendants(matching: .any)["grinning face"].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 3))
            face.tap()
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi 😀")
            app.buttons["ABC"].firstMatch.tap()
            selectField("Number pad", in: app)
            try selectJive()
            XCTAssertTrue(key("1").exists)
            XCTAssertFalse(key(".").exists)
            XCTAssertFalse(key("a").exists)
            XCTAssertFalse(key("space").exists)
            key("4").tap()
            key("2").tap()
            capture("ExtensionNumberPad")
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi 😀42")
            selectField("Decimal pad", in: app)
            let separator = Locale.current.decimalSeparator ?? "."
            try selectJive()
            XCTAssertTrue(key(separator).exists)
            key(separator).tap()
            key("5").tap()
            capture("ExtensionDecimalPad")
            XCTAssertEqual((app.textViews.firstMatch.value as? String)?.lowercased(), "hi 😀42" + separator + "5")
            for (title, required, absent, name) in [
                ("Numbers and punctuation", "letters", "a", "Punctuation"),
                ("Email address", "@", "Emoji", "Email"),
                ("Web search", ".", ".com", "WebSearch"),
                ("URL", ".com", "space", "URL"),
                ("Social", "#", ".com", "Social"),
                ("ASCII", "a", "Emoji", "ASCII"),
                ("ASCII number pad", "0", separator, "ASCIINumberPad"),
                ("Text", "a", "0", "Text"),
            ] {
                selectField(title, in: app)
                if title == "Web search" { capture("WebSearchHost") }
                try selectJive()
                XCTAssertTrue(key(required).exists, title)
                XCTAssertFalse(key(absent).exists, title)
                if title == "Web search" {
                    XCTAssertTrue(key("space").exists)
                    XCTAssertTrue(key("search").exists || key("go").exists)
                }
                if title == "URL" { XCTAssertTrue(key("go").exists) }
                capture("Extension" + name)
            }
            XCTAssertTrue(key("Emoji").exists)
            func typeTypo() {
                for letter in "kyeboarf" { key(String(letter)).tap() }
            }
            key("space").tap()
            let field = app.textViews.firstMatch
            let initial = try XCTUnwrap(field.value as? String)
            typeTypo()
            XCTAssertEqual(field.value as? String, initial + "kyeboarf")
            XCTAssertTrue(app.descendants(matching: .any)["candidate.keyboard"].firstMatch.waitForExistence(timeout: 3))
            capture("TypoSuggestion")
            key("space").tap()
            XCTAssertEqual(field.value as? String, initial + "keyboard ")
            capture("TypoRepair")

            // Type ahead, erase the entire correction and insist on the original spelling.
            key("x").tap()
            for _ in "keyboard x" { key("Delete").tap() }
            XCTAssertEqual(field.value as? String, initial)
            typeTypo()
            key("space").tap()
            let prefix = initial + "kyeboarf "
            XCTAssertEqual(field.value as? String, prefix)

            // The same typo one word later still corrects and supports immediate undo.
            typeTypo()
            key("space").tap()
            XCTAssertEqual(field.value as? String, prefix + "keyboard ")
            key("Delete").tap()
            XCTAssertEqual(field.value as? String, prefix + "kyeboarf")
            key("space").tap()
            XCTAssertEqual(field.value as? String, prefix + "kyeboarf ")

            // This same spelling was corrected above. Explicitly save it, then check that
            // the extension restores correction after the app publishes a reset request.
            typeTypo()
            let literal = app.descendants(matching: .any)["candidate.kyeboarf"].firstMatch
            XCTAssertTrue(literal.waitForExistence(timeout: 3))
            literal.press(forDuration: 0.7)
            XCTAssertEqual(field.value as? String, prefix + "kyeboarf kyeboarf ")
            typeTypo()
            key("space").tap()
            let saved = prefix + "kyeboarf kyeboarf kyeboarf "
            XCTAssertEqual(field.value as? String, saved)
            app.buttons["Keyboard settings"].tap()
            app.buttons["Forget Saved Words"].tap()
            app.alerts.buttons["Forget All"].tap()
            app.navigationBars["Keyboard settings"].buttons["Done"].tap()
            field.tap()
            try selectJive()
            XCTAssertTrue(
                app.descendants(matching: .any)["Loading dictionary…"].firstMatch.waitForNonExistence(timeout: 12))
            typeTypo()
            key("space").tap()
            // Refocusing by tapping the host can place the caret at the beginning, where
            // Jive capitalizes the correction. Verify the new word and all existing text.
            var result = try XCTUnwrap(field.value as? String)
            let correction = try XCTUnwrap(result.range(of: "keyboard ", options: .caseInsensitive))
            result.removeSubrange(correction)
            XCTAssertEqual(result, saved)
        #endif
    }
}
