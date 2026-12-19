import UIKit
import XCTest

@testable import jive

@MainActor
final class SpellingTests: XCTestCase {
    func testVideoExamplePrefersTheNearbyKeyEvenWhenTheDistantWordIsMoreFrequent() {
        let spelling = Spelling(words: ["pad", "sad"])
        let suggestions = spelling.suggestions(for: "xad", rowScale: 54 / 39.5)
        XCTAssertEqual(suggestions.options, ["sad", "pad"])
        XCTAssertEqual(suggestions.replacement, "sad")
    }

    func testKeyboardSpacingChangesTheRankingOfHorizontalAndVerticalMisses() {
        for (size, expected) in [(CGSize(width: 402, height: 268), "cad"), (CGSize(width: 800, height: 204), "dad")] {
            let keyboard = KeyboardView(document: TestDocument())
            keyboard.session.engine = TypingEngine(words: ["dad", "cad"])
            keyboard.frame.size = size
            keyboard.layoutIfNeeded()
            keyboard.session.shift = .off
            for letter in "xad" { keyboard.activate(.character(String(letter))) }
            XCTAssertEqual(keyboard.session.options.prefix(2), ["xad", expected])
        }
    }

    func testCombinedErrorsCanOccurAnywhereInAWord() {
        let spelling = Spelling(words: ["keyboard"])
        for typo in [
            "jeyboarf",  // Two nearby substitutions, including the first letter.
            "kyeborad",  // Two separate swaps.
            "kyebord",  // A swap and a missing letter.
            "kxeybord",  // An extra tap and a missing letter.
            "keybqrd",  // A missing letter and a substitution.
        ] {
            XCTAssertEqual(spelling.suggestions(for: typo).options.first, "keyboard", typo)
        }
        XCTAssertEqual(spelling.suggestions(for: "Kyeboarf").replacement, "Keyboard")
        XCTAssertEqual(spelling.suggestions(for: "kebord").options.first, "keyboard")
        XCTAssertTrue(spelling.suggestions(for: "qzxvbn").options.isEmpty)
    }

    func testApostropheCanBeRestoredAlongsideASwappedPair() {
        let spelling = Spelling(words: ["wouldn't"])
        XCTAssertEqual(spelling.suggestions(for: "wuoldnt").replacement, "wouldn't")
        XCTAssertEqual(spelling.suggestions(for: "wuoldn't").replacement, "wouldn't")
        XCTAssertNil(spelling.suggestions(for: "wouldn't").replacement)
    }

    func testAmbiguityRepeatedLettersAndMixedCasePreventAutomaticChanges() {
        let spelling = Spelling(words: ["gog", "god", "hey", "keyboard"])
        let tied = spelling.suggestions(for: "gof")
        XCTAssertTrue(tied.options.contains("god"))
        XCTAssertTrue(tied.options.contains("gog"))
        XCTAssertNil(tied.replacement)
        for literal in ["heyy", "keYboarf", "god", "école", "x", "xn", "abc123", String(repeating: "a", count: 80)] {
            XCTAssertNil(spelling.suggestions(for: literal).replacement, literal)
        }
    }

    func testLearnedSpellingsRemainLiteralAndParticipateInCorrection() {
        var spelling = Spelling(words: ["keyboard"])
        XCTAssertEqual(spelling.suggestions(for: "kyeboarf").replacement, "keyboard")
        spelling.learn("kyeboarf")
        XCTAssertNil(spelling.suggestions(for: "Kyeboarf").replacement)
        spelling.learn("dumpling")
        XCTAssertEqual(spelling.suggestions(for: "dumlping").replacement, "dumpling")
    }

    func testSavedSpellingsStayInTheirSessionAndSupersedeCaseVariants() {
        let base = TypingEngine(words: ["keyboard"])
        var session = base
        session.learn("KeyBoard")
        session.learn("dumpling")
        session.learn("Dumpling")

        let corrected = session.spelling.suggestions(for: "kyeboarf")
        XCTAssertEqual(corrected.options, ["KeyBoard"])
        XCTAssertEqual(corrected.replacement, "KeyBoard")
        XCTAssertEqual(session.spelling.suggestions(for: "dumlping").replacement, "Dumpling")
        XCTAssertEqual(base.spelling.suggestions(for: "kyeboarf").replacement, "keyboard")
        XCTAssertTrue(base.spelling.suggestions(for: "dumlping").options.isEmpty)
    }

