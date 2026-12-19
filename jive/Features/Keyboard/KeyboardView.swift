import UIKit

/// The practice screen and iOS extension use the same key views, gesture path and editor.
final class KeyboardView: UIView {
    let session: KeyboardSession
    // The iPhone extension container supplies top and bottom padding outside its interactive area.
    var systemPadding: UIEdgeInsets = .zero
    var returnLabel = "return"
    var needsGlobe = false { didSet { if oldValue != needsGlobe { buildKeys() } } }
    var emojiKey = false { didSet { if oldValue != emojiKey { buildKeys() } } }
    private var picker: EmojiPicker?
    private var searching = false
    var configureGlobe: ((UIControl) -> Void)?
    var advanceInputMode: (() -> Void)?
    var hostCapitalization: UITextAutocapitalizationType = .sentences
    private var preferences = KeyboardPreferences()
    private let savedWords: SavedWords
    private let bar = CandidateBar()
    private var rows: [[KeyCap]] = []
    private var renderedShift: KeyboardSession.Shift?
    private var renderedReturnLabel: String?
    private(set) var layout = KeyboardLayout(.default)
    private var plane = KeyboardLayout.Plane.letters
    private var active: KeyCap?
    private var stroke = LetterStroke()
    private var hold: Task<Void, Never>?
    private var loading: Task<Void, Never>?
    private var loadFailed = false
    private var handledHold = false
    private var cursorX: CGFloat?
    private var lastShift: TimeInterval = 0
    private let trail = CAShapeLayer()
    private var trailPath = UIBezierPath()
    private let accents = UIStackView()
    private var accentIndex = 0
    private var edge: CGFloat { layout.isPad ? 2 : 3.5 }
    private var pitch: CGFloat { max(1, (bounds.width - 2 * edge) / 10) }
    private var rowPitch: CGFloat {
        min(54, max(30, (bounds.height - (layout.isPad ? 25 : 46)) / 4))
    }
    private var rowTop: CGFloat { min(46.5, bounds.height - rowPitch * 4 - 5.5) }
    private static let engine = Task.detached(priority: .userInitiated) {
        try TypingEngine(words: EnglishVocabulary.bundled().words, model: try? EnglishSwipeModel.load())
    }

