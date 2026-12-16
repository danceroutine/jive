import Foundation

/// Owns the current typing session. A host edit or selection invalidates its editing history.
@MainActor final class KeyboardSession {
    enum Shift { case off, once, locked }
    enum Capitalization { case none, words, sentences, allCharacters }

    private struct Commit {
        let inserted: String
        let undo: String
        let alternatives: [String]
        let separator: String
    }

    /// Track positions relative to our own edits. The host can clip the visible
    /// prefix, so neither its length nor its contents identify a word's position.
    private struct CorrectionHistory {
        private static let capacity = 16
        private var cursor = 0
        private var words: [(start: Int, original: String)] = []

        mutating func advance(by count: Int) {
            cursor += count
            // Backspacing to a word's start preserves the choice. Crossing it discards the choice.
            while let last = words.last, last.start > cursor { words.removeLast() }
        }

        mutating func record(_ correction: Commit) {
            let start = cursor - correction.inserted.count
            if words.last?.start == start { words.removeLast() }
            if words.count == Self.capacity { words.removeFirst() }
            words.append((start, correction.undo))
        }

        func isRetype(_ word: String) -> Bool {
            guard let last = words.last else { return false }
            return last.original == word && last.start == cursor - word.count
        }
    }

    let document: KeyboardDocument
    var engine: TypingEngine?
    var swipeAssistance = true
    var autoCorrect = true
    var capitalize = true
    var capitalization = Capitalization.sentences
    var addressEntry = false
    var asciiOnly = false
    /// Distance between letter rows in units of one column of the active keyboard.
    var rowScale: Float = 1
    var shift = Shift.off
    private(set) var typed = ""
    private var recent: Commit?
    private var corrections = CorrectionHistory()
    private var followsSwipe = false
    private var editPrefix = ""
    private var expectedBefore: String?
    private var expectedAfter: String?
    private var spelling: Spelling.Suggestions?
    private var lastSpace: TimeInterval = 0

    init(document: KeyboardDocument, engine: TypingEngine? = nil) {
        self.document = document
        self.engine = engine
        reset()
    }

    var options: [String] {
        if let recent { return recent.alternatives }
        guard !addressEntry else { return [] }
        if !typed.isEmpty {
            let suggestions = spelling?.options ?? []
            return distinct([typed] + (uppercaseWords ? suggestions.map { $0.uppercased() } : suggestions))
        }
        guard document.allowsCorrection, let before = expectedBefore, before.last == " " else { return [] }
        let last = before.split(whereSeparator: \.isWhitespace).last?.lowercased() ?? ""
        return distinct((Self.continuations[last] ?? ["the", "I", "you"]).map { cased($0) })
    }

    private static let continuations = [
        "i": ["am", "can", "think"], "you": ["are", "can", "have"], "how": ["are", "is", "do"],
        "are": ["you", "we", "they"], "on": ["the", "my", "your"], "to": ["the", "be", "get"],
        "thank": ["you", "them", "everyone"], "see": ["you", "the", "if"], "good": ["morning", "to", "night"],
        "let": ["me", "us", "them"], "can": ["you", "I", "we"], "it": ["is", "was", "will"],
    ]

    private func distinct(_ words: [String]) -> [String] {
        var seen = Set<String>()
        return words.filter { seen.insert($0).inserted }
    }

    private func remember() {
        expectedBefore = document.before
        expectedAfter = document.after
    }

    @discardableResult
    func synchronize() -> Bool {
        if document.hasSelection || expectedBefore != document.before || expectedAfter != document.after {
            reset()
            return false
        }
        return true
    }

    func reset() {
        corrections = CorrectionHistory()
        finishComposition()
    }

    private func finishComposition() {
        typed = ""
        recent = nil
        followsSwipe = false
        editPrefix = ""
        lastSpace = 0
        spelling = nil
        remember()
        updateShift()
    }

    private func shouldCapitalize(afterSpace: Bool = false, fallback: String = "") -> Bool {
        guard capitalize else { return false }
        let before = expectedBefore ?? fallback
        switch capitalization {
        case .none: return false
        case .allCharacters: return true
        case .words: return afterSpace || before.isEmpty || before.last?.isWhitespace == true
        case .sentences:
            if afterSpace && expectedBefore == nil { return false }
            return before.isEmpty || before.last?.isNewline == true
                || ((afterSpace || before.last?.isWhitespace == true)
                    && before.last(where: { !$0.isWhitespace }).map { ".!?".contains($0) } == true)
        }
    }

