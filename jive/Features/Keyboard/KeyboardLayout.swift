import UIKit

/// The host chooses the keyboard type. The user's 123, #+= and ABC choices
/// stay local to that field. Positions are measured in QWERTY key pitches.
struct KeyboardLayout {
    enum Plane { case letters, numbers, symbols }

    struct Slot {
        let action: KeyCap.Action
        let x: CGFloat
        let width: CGFloat

        init(_ action: KeyCap.Action, _ x: CGFloat, _ width: CGFloat = 1) {
            self.action = action
            self.x = x
            self.width = width
        }
    }

    let type: UIKeyboardType
    let decimalSeparator: String

    init(_ type: UIKeyboardType, locale: Locale = .current) {
        self.type = type
        decimalSeparator = locale.decimalSeparator ?? "."
    }

    var isPad: Bool { type == .numberPad || type == .asciiCapableNumberPad || type == .decimalPad }
    var portraitHeight: CGFloat { isPad ? 241 : 268 }
    var isAddress: Bool { type == .emailAddress || type == .URL }
    var allowsEmoji: Bool { !isPad && !isAddress && type != .asciiCapable }
    var startingPlane: Plane { type == .numbersAndPunctuation ? .numbers : .letters }

    func rows(plane: Plane, needsGlobe: Bool, emojiKey: Bool) -> [[Slot]] {
        if isPad { return padRows(needsGlobe: needsGlobe) }
        let characters: [String] =
            switch plane {
            case .letters: QWERTY.rows
            case .numbers: ["1234567890", "-/:;()$&@\"", ".,?!'"]
            case .symbols:
                ["[]{}#%^*+=", type == .asciiCapable ? "_\\|~<>$&`%" : "_\\|~<>€£¥•", ".,?!'"]
            }
        let first = characters[0].enumerated().map { Slot(.character(String($1)), CGFloat($0)) }
        let indent = (10 - CGFloat(characters[1].count)) / 2
        let second = characters[1].enumerated().map { Slot(.character(String($1)), CGFloat($0) + indent) }
        let left: KeyCap.Action = plane == .letters ? .shift : plane == .numbers ? .symbols : .numbers
        var third = [Slot(left, 0, 1.3)]
        let width = 7 / CGFloat(characters[2].count)
        for (i, character) in characters[2].enumerated() {
            third.append(Slot(.character(String(character)), 1.5 + CGFloat(i) * width, width))
        }
        third.append(Slot(.delete, 8.7, 1.3))

        let showEmoji = emojiKey && allowsEmoji
        var bottom = [Slot(plane == .letters ? .numbers : .letters, 0, needsGlobe || showEmoji ? 1.25 : 2.5)]
        if needsGlobe || showEmoji { bottom.append(Slot(needsGlobe ? .globe : .emoji, 1.25, 1.25)) }
        if plane == .letters {
            bottom += shortcuts
        } else {
            bottom.append(Slot(.space, 2.5, 5))
        }
        bottom.append(Slot(.enter, 7.5, 2.5))
        return [first, second, third, bottom]
    }

    private var shortcuts: [Slot] {
        switch type {
        case .URL:
            [Slot(.character("."), 2.5, 1.4), Slot(.character("/"), 3.9, 1.4), Slot(.character(".com"), 5.3, 2.2)]
        case .emailAddress, .twitter:
            [
                Slot(.space, 2.5, 2.5), Slot(.character("@"), 5, 1.25),
                Slot(.character(type == .twitter ? "#" : "."), 6.25, 1.25),
            ]
        case .webSearch:
            [Slot(.space, 2.5, 3.75), Slot(.character("."), 6.25, 1.25)]
        default:
            [Slot(.space, 2.5, 5)]
        }
    }

    private func padRows(needsGlobe: Bool) -> [[Slot]] {
        let width: CGFloat = 10 / 3
        var rows: [[Slot]] = []
        for digits in ["123", "456", "789"] {
            rows.append(digits.enumerated().map { Slot(.character(String($1)), CGFloat($0) * width, width) })
        }
        var bottom: [Slot] = []
        if needsGlobe { bottom.append(Slot(.globe, 0, type == .decimalPad ? width / 2 : width)) }
        if type == .decimalPad {
            let offset = needsGlobe ? width / 2 : 0
            bottom.append(Slot(.character(decimalSeparator), offset, width - offset))
        }
        bottom += [Slot(.character("0"), width, width), Slot(.delete, 2 * width, width)]
        rows.append(bottom)
        return rows
    }
}

extension UIReturnKeyType {
    var jiveLabel: String {
        switch self {
        case .search, .google, .yahoo: "search"
        case .send: "send"
        case .done: "done"
        case .go: "go"
        case .next: "next"
        case .join: "join"
        case .route: "route"
        case .emergencyCall: "emergency call"
        case .continue: "continue"
        default: "return"
        }
    }
}
