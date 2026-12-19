import UIKit
import XCTest

@testable import jive

@MainActor
final class KeyboardLayoutTests: XCTestCase {
    private func keys(_ keyboard: KeyboardView) -> [KeyCap] {
        keyboard.subviews.compactMap { $0 as? KeyCap }
    }

    func testKeyboardTypesFitTheGridWithAndWithoutGlobe() {
        let types: [UIKeyboardType] = [
            .default, .asciiCapable, .numbersAndPunctuation, .URL, .numberPad, .emailAddress, .decimalPad,
            .twitter, .webSearch, .asciiCapableNumberPad,
        ]
        for type in types {
            for plane in [KeyboardLayout.Plane.letters, .numbers, .symbols] {
                for globe in [false, true] {
                    let rows = KeyboardLayout(type).rows(plane: plane, needsGlobe: globe, emojiKey: true)
                    XCTAssertEqual(rows.count, 4)
                    XCTAssertEqual(rows.flatMap { $0 }.filter { $0.action == .globe }.count, globe ? 1 : 0)
                    for row in rows {
                        var end: CGFloat = 0
                        for slot in row {
                            XCTAssertGreaterThanOrEqual(slot.x, end - 0.001)
                            XCTAssertGreaterThanOrEqual(slot.width, 1)
                            end = slot.x + slot.width
                            XCTAssertLessThanOrEqual(end, 10.001)
                        }
                    }
                }
            }
        }
    }

    func testPadsExposeOnlyDigitsDeleteAndTheRequestedDecimalSeparator() {
        for type in [UIKeyboardType.numberPad, .asciiCapableNumberPad, .decimalPad] {
            for (id, separator) in [("en_US", "."), ("fr_FR", ",")] {
                let layout = KeyboardLayout(type, locale: Locale(identifier: id))
                let actions = layout.rows(plane: .letters, needsGlobe: false, emojiKey: true)
                    .flatMap { $0 }.map(\.action)
                var expected = "123456789".map { KeyCap.Action.character(String($0)) }
                if type == .decimalPad { expected.append(.character(separator)) }
                expected += [.character("0"), .delete]
                XCTAssertEqual(actions, expected)
            }
        }
    }

    func testReturnKeyFollowsHostActionWithinTheSameWebSearchField() throws {
        let doc = TestDocument()
        let keyboard = KeyboardView(document: doc, keyboardType: .webSearch)
        for (action, label) in [(UIReturnKeyType.search, "search"), (.go, "go"), (.next, "next"), (.default, "return")]
        {
            keyboard.returnLabel = action.jiveLabel
            keyboard.hostChanged(keyboardType: .webSearch)
            let enter = try XCTUnwrap(keys(keyboard).first { $0.action == .enter })
            XCTAssertEqual(enter.accessibilityLabel, label)
        }
        keyboard.activate(.enter)
        XCTAssertEqual(doc.text, "\n")
    }

    func testHostCapitalizationChangesOnTheSameLayoutAndHonorsTheUserSwitch() {
        let doc = TestDocument()
        let keyboard = KeyboardView(document: doc)
        var preferences = KeyboardPreferences()
        preferences[.capitals] = true
        keyboard.reloadPreferences(preferences)
        for (mode, expected) in [
            (UITextAutocapitalizationType.words, "Lo"), (.sentences, "lo"), (.allCharacters, "LO"), (.none, "lo"),
        ] {
            doc.text = "Ada "
            keyboard.hostCapitalization = mode
            keyboard.hostChanged()
            keyboard.activate(.character("l"))
            keyboard.activate(.character("o"))
            XCTAssertEqual(doc.text, "Ada " + expected)
        }
        doc.text = ""
        keyboard.hostCapitalization = .allCharacters
        preferences[.capitals] = false
        keyboard.reloadPreferences(preferences)
        keyboard.activate(.character("a"))
        XCTAssertEqual(doc.text, "a")
    }

    func testGlobeAccessibilityAdvancesOnceAndLeavesTouchHandlingToTheSystem() throws {
        let keyboard = KeyboardView(document: TestDocument())
        var advances = 0
        keyboard.needsGlobe = true
        let globe = try XCTUnwrap(keys(keyboard).first { $0.action == .globe })
        XCTAssertFalse(globe.accessibilityActivate())
        keyboard.advanceInputMode = { advances += 1 }
        XCTAssertTrue(globe.accessibilityActivate())
        XCTAssertEqual(advances, 1)
        keyboard.activate(.globe)
        XCTAssertEqual(advances, 1)
    }

