/// A single English vocabulary powers swipe typing and tap suggestions.
struct TypingEngine: Sendable {
    private(set) var decoder: SwipeDecoder
    private(set) var spelling: Spelling

    init(words: [String], model: (any SwipePredicting)? = nil) {
        decoder = SwipeDecoder(words: words, model: model)
        spelling = Spelling(words: words)
    }

    mutating func learn(_ word: String) {
        decoder.add(word)
        spelling.learn(word)
    }
}
