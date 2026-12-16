import Foundation

/// Ranks a stroke against word shapes. Prior text never participates in eligibility.
struct SwipeDecoder: Sendable {
    typealias Point = QWERTY.Point

    /// Sixteen positions at equal distances along the stroke, independent of drawing speed.
    private struct Path: Sendable {
        var x = SIMD16<Float>()
        var y = SIMD16<Float>()
        var length: Float = 0

        init(_ points: [Point]) {
            var distances: [Float] = [0]
            distances.reserveCapacity(points.count)
            for i in 1..<points.count {
                let delta = points[i] - points[i - 1]
                length += (delta * delta).sum().squareRoot()
                distances.append(length)
            }
            var i = 0
            for j in 0..<16 {
                let target = length * Float(j) / 15
                while i + 1 < points.count && distances[i + 1] < target { i += 1 }
                let next = min(i + 1, points.count - 1)
                let proportion = (target - distances[i]) / max(0.00001, distances[next] - distances[i])
                let sample = points[i] + (points[next] - points[i]) * proportion
                x[j] = sample.x
                y[j] = sample.y
            }
        }

        init(_ template: Template) {
            x = SIMD16<Float>(template.x) / 24
            y = SIMD16<Float>(template.y) / 24
            length = template.length
        }

        /// Banded dynamic time warping tolerates corner cutting and local detours.
        func alignmentCost(to other: Path) -> Float {
            var previous = SIMD16<Float>(repeating: .infinity)
            for i in 0..<16 {
                let dx = other.x - x[i]
                let dy = other.y - y[i]
                let squared = dx * dx + dy * dy
                var row = SIMD16<Float>(repeating: .infinity)
                for j in max(0, i - 3)...min(15, i + 3) {
                    let diagonal: Float = j > 0 ? previous[j - 1] : (i == 0 ? 0 : .infinity)
                    let left: Float = j > 0 ? row[j - 1] : .infinity
                    row[j] = squared[j] + min(diagonal, min(left, previous[j]) + 0.03)
                }
                previous = row
            }
            return previous[15] / 16
        }

        func error(from other: Path) -> Float {
            let dx = x - other.x
            let dy = y - other.y
            let squared = dx * dx + dy * dy
            let stretch = (length - other.length) / max(3, other.length)
            return squared.sum() / 16 + 0.4 * (squared[0] + squared[15]) + 0.45 * stretch * stretch
        }
    }

    /// Quantize the templates to keep the extension's working set small.
    private struct Template: Sendable {
        let x: SIMD16<UInt8>
        let y: SIMD16<UInt8>
        let length: Float
        let rank: Int
        let word: String
    }

    // Keep the shared template buckets immutable even when sessions learn many words.
    private let groups: [[Template]]
    private var personal = [[Template]](repeating: [], count: 26 * 26)

    private let model: (any SwipePredicting)?

    init(words: [String], model: (any SwipePredicting)? = nil) {
        self.model = model
        var groups = [[Template]](repeating: [], count: 26 * 26)
        for (rank, word) in words.enumerated() {
            Self.add(word, rank: rank, to: &groups)
        }
        self.groups = groups
    }

    mutating func add(_ word: String, rank: Int = 0) {
        Self.add(word, rank: rank, to: &personal)
    }

    private func buckets(from start: Int, to end: Int) -> [[Template]] {
        let group = 26 * start + end
        return [groups[group], personal[group]]
    }

    private static func add(_ word: String, rank: Int, to groups: inout [[Template]]) {
        let keys = QWERTY.keys(for: word)
        guard let start = keys.first, let end = keys.last else { return }
        let path = Path(keys.map { QWERTY.centers[$0] })
        groups[26 * start + end].append(
            Template(
                x: SIMD16<UInt8>((path.x * 24).rounded(.toNearestOrEven)),
                y: SIMD16<UInt8>((path.y * 24).rounded(.toNearestOrEven)),
                length: path.length, rank: rank, word: word))
    }

    /// Preserve every geometrically tied spelling, including case and punctuation variants.
    func candidates(for points: [Point], assisted: Bool = true) -> [String] {
        guard let first = points.first, let last = points.last, points.count >= 2,
            points.allSatisfy({ $0.x.isFinite && $0.y.isFinite })
        else { return [] }
        let trace = Path(points)
        func nearby(_ point: Point) -> [Int] {
            QWERTY.centers.indices.filter {
                let delta = QWERTY.centers[$0] - point
                return (delta * delta).sum() < 1.6
            }
        }
        let ends = nearby(last)
        let nearbyBuckets = nearby(first).flatMap { start in ends.flatMap { buckets(from: start, to: $0) } }
        // Sort lightweight indices, copying only the templates we align.
        var shortlist: [(score: Float, error: Float, bucket: Int, index: Int)] = []
        for (bucket, templates) in nearbyBuckets.enumerated() {
            for index in templates.indices {
                let template = templates[index]
                if abs(template.length - trace.length) > max(3, trace.length * 0.8) { continue }
                let shape = Path(template)
                let error = trace.error(from: shape)
                let score = error + logf(Float(template.rank + 1)) * 0.04
                shortlist.append((score, error, bucket, index))
            }
        }
        shortlist.sort { $0.score < $1.score }
        var scores: [(score: Float, rank: Int, word: String)] = []
        // Repeated letters can give hundreds of saved spellings the same shape.
        // Frequency must not push a precise match out of the alignment pass.
        for (index, candidate) in shortlist.enumerated() where index < 80 || candidate.error <= 0.02 {
            let template = nearbyBuckets[candidate.bucket][candidate.index]
            let shape = Path(template)
            let cost = candidate.error * 0.16 + trace.alignmentCost(to: shape)
            let prior = logf(Float(template.rank + 1)) * min(0.043, cost * 0.13 + 0.0002)
            scores.append((cost + prior, template.rank, template.word))
        }
        scores.sort { $0.score == $1.score ? $0.rank < $1.rank : $0.score < $1.score }
        let geometric = scores.enumerated().prefix { $0.offset < 12 || $0.element.score < 0.15 }.map { $0.element.word }

        // A close template match already resolves precise strokes and single-key loops.
        // Keep all its spelling variants. Ask the model to disambiguate less precise paths.
        guard assisted, (scores.first?.score ?? .infinity) > 0.02,
            let prediction = try? model?.predict(points), let evidence = SwipeEvidence(prediction)
        else { return geometric }

        // Recover a confident spelling even when a missed endpoint excluded its template.
        // The actual word (including capitalization) must still exist in Jive's vocabulary.
        let keys = QWERTY.keys(for: evidence.greedy)
        if let start = keys.first, let end = keys.last {
            for template in buckets(from: start, to: end).joined() where template.word.lowercased() == evidence.greedy {
                guard !scores.contains(where: { $0.word == template.word }) else { continue }
                let shape = Path(template)
                let cost = trace.error(from: shape) * 0.16 + trace.alignmentCost(to: shape)
                scores.append((cost + 0.043 * logf(Float(template.rank + 1)), template.rank, template.word))
            }
        }
        for index in scores.indices {
            scores[index].score += 0.16 * evidence.cost(of: scores[index].word)
        }
        scores.sort { $0.score == $1.score ? $0.rank < $1.rank : $0.score < $1.score }
        let ranked = scores.prefix(12).map(\.word)
        return ranked + geometric.filter { !ranked.contains($0) }
    }
}