    func testDictionaryStatusCannotSelectOrSaveAnObscuredCandidate() throws {
        let bar = CandidateBar()
        bar.set(words: ["word"], literal: "word")
        bar.set(words: ["word"], literal: "word", message: "Loading dictionary…")
        let status = try XCTUnwrap(bar.subviews.compactMap { $0 as? UILabel }.first)
        XCTAssertEqual(status.text, "Loading dictionary…")
        XCTAssertFalse(status.isUserInteractionEnabled)
        XCTAssertFalse(bar.subviews.contains { $0 is UIButton })

        var chosen: String?
        bar.choose = { chosen = $0 }
        bar.set(words: ["word"], literal: "word")
        XCTAssertNil(status.superview)
        let word = try XCTUnwrap(bar.subviews.first { $0.accessibilityIdentifier == "candidate.word" } as? UIButton)
        word.sendActions(for: .touchUpInside)
        XCTAssertEqual(chosen, "word")
    }

    func testFieldTransitionsClearTransientInputAndPreserveManualPlaneWithinAField() throws {
        let doc = TestDocument()
        let keyboard = KeyboardView(document: doc)
        keyboard.emojiKey = true
        keyboard.session.shift = .locked
        keyboard.toggleEmoji()
        keyboard.hostChanged(keyboardType: .numberPad)
        XCTAssertFalse(keyboard.subviews.contains { $0 is EmojiPicker })
        XCTAssertTrue(try XCTUnwrap(keyboard.subviews.first { $0 is CandidateBar }).isHidden)
        XCTAssertEqual(keyboard.session.shift, .off)
        XCTAssertFalse(keys(keyboard).contains { $0.action == .emoji })
        for digit in ["0", "2", "8"] {
            let key = try XCTUnwrap(keys(keyboard).first { $0.action == .character(digit) })
            XCTAssertTrue(key.accessibilityActivate())
            keyboard.hostChanged(keyboardType: .numberPad)
        }
        keyboard.activate(.delete)
        XCTAssertEqual(doc.text, "02")
        keyboard.hostChanged(keyboardType: .numbersAndPunctuation)
        XCTAssertTrue(keys(keyboard).contains { $0.action == .letters })
        keyboard.activate(.letters)
        keyboard.hostChanged(keyboardType: .numbersAndPunctuation)
        XCTAssertTrue(keys(keyboard).contains { $0.action == .shift })
        keyboard.hostChanged(keyboardType: .numbersAndPunctuation, reset: true)
        XCTAssertTrue(keys(keyboard).contains { $0.action == .letters })
        keyboard.hostChanged(keyboardType: .default)
        XCTAssertTrue(keys(keyboard).contains { $0.action == .space })
        XCTAssertTrue(keys(keyboard).contains { $0.action == .emoji })
        XCTAssertFalse(try XCTUnwrap(keyboard.subviews.first { $0 is CandidateBar }).isHidden)
    }

    func testAddressSegmentsNeverGainCapitalizationCorrectionsOrSpaces() throws {
        for type in [UIKeyboardType.emailAddress, .URL] {
            let doc = TestDocument()
            let keyboard = KeyboardView(document: doc, keyboardType: type)
            let session = keyboard.session
            session.engine = TypingEngine(words: ["the", "dog", "cat"])
            for letter in "teh" { keyboard.activate(.character(String(letter))) }
            XCTAssertTrue(session.options.isEmpty)
            keyboard.activate(.character("@"))
            session.swipe(try XCTUnwrap(SwipeRegression.gesture("dog").trace))
            keyboard.activate(.character("."))
            session.swipe(try XCTUnwrap(SwipeRegression.gesture("cat").trace))
            keyboard.activate(.character("x"))
            XCTAssertEqual(doc.text, "teh@dog.catx")
            session.space(at: 2)
            session.space(at: 2.1)
            XCTAssertEqual(doc.text, "teh@dog.catx  ")
        }
    }

    func testASCIIModeOmitsEmojiAndNonASCIIKeysAndSuggestions() {
        let layout = KeyboardLayout(.asciiCapable)
        for plane in [KeyboardLayout.Plane.letters, .numbers, .symbols] {
            for slot in layout.rows(plane: plane, needsGlobe: false, emojiKey: true).flatMap({ $0 }) {
                XCTAssertNotEqual(slot.action, .emoji)
                if case .character(let value) = slot.action { XCTAssertTrue(value.allSatisfy(\.isASCII)) }
            }
        }
        let keyboard = KeyboardView(document: TestDocument(), keyboardType: .asciiCapable)
        keyboard.session.engine = TypingEngine(words: ["café", "cafe"])
        keyboard.session.shift = .off
        for letter in "caf" { keyboard.activate(.character(String(letter))) }
        XCTAssertTrue(keyboard.session.options.contains("cafe"))
        XCTAssertFalse(keyboard.session.options.contains("café"))
    }
}
