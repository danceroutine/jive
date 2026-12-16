import Foundation

/// Owns only the active composition. A host edit or selection invalidates every replaceable range.
@MainActor final class KeyboardSession {
    enum Shift { case off, once, locked }

    private struct Commit {
        let inserted: String
        let undo: String
        let alternatives: [String]
        let separator: String
    }

    let document: KeyboardDocument
    var engine: TypingEngine?
    var swipeAssistance = true
    var autoCorrect = true
    var capitalize = true
    var addressEntry = false
    var asciiOnly = false
    /// Distance between letter rows in units of one column of the active keyboard.
    var rowScale: Float = 1
    var shift = Shift.off
    private(set) var typed = ""
    private var recent: Commit?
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
            return distinct([typed] + (spelling?.options ?? []))
        }
        guard document.allowsCorrection, let before = document.before, before.last == " " else { return [] }
        let last = before.split(whereSeparator: \.isWhitespace).last?.lowercased() ?? ""
        return Self.continuations[last] ?? ["the", "I", "you"]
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
        typed = ""
        recent = nil
        lastSpace = 0
        spelling = nil
        remember()
        if shift != .locked { shift = shouldCapitalize ? .once : .off }
    }

    private var shouldCapitalize: Bool {
        guard capitalize else { return false }
        let before = document.before ?? ""
        return before.isEmpty || before.hasSuffix("\n")
            || (before.last == " " && before.last(where: { !$0.isWhitespace }).map { ".!?".contains($0) } == true)
    }

    private func cased(_ word: String) -> String {
        switch shift {
        case .off: word
        case .once: word.prefix(1).uppercased() + word.dropFirst()
        case .locked: word.uppercased()
        }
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
        remember()
    }

    func type(_ character: String) {
        synchronize()
        let letter = character.first?.isLetter == true
        let beginsWord = !addressEntry && letter && recent?.alternatives.isEmpty == false
        let value = letter ? cased(character) : character
        document.insert((beginsWord ? " " : "") + value)
        recent = nil
        lastSpace = 0
        if !addressEntry && (letter || (character == "'" && !typed.isEmpty)) {
            typed += value
        } else {
            typed = ""
        }
        if shift != .locked { shift = character == "\n" && capitalize ? .once : .off }
        updateSpelling()
    }

    func swipe(_ points: [QWERTY.Point]) {
        guard var candidates = engine?.decoder.candidates(for: points, assisted: swipeAssistance) else { return }
        if asciiOnly { candidates.removeAll { !$0.allSatisfy(\.isASCII) } }
        guard !candidates.isEmpty else { return }
        synchronize()
        let alternatives = distinct(candidates.map(cased) + candidates)
        let before = document.before?.last
        let needsSpace =
            recent?.alternatives.isEmpty == false
            || before.map {
                $0.isLetter || $0.isNumber || ".,!?:;)]}".contains($0)
            } == true
        let separator = !addressEntry && !document.hasSelection && needsSpace ? " " : ""
        let insertion = separator + alternatives[0]
        document.insert(insertion)
        typed = ""
        spelling = nil
        lastSpace = 0
        recent = Commit(inserted: insertion, undo: "", alternatives: alternatives, separator: separator)
        if shift != .locked { shift = .off }
        remember()
    }

    /// Explicit candidate selection can replace only our own unsuperseded insertion.
    func choose(_ word: String) {
        guard synchronize(), options.contains(word) else { return }
        if let recent {
            let text = recent.separator + word
            guard replace(recent.inserted, with: text) else { return }
            self.recent = Commit(
                inserted: text, undo: "", alternatives: recent.alternatives, separator: recent.separator)
            remember()
        } else {
            guard replace(typed, with: word + " ") else { return }
            reset()
        }
    }

    func space(at time: TimeInterval) {
        if addressEntry {
            type(" ")
            return
        }
        synchronize()
        if time - lastSpace < 0.32, lastSpace > 0, let before = document.before, before.hasSuffix(" "),
            before.dropLast().last?.isLetter == true, document.allowsCorrection, replace(" ", with: ". ")
        {
            recent = Commit(inserted: ". ", undo: " ", alternatives: [], separator: "")
        } else if autoCorrect, document.allowsCorrection, let fixed = spelling?.replacement,
            replace(typed, with: fixed + " ")
        {
            recent = Commit(inserted: fixed + " ", undo: typed, alternatives: [], separator: "")
        } else {
            document.insert(" ")
            recent = nil
        }
        typed = ""
        spelling = nil
        lastSpace = time
        if shift != .locked { shift = shouldCapitalize ? .once : .off }
        remember()
    }

    func backspace() {
        synchronize()
        if let recent, replace(recent.inserted, with: recent.undo) {
            reset()
            return
        }
        document.deleteOne()
        recent = nil
        lastSpace = 0
        if !typed.isEmpty { typed.removeLast() }
        if shift != .locked { shift = shouldCapitalize ? .once : .off }
        updateSpelling()
    }

    private func replace(_ suffix: String, with text: String) -> Bool {
        guard !document.hasSelection, suffix.isEmpty || document.before?.hasSuffix(suffix) == true else {
            reset()
            return false
        }
        for _ in suffix { document.deleteOne() }
        if !text.isEmpty { document.insert(text) }
        return true
    }
}
