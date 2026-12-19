import ExecuTorch
import Foundation

/// A separate experiment. Use only exact embeddings for the last uninterrupted run of
/// known words. Keep the app's first choice when its embedding or left context is missing.
@main
struct BenchmarkContext {
    let model: Module
    let index: [String: Int]
    let embeddings: [Float]
    let bias: [Float]

    init(directory: URL) throws {
        model = Module(filePath: directory.appending(path: "context_lm.pte").path)
        let data: [Value] = try model.execute("get_embeddings", [])
        guard data.count == 4, let table: Tensor<Float> = data[0].tensor(), table.shape == [32768, 16],
            let offsets: Tensor<Float> = data[1].tensor(), offsets.count == 32768
        else { throw CocoaError(.fileReadCorruptFile) }
        embeddings = table.withUnsafeBytes { Array($0) }
        bias = offsets.withUnsafeBytes { Array($0) }
        let vocab = try String(contentsOf: directory.appending(path: "vocab.txt"), encoding: .utf8)
        let words = vocab.split(separator: "\n").prefix(offsets.count - 1)
        index = Dictionary(
            words.enumerated().map { ($1.lowercased(), $0 + 1) }, uniquingKeysWith: { first, _ in first })
    }

    func rerank(_ candidates: [String], preceding: Substring) throws -> String? {
        guard candidates.count > 1, index[candidates[0]] != nil else { return nil }
        var ids: [Int64] = []
        for word in preceding.split(separator: " ").suffix(16).reversed() {
            guard let id = index[word.lowercased().trimmingCharacters(in: .punctuationCharacters)] else { break }
            ids.append(Int64(id))
        }
        guard !ids.isEmpty else { return nil }
        let position = (ids.count - 1) * 16
        let padded = ids.reversed() + [Int64](repeating: 0, count: 16 - ids.count)
        let hashes = Tensor([Int64](repeating: 0, count: 32), shape: [1, 16, 2])
        let result: [Value] = try model.forward(Tensor(padded, shape: [1, 16]), hashes)
        guard let vectors: Tensor<Float> = result.first?.tensor(), vectors.shape == [1, 16, 16] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let context = vectors.withUnsafeBytes { Array($0[position..<(position + 16)]) }
        var best = -Float.infinity
        var winner: String?
        for (rank, word) in candidates.prefix(4).enumerated() {
            guard let id = index[word] else { continue }
            var score = bias[id] - 4 * logf(Float(rank + 1))
            for i in 0..<16 { score += context[i] * embeddings[id * 16 + i] }
            if score > best {
                best = score
                winner = word
            }
        }
        return winner
    }

    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        let experiment = try BenchmarkContext(directory: directory)
        let left = try String(contentsOf: directory.appending(path: "preceding.tsv"), encoding: .utf8)
        let contexts = left.dropLast().split(separator: "\n", omittingEmptySubsequences: false)
        let records = try String(contentsOfFile: "jiveTests/Fixtures/Gestures.tsv", encoding: .utf8).split(
            separator: "\n")
        guard contexts.count == records.count, records.count == 1000 else { throw CocoaError(.fileReadCorruptFile) }
        let resources = URL(fileURLWithPath: "jive/Resources")
        let vocabulary = try EnglishVocabulary(url: resources.appending(path: "English.lexicon"))
        let decoder = try SwipeDecoder(words: vocabulary.words, model: EnglishSwipeModel.load(from: resources))
        var baseline = 0
        var contextual = 0
        var scored = 0
        var wins = 0
        var losses = 0
        for (line, context) in zip(records, contexts) {
            let (target, stroke) = try SwipeRegression.record(line)
            let candidates: [String]
            if let trace = stroke.trace {
                candidates = decoder.candidates(for: trace).map { $0.lowercased() }
            } else if let point = stroke.points.first {
                candidates = [String(UnicodeScalar(QWERTY.letters[QWERTY.nearest(point)]))]
            } else {
                candidates = []
            }
            let winner = try experiment.rerank(candidates, preceding: context)
            if winner != nil { scored += 1 }
            let before = candidates.first == target
            let after = (winner ?? candidates.first) == target
            if before { baseline += 1 }
            if after { contextual += 1 }
            if !before && after { wins += 1 }
            if before && !after { losses += 1 }
        }
        print("First of 1000:", baseline, "without context,", contextual, "with context")
        print(scored, "scored,", wins, "gains,", losses, "losses")
    }
}