    func testPersonalAndBundledSpellingsShareOneConfidenceGap() {
        var spelling = Spelling(words: ["gog"])
        XCTAssertEqual(spelling.suggestions(for: "gof").replacement, "gog")
        spelling.learn("god")
        let ambiguous = spelling.suggestions(for: "gof")
        XCTAssertEqual(ambiguous.options, ["god", "gog"])
        XCTAssertNil(ambiguous.replacement)
    }

    func testCorrectionOnlyChangesTheActiveWordAndUndoKeepsTheLiteralOnTheNextSpace() {
        let doc = TestDocument()
        doc.text = "First word. "
        let session = KeyboardSession(document: doc, engine: TypingEngine(words: ["keyboard"]))
        for letter in "kyeboarf" { session.type(String(letter)) }
        XCTAssertEqual(doc.text, "First word. Kyeboarf")
        XCTAssertEqual(session.options.prefix(2), ["Kyeboarf", "Keyboard"])
        session.space(at: 10)
        XCTAssertEqual(doc.text, "First word. Keyboard ")
        session.backspace()
        XCTAssertEqual(doc.text, "First word. Kyeboarf")
        session.space(at: 11)
        XCTAssertEqual(doc.text, "First word. Kyeboarf ")
    }

    func testRetypingTheOriginalAtTheSamePositionKeepsOnlyThatOccurrence() throws {
        let doc = TestDocument()
        doc.text = "Say "
        let engine = try TypingEngine(words: EnglishVocabulary.bundled().words)
        let session = KeyboardSession(document: doc, engine: engine)
        func typeTypo() {
            for letter in "kyeboarf" { session.type(String(letter)) }
        }

        typeTypo()
        session.space(at: 1)
        for letter in "more" { session.type(String(letter)) }
        XCTAssertEqual(doc.text, "Say keyboard more")
        for _ in "keyboard more" { session.backspace() }
        XCTAssertEqual(doc.text, "Say ")

        typeTypo()
        XCTAssertTrue(session.options.contains("keyboard"))
        session.space(at: 2)
        XCTAssertEqual(doc.text, "Say kyeboarf ")
        typeTypo()
        session.space(at: 3)
        XCTAssertEqual(doc.text, "Say kyeboarf keyboard ")
    }

    func testRetypeRequiresTheSameSpellingAndAnUninterruptedEditingSession() {
        enum Change: CaseIterable { case spelling, field, hostEdit, deletedPastWord }
        for change in Change.allCases {
            let doc = TestDocument()
            doc.text = "Say "
            let session = KeyboardSession(document: doc, engine: TypingEngine(words: ["keyboard", "the"]))
            for letter in "kyeboarf" { session.type(String(letter)) }
            session.space(at: 1)
            session.type("x")
            XCTAssertEqual(doc.text, "Say keyboard x")
            for _ in "keyboard x" { session.backspace() }
            XCTAssertEqual(doc.text, "Say ")

            switch change {
            case .spelling: break
            case .field: session.reset()
            case .hostEdit: doc.after = "elsewhere"
            case .deletedPastWord:
                session.backspace()
                session.space(at: 2)
            }
            let different = change == .spelling
            for letter in different ? "teh" : "kyeboarf" { session.type(String(letter)) }
            session.space(at: 3)
            XCTAssertEqual(doc.text, different ? "Say the " : "Say keyboard ", "\(change)")
        }
    }

    func testBundledWordsIncludeMultiErrorCorrectionsAndRespectTheLiteralChoice() throws {
        let spelling = Spelling(words: try EnglishVocabulary.bundled().words)
        for (typo, expected) in [
            ("kyeboarf", "keyboard"), ("tyipnh", "typing"), ("envirnomemt", "environment"),
            ("beuatifuk", "beautiful"), ("rstauranr", "restaurant"),
        ] {
            XCTAssertEqual(spelling.suggestions(for: typo, rowScale: 54 / 39.5).replacement, expected, typo)
        }
        let candidates = spelling.suggestions(for: "xad").options
        XCTAssertTrue(candidates.contains("sad"))
        XCTAssertLessThan(try XCTUnwrap(candidates.firstIndex(of: "sad")), candidates.firstIndex(of: "pad") ?? Int.max)
        for word in ["keyboard", "fuck", "teh", "don't", "ass"] {
            XCTAssertNil(spelling.suggestions(for: word).replacement, word)
        }
    }
}
