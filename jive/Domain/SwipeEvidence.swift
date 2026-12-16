import Foundation

/// A swipe can provide letter evidence without reading the document or owning the dictionary.
protocol SwipePredicting: Sendable {
    func predict(_ points: [QWERTY.Point]) throws -> [Float]
}

/// Align a spelling with the best CTC path through the 32 frames. Each frame may extend a
/// letter, emit a blank, or start the next letter. Doubled letters require an intervening blank.
struct SwipeEvidence {
    private static let blank = 26
    private let scores: [Float]
    let greedy: String

    init?(_ scores: [Float]) {
        guard scores.count == 32 * 27, scores.allSatisfy(\.isFinite) else { return nil }
        self.scores = scores
        var bytes: [UInt8] = []
        var previous = Self.blank
        for offset in stride(from: 0, to: scores.count, by: 27) {
            var best = 0
            for i in 1..<27 where scores[offset + i] > scores[offset + best] { best = i }
            if best != previous && best != Self.blank { bytes.append(UInt8(97 + best)) }
            previous = best
        }
        greedy = String(decoding: bytes, as: UTF8.self)
    }

    func cost(of word: String) -> Float {
        let letters = QWERTY.keys(for: word, collapseRepeats: false).map { Int(QWERTY.letters[$0]) - 97 }
        guard !letters.isEmpty, letters.count <= 32 else { return .infinity }
        var path = [Float](repeating: -.infinity, count: 2 * letters.count + 1)
        path[0] = 0
        for frame in 0..<32 {
            let offset = frame * 27
            let blank = scores[offset + Self.blank]
            // Work backwards so every transition uses the previous frame.
            for i in (0..<min(letters.count, frame + 1)).reversed() {
                let state = 2 * i + 1
                path[state + 1] = max(path[state + 1], path[state]) + blank
                var best = max(path[state], path[state - 1])
                if i > 0, letters[i - 1] != letters[i] { best = max(best, path[state - 2]) }
                path[state] = best + scores[offset + letters[i]]
            }
            path[0] += blank
        }
        return -max(path[path.count - 1], path[path.count - 2])
    }
}
