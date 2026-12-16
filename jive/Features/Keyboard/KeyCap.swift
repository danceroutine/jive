import UIKit

/// A full-pitch touch target with an inset visual key face.
final class KeyCap: UIControl {
    enum Action: Equatable {
        case character(String)
        case numbers, symbols, letters, shift, space, enter, delete, globe, emoji
    }

    let slot: KeyboardLayout.Slot
    var action: Action { slot.action }
    weak var keyboard: KeyboardView?
    private let face = UIView()
    private let label = UILabel()
    private let icon = UIImageView()
    private var digitHint: UILabel?
    private var inset: CGFloat = 3
    private var fontSize: CGFloat = 22
    private var baseline: CGFloat = 0

    init(_ slot: KeyboardLayout.Slot, keyboard: KeyboardView) {
        self.slot = slot
        self.keyboard = keyboard
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = [.keyboardKey]
        face.isUserInteractionEnabled = false
        face.layer.cornerCurve = .continuous
        face.layer.cornerRadius = keyboard.layout.isPad ? 12 : 8.5
        face.layer.borderWidth = 0.75
        face.layer.shadowColor = JivePalette.controlShadow.cgColor
        face.layer.shadowOffset = CGSize(width: 0, height: 1)
        face.layer.shadowRadius = 0.5
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.62
        if action == .space {
            icon.image = UIImage(resource: .dumpling)
            icon.contentMode = .scaleAspectFit
            icon.alpha = 0.45
        } else {
            icon.contentMode = .center
        }
        addSubview(face)
        face.addSubview(label)
        face.addSubview(icon)
        if keyboard.layout.isPad, case .character(let digit) = action, let number = Int(digit), (2...9).contains(number)
        {
            let hint = UILabel()
            let letters = ["ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"][number - 2]
            hint.attributedText = NSAttributedString(string: letters, attributes: [.kern: 2])
            hint.textAlignment = .center
            hint.textColor = JivePalette.secondary
            hint.font = .systemFont(ofSize: 9.25, weight: .semibold)
            face.addSubview(hint)
            digitHint = hint
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (key: KeyCap, _) in key.updateColor() }
        update()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isHighlighted: Bool {
        didSet { updateColor() }
    }

    private func updateColor() {
        let shifted = action == .shift && keyboard?.session.shift != .off
        let selected = shifted || isHighlighted
        let border = selected ? JivePalette.selectedBorder : JivePalette.border
        face.layer.borderColor = border.resolvedColor(with: traitCollection).cgColor
        face.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0 : 1
        face.alpha = isHighlighted ? JivePalette.pressedOpacity : 1
        if let layout = keyboard?.layout, layout.isPad, !isHighlighted,
            action == .delete || action == .globe || action == .character(layout.decimalSeparator)
        {
            face.layer.borderColor = UIColor.clear.cgColor
            face.layer.shadowOpacity = 0
            face.backgroundColor = .clear
            icon.tintColor = JivePalette.text
        } else if action == .enter {
            face.backgroundColor = JivePalette.accent
            label.textColor = JivePalette.onAccent
            icon.tintColor = JivePalette.onAccent
        } else {
            face.backgroundColor = selected ? JivePalette.selected : JivePalette.raised
            label.textColor = JivePalette.text
            icon.tintColor = selected ? JivePalette.accent : JivePalette.muted
        }
    }

    func update() {
        let upper = keyboard?.session.shift != .off
        var symbol: String?
        var display = ""
        var spoken: String?
        baseline = -1
        fontSize = 18
        switch action {
        case .character(let value):
            display = upper && value.count == 1 ? value.uppercased() : value
            fontSize = value.count > 1 ? 17 : upper || value.first?.isLetter != true ? 22 : 23.5
            baseline = upper ? -1 : -1.5
        case .shift:
            spoken = "Shift"
            symbol = keyboard?.session.shift == .locked ? "capslock.fill" : upper ? "shift.fill" : "shift"
        case .delete:
            spoken = "Delete"
            symbol = "delete.backward"
        case .numbers:
            display = "123"
            spoken = "more"
        case .letters:
            display = "ABC"
            spoken = "letters"
        case .symbols:
            display = "#+="
            fontSize = 15
        case .space: spoken = "space"
        case .enter:
            spoken = keyboard?.returnLabel ?? "return"
            if spoken == "return" { symbol = "return" } else { display = spoken ?? "" }
        case .emoji:
            spoken = "Emoji"
            symbol = "face.smiling"
        case .globe:
            spoken = "Next keyboard"
            symbol = "globe"
        }
        accessibilityLabel = spoken ?? display
        accessibilityIdentifier = "key." + (spoken ?? display.lowercased())
        label.text = display
        if action != .space {
            icon.image = symbol.flatMap {
                UIImage(
                    systemName: $0,
                    withConfiguration:
                        UIImage.SymbolConfiguration(
                            pointSize: keyboard?.layout.isPad == true ? 22 : 19.25, weight: .regular))
            }
        }
        updateColor()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height
        let scale = min(1, height / 54)
        let pad = keyboard?.layout.isPad == true
        let frame = bounds.insetBy(dx: inset, dy: (pad ? 3 : 5.5) * scale)
        if face.frame != frame {
            face.frame = frame
            face.layer.shadowPath = UIBezierPath(roundedRect: face.bounds, cornerRadius: face.layer.cornerRadius).cgPath
        }
        label.font = .systemFont(
            ofSize: fontSize * max(0.82, scale), weight: UIFont.Weight(0.055), width: UIFont.Width(-0.045))
        let roomForHints = pad && face.bounds.height >= 40
        digitHint?.isHidden = !roomForHints
        digitHint?.frame = CGRect(x: 0, y: face.bounds.midY + 9, width: face.bounds.width, height: 12)
        label.frame = face.bounds.offsetBy(dx: 0, dy: roomForHints ? -5 : baseline)
        if action == .space {
            // The navbar SVG includes padding around its outline.
            let side = 14 * max(0.85, scale)
            icon.frame = CGRect(
                x: face.bounds.maxX - side - 5, y: face.bounds.maxY - side - 4, width: side, height: side)
        } else {
            icon.frame = face.bounds
        }
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        keyboard?.began(self, at: touch.location(in: keyboard))
        return true
    }
    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        for sample in event?.coalescedTouches(for: touch) ?? [touch] {
            keyboard?.moved(self, point: sample.location(in: keyboard))
        }
        return true
    }
    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        keyboard?.ended(self, at: touch?.location(in: keyboard))
    }
    override func cancelTracking(with event: UIEvent?) {
        keyboard?.cancel(self)
    }
    override func accessibilityActivate() -> Bool {
        guard let keyboard else { return false }
        if action == .globe {
            // VoiceOver activation has no touch event for the system's input mode menu.
            guard let advance = keyboard.advanceInputMode else { return false }
            advance()
        } else {
            keyboard.activate(action)
        }
        return true
    }
}
