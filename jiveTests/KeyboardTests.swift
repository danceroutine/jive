import XCTest

@testable import jive

@MainActor
final class KeyboardTests: XCTestCase {
    private static let engine = TypingEngine(words: [
        "the", "world", "hello", "help", "hey", "and", "have", "can't", "cat", "dog", "dogs", "dog's", "dogs'", "to",
        "too",
    ])

    func testAdjacentSwipesDoNotRewriteAlreadyEnteredWords() throws {
        let doc = TestDocument()
        doc.text = "left wing"
        let session = KeyboardSession(document: doc, engine: TypingEngine(words: ["conspiracy", "wrong"]))
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("conspiracy").trace))
        XCTAssertEqual(doc.text, "left wing conspiracy")
        session.backspace()
        XCTAssertEqual(doc.text, "left wing")
    }

    func testAlternativeAndFollowingSwipePreservePossessive() throws {
        let doc = TestDocument()
        let session = KeyboardSession(document: doc, engine: Self.engine)
        session.shift = .off
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("dogs").trace))
        session.choose("dogs'")
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("cat").trace))
        XCTAssertEqual(doc.text, "dogs' cat")
        session.type("!")
        XCTAssertEqual(doc.text, "dogs' cat!")
    }

    func testHostMovementCancelsPendingEdits() throws {
        let doc = TestDocument()
        let session = KeyboardSession(document: doc, engine: Self.engine)
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("to").trace))
        doc.text = "Other text"
        session.choose("too")
        XCTAssertEqual(doc.text, "Other text")
        session.backspace()
        XCTAssertEqual(doc.text, "Other tex")
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("to").trace))
        doc.hasSelection = true
        session.choose("too")
        XCTAssertEqual(doc.text, "Other tex to")
    }

    func testConfidentTranspositionIsReversible() {
        let doc = TestDocument()
        let session = KeyboardSession(document: doc, engine: Self.engine)
        for c in "teh" { session.type(String(c)) }
        session.space(at: 12)
        XCTAssertEqual(doc.text, "The ")
        session.backspace()
        XCTAssertEqual(doc.text, "Teh")
        session.space(at: 15)
        XCTAssertEqual(doc.text, "Teh ")
    }

    func testLiteralTypingPersonalWordsAndRepeatedLettersSurviveSpace() {
        for word in ["teh", "heyyy", "wOrld", "dog"] {
            let doc = TestDocument()
            let session = KeyboardSession(document: doc, engine: Self.engine)
            session.shift = .off
            if word == "teh" { session.engine?.learn(word) }
            for c in word { session.type(String(c)) }
            session.space(at: 10)
            XCTAssertEqual(doc.text, word + " ")
        }
    }

    func testHostAndKeyboardCorrectionPreferencesAreRespected() {
        for disableInHost in [true, false] {
            let doc = TestDocument()
            doc.allowsCorrection = !disableInHost
            let session = KeyboardSession(document: doc, engine: Self.engine)
            session.autoCorrect = disableInHost
            for c in "teh" { session.type(String(c)) }
            session.space(at: 5)
            XCTAssertEqual(doc.text, "Teh ")
        }
    }

    func testCompressedNoisyStrokeAndSingleLetterLoop() throws {
        let decoder = Self.engine.decoder
        let stroke = try XCTUnwrap(SwipeRegression.gesture("hello").trace)
        XCTAssertEqual(decoder.candidates(for: stroke.map { $0 + SIMD2(0.13, 0.08) }).first, "hello")
        XCTAssertNotNil(SwipeRegression.gesture("a").trace)
        XCTAssertTrue(decoder.candidates(for: []).isEmpty)
        XCTAssertTrue(decoder.candidates(for: [.zero, SIMD2(.nan, 0)]).isEmpty)
    }

    func testSpaceShortcutAndUndo() {
        let doc = TestDocument()
        doc.text = "Testing"
        let session = KeyboardSession(document: doc, engine: Self.engine)
        session.space(at: 5)
        session.space(at: 5.2)
        XCTAssertEqual(doc.text, "Testing. ")
        session.backspace()
        XCTAssertEqual(doc.text, "Testing ")
    }

    func testInstalledVocabularyAndRegressionInputs() throws {
        let words = try EnglishVocabulary.bundled().words
        XCTAssertGreaterThan(words.count, 90000)
        let spelling = Spelling(words: words)
        XCTAssertNil(spelling.suggestions(for: "hru").replacement)
        XCTAssertNil(spelling.suggestions(for: "fucking").replacement)
        XCTAssertEqual(spelling.suggestions(for: "fuvk").replacement, "fuck")
        XCTAssertEqual(spelling.suggestions(for: "kyeboard").replacement, "keyboard")
        XCTAssertEqual(spelling.suggestions(for: "teh").options.first, "the")
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(
                forResource: "Cases", withExtension: "tsv",
                subdirectory: "Fixtures/Swipeblocked"))
        let cases = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        XCTAssertEqual(cases.count, SwipeRegression.totals.values.reduce(0, +))
        let vocabulary = Set(words)
        for line in cases {
            for spelling in line.split(whereSeparator: \.isWhitespace).dropFirst() {
                XCTAssertTrue(vocabulary.contains(String(spelling)), "Missing spelling at \(line)")
            }
        }
    }
}
