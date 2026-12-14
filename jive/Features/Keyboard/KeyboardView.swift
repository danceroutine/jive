import UIKit

/// The practice screen and iOS extension use the same key views, gesture path and editor.
final class KeyboardView: UIView {
    enum Plane { case letters, numbers, symbols }
    static let height: CGFloat = 268
    let session: KeyboardSession
    // The iPhone extension container supplies top and bottom padding outside its interactive area.
    var systemPadding: UIEdgeInsets = .zero
    var returnLabel = "return"
    var needsGlobe = false { didSet { if oldValue != needsGlobe { buildKeys() } } }
    var emojiKey = false { didSet { if oldValue != emojiKey { buildKeys() } } }
    private var picker: EmojiPicker?
    private var searching = false
    var configureGlobe: ((UIControl) -> Void)?
    var hostCapitalization = true
    private let preferences = KeyboardPreferences()
    private let bar = CandidateBar()
    private var rows: [[KeyCap]] = []
    private var plane = Plane.letters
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
    private let optionsPanel = UIStackView()
    private var pitch: CGFloat { max(1, (bounds.width - 7) / 10) }
    private var rowPitch: CGFloat { min(54, max(30, (bounds.height - 46) / 4)) }
    private var rowTop: CGFloat { min(46.5, bounds.height - rowPitch * 4 - 5.5) }
    private static let engine = Task.detached(priority: .userInitiated) {
        try TypingEngine(words: EnglishVocabulary.bundled().words)
    }

