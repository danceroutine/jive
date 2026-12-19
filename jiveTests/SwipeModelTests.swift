import XCTest

@testable import jive

final class SwipeModelTests: XCTestCase {
    private struct Stub: SwipePredicting {
        let scores: [Float]?
        func predict(_ points: [QWERTY.Point]) throws -> [Float] {
            guard let scores else { throw CocoaError(.fileReadCorruptFile) }
            return scores
        }
    }

    private func frames(_ labels: [Int]) -> [Float] {
        var values = [Float](repeating: -12, count: 32 * 27)
        for index in 0..<32 {
            values[index * 27 + (index < labels.count ? labels[index] : 26)] = 0
        }
        return values
    }

    func testBundledModelsRecognizeARecordedGesture() throws {
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "Gestures", withExtension: "tsv", subdirectory: "Fixtures"))
        let line = try XCTUnwrap(String(contentsOf: url, encoding: .utf8).split(separator: "\n").first)
        let record = try SwipeRegression.record(line)
        let model = try EnglishSwipeModel.load()
        let output = try model.predict(XCTUnwrap(record.stroke.trace))
        XCTAssertEqual(SwipeEvidence(output)?.greedy, record.target)
        for name in ["FUTO-Model-License", "Runtime-Notices"] {
            let notice = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "txt"))
            XCTAssertFalse(try String(contentsOf: notice, encoding: .utf8).isEmpty)
        }
        XCTAssertNil(Bundle.main.url(forResource: "context_lm", withExtension: "pte"))
    }

    func testBlankSeparatesDoubleLettersAndSpellingVariantsStayEquivalent() throws {
        let model = try XCTUnwrap(SwipeEvidence(frames([19, 19, 14, 26, 14])))
        XCTAssertEqual(model.greedy, "too")
        XCTAssertLessThan(model.cost(of: "too"), model.cost(of: "to"))
        XCTAssertEqual(model.cost(of: "too"), model.cost(of: "T’óo"))
    }

    func testLearnedTemplatesParticipateInBothGeometricAndAssistedMatching() {
        let base = SwipeDecoder(words: ["to"], model: Stub(scores: frames([19, 14, 26, 14])))
        var session = base
        session.add("too")
        let precise = [QWERTY.centers[4], QWERTY.centers[8]]
        XCTAssertEqual(base.candidates(for: precise), ["to"])
        XCTAssertEqual(session.candidates(for: precise), ["to", "too"])

        // Both endpoints miss the dictionary buckets. Only the model can recover a known spelling.
        let offset: [QWERTY.Point] = [[2.5, 0.5], [6.5, 0.5]]
        XCTAssertTrue(session.candidates(for: offset, assisted: false).isEmpty)
        XCTAssertTrue(base.candidates(for: offset).isEmpty)
        XCTAssertEqual(session.candidates(for: offset), ["too"])
    }

    func testManySavedVariantsCannotDisplaceABundledSpellingOnAPreciseStroke() {
        let bundled = ["we'd", "weed", "wed"]
        var decoder = SwipeDecoder(words: bundled)
        var expected = Set(bundled)
        for w in 1...10 {
            for e in 3...12 {
                let word = String(repeating: "w", count: w) + String(repeating: "e", count: e) + "d"
                decoder.add(word)
                expected.insert(word)
            }
        }
        let trace: [QWERTY.Point] = [[1.5, 0.5], [2.5, 0.5], [3, 1.5]]
        XCTAssertEqual(Set(decoder.candidates(for: trace)), expected)
    }

    func testAssistanceRespectsTheDictionaryAndPreservesAlternativesOnFailure() {
        let points: [QWERTY.Point] = [[4.62, 0.72], [6.42, 0.7], [8.58, 0.75]]
        let words = ["to", "too", "To", "two"]
        let fallback = SwipeDecoder(words: words).candidates(for: points)
        XCTAssertEqual(fallback.first, "to")
        let assisted = SwipeDecoder(words: words, model: Stub(scores: frames([19, 14, 26, 14])))
        XCTAssertEqual(assisted.candidates(for: points).first, "too")
        XCTAssertEqual(assisted.candidates(for: points, assisted: false), fallback)
        for scores in [nil, [], [Float](repeating: .nan, count: 864)] as [[Float]?] {
            let decoder = SwipeDecoder(words: words, model: Stub(scores: scores))
            XCTAssertEqual(decoder.candidates(for: points), fallback)
        }
        let unknown = SwipeDecoder(words: words, model: Stub(scores: frames([14, 14, 26, 14])))
        let result = unknown.candidates(for: points)
        XCTAssertFalse(result.contains("oo"))
        XCTAssertTrue(Set(fallback).isSubset(of: result))
    }
}
