import UIKit

/// Bridges iOS's proxy to the same editor used by the app's practice keyboard.
final class KeyboardViewController: UIInputViewController {
    private var keyboard: KeyboardView!
    private var height: NSLayoutConstraint?
    private let padding = UIEdgeInsets(top: 17, left: 0, bottom: 8, right: 0)
    private var documentID: UUID?

    override func viewDidLoad() {
        super.viewDidLoad()
        hasDictationKey = false
        keyboard = KeyboardView(document: ProxyDocument(controller: self))
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        keyboard.emojiKey = true
        keyboard.systemPadding = padding
        view.clipsToBounds = false
        keyboard.configureGlobe = { [weak self] control in
            control.addTarget(
                self, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
        }
        view.addSubview(keyboard)
        let height = view.heightAnchor.constraint(equalToConstant: KeyboardView.height - padding.top - padding.bottom)
        height.priority = .defaultHigh
        self.height = height
        NSLayoutConstraint.activate([
            height, keyboard.topAnchor.constraint(equalTo: view.topAnchor, constant: -padding.top),
            keyboard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: padding.bottom),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        sync(reset: true)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        height?.constant =
            (traitCollection.verticalSizeClass == .compact ? 204 : KeyboardView.height) - padding.top - padding.bottom
        keyboard.needsGlobe = needsInputModeSwitchKey
    }

    override func textDidChange(_ textInput: UITextInput?) { sync() }
    override func selectionDidChange(_ textInput: UITextInput?) { sync() }

    private func sync(reset: Bool = false) {
        guard let keyboard else { return }
        let proxy = textDocumentProxy
        keyboard.hostCapitalization = proxy.autocapitalizationType != UITextAutocapitalizationType.none
        keyboard.overrideUserInterfaceStyle = proxy.keyboardAppearance == .dark ? .dark : .unspecified
        keyboard.returnLabel =
            switch proxy.returnKeyType {
            case .search, .google, .yahoo: "search"
            case .send: "send"
            case .done: "done"
            case .go: "go"
            case .next: "next"
            case .join: "join"
            default: "return"
            }
        keyboard.hostChanged(reset: reset || documentID != proxy.documentIdentifier)
        documentID = proxy.documentIdentifier
    }

    private final class ProxyDocument: KeyboardDocument {
        weak var controller: KeyboardViewController?
        init(controller: KeyboardViewController) { self.controller = controller }
        private var proxy: UITextDocumentProxy? { controller?.textDocumentProxy }
        var before: String? { proxy?.documentContextBeforeInput }
        var after: String? { proxy?.documentContextAfterInput }
        var hasSelection: Bool { proxy?.selectedText?.isEmpty == false }
        var allowsCorrection: Bool {
            guard let proxy, proxy.autocorrectionType != .no else { return false }
            switch proxy.keyboardType {
            case .emailAddress, .URL, .asciiCapableNumberPad, .numberPad, .phonePad: return false
            default: return true
            }
        }
        func insert(_ text: String) { proxy?.insertText(text) }
        func deleteOne() { proxy?.deleteBackward() }
        func move(_ offset: Int) { proxy?.adjustTextPosition(byCharacterOffset: offset) }
    }
}
