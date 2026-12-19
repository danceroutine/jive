import Foundation

@main
struct RunRegression {
    /// The app can recover from an inference error. The regression suite must surface it.
    private struct CheckedModel: SwipePredicting {
        let runtime: any SwipePredicting

        func predict(_ points: [QWERTY.Point]) throws -> [Float] {
            do {
                return try runtime.predict(points)
            } catch {
                print("Swipe inference failed", error)
                exit(1)
            }
        }
    }

    @MainActor static func main() throws {
        let url = URL(fileURLWithPath: "jive/Resources/English.lexicon")
        let words = try EnglishVocabulary(url: url).words
        let model = try EnglishSwipeModel.load(from: url.deletingLastPathComponent())
        let engine = TypingEngine(words: words, model: CheckedModel(runtime: model))
        let failures =
            SwipeRegression.duckingAndFuckingFailures(engine: engine)
            + SwipeRegression.pleaseFailures(engine: engine)
        guard failures.isEmpty else {
            for failure in failures { print(failure) }
            exit(1)
        }
        print("ducking and fucking each won their own swipes and survived Space with Swipe Assistance on and off")
        print("please won its swipe, extra letters survived Space and saved pleeeeease remained selectable")
        checkTapCorrections(engine.spelling, words: words)
        let fixtures = URL(fileURLWithPath: "jiveTests/Fixtures")
        let gestures = fixtures.appending(path: "Gestures.tsv")
        let fallback = try SwipeRegression.benchmark(engine: engine, fixture: gestures, assisted: false)
        let ranks = try SwipeRegression.benchmark(engine: engine, fixture: gestures)
        print("Recorded gestures by rank (1, 2, 3, 4, missed)")
        print("Geometry alone", fallback)
        print("Swipe Assistance", ranks)
        let cases = fixtures.appending(path: "Swipeblocked/Cases.tsv")
        try checkImpreciseSwipes(engine.decoder, fixture: cases)
        let report = try SwipeRegression.run(engine: engine, fixture: cases)
        print(
            report.counts, report.swipes, "swipes,", report.first, "first,", report.topThree,
            "top three, worst rank", report.maxRank)
        print(report.failures.count, "failures")
        for failure in report.failures.prefix(10) { print(failure) }
        guard report.failures.isEmpty, report.counts == SwipeRegression.totals, report.swipes == 42_533,
            report.maxRank <= 12, report.first >= 39_805, report.topThree >= 42_266
        else {
            print("Swipeblocked coverage or candidate rank regressed")
            exit(1)
        }
        guard fallback.reduce(0, +) == 1000, fallback[0] >= 738, fallback.prefix(4).reduce(0, +) >= 882,
            ranks.reduce(0, +) == 1000, ranks[0] >= 883, ranks.prefix(4).reduce(0, +) >= 940
        else {
            print("Recorded gesture accuracy regressed")
            exit(1)
        }
    }

    /// Exercise the assisted route independently of the precise-path shortcut. Every
    /// alternative the geometric matcher offers must remain available after inference.
    @MainActor static func checkImpreciseSwipes(_ decoder: SwipeDecoder, fixture: URL) throws {
        let cases = try String(contentsOf: fixture, encoding: .utf8)
        let words = Set(cases.split(separator: "\n").flatMap { $0.split(whereSeparator: \.isWhitespace).dropFirst() })
        var missing = 0
        var dropped = 0
        for word in words.sorted() {
            guard let trace = SwipeRegression.gesture(String(word)).trace else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let shifted = trace.map { $0 + QWERTY.Point(0.14, 0.09) }
            let fallback = decoder.candidates(for: shifted, assisted: false)
            let assisted = decoder.candidates(for: shifted)
            if !assisted.contains(String(word)) { missing += 1 }
            if !Set(fallback).isSubset(of: assisted) { dropped += 1 }
        }
        print(words.count, "offset gestures,", missing, "missing spellings,", dropped, "lost alternatives")
        guard words.count == 3718, missing == 0, dropped == 0 else { exit(1) }
    }

    /// Perturb each eligible common word with an adjacent swap and a final-key miss.
    /// Include ambiguous results so a more aggressive threshold cannot hide wrong replacements.
    static func checkTapCorrections(_ spelling: Spelling, words: [String]) {
        var count = 0
        var suggested = 0
        var repaired = 0
        var wrong = 0
        for word in words.prefix(12000) {
            let expected = word.lowercased()
            var taps = Array(expected)
            guard taps.count >= 6, taps[1] != taps[2], taps.allSatisfy(\.isLetter), let last = taps.last,
                let row = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].first(where: { $0.contains(last) }),
                let column = row.firstIndex(of: last)
            else { continue }
            taps.swapAt(1, 2)
            let next = row.index(after: column)
            taps[taps.count - 1] = row[next == row.endIndex ? row.index(before: column) : next]
            let result = spelling.suggestions(for: String(taps), rowScale: 54 / 39.5)
            count += 1
            if result.options.prefix(3).contains(expected) { suggested += 1 }
            if let replacement = result.replacement {
                if replacement == expected { repaired += 1 } else { wrong += 1 }
            }
        }
        print(
            count, "two-error typos,", suggested, "top three,", repaired, "correct and", wrong,
            "incorrect automatic replacements")
        guard count == 7604, suggested >= 7567, repaired >= 5461, wrong <= 142 else {
            print("Tap correction coverage or accuracy regressed")
            exit(1)
        }
    }
}
