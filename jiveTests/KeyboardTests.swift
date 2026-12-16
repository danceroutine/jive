import XCTest

@testable import jive

@MainActor
final class KeyboardTests: XCTestCase {
    private static let engine = TypingEngine(words: [
        "the", "world", "hello", "help", "hey", "and", "have", "can't", "cat", "dog", "dogs", "dog's", "dogs'", "to",
        "too",
    ])

    func testDuckingAndFuckingEachWinTheirOwnSwipeAndSurviveSpace() throws {
        let engine = try TypingEngine(words: EnglishVocabulary.bundled().words, model: EnglishSwipeModel.load())
        let failures = SwipeRegression.duckingAndFuckingFailures(engine: engine)
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

    func testPleaseWinsItsSwipeAndPleeeeeaseSurvivesTypingAndExplicitSave() throws {
        let engine = try TypingEngine(words: EnglishVocabulary.bundled().words, model: EnglishSwipeModel.load())
        let failures = SwipeRegression.pleaseFailures(engine: engine)
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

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

    func testResumingAWordDoesNotCorrectItsSuffixInIsolation() {
        let doc = TestDocument()
        doc.text = "p"
        let engine = TypingEngine(words: ["people"])
        XCTAssertEqual(engine.spelling.suggestions(for: "eople").replacement, "people")
        let session = KeyboardSession(document: doc, engine: engine)
        for letter in "eople" { session.type(String(letter)) }
        XCTAssertTrue(session.options.isEmpty)
        session.space(at: 3)
        XCTAssertEqual(doc.text, "people ")
        for letter in "eople" { session.type(String(letter)) }
        session.space(at: 4)
        XCTAssertEqual(doc.text, "people people ")
    }

    func testCapitalizationAcrossExplicitAndImplicitSpaces() throws {
        let world = try XCTUnwrap(SwipeRegression.gesture("world").trace)
        let cases: [(KeyboardSession.Capitalization, String)] = [
            (.none, "hi world world hi! world"),
            (.sentences, "Hi world world hi! World"),
            (.words, "Hi World World Hi! World"),
            (.allCharacters, "HI WORLD WORLD HI! WORLD"),
        ]
        for (mode, expected) in cases {
            let doc = TestDocument()
            let session = KeyboardSession(document: doc, engine: Self.engine)
            session.capitalization = mode
            session.reset()
            for letter in "hi" { session.type(String(letter)) }
            session.space(at: 1)
            session.swipe(world)
            session.swipe(world)
            for letter in "hi!" { session.type(String(letter)) }
            session.swipe(world)
            XCTAssertEqual(doc.text, expected, "\(mode)")
        }
    }

    func testContinuationFollowsShiftAndCapitalizationPreference() {
        let doc = TestDocument()
        doc.text = "Hello. "
        let session = KeyboardSession(document: doc, engine: Self.engine)
        XCTAssertEqual(session.options.first, "The")
        session.choose("The")
        XCTAssertEqual(doc.text, "Hello. The ")
        session.capitalization = .allCharacters
        session.reset()
        XCTAssertEqual(session.options.first, "THE")
        session.capitalize = false
        session.reset()
        XCTAssertEqual(session.options.first, "the")
        session.shift = .locked
        XCTAssertEqual(session.options.first, "THE")
    }

    private final class LimitedDocument: KeyboardDocument {
        var text = ""
        var limit = 3
        var contextLimit: Int? = .max
        var hidesEmptyContext = false
        var protectedLength = 0
        var truncates = false
        var before: String? {
            guard let contextLimit else { return nil }
            if hidesEmptyContext && text.isEmpty { return nil }
            var visible = text[...]
            while visible.utf16.count > contextLimit { visible = visible.dropFirst() }
            return String(visible)
        }
        var after: String? { "" }
        var hasSelection: Bool { false }
        var allowsCorrection: Bool { true }
        func insert(_ value: String) {
            if truncates {
                text += value.prefix(limit - text.count)
            } else if text.count + value.count <= limit {
                text += value
            }
        }
        func deleteOne() { if text.count > protectedLength { text.removeLast() } }
        func move(_ offset: Int) {}
    }

    func testHiddenContextConsumesShiftAndSpacesSwipesWithoutClaimingAnEditableRange() throws {
        let doc = LimitedDocument()
        doc.contextLimit = nil
        doc.limit = 40
        let session = KeyboardSession(document: doc, engine: Self.engine)
        for letter in "teh" { session.type(String(letter)) }
        XCTAssertTrue(session.options.isEmpty)
        session.space(at: 1)
        for letter in "hi\nhi" { session.type(String(letter)) }
        session.space(at: 2)
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("cat").trace))
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("dog").trace))
        XCTAssertTrue(session.options.isEmpty)
        session.type("a")
        XCTAssertEqual(doc.text, "Teh hi\nHi cat dog a")
    }

    func testRejectedDeletionLeavesTheCompositionIntact() {
        let doc = LimitedDocument()
        doc.protectedLength = 3
        let session = KeyboardSession(document: doc, engine: Self.engine)
        for letter in "teh" { session.type(String(letter)) }
        session.backspace()
        XCTAssertEqual(session.typed, "Teh")
        doc.limit = 10
        session.space(at: 2)
        XCTAssertEqual(doc.text, "Teh ")
    }

    func testPartialDeletionRestoresOnlyTheRemovedSuffix() {
        let doc = LimitedDocument()
        doc.limit = 20
        doc.protectedLength = 2
        let session = KeyboardSession(document: doc, engine: Self.engine)
        for letter in "teh" { session.type(String(letter)) }
        session.space(at: 2)
        XCTAssertEqual(doc.text, "Teh ")
    }

    func testTruncatedInsertionCannotClaimMatchingTextThatAlreadyExisted() throws {
        let doc = LimitedDocument()
        doc.text = "ha"
        doc.limit = 4
        doc.truncates = true
        let session = KeyboardSession(document: doc, engine: TypingEngine(words: ["haha"]))
        session.addressEntry = true
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("haha").trace))
        XCTAssertEqual(doc.text, "haha")
        XCTAssertTrue(session.options.isEmpty)
        session.backspace()
        XCTAssertEqual(doc.text, "hah")
    }

    func testClippedContextDoesNotAddASecondSpaceOrArmUndo() {
        let doc = LimitedDocument()
        doc.text = "here "
        doc.limit = 20
        doc.contextLimit = 3
        let session = KeyboardSession(document: doc, engine: Self.engine)
        for letter in "teh" { session.type(String(letter)) }
        session.space(at: 1)
        XCTAssertEqual(doc.text, "here the ")
        session.backspace()
        XCTAssertEqual(doc.text, "here the")
    }

    func testUndoSurvivesTheFirstClippingOfLeadingContext() {
        for length in 6...8 {
            let doc = LimitedDocument()
            doc.text = "here "
            doc.limit = 20
            doc.contextLimit = length
            let session = KeyboardSession(document: doc, engine: Self.engine)
            for letter in "teh" { session.type(String(letter)) }
            session.space(at: 1)
            XCTAssertEqual(doc.text, "here the ")
            session.backspace()
            XCTAssertEqual(doc.text, "here teh")
        }
    }

    func testRetypingTheFirstWordSurvivesAnEmptyDocumentWithNoVisibleContext() {
        let doc = LimitedDocument()
        doc.limit = 20
        doc.hidesEmptyContext = true
        let session = KeyboardSession(document: doc, engine: TypingEngine(words: ["wouldn't"]))
        for letter in "wuoldnt" { session.type(String(letter)) }
        session.space(at: 1)
        session.type("x")
        XCTAssertEqual(doc.text, "Wouldn't x")
        for _ in "Wouldn't x" { session.backspace() }
        XCTAssertNil(doc.before)
        for letter in "wuoldnt" { session.type(String(letter)) }
        session.space(at: 2)
        XCTAssertEqual(doc.text, "Wuoldnt ")
    }

    func testRetypeFindsTheRightCorrectionWhenTheHostRepeatsTheSameClippedContext() {
        let doc = LimitedDocument()
        doc.text = "Repeat the say "
        doc.limit = 60
        doc.contextLimit = 8
        let session = KeyboardSession(document: doc, engine: Self.engine)
        func typeTypo() {
            for letter in "teh" { session.type(String(letter)) }
        }

        // The host reports "the say " at both positions.
        typeTypo()
        session.space(at: 1)
        for letter in "say" { session.type(String(letter)) }
        session.space(at: 2)
        typeTypo()
        session.space(at: 3)
        XCTAssertEqual(doc.text, "Repeat the say the say the ")
        session.backspace()  // Undo only the second correction.
        XCTAssertEqual(doc.text, "Repeat the say the say teh")
        for _ in "the say teh" { session.backspace() }
        XCTAssertEqual(doc.text, "Repeat the say ")
        typeTypo()
        session.space(at: 4)
        XCTAssertEqual(doc.text, "Repeat the say teh ")
    }

    func testCorrectionAfterASwipePreservesTheImplicitSpaceInClippedContext() throws {
        let cat = try XCTUnwrap(SwipeRegression.gesture("cat").trace)
        for emoji in ["", "🧐", "👨‍👨‍👧‍👧", "🏋🏻‍♀️"] {
            for distance in 0...20 {
                let doc = LimitedDocument()
                let initial = "here is some longer text" + emoji + String(repeating: "w", count: distance)
                doc.text = initial
                doc.limit = 60
                doc.contextLimit = 20
                let session = KeyboardSession(document: doc, engine: Self.engine)
                session.swipe(cat)
                // A swipe directly after an emoji leaves spacing to the user.
                // In both cases the following typed word needs a separator after “cat”.
                let afterSwipe = initial + (distance == 0 && !emoji.isEmpty ? "cat" : " cat")
                XCTAssertEqual(doc.text, afterSwipe)
                for letter in "teh" { session.type(String(letter)) }
                session.space(at: 1)
                XCTAssertEqual(doc.text, afterSwipe + " the ")
                session.backspace()
                XCTAssertEqual(doc.text, afterSwipe + " teh")
            }
        }
    }

    func testRejectedSwipeCannotReplaceOrUndoAnIdenticalExistingWord() throws {
        let doc = LimitedDocument()
        doc.text = "to"
        let session = KeyboardSession(document: doc, engine: Self.engine)
        session.addressEntry = true
        session.swipe(try XCTUnwrap(SwipeRegression.gesture("to").trace))
        XCTAssertTrue(session.options.isEmpty)
        session.choose("too")
        XCTAssertEqual(doc.text, "to")
        session.backspace()
        XCTAssertEqual(doc.text, "t")
    }

    func testLengthLimitPreservesTypedWordWhenCorrectionOrChoiceIsRejected() {
        for automatic in [true, false] {
            let doc = LimitedDocument()
            let session = KeyboardSession(document: doc, engine: Self.engine)
            for letter in "teh" { session.type(String(letter)) }
            XCTAssertTrue(session.options.contains("The"))
            if automatic { session.space(at: 2) } else { session.choose("The") }
            XCTAssertEqual(doc.text, "Teh")
            session.backspace()
            XCTAssertEqual(doc.text, "Te")
        }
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
