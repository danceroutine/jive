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
        keyboard = KeyboardView(
            document: ProxyDocument(controller: self), keyboardType: textDocumentProxy.keyboardType ?? .default)
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        keyboard.emojiKey = true
        keyboard.systemPadding = padding
        view.clipsToBounds = false
        keyboard.configureGlobe = { [weak self] control in
            control.addTarget(
                self, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
        }
        keyboard.advanceInputMode = { [weak self] in self?.advanceToNextInputMode() }
        view.addSubview(keyboard)
        NotificationCenter.default.addObserver(
            self, selector: #selector(hostBecameActive), name: .NSExtensionHostDidBecomeActive, object: nil)
        let height = view.heightAnchor.constraint(equalToConstant: contentHeight)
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

    @objc private func hostBecameActive() {
        sync(onlyIfTraitsChanged: true)
        keyboard.reloadPreferences()
    }

    private var contentHeight: CGFloat {
        (traitCollection.verticalSizeClass == .compact ? 204 : keyboard.layout.portraitHeight) - padding.top
            - padding.bottom
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        keyboard.needsGlobe = needsInputModeSwitchKey
        sync(onlyIfTraitsChanged: true)
        height?.constant = contentHeight
    }

    override func textWillChange(_ textInput: UITextInput?) { sync(onlyIfTraitsChanged: true) }
    override func textDidChange(_ textInput: UITextInput?) { sync() }
    override func selectionDidChange(_ textInput: UITextInput?) { sync() }

    private func sync(reset: Bool = false, onlyIfTraitsChanged: Bool = false) {
        guard let keyboard else { return }
        let proxy = textDocumentProxy
        // During initial layout the public getter can return nil before the host connects.
        // Read its Objective-C result directly to avoid Swift's non-optional UUID bridge.
        let getter = #selector(getter: UITextDocumentProxy.documentIdentifier)
        let identifier = proxy.perform(getter)?.takeUnretainedValue() as? UUID
        let newDocument = reset || documentID != identifier
        let type = proxy.keyboardType ?? .default
        let capitalization = proxy.autocapitalizationType ?? .sentences
        let label = (proxy.returnKeyType ?? .default).jiveLabel
        let style: UIUserInterfaceStyle =
            switch proxy.keyboardAppearance {
            case .light: .light
            case .dark: .dark
            default: .unspecified
            }
        if onlyIfTraitsChanged && !newDocument && keyboard.layout.type == type
            && keyboard.hostCapitalization == capitalization && keyboard.returnLabel == label
            && keyboard.overrideUserInterfaceStyle == style
        {
            return
        }
        documentID = identifier
        keyboard.hostCapitalization = capitalization
        keyboard.overrideUserInterfaceStyle = style
        keyboard.returnLabel = label
        keyboard.hostChanged(keyboardType: type, reset: newDocument)
        height?.constant = contentHeight
    }

    private final class ProxyDocument: KeyboardDocument {
        weak var controller: KeyboardViewController?
        init(controller: KeyboardViewController) { self.controller = controller }
        private var proxy: UITextDocumentProxy? { controller?.textDocumentProxy }
        var before: String? { proxy?.documentContextBeforeInput }
        var after: String? { proxy?.documentContextAfterInput }
        var hasSelection: Bool { proxy?.selectedText?.isEmpty == false }
        var allowsCorrection: Bool {
            guard let proxy else { return false }
            return proxy.autocorrectionType != .no
        }
        func insert(_ text: String) { proxy?.insertText(text) }
        func deleteOne() { proxy?.deleteBackward() }
        func move(_ offset: Int) { proxy?.adjustTextPosition(byCharacterOffset: offset) }
    }
}
