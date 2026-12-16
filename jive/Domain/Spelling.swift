import Foundation

/// Tap spelling shares one weighted edit-distance row per dictionary prefix.
struct Spelling: Sendable {
    struct Suggestions: Equatable {
        let replacement: String?
        let options: [String]
    }

    // Flat links keep the keyboard extension from allocating a dictionary for each prefix.
    // Index zero is the root and also marks the end of a sibling list.
    private struct Node: Sendable {
        var child: Int32 = 0
        var sibling: Int32 = 0
        var word: Int32 = -1
        var longest: UInt8 = 0
        let key: UInt8
    }

    private static let maxWordLength = 32
    private static let apostrophe = UInt8(QWERTY.letters.count)

    private static func keys(_ word: String) -> [UInt8]? {
        var keys: [UInt8] = []
        for byte in word.utf8 {
            if byte == 39 {
                keys.append(apostrophe)
            } else if let index = QWERTY.key(byte) {
                keys.append(UInt8(index))
            } else {
                return nil
            }
        }
        return keys
    }

    private var nodes = [Node(key: 0)]
    private var words: [String]
    private let dictionaryCount: Int
    private var prefixes: [String: [String]] = [:]

    init(words: [String]) {
        self.words = words
        dictionaryCount = words.count
        nodes.reserveCapacity(words.count * 3)
        for (rank, word) in words.enumerated() {
            let key = word.lowercased()
            insert(key, at: rank)
            if rank < 12000 && key.count > 1 {
                for length in 1..<min(5, key.count) {
                    let prefix = String(key.prefix(length))
                    if (prefixes[prefix]?.count ?? 0) < 3 {
                        prefixes[prefix, default: []].append(word)
                    }
                }
            }
        }
    }

    private mutating func insert(_ word: String, at index: Int) {
        guard let keys = Self.keys(word), (1...Self.maxWordLength).contains(keys.count) else { return }
        var parent = 0
        for key in keys {
            var child = Int(nodes[parent].child)
            while child != 0 && nodes[child].key != key { child = Int(nodes[child].sibling) }
            if child == 0 {
                child = nodes.count
                nodes.append(Node(sibling: nodes[parent].child, key: key))
                nodes[parent].child = Int32(child)
            }
            nodes[child].longest = max(nodes[child].longest, UInt8(keys.count))
            parent = child
        }
        if nodes[parent].word < 0 || index >= dictionaryCount { nodes[parent].word = Int32(index) }
    }

    mutating func learn(_ word: String) {
        words.append(word)
        insert(word.lowercased(), at: words.count - 1)
    }

    func suggestions(for typed: String, rowScale: Float = 1) -> Suggestions {
        let key = typed.lowercased()
        let caseMatch: (String) -> String = { suggestion in
            guard typed.first?.isUppercase == true else { return suggestion }
            return suggestion.prefix(1).uppercased() + suggestion.dropFirst()
        }
        var options = (prefixes[key] ?? []).map(caseMatch)
        guard (3...24).contains(key.utf8.count), let input = Self.keys(key),
            !typed.dropFirst().contains(where: \.isUppercase)
        else {
            return Suggestions(replacement: nil, options: options)
        }

        var search = Search(input: input, rowScale: rowScale)
        search.visit(self, parent: 0, depth: 1, previousMinimum: 0)
        let corrections = search.matches.map { caseMatch(words[$0.index]) }
        if (search.exactRank ?? Int.max) > 10000 {
            options = corrections + options
        } else {
            options += corrections
        }
        let replacement = search.canReplace ? corrections.first : nil
        return Suggestions(replacement: replacement, options: options)
    }

    private struct Match {
        let index: Int
        let rank: Int
        let cost: Float
        let score: Float
    }

    /// Weighted Wagner–Fischer with an extra diagonal for adjacent transpositions.
    /// Columns consume taps. Rows consume letters of a candidate spelling.
    private struct Search {
        static let deletion: Float = 1
        static let swap: Float = 0.5
        let input: [UInt8]
        let width: Int
        let radius: Float
        let replacementLimit: Float
        let substitutions: [Float]
        var matrix: [Float]
        var matches: [Match] = []
        var exactRank: Int?

