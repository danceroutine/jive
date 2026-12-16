import Foundation

#if canImport(jive)
    @testable import jive
#endif

@MainActor
final class TestDocument: KeyboardDocument {
    var text = ""
    var before: String? { text }
    var after: String? = ""
    var hasSelection = false
    var allowsCorrection = true
    func insert(_ text: String) { self.text += text }
    func deleteOne() { if !text.isEmpty { text.removeLast() } }
    func move(_ offset: Int) {}
}

/// Test inputs come from the published spellings, never from the decoder's templates or candidates.
@MainActor
enum SwipeRegression {
    static let totals = [
        "list": 6544, "V": 565, "O": 382, "S": 1662,
        "added": 2670, "removed": 966, "examples": 164,
    ]

    static func gesture(_ word: String) -> LetterStroke {
        var stroke = LetterStroke()
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        let digits = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
        let spelling = word.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        let letters = spelling.map { c in c.wholeNumberValue.map { digits[$0] } ?? String(c) }.joined()
        var centers: [SIMD2<Float>] = []
        for letter in letters where letter.isLetter {
            for (row, keys) in rows.enumerated() {
                if let column = Array(keys).firstIndex(of: letter) {
                    let point = SIMD2<Float>(Float(column) + [0.5, 1, 2][row], Float(row) + 0.5)
                    if centers.last != point { centers.append(point) }
                }
            }
        }
        guard let first = centers.first else { return stroke }
        if centers.count == 1 {
            for i in 0...16 {
                let angle = Float(i) * .pi / 8
                stroke.append(first + SIMD2(cosf(angle), sinf(angle)) * 0.22)
            }
        } else {
            stroke.append(first)
            for (a, b) in zip(centers, centers.dropFirst()) {
                let count = max(5, Int(abs(a.x - b.x) * 4))
                for j in 1...count {
                    let t = Float(j) / Float(count)
                    let offset = SIMD2<Float>(0.035, -0.04) * sinf(.pi * t)
                    stroke.append(a + (b - a) * t + offset)
                }
            }
        }
        return stroke
    }

    static func duckingAndFuckingFailures(engine: TypingEngine) -> [String] {
        firstChoiceFailures(for: ["ducking", "fucking"], engine: engine)
    }

    static func pleaseFailures(engine: TypingEngine) -> [String] {
        let stretched = "pleeeeease"
        var failures = firstChoiceFailures(for: ["please"], engine: engine)

        // A single extra e is close enough to look like a typo. The README uses five in a row.
        for word in ["please", "pleease", stretched] {
            let doc = TestDocument()
            doc.text = "Say "
            let session = KeyboardSession(document: doc, engine: engine)
            session.autoCorrect = true
            for letter in word { session.type(String(letter)) }
            session.space(at: 1)
            if doc.text != "Say " + word + " " {
                failures.append("Typing \(word) and pressing Space produced '\(doc.text)'")
            }
        }

        // Consecutive e's share a key. After an explicit save, either spelling must be selectable.
        guard let trace = gesture("please").trace else { return failures }
        var personalized = engine
        personalized.learn(stretched)
        for assisted in [false, true] {
            for word in ["please", stretched] {
                let doc = TestDocument()
                doc.text = "Say "
                let session = KeyboardSession(document: doc, engine: personalized)
                session.swipeAssistance = assisted
                session.swipe(trace)
                guard session.options.contains(word) else {
                    failures.append("Missing \(word) after saving \(stretched), assistance \(assisted)")
                    continue
                }
                session.choose(word)
                session.space(at: 1)
                if doc.text != "Say " + word + " " {
                    failures.append("Choosing \(word) with assistance \(assisted) produced '\(doc.text)'")
                }
            }
        }
        return failures
    }