    private func updateShift(after insertion: String = "") {
        if shift != .locked { shift = shouldCapitalize(fallback: insertion) ? .once : .off }
    }

    private var uppercaseWords: Bool {
        shift == .locked || (capitalize && capitalization == .allCharacters && shift == .once)
    }

    private func cased(_ word: String, afterSpace: Bool = false) -> String {
        if uppercaseWords { return word.uppercased() }
        if shift == .once || (afterSpace && shouldCapitalize(afterSpace: true)) {
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        return word
    }

    private func updateSpelling() {
        spelling =
            !typed.isEmpty && document.allowsCorrection
            ? engine?.spelling.suggestions(for: typed, rowScale: rowScale) : nil
        if asciiOnly, let suggestions = spelling {
            spelling = Spelling.Suggestions(
                replacement: suggestions.replacement.flatMap { $0.allSatisfy(\.isASCII) ? $0 : nil },
                options: suggestions.options.filter { $0.allSatisfy(\.isASCII) })
        }
    }

    func type(_ character: String) {
        synchronize()
        let letter = character.first?.isLetter == true
        let beginsWord = !addressEntry && letter && followsSwipe
        // A suffix typed after moving the cursor or resuming editing is not a new word.
        let insideWord = expectedBefore?.last.map { $0.isLetter || $0.isNumber || "'’_".contains($0) } == true
        let canCompose = !typed.isEmpty || beginsWord || !insideWord
        let value = letter ? cased(character, afterSpace: beginsWord) : character
        let accepted = insert((beginsWord ? " " : "") + value)
        recent = nil
        followsSwipe = false
        lastSpace = 0
        if accepted && canCompose && !addressEntry && (letter || (character == "'" && !typed.isEmpty)) {
            // Anchor the word to visible text, including any separator inserted after a swipe.
            if typed.isEmpty, let before = expectedBefore { editPrefix = String(before.dropLast(value.count)) }
            typed += value
        } else {
            typed = ""
        }
        updateShift(after: value)
        updateSpelling()
    }

    func swipe(_ points: [QWERTY.Point]) {
        guard var candidates = engine?.decoder.candidates(for: points, assisted: swipeAssistance) else { return }
        if asciiOnly { candidates.removeAll { !$0.allSatisfy(\.isASCII) } }
        guard !candidates.isEmpty else { return }
        synchronize()
        let before = expectedBefore?.last
        let needsSpace =
            followsSwipe
            || before.map {
                $0.isLetter || $0.isNumber || ".,!?:;)]}".contains($0)
            } == true
        let separator = !addressEntry && !document.hasSelection && needsSpace ? " " : ""
        let alternatives = distinct(candidates.map { cased($0, afterSpace: !separator.isEmpty) } + candidates)
        let insertion = separator + alternatives[0]
        editPrefix = expectedBefore ?? ""
        let accepted = insert(insertion)
        typed = ""
        spelling = nil
        lastSpace = 0
        recent =
            accepted ? Commit(inserted: insertion, undo: "", alternatives: alternatives, separator: separator) : nil
        // A host can hide context. Keep spacing independent of permission to replace a range.
        followsSwipe = accepted || expectedBefore == nil
        updateShift(after: insertion)
    }

    /// Explicit candidate selection can replace only our own unsuperseded insertion.
    func choose(_ word: String) {
        guard synchronize(), options.contains(word) else { return }
        if let recent {
            let text = recent.separator + word
            guard replace(recent.inserted, with: text) else { return }
            self.recent = Commit(
                inserted: text, undo: "", alternatives: recent.alternatives, separator: recent.separator)
            updateShift()
        } else {
            guard replace(typed, with: word + " ") else { return }
            finishComposition()
        }
    }

    func space(at time: TimeInterval) {
        if addressEntry {
            type(" ")
            return
        }
        synchronize()
        var accepted = true
        let original = expectedBefore
        let tail = expectedAfter
        let selection = document.hasSelection
        if time - lastSpace < 0.32, lastSpace > 0, let before = expectedBefore, before.hasSuffix(" "),
            before.dropLast().last?.isLetter == true, document.allowsCorrection,
            replace(" ", with: ". ", prefix: String(before.dropLast()))
        {
            editPrefix = String(before.dropLast())
            recent = Commit(inserted: ". ", undo: " ", alternatives: [], separator: "")
        } else if autoCorrect, document.allowsCorrection, let fixed = spelling?.replacement,
            !corrections.isRetype(typed), replace(typed, with: fixed + " ")
        {
            let correction = Commit(inserted: fixed + " ", undo: typed, alternatives: [], separator: "")
            corrections.record(correction)
            recent = correction
        } else if original == expectedBefore && tail == expectedAfter && selection == document.hasSelection {
            accepted = insert(" ")
            recent = nil
        } else {
            reset()
            return
        }
        typed = ""
        spelling = nil
        followsSwipe = false
        lastSpace = accepted ? time : 0
        updateShift(after: " ")
    }

    func backspace() {
        synchronize()
        if let recent {
            replace(recent.inserted, with: recent.undo)
            finishComposition()
            return
        }
        let previous = expectedBefore
        let tail = expectedAfter
        document.deleteOne()
        remember()
        // Some hosts return nil once the final character before the cursor is gone.
        let current = expectedBefore ?? ""
        if let previous, !previous.isEmpty, current != previous,
            current.hasSuffix(previous.dropLast()), tail == expectedAfter, !document.hasSelection
        {
            corrections.advance(by: -1)
        } else {
            corrections = CorrectionHistory()
        }
        recent = nil
        followsSwipe = false
        lastSpace = 0
        if !typed.isEmpty && previous != expectedBefore { typed.removeLast() }
        updateShift()
        updateSpelling()
    }

    /// Only claim an insertion we can observe. A host may enforce a length limit or reject edits.
    private func insert(_ text: String) -> Bool {
        let before = expectedBefore ?? ""
        let tail = expectedAfter
        document.insert(text)
        remember()
        guard let current = expectedBefore, current != before, current.hasSuffix(text), expectedAfter == tail else {
            corrections = CorrectionHistory()
            return false
        }
        let prefix = current.dropLast(text.count)
        // A clipped context can shrink when an entire emoji drops off the leading edge.
        // Require overlap and exclude a partial append that happens to end with the requested text.
        guard prefix == before || (!prefix.isEmpty && before.hasSuffix(prefix) && !current.hasPrefix(before)) else {
            corrections = CorrectionHistory()
            return false
        }
        corrections.advance(by: text.count)
        return true
    }

    @discardableResult
    private func replace(_ suffix: String, with text: String, prefix: String? = nil) -> Bool {
        guard !document.hasSelection, suffix.isEmpty || expectedBefore?.hasSuffix(suffix) == true else {
            reset()
            return false
        }
        if text.hasPrefix(suffix) {
            return text == suffix || insert(String(text.dropFirst(suffix.count)))
        }
        let original = expectedBefore ?? ""
        let tail = expectedAfter
        let prefix = prefix ?? editPrefix
        for _ in suffix { document.deleteOne() }
        remember()
        let current = expectedBefore ?? ""
        guard expectedAfter == tail, !document.hasSelection, current != original else {
            reset()
            return false
        }
        // Deleting a word may reveal more leading context than its first tap did.
        guard current == prefix || (!prefix.isEmpty && current.hasSuffix(prefix)) else {
            // Restore only a verifiable partial deletion. Other changes belong to the host.
            if current.hasPrefix(prefix), original.hasPrefix(current), current.count < original.count {
                _ = insert(String(original.dropFirst(current.count)))
            }
            reset()
            return false
        }
        corrections.advance(by: -suffix.count)
        if text.isEmpty { return true }
        let base = expectedBefore
        if insert(text) { return true }
        // Restore the literal if the host rejected the replacement and left the cursor in place.
        if expectedBefore == base && expectedAfter == tail && !document.hasSelection {
            _ = insert(suffix)
        }
        reset()
        return false
    }
}