        init(input: [UInt8], rowScale: Float) {
            self.input = input
            width = input.count + 1
            // Longer words offer more evidence. Show alternatives over a wider
            // distance than we will ever commit automatically on Space.
            (radius, replacementLimit) =
                switch input.count {
                case ...4: (1.65, 0.85)
                case 5: (2.15, 1.05)
                case 6...7: (2.15, 1.65)
                default: (2.65, 1.95)
                }
            matrix = [Float](repeating: 0, count: width * (Spelling.maxWordLength + 1))
            for j in 1...input.count { matrix[j] = Float(j) * Self.deletion }

            // Normalize both axes by one column pitch. A nearby miss costs less
            // than one edit, while a distant substitution is still possible.
            var costs: [Float] = []
            for target in 0...Spelling.apostrophe {
                for tap in input {
                    if tap == target {
                        costs.append(0)
                    } else if target == Spelling.apostrophe || tap == Spelling.apostrophe {
                        costs.append(1.4)
                    } else {
                        let delta = QWERTY.centers[Int(target)] - QWERTY.centers[Int(tap)]
                        let distance = hypotf(delta.x, delta.y * rowScale)
                        costs.append(2 * distance / (distance + 2.5))
                    }
                }
            }
            substitutions = costs
        }

        // The confidence gap is measured against the runner-up, including rare words.
        // Keep ambiguous, short and emphatically repeated spellings under the user's control.
        var canReplace: Bool {
            guard exactRank == nil, let best = matches.first,
                best.rank < (input.count == 3 ? 1500 : 12000),
                !zip(input, input.dropFirst()).contains(where: ==)
            else { return false }
            let gap = (matches.dropFirst().first?.score ?? .infinity) - best.score
            return best.cost <= replacementLimit && gap > (best.cost > 1 ? 0.22 : 0.12)
        }

        private mutating func offer(index: Int, cost: Float, in dictionary: Spelling) {
            let rank = index < dictionary.dictionaryCount ? index : 0
            if cost == 0 {
                exactRank = rank
                return
            }
            let score = cost + 0.025 * log1pf(Float(rank))
            let position =
                matches.firstIndex {
                    score == $0.score ? dictionary.words[index] < dictionary.words[$0.index] : score < $0.score
                } ?? matches.count
            guard position < 3 else { return }
            matches.insert(Match(index: index, rank: rank, cost: cost, score: score), at: position)
            if matches.count > 3 { matches.removeLast() }
        }

        mutating func visit(_ dictionary: Spelling, parent: Int, depth: Int, previousMinimum: Float) {
            let previous = (depth - 1) * width
            let row = depth * width
            var child = Int(dictionary.nodes[parent].child)
            while child != 0 {
                let index = child
                let node = dictionary.nodes[index]
                child = Int(node.sibling)
                let cutoff = matches.count == 3 ? min(radius, matches[2].score) : radius
                let extraTaps = input.count - Int(node.longest)
                if Float(extraTaps) * Self.deletion > cutoff { continue }

                let insertion: Float = node.key == Spelling.apostrophe ? 0.4 : 0.9
                let offset = Int(node.key) * input.count
                matrix[row] = matrix[previous] + insertion
                var minimum = matrix[row]
                for j in 1...input.count {
                    var cost = min(
                        matrix[previous + j] + insertion,
                        matrix[row + j - 1] + Self.deletion,
                        matrix[previous + j - 1] + substitutions[offset + j - 1])
                    if depth > 1, j > 1, node.key == input[j - 2], dictionary.nodes[parent].key == input[j - 1] {
                        cost = min(cost, matrix[previous - width + j - 2] + Self.swap)
                    }
                    matrix[row + j] = cost
                    minimum = min(minimum, cost)
                }

                let cost = matrix[row + input.count]
                if node.word >= 0 && cost <= cutoff {
                    offer(index: Int(node.word), cost: cost, in: dictionary)
                }
                // A swap can skip this row. Account for that path before pruning the subtree.
                if node.child != 0 && min(minimum, previousMinimum + Self.swap) <= cutoff {
                    visit(dictionary, parent: index, depth: depth + 1, previousMinimum: minimum)
                }
            }
        }
    }
}
