import UIKit

/// A full-pitch touch target with an inset visual key face.
final class KeyCap: UIControl {
    enum Action: Equatable {
        case character(String)
        case numbers, symbols, letters, shift, space, enter, delete, globe, emoji
    }

    let action: Action
    weak var keyboard: KeyboardView?
    private let face = UIView()
    private let label = UILabel()
    private let icon = UIImageView()
    private var inset: CGFloat = 3
    private var fontSize: CGFloat = 22
    private var baseline: CGFloat = 0

    init(_ action: Action, keyboard: KeyboardView) {
        self.action = action
        self.keyboard = keyboard
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = [.keyboardKey]
        face.isUserInteractionEnabled = false
        face.layer.cornerCurve = .continuous
        face.layer.cornerRadius = 8.5
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.62
        icon.contentMode = .center
        addSubview(face)
        face.addSubview(label)
        face.addSubview(icon)
        update()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isHighlighted: Bool {
        didSet { updateColor() }
    }

    private func updateColor() {
        let dark = traitCollection.userInterfaceStyle == .dark
        face.backgroundColor =
            isHighlighted
            ? UIColor(white: dark ? 0.62 : 0.76, alpha: 1)
            : UIColor(white: dark ? 0.32 : 1, alpha: 1)
        label.textColor = .label
        icon.tintColor = .label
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
            display = upper ? value.uppercased() : value
            fontSize = upper || value.first?.isLetter != true ? 22 : 23.5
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
        icon.image = symbol.flatMap {
            UIImage(
                systemName: $0,
                withConfiguration:
                    UIImage.SymbolConfiguration(pointSize: 19.25, weight: .regular))
        }
        updateColor()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height
        let scale = min(1, height / 54)
        face.frame = bounds.insetBy(dx: inset, dy: 5.5 * scale)
        label.font = .systemFont(
            ofSize: fontSize * max(0.82, scale), weight: UIFont.Weight(0.055), width: UIFont.Width(-0.045))
        label.frame = face.bounds.offsetBy(dx: 0, dy: baseline)
        icon.frame = face.bounds
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        keyboard?.began(self, touch: touch)
        return true
    }
    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        for sample in event?.coalescedTouches(for: touch) ?? [touch] {
            keyboard?.moved(self, point: sample.location(in: keyboard))
        }
        return true
    }
    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        keyboard?.ended(self, touch: touch)
    }
    override func cancelTracking(with event: UIEvent?) {
        keyboard?.cancel(self)
    }
    override func accessibilityActivate() -> Bool {
        keyboard?.activate(action)
        return true
    }
}
