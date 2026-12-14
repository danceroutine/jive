import Foundation

/// One-edit spelling and prefix completions. Frequency breaks ties between plausible taps.
struct Spelling: Sendable {
    struct Suggestions: Equatable {
        let replacement: String?
        let options: [String]
    }

    private var ranks: [String: Int] = [:]
    private var prefixes: [String: [String]] = [:]

    init(words: [String]) {
        ranks.reserveCapacity(words.count)
        for (rank, word) in words.enumerated() {
            let key = word.lowercased()
            if ranks[key] == nil { ranks[key] = rank }
            // Cache common completions for short prefixes. Rare words remain eligible for edits.
            if rank < 12000 {
                for length in 1..<min(5, key.count) {
                    let prefix = String(key.prefix(length))
                    if (prefixes[prefix]?.count ?? 0) < 3 {
                        prefixes[prefix, default: []].append(word)
                    }
                }
            }
        }
    }

    mutating func learn(_ word: String) { ranks[word.lowercased()] = 0 }

    func suggestions(for typed: String) -> Suggestions {
        let key = typed.lowercased()
        let bytes = Array(key.utf8)
        let caseMatch: (String) -> String = { suggestion in
            guard typed.first?.isUppercase == true else { return suggestion }
            return suggestion.prefix(1).uppercased() + suggestion.dropFirst()
        }
        var options = (prefixes[key] ?? []).map(caseMatch)
        guard (3...24).contains(bytes.count), bytes.allSatisfy({ QWERTY.key($0) != nil }),
            !typed.dropFirst().contains(where: \.isUppercase)
        else {
            return Suggestions(replacement: nil, options: options)
        }
        var edits: [String: Float] = [:]
        func offer(_ value: [UInt8], cost: Float) {
            let word = String(decoding: value, as: UTF8.self)
            guard let rank = ranks[word], word != key else { return }
            let score = cost + 0.055 * logf(Float(rank + 1))
            edits[word] = min(score, edits[word] ?? .infinity)
        }
        for i in bytes.indices {
            var copy = bytes
            copy.remove(at: i)
            offer(copy, cost: 1)
            if i > 0 {
                copy = bytes
                copy.swapAt(i - 1, i)
                offer(copy, cost: 0.42)
            }
            let current = QWERTY.centers[QWERTY.key(bytes[i])!]
            for (index, letter) in QWERTY.letters.enumerated() {
                let delta = QWERTY.centers[index] - current
                guard (delta * delta).sum() < 2.5 else { continue }
                copy = bytes
                copy[i] = letter
                offer(copy, cost: 0.68)
            }
        }
        for i in 0...bytes.count {
            for letter in QWERTY.letters + [39] {
                var copy = bytes
                copy.insert(letter, at: i)
                offer(copy, cost: letter == 39 ? 0.4 : 0.87)
            }
        }
        let sorted = edits.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value < $1.value }
        let best = sorted.first
        let candidateRank = best.flatMap { ranks[$0.key] } ?? Int.max
        let confident =
            candidateRank < (bytes.count == 3 ? 1_500 : 12_000)
            && (best?.value ?? 2) < 1.04
            && (sorted.dropFirst().first?.value ?? 2) - (best?.value ?? 2) > 0.12
        let repeated = zip(bytes, bytes.dropFirst()).contains(where: ==)
        let replacement = ranks[key] == nil && !repeated && confident ? best.map { caseMatch($0.key) } : nil
        let corrections = sorted.prefix(3).map { caseMatch($0.key) }
        if ranks[key] == nil || (ranks[key] ?? 0) > 10000 {
            options = corrections + options
        } else {
            options += corrections
        }
        return Suggestions(replacement: replacement, options: options)
    }
}
