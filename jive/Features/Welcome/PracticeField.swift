import SwiftUI

/// Lets people try the shipping keyboard before enabling the extension in Settings.
struct PracticeField: UIViewRepresentable {
    @Binding var useSystem: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let field = UITextView()
        field.font = .preferredFont(forTextStyle: .title3)
        field.adjustsFontForContentSizeCategory = true
        field.backgroundColor = .clear
        field.accessibilityIdentifier = "Practice"
        field.returnKeyType = .default
        field.delegate = context.coordinator
        context.coordinator.field = field
        context.coordinator.showSystem = { useSystem = true }
        context.coordinator.configure(system: useSystem)
        return field
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        if (uiView.inputView == nil) != useSystem { context.coordinator.configure(system: useSystem) }
    }

    @MainActor final class Coordinator: NSObject, KeyboardDocument, UITextViewDelegate {
        weak var field: UITextView?
        weak var keyboard: KeyboardView?
        var showSystem: (() -> Void)?
        private var editing = false

        func configure(system: Bool) {
            guard let field else { return }
            if system {
                field.inputView = nil
            } else {
                let input = UIInputView(frame: CGRect(x: 0, y: 0, width: 402, height: 335), inputViewStyle: .keyboard)
                let keys = KeyboardView(document: self)
                keys.frame = CGRect(x: 0, y: 0, width: 402, height: KeyboardView.height)
                keys.autoresizingMask = [.flexibleWidth]
                keyboard = keys
                input.addSubview(keys)
                let emoji = UIButton(type: .system)
                let mic = UIButton(type: .system)
                for (button, name, x) in [(emoji, "face.smiling", 12), (mic, "mic", 330)] {
                    button.tintColor = .label
                    button.setImage(
                        UIImage(
                            systemName: name,
                            withConfiguration:
                                UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)), for: .normal)
                    button.frame = CGRect(x: x, y: 264, width: 60, height: 60)
                    button.autoresizingMask = button == mic ? .flexibleLeftMargin : .flexibleRightMargin
                    input.addSubview(button)
                }
                emoji.accessibilityLabel = "Emoji"
                emoji.addAction(UIAction { [weak keys] _ in keys?.toggleEmoji() }, for: .touchUpInside)
                mic.accessibilityLabel = "Switch to system keyboard for dictation"
                mic.addAction(UIAction { [weak self] _ in self?.showSystem?() }, for: .touchUpInside)
                field.inputView = input
            }
            field.reloadInputViews()
        }
        private var range: NSRange { field?.selectedRange ?? NSRange(location: 0, length: 0) }
        var before: String? { (field?.text as NSString?)?.substring(to: range.location) }
        var after: String? { (field?.text as NSString?)?.substring(from: NSMaxRange(range)) }
        var hasSelection: Bool { range.length > 0 }
        var allowsCorrection: Bool { true }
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
