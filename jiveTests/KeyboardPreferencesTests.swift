import XCTest

@testable import jive

@MainActor
final class KeyboardPreferencesTests: XCTestCase {
    private func defaults() throws -> UserDefaults {
        let suite = "KeyboardPreferencesTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    private func settingsFile() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory.appending(path: "preferences.json")
    }

    func testAppGroupIsConfigured() throws {
        let file = try XCTUnwrap(KeyboardPreferences.sharedFile)
        XCTAssertNotNil(KeyboardPreferences.read(from: file))
    }

    func testAppPublishesAllSettingsAndMigratesOnlyItsPreviousSwitches() throws {
        let local = try defaults()
        local.set(false, forKey: "corrections")
        local.set(["personal-example"], forKey: "personal")
        let file = try settingsFile()
        let store = KeyboardSettingsStore(file: file, local: local)
        XCTAssertFalse(store.preferences[.corrections])
        XCTAssertFalse(store.preferences[.feedback])
        XCTAssertTrue(store.preferences[.swipeAssistance])
        XCTAssertTrue(store.preferences[.capitals])
        for option in KeyboardPreferences.Option.allCases {
            let prior = store.preferences[option]
            store.set(option, enabled: !prior)
            let snapshot = try XCTUnwrap(KeyboardPreferences.read(from: file))
            XCTAssertEqual(snapshot[option], !prior)
            XCTAssertEqual(snapshot, store.preferences)
        }
        XCTAssertEqual(KeyboardSettingsStore(file: file, local: local).preferences, store.preferences)
        XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).contains("personal-example"))
    }

    func testResetIsPrivateAndOnlyAppliesOnceEvenAfterRelaunch() throws {
        let app = try defaults()
        let keyboard = SavedWords(storage: try defaults())
        let file = try settingsFile()
        let store = KeyboardSettingsStore(file: file, local: app)
        keyboard.personal = ["local-only"]
        store.forgetWords()
        XCTAssertEqual(keyboard.personal, ["local-only"])
        let snapshot = try XCTUnwrap(KeyboardPreferences.read(from: file))
        XCTAssertNotNil(snapshot.forgetWordsRequest)
        keyboard.applyReset(snapshot.forgetWordsRequest)
        XCTAssertEqual(keyboard.personal, [])
        keyboard.personal = ["later"]
        store.set(.feedback, enabled: true)
        let reloaded = try XCTUnwrap(KeyboardPreferences.read(from: file))
        SavedWords(storage: keyboard.storage).applyReset(reloaded.forgetWordsRequest)
        XCTAssertEqual(keyboard.personal, ["later"])
        store.forgetWords()
        keyboard.applyReset(store.preferences.forgetWordsRequest)
        XCTAssertTrue(keyboard.personal.isEmpty)
    }

    func testUnavailableGroupPreservesCurrentSettingsAndSavedWords() throws {
        let local = try defaults()
        let words = SavedWords(storage: local)
        words.personal = ["keep"]
        let store = KeyboardSettingsStore(file: nil, local: local)
        store.set(.capitals, enabled: false)
        XCTAssertTrue(store.saveFailed)
        XCTAssertTrue(store.preferences[.capitals])
        store.forgetWords()
        XCTAssertEqual(words.personal, ["keep"])
        XCTAssertNil(store.preferences.forgetWordsRequest)
    }

    func testKeyboardAppliesChangesAndKeepsHostRestrictions() {
        let keyboard = KeyboardView(document: TestDocument())
        var options = KeyboardPreferences()
        options[.swipeAssistance] = false
        options[.corrections] = false
        keyboard.hostCapitalization = .none
        keyboard.reloadPreferences(options)
        XCTAssertFalse(keyboard.session.autoCorrect)
        XCTAssertFalse(keyboard.session.swipeAssistance)
        XCTAssertFalse(keyboard.session.capitalize)
        keyboard.hostCapitalization = .sentences
        keyboard.reloadPreferences(KeyboardPreferences())
        XCTAssertTrue(keyboard.session.autoCorrect)
        XCTAssertTrue(keyboard.session.swipeAssistance)
        XCTAssertTrue(keyboard.session.capitalize)
    }
}