    /// Each word must land on the first swipe, without selecting an alternative or saving a spelling.
    private static func firstChoiceFailures(for words: [String], engine: TypingEngine) -> [String] {
        var failures: [String] = []
        for word in words {
            guard let trace = gesture(word).trace else {
                failures.append("Missing swipe for \(word)")
                continue
            }
            for offset in [QWERTY.Point.zero, QWERTY.Point(0.14, 0.09), QWERTY.Point(-0.14, 0.09)] {
                for assisted in [false, true] {
                    let doc = TestDocument()
                    doc.text = "I meant "
                    let expected = doc.text + word
                    let session = KeyboardSession(document: doc, engine: engine)
                    session.swipeAssistance = assisted
                    session.swipe(trace.map { $0 + offset })
                    let scenario = "\(word), offset \(offset), assistance \(assisted)"
                    if session.options.first != word || doc.text != expected {
                        failures.append("\(scenario) produced '\(doc.text)' with choices \(session.options.prefix(3))")
                    }
                    session.space(at: 1)
                    if doc.text != expected + " " {
                        failures.append("\(scenario) produced '\(doc.text)' after Space")
                    }
                }
            }
        }
        return failures
    }

    struct Report {
        var counts: [String: Int] = [:]
        var failures: [String] = []
        var swipes = 0
        var first = 0
        var topThree = 0
        var maxRank = 0
    }

    static func run(engine: TypingEngine, fixture: URL) throws -> Report {
        let cases = try String(contentsOf: fixture, encoding: .utf8)
        let doc = TestDocument()
        let session = KeyboardSession(document: doc, engine: engine)
        session.capitalize = false
        var report = Report()
        for (index, line) in cases.split(separator: "\n").enumerated() {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 2, !fields[1].isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            report.counts[String(fields[0]), default: 0] += 1
            doc.text = ""
            session.reset()
            var expected = ""
            for token in fields[1].split(separator: " ") {
                let word = String(token)
                guard let trace = gesture(word).trace else {
                    report.failures.append("Line \(index + 1): no swipe for \(word)")
                    break
                }
                let prefix = expected.isEmpty ? "" : expected + " "
                expected = prefix + word
                session.swipe(trace)
                let candidates = session.options
                report.swipes += 1
                guard let rank = candidates.firstIndex(of: word) else {
                    report.failures.append("Line \(index + 1): \(word) missing from \(candidates)")
                    break
                }
                if rank == 0 { report.first += 1 }
                if rank < 3 { report.topThree += 1 }
                report.maxRank = max(report.maxRank, rank + 1)
                if rank != 0 { session.choose(word) }
                guard doc.text == expected else {
                    report.failures.append("Line \(index + 1): unexpected edit at \(word)")
                    break
                }
            }
            if doc.text != fields[1] { report.failures.append("Incomplete line \(index + 1)") }
        }
        return report
    }

    nonisolated static func record(_ line: Substring) throws -> (target: String, stroke: LetterStroke) {
        let fields = line.split(separator: "\t")
        guard let label = fields.first, fields.count > 1 else { throw CocoaError(.fileReadCorruptFile) }
        var stroke = LetterStroke()
        for pair in fields.dropFirst() {
            let xy = pair.split(separator: ",")
            guard xy.count == 2, let x = Float(xy[0]), let y = Float(xy[1]) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            stroke.append(QWERTY.Point(x / 100, y * 0.003))
        }
        return (label.lowercased().trimmingCharacters(in: .punctuationCharacters), stroke)
    }

    static func benchmark(engine: TypingEngine, fixture: URL, assisted: Bool = true) throws -> [Int] {
        let records = try String(contentsOf: fixture, encoding: .utf8)
        var ranks = [Int](repeating: 0, count: 5)
        for line in records.split(separator: "\n") {
            let (target, stroke) = try record(line)
            let choices: [String]
            if let trace = stroke.trace {
                choices = engine.decoder.candidates(for: trace, assisted: assisted)
            } else if let tap = stroke.points.first {
                choices = [String(UnicodeScalar(QWERTY.letters[QWERTY.nearest(tap)]))]
            } else {
                choices = []
            }
            ranks[min(4, choices.firstIndex { $0.lowercased() == target } ?? 4)] += 1
        }
        return ranks
    }
}