    init(document: KeyboardDocument, keyboardType: UIKeyboardType = .default, savedWords: SavedWords = SavedWords()) {
        session = KeyboardSession(document: document)
        self.savedWords = savedWords
        super.init(frame: .zero)
        layer.cornerRadius = 29
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        clipsToBounds = true
        backgroundColor = JivePalette.background
        addSubview(bar)
        bar.choose = { [weak self] word in
            self?.session.choose(word)
            self?.refresh()
        }
        bar.save = { [weak self] word in self?.learn(word) }
        trail.lineWidth = 5.5
        trail.strokeColor = JivePalette.swipe.resolvedColor(with: traitCollection).cgColor
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: KeyboardView, _) in
            view.trail.strokeColor = JivePalette.swipe.resolvedColor(with: view.traitCollection).cgColor
        }
        trail.fillColor = nil
        trail.lineCap = .round
        trail.lineJoin = .round
        trail.zPosition = 2
        layer.addSublayer(trail)
        accents.distribution = .fillEqually
        accents.backgroundColor = JivePalette.floating
        accents.installBorder(JivePalette.border)
        accents.layer.cornerRadius = 10
        accents.clipsToBounds = true
        accents.layer.zPosition = 3
        accents.isHidden = true
        addSubview(accents)
        hostChanged(keyboardType: keyboardType, reset: true)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil, let active { cancel(active) }
        super.willMove(toWindow: newWindow)
    }

    private func loadVocabulary() {
        loading?.cancel()
        loading = Task { [weak self] in
            do {
                var engine = try await Self.engine.value
                guard !Task.isCancelled, let self else { return }
                for word in savedWords.personal { engine.learn(word) }
                session.engine = engine
                refresh()
            } catch {
                self?.loadFailed = true
                self?.refresh()
            }
        }
    }

    private var capitalization: KeyboardSession.Capitalization {
        switch hostCapitalization {
        case .none: .none
        case .words: .words
        case .allCharacters: .allCharacters
        case .sentences: .sentences
        @unknown default: .sentences
        }
    }

    private func applyPreferences() {
        session.autoCorrect = preferences[.corrections]
        session.swipeAssistance = preferences[.swipeAssistance]
        session.capitalization = capitalization
        session.capitalize = preferences[.capitals] && hostCapitalization != .none && !layout.isAddress && !layout.isPad
        session.reset()
    }

    private func updatePreferences(_ latest: KeyboardPreferences) {
        if latest.forgetWordsRequest != preferences.forgetWordsRequest {
            savedWords.applyReset(latest.forgetWordsRequest)
            loading?.cancel()
            session.engine = nil
        }
        preferences = latest
        applyPreferences()
        if !layout.isPad && session.engine == nil { loadVocabulary() }
    }

    func reloadPreferences(
        _ snapshot: KeyboardPreferences? = KeyboardPreferences.read(from: KeyboardPreferences.sharedFile)
    ) {
        guard let snapshot, snapshot != preferences else { return }
        updatePreferences(snapshot)
        refresh()
    }

    /// Ordinary text updates preserve a manually selected plane. Moving to a
    /// different field cancels any gesture and discards the old editing context.
    func hostChanged(keyboardType: UIKeyboardType? = nil, reset: Bool = false) {
        let type = keyboardType ?? layout.type
        if reset || type != layout.type {
            if let active { cancel(active) }
            picker?.removeFromSuperview()
            picker = nil
            searching = false
            lastShift = 0
            session.shift = .off
            layout = KeyboardLayout(type)
            plane = layout.startingPlane
            session.addressEntry = layout.isAddress
            session.asciiOnly = type == .asciiCapable
            updatePreferences(KeyboardPreferences.read(from: KeyboardPreferences.sharedFile) ?? preferences)
            buildKeys()
        } else {
            if session.capitalization != capitalization {
                applyPreferences()
            } else {
                session.synchronize()
            }
            refresh()
        }
    }

    private func learn(_ word: String) {
        // The host can change the selection while the long press is in progress.
        guard session.synchronize(), session.typed == word, !word.isEmpty, word.count <= 32,
            session.document.allowsCorrection
        else {
            refresh()
            return
        }
        if !savedWords.personal.contains(word) {
            savedWords.personal += [word]
            loadVocabulary()
        }
        session.choose(word)
        refresh()
        bar.set(words: [], literal: nil, message: "Saved to your words")
    }

    private func buildKeys() {
        if let active { cancel(active) }
        for row in rows { for key in row { key.removeFromSuperview() } }
        let slots = layout.rows(plane: plane, needsGlobe: needsGlobe, emojiKey: emojiKey)
        rows = slots.map { row in
            row.map { slot in
                let key = KeyCap(slot, keyboard: self)
                if slot.action == .globe { configureGlobe?(key) }
                addSubview(key)
                return key
            }
        }
        if let picker { bringSubviewToFront(picker) }
        setNeedsLayout()
        refresh()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !layout.isPad { session.rowScale = Float(rowPitch / pitch) }
        let safe = bounds.inset(by: systemPadding)
        let barStart = max(1, systemPadding.top)
        bar.frame = CGRect(x: 0, y: barStart, width: bounds.width, height: max(0, rowTop - barStart + 1))
        picker?.frame = searching ? bar.frame : safe
        let start = layout.isPad ? min(21, safe.maxY - 4 * rowPitch) : rowTop
        for (index, row) in rows.enumerated() {
            let y = start + CGFloat(index) * rowPitch
            for key in row {
                key.frame = CGRect(
                    x: edge + key.slot.x * pitch, y: y, width: key.slot.width * pitch, height: rowPitch)
            }
        }
    }

    private func refresh() {
        // New caps render on creation. Most text changes only affect the suggestion bar.
        if renderedShift != session.shift || renderedReturnLabel != returnLabel {
            renderedShift = session.shift
            renderedReturnLabel = returnLabel
            for row in rows { for key in row { key.update() } }
        }
        bar.isHidden = layout.isPad || picker != nil
        guard !layout.isPad else {
            bar.set(words: [], literal: nil)
            return
        }
        bar.set(
            words: session.options, literal: session.typed.isEmpty ? nil : session.typed,
            message: loadFailed
                ? "Dictionary unavailable · tap to type" : session.engine == nil ? "Loading dictionary…" : nil)
    }

    private func normalized(_ point: CGPoint) -> QWERTY.Point {
        QWERTY.Point(Float((point.x - edge) / pitch), Float((point.y - rowTop) / rowPitch))
    }

    func began(_ key: KeyCap, at point: CGPoint) {
        if let previous = active {
            // Overlapping thumb taps should land in press order.
            ended(previous, at: nil)
        }
        guard key.superview === self else { return }
        active = key
        handledHold = false
        stroke = LetterStroke()
        stroke.append(normalized(point))
        trailPath = UIBezierPath()
        trailPath.move(to: point)
        if preferences[.feedback] { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.5) }
        if key.action == .delete {
            // Deleting an empty query exits search. The same press must never reach the document.
            let deletingQuery = searching
            activate(.delete)
            if deletingQuery || active !== key { return }
        } else if searching || layout.isPad {
            return
        }
        hold = Task { [weak self, weak key] in
            try? await Task.sleep(for: .milliseconds(410))
            if key?.action == .delete {
                // Never hold the keyboard alive across repeat intervals.
                while !Task.isCancelled, let key, self?.active === key {
                    self?.activate(.delete)
                    try? await Task.sleep(for: .milliseconds(85))
                }
                return
            }
            guard !Task.isCancelled, let self, let key, active === key else { return }
            switch key.action {
            case .space:
                cursorX = point.x
                handledHold = true
                for row in rows { for cap in row { cap.alpha = 0.45 } }
            case .character(let letter):
                showAccents(letter, key: key, touchX: point.x)
            default: break
            }
        }
    }

    func moved(_ key: KeyCap, point: CGPoint) {
        guard key === active else { return }
        if let x = cursorX {
            let steps = Int((point.x - x) / 8)
            if steps != 0 {
                session.document.move(steps)
                cursorX = x + CGFloat(steps) * 8
                session.reset()
            }
        } else if !accents.isHidden {
            accentIndex = accentCell(at: point.x, count: accents.arrangedSubviews.count)
            highlightAccent()
        } else if case .character(let character) = key.action, plane == .letters, !layout.isPad,
            character.first?.isLetter == true, !searching
        {
            stroke.append(normalized(point))
            trailPath.addLine(to: point)
            if stroke.isSwipe {
                hold?.cancel()
                trail.path = trailPath.cgPath
            }
        }
    }

    func ended(_ key: KeyCap, at point: CGPoint?) {
        guard active === key else { return }
        if let point { moved(key, point: point) }
        let accent = accents.isHidden ? nil : (accents.arrangedSubviews[accentIndex] as? UILabel)?.text
        let trace = stroke.trace
        cancel(key)
        if let accent {
            activate(.character(accent))
        } else if !handledHold && key.action != .delete {
            if let trace, session.engine != nil, !searching {
                lastShift = 0
                session.swipe(trace)
                refresh()
            } else {
                activate(key.action)
            }
        }
    }

    func cancel(_ key: KeyCap) {
        guard active === key else { return }
        hold?.cancel()
        hold = nil
        active = nil
        trail.path = nil
        if cursorX != nil {
            cursorX = nil
            for row in rows { for cap in row { cap.alpha = 1 } }
        }
        accents.isHidden = true
    }

    func toggleEmoji() {
        guard layout.allowsEmoji else { return }
        if let active { cancel(active) }
        if let picker {
            picker.removeFromSuperview()
            self.picker = nil
            searching = false
            if plane != .letters {
                plane = .letters
                buildKeys()
            } else {
                refresh()
            }
            return
        }
        let panel = EmojiPicker(
            editing: { [weak self] editing in
                guard let self else { return }
                searching = editing
                if editing && plane != .letters {
                    plane = .letters
                    buildKeys()
                }
                setNeedsLayout()
            },
            insert: { [weak self] glyph in
                self?.session.type(glyph)
                self?.refresh()
            },
            done: { [weak self] in
                self?.toggleEmoji()
            },
            backspace: { [weak self] in
                self?.session.backspace()
            })
        bar.isHidden = true
        picker = panel
        addSubview(panel)
        setNeedsLayout()
    }

    func activate(_ action: KeyCap.Action) {
        if searching {
            switch action {
            case .character(let letter): picker?.edit(letter)
            case .delete: picker?.edit(nil)
            case .space: picker?.edit(" ")
            case .enter:
                searching = false
                setNeedsLayout()
            case .emoji: toggleEmoji()
            case .letters, .numbers, .symbols:
                plane = action == .letters ? .letters : action == .numbers ? .numbers : .symbols
                buildKeys()
            default: break
            }
            return
        }
        let time = CACurrentMediaTime()
        if action != .shift { lastShift = 0 }
        var next = plane
        switch action {
        case .shift:
            if time - lastShift < 0.32 {
                session.shift = .locked
                lastShift = 0
            } else {
                session.shift = session.shift == .off ? .once : .off
                lastShift = time
            }
        case .character(let letter):
            session.type(letter)
            if letter == "'" { next = .letters }
        case .numbers: next = .numbers
        case .symbols: next = .symbols
        case .letters: next = .letters
        case .enter:
            session.type("\n")
            next = .letters
        case .space:
            session.space(at: time)
            next = .letters
        case .delete: session.backspace()
        case .globe: break
        case .emoji: toggleEmoji()
        }
        if next != plane {
            plane = next
            buildKeys()
        } else {
            refresh()
        }
    }

    private func accentCell(at x: CGFloat, count: Int) -> Int {
        let width = max(1, accents.bounds.width / CGFloat(count))
        return min(count - 1, max(0, Int((x - accents.frame.minX) / width)))
    }

    private func showAccents(_ value: String, key: KeyCap, touchX: CGFloat) {
        guard layout.type != .asciiCapable, !layout.isPad else { return }
        let choices = [
            "a": "aàáâäæãåā", "e": "eèéêëēėę", "i": "iìíîïī", "o": "oòóôöœõøō",
            "u": "uùúûüū", "c": "cçćč", "n": "nñń", "s": "sßśš", "y": "yÿý",
            "z": "zžźż", ".": ".…", "-": "-–—", "'": "'’‘", "$": "$€£¥₹",
        ]
        let variants: [String]
        if (value == "." || value == ".com") && (layout.isAddress || layout.type == .webSearch) {
            variants = [".com", ".org", ".net", ".edu", ".gov", ".us"]
        } else if let letters = choices[value] {
            variants = letters.map(String.init)
        } else {
            return
        }
        handledHold = true
        for view in accents.arrangedSubviews { view.removeFromSuperview() }
        let suffixes = variants[0].count > 1
        let itemWidth = max(1, min(suffixes ? 56 : 34, (bounds.width - 6) / CGFloat(variants.count)))
        let width = CGFloat(variants.count) * itemWidth
        let alignRight = key.frame.midX > bounds.midX
        accents.frame = CGRect(
            x: min(
                bounds.width - width - 3, max(3, key.frame.midX - (alignRight ? width - itemWidth / 2 : itemWidth / 2))),
            y: max(3, key.frame.minY - 42), width: width, height: 42)
        // The screen edge can shift the menu. Keep the default under a stationary finger.
        accentIndex = accentCell(at: touchX, count: variants.count)
        var choicesInOrder = Array(variants.dropFirst())
        if alignRight { choicesInOrder.reverse() }
        choicesInOrder.insert(variants[0], at: accentIndex)
        for variant in choicesInOrder {
            let label = UILabel()
            label.text = variant
            label.font = .systemFont(ofSize: suffixes ? 16 : 21)
            label.textAlignment = .center
            accents.addArrangedSubview(label)
        }
        highlightAccent()
        accents.isHidden = false
    }

    private func highlightAccent() {
        for (i, view) in accents.arrangedSubviews.enumerated() {
            view.backgroundColor = i == accentIndex ? JivePalette.accent : .clear
            (view as? UILabel)?.textColor = i == accentIndex ? JivePalette.onAccent : JivePalette.text
        }
    }
}