    init(document: KeyboardDocument) {
        session = KeyboardSession(document: document)
        super.init(frame: .zero)
        layer.cornerRadius = 29
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        clipsToBounds = true
        addSubview(bar)
        bar.choose = { [weak self] word in
            self?.session.choose(word)
            self?.refresh()
        }
        bar.save = { [weak self] word in self?.learn(word) }
        trail.lineWidth = 5.5
        trail.strokeColor = UIColor.systemBlue.withAlphaComponent(0.67).cgColor
        trail.fillColor = nil
        trail.lineCap = .round
        trail.lineJoin = .round
        trail.zPosition = 2
        layer.addSublayer(trail)
        accents.distribution = .fillEqually
        accents.backgroundColor = .secondarySystemBackground
        accents.layer.cornerRadius = 10
        accents.layer.zPosition = 3
        accents.isHidden = true
        addSubview(accents)
        applyPreferences()
        buildKeys()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: KeyboardView, _) in view.refresh() }
        loadVocabulary()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func loadVocabulary() {
        loading?.cancel()
        loading = Task { [weak self] in
            do {
                var engine = try await Self.engine.value
                guard !Task.isCancelled, let self else { return }
                for word in preferences.personal { engine.learn(word) }
                session.engine = engine
                refresh()
            } catch {
                self?.loadFailed = true
                self?.refresh()
            }
        }
    }

    private func applyPreferences() {
        session.autoCorrect = preferences.corrections
        session.capitalize = preferences.capitals && hostCapitalization
        session.reset()
    }

    func hostChanged(reset: Bool = false) {
        session.capitalize = preferences.capitals && hostCapitalization
        if reset { session.reset() } else { session.synchronize() }
        refresh()
    }

    private func learn(_ word: String) {
        guard !word.isEmpty, word.count <= 32, session.document.allowsCorrection else { return }
        if !preferences.personal.contains(word) {
            preferences.personal += [word]
            loadVocabulary()
        }
        session.choose(word)
        refresh()
        bar.set(words: [], literal: nil, message: "Saved to your words")
    }

    private func buildKeys() {
        rows.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        let values: [String] =
            switch plane {
            case .letters: QWERTY.rows
            case .numbers: ["1234567890", "-/:;()$&@\"", ".,?!'"]
            case .symbols: ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"]
            }
        var actions: [[KeyCap.Action]] = values.map { $0.map { .character(String($0)) } }
        actions[2].insert(plane == .letters ? .shift : plane == .numbers ? .symbols : .numbers, at: 0)
        actions[2].append(.delete)
        var bottom: [KeyCap.Action] = [plane == .letters ? .numbers : .letters]
        if needsGlobe { bottom.append(.globe) } else if emojiKey { bottom.append(.emoji) }
        bottom += [.space, .enter]
        actions.append(bottom)
        rows = actions.map { row in
            row.map { action in
                let key = KeyCap(action, keyboard: self)
                if action == .globe { configureGlobe?(key) }
                addSubview(key)
                return key
            }
        }
        setNeedsLayout()
        refresh()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let safe = bounds.inset(by: systemPadding)
        let barStart = max(1, systemPadding.top)
        bar.frame = CGRect(x: 0, y: barStart, width: bounds.width, height: max(0, rowTop - barStart + 1))
        optionsPanel.frame = safe.insetBy(dx: 18, dy: 4)
        picker?.frame = searching ? bar.frame : safe
        for (index, row) in rows.enumerated() {
            let y = rowTop + CGFloat(index) * rowPitch
            let count = CGFloat(row.count)
            for (column, key) in row.enumerated() {
                let i = CGFloat(column)
                var x = (10 - count) / 2 + i
                var width: CGFloat = 1
                if index == 2 {
                    let letters = count - 2
                    width = 7 / letters
                    x = 1.5 + (i - 1) * width
                    if column == 0 {
                        x = 0
                        width = 1.3
                    }
                    if column == row.count - 1 {
                        x = 8.7
                        width = 1.3
                    }
                } else if index == 3 {
                    switch key.action {
                    case .enter:
                        x = 7.5
                        width = 2.5
                    case .space:
                        x = 2.5
                        width = 5
                    case .globe, .emoji:
                        x = 1.25
                        width = 1.25
                    default:
                        x = 0
                        width = (needsGlobe || emojiKey) ? 1.25 : 2.5
                    }
                }
                key.frame = CGRect(x: 3.5 + x * pitch, y: y, width: width * pitch, height: rowPitch)
            }
        }
    }

    private func refresh() {
        backgroundColor =
            traitCollection.userInterfaceStyle == .dark
            ? UIColor(white: 0.15, alpha: 1) : UIColor(red: 226 / 255, green: 228 / 255, blue: 232 / 255, alpha: 1)
        for row in rows { for key in row { key.update() } }
        bar.set(
            words: session.options, literal: session.typed.isEmpty ? nil : session.typed,
            message: loadFailed
                ? "Dictionary unavailable · tap to type" : session.engine == nil ? "Loading dictionary…" : nil)
    }

    private func normalized(_ point: CGPoint) -> QWERTY.Point {
        QWERTY.Point(Float((point.x - 3.5) / pitch), Float((point.y - rowTop) / rowPitch))
    }

    func began(_ key: KeyCap, touch: UITouch) {
        if let previous = active {
            // Overlapping thumb taps should land in press order.
            ended(previous, touch: nil)
        }
        active = key
        handledHold = false
        let point = touch.location(in: self)
        stroke = LetterStroke()
        stroke.append(normalized(point))
        trailPath = UIBezierPath()
        trailPath.move(to: point)
        if preferences.feedback { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.5) }
        if key.action == .delete { activate(.delete) }
        if searching { return }
        hold = Task { [weak self, weak key] in
            try? await Task.sleep(for: .milliseconds(410))
            guard !Task.isCancelled, let self, let key, active === key else { return }
            switch key.action {
            case .delete:
                while !Task.isCancelled {
                    activate(.delete)
                    try? await Task.sleep(for: .milliseconds(85))
                }
            case .space:
                cursorX = point.x
                handledHold = true
                rows.flatMap { $0 }.forEach { $0.alpha = 0.45 }
            case .character(let letter):
                showAccents(letter, key: key)
            case .numbers, .letters:
                handledHold = true
                showOptions()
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
            accentIndex = min(accents.arrangedSubviews.count - 1, max(0, Int((point.x - accents.frame.minX) / 34)))
            highlightAccent()
        } else if case .character = key.action, plane == .letters {
            stroke.append(normalized(point))
            trailPath.addLine(to: point)
            if stroke.isSwipe {
                hold?.cancel()
                trail.path = trailPath.cgPath
            }
        }
    }

    func ended(_ key: KeyCap, touch: UITouch?) {
        guard active === key else { return }
        if let touch { moved(key, point: touch.location(in: self)) }
        let accent = accents.isHidden ? nil : (accents.arrangedSubviews[accentIndex] as? UILabel)?.text
        let trace = stroke.trace
        cancel(key)
        if let accent {
            activate(.character(accent))
        } else if !handledHold && key.action != .delete {
            if let trace, session.engine != nil, !searching {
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
        active = nil
        trail.path = nil
        cursorX = nil
        accents.isHidden = true
        for row in rows { for cap in row { cap.alpha = 1 } }
    }

    func toggleEmoji() {
        if let picker {
            picker.removeFromSuperview()
            self.picker = nil
            searching = false
            bar.isHidden = false
            refresh()
            return
        }
        let panel = EmojiPicker(
            editing: { [weak self] editing in
                self?.searching = editing
                self?.setNeedsLayout()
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
        panel.backgroundColor = backgroundColor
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

    private func showAccents(_ value: String, key: KeyCap) {
        let choices = [
            "a": "aàáâäæãåā", "e": "eèéêëēėę", "i": "iìíîïī", "o": "oòóôöœõøō",
            "u": "uùúûüū", "c": "cçćč", "n": "nñń", "s": "sßśš", "y": "yÿý",
            "z": "zžźż", ".": ".…", "-": "-–—", "'": "'’‘", "$": "$€£¥₹",
        ]
        guard let letters = choices[value] else { return }
        handledHold = true
        accents.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let width = CGFloat(letters.count) * 34
        let alignRight = key.frame.midX > bounds.midX
        for letter in alignRight ? Array(letters.reversed()) : Array(letters) {
            let label = UILabel()
            label.text = String(letter)
            label.font = .systemFont(ofSize: 21)
            label.textAlignment = .center
            accents.addArrangedSubview(label)
        }
        accents.frame = CGRect(
            x: min(bounds.width - width - 3, max(3, key.frame.midX - (alignRight ? width - 17 : 17))),
            y: max(3, key.frame.minY - 42), width: width, height: 42)
        accentIndex = alignRight ? letters.count - 1 : 0
        highlightAccent()
        accents.isHidden = false
    }

    private func highlightAccent() {
        for (i, view) in accents.arrangedSubviews.enumerated() {
            view.backgroundColor = i == accentIndex ? .systemBlue : .clear
            (view as? UILabel)?.textColor = i == accentIndex ? .white : .label
        }
    }

    private func showOptions() {
        optionsPanel.arrangedSubviews.forEach { $0.removeFromSuperview() }
        optionsPanel.axis = .vertical
        optionsPanel.distribution = .fillEqually
        optionsPanel.backgroundColor = .secondarySystemBackground
        optionsPanel.layer.cornerRadius = 18
        optionsPanel.layoutMargins = UIEdgeInsets(top: 4, left: 16, bottom: 4, right: 16)
        optionsPanel.isLayoutMarginsRelativeArrangement = true
        addSubview(optionsPanel)
        for (name, path) in [
            ("Auto-Correction", \KeyboardPreferences.corrections),
            ("Auto-Capitalization", \.capitals), ("Haptics", \.feedback),
        ] {
            let toggle = UISwitch()
            toggle.isOn = preferences[keyPath: path]
            toggle.accessibilityLabel = name
            toggle.addAction(
                UIAction { [weak toggle, weak self] _ in
                    self?.preferences[keyPath: path] = toggle?.isOn == true
                    self?.applyPreferences()
                }, for: .valueChanged)
            let title = UILabel()
            title.text = name
            let row = UIStackView(arrangedSubviews: [title, toggle])
            row.alignment = .center
            optionsPanel.addArrangedSubview(row)
        }
        let forget = UIButton(type: .system)
        forget.setTitle("Forget saved words (\(preferences.personal.count))", for: .normal)
        forget.isEnabled = !preferences.personal.isEmpty
        forget.addAction(
            UIAction { [weak self, weak forget] _ in
                guard let self, let forget else { return }
                if forget.title(for: .normal) == "Confirm forget all" {
                    preferences.personal = []
                    loadVocabulary()
                    forget.setTitle("Saved words cleared", for: .normal)
                    forget.isEnabled = false
                } else {
                    forget.setTitle("Confirm forget all", for: .normal)
                }
            }, for: .touchUpInside)
        optionsPanel.addArrangedSubview(forget)
        let done = UIButton(type: .system)
        done.setTitle("Done", for: .normal)
        done.addAction(
            UIAction { [weak self] _ in
                self?.optionsPanel.removeFromSuperview()
                self?.refresh()
            }, for: .touchUpInside)
        optionsPanel.addArrangedSubview(done)
        setNeedsLayout()
    }
}
