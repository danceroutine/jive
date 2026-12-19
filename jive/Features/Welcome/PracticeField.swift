import SwiftUI

/// Lets people try the shipping keyboard before enabling the extension in Settings.
struct PracticeField: UIViewRepresentable {
    @Binding var useSystem: Bool
    let type: UIKeyboardType
    let preferences: KeyboardPreferences

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let field = UITextView()
        field.font = .preferredFont(forTextStyle: .title3)
        field.adjustsFontForContentSizeCategory = true
        field.backgroundColor = .clear
        field.textColor = JivePalette.text
        field.tintColor = JivePalette.accent
        field.accessibilityIdentifier = "Practice"
        field.delegate = context.coordinator
        context.coordinator.field = field
        context.coordinator.showSystem = { useSystem = true }
        context.coordinator.configure(system: useSystem, type: type)
        return field
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.keyboardType != type || (uiView.inputView == nil) != useSystem {
            context.coordinator.configure(system: useSystem, type: type)
        }
        context.coordinator.keyboard?.reloadPreferences(preferences)
    }

    @MainActor final class Coordinator: NSObject, KeyboardDocument, UITextViewDelegate {
        weak var field: UITextView?
        weak var keyboard: KeyboardView?
        var showSystem: (() -> Void)?
        private var editing = false

        func configure(system: Bool, type: UIKeyboardType) {
            guard let field else { return }
            // A live reload alone can leave a remote keyboard with the old input traits.
            let refocus = system && field.isFirstResponder && field.keyboardType != type
            if refocus { field.resignFirstResponder() }
            let layout = KeyboardLayout(type)
            field.keyboardType = type
            field.autocorrectionType = layout.isAddress || layout.isPad ? .no : .default
            field.autocapitalizationType = layout.isAddress || layout.isPad ? .none : .sentences
            field.returnKeyType = type == .webSearch ? .search : type == .URL ? .go : .default
            if system {
                keyboard = nil
                field.inputView = nil
            } else {
                let height = layout.portraitHeight
                let input = UIInputView(
                    frame: CGRect(x: 0, y: 0, width: 402, height: height + 67), inputViewStyle: .keyboard)
                let footer = UIView(frame: CGRect(x: 0, y: height, width: 402, height: 67))
                footer.backgroundColor = JivePalette.background
                footer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                input.addSubview(footer)
                let keys = KeyboardView(document: self, keyboardType: type)
                keys.returnLabel = field.returnKeyType.jiveLabel
                keys.hostCapitalization = field.autocapitalizationType
                keys.hostChanged()
                keys.frame = CGRect(x: 0, y: 0, width: 402, height: height)
                keys.autoresizingMask = [.flexibleWidth]
                keyboard = keys
                input.addSubview(keys)
                let emoji = KeyboardButton()
                let mic = KeyboardButton()
                for (button, name, x) in [(emoji, "face.smiling", 12), (mic, "mic", 330)] {
                    button.tintColor = JivePalette.muted
                    button.setImage(
                        UIImage(
                            systemName: name,
                            withConfiguration:
                                UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)), for: .normal)
                    button.frame = CGRect(x: CGFloat(x), y: height - 4, width: 60, height: 60)
                    button.autoresizingMask = button == mic ? .flexibleLeftMargin : .flexibleRightMargin
                    input.addSubview(button)
                }
                emoji.accessibilityLabel = "Emoji"
                emoji.isHidden = !layout.allowsEmoji
                mic.isHidden = layout.isPad
                emoji.addAction(UIAction { [weak keys] _ in keys?.toggleEmoji() }, for: .touchUpInside)
                mic.accessibilityLabel = "Switch to system keyboard for dictation"
                mic.addAction(UIAction { [weak self] _ in self?.showSystem?() }, for: .touchUpInside)
                field.inputView = input
            }
            if refocus {
                field.becomeFirstResponder()
            } else {
                field.reloadInputViews()
            }
        }
        private var range: NSRange { field?.selectedRange ?? NSRange(location: 0, length: 0) }
        var before: String? { (field?.text as NSString?)?.substring(to: range.location) }
        var after: String? { (field?.text as NSString?)?.substring(from: NSMaxRange(range)) }
        var hasSelection: Bool { range.length > 0 }
        var allowsCorrection: Bool { field?.autocorrectionType != .no }
        func insert(_ text: String) {
            editing = true
            field?.insertText(text)
            editing = false
        }
        func deleteOne() {
            editing = true
            field?.deleteBackward()
            editing = false
        }
        func move(_ offset: Int) {
            guard let field, let start = field.selectedTextRange?.start,
                let end = field.position(from: start, offset: offset)
            else { return }
            field.selectedTextRange = field.textRange(from: end, to: end)
        }
        func textViewDidChangeSelection(_ textView: UITextView) {
            if !editing { keyboard?.hostChanged() }
        }
    }
}
